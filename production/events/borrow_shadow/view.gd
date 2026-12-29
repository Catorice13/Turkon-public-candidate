extends Node3D
const Room = preload("encounter.gd")
const Shore = preload("shore.gd")
const Weather = Shore.Weather
const Actor = Shore.Reflection.Double.Actor
const Sound = preload("sound.gd")
const Camera = preload("res://players/party_camera.gd")
const Devices = preload("res://players/device_input.gd")
var actors: Array[Actor] = []
var world: Room
var camera: Camera
var devices: Devices
var live := DisplayServer.get_name() != "headless"
var weather: Weather
var shore: Shore
var reflection: Shore.Reflection
var sound := Sound.new()


func build() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_4X
	weather = Weather.new()
	add_child(weather)
	if not Weather.noise_ready():
		Weather.keep_noise(Weather.make_noise())
	weather.setup()
	shore = Shore.new()
	add_child(shore)
	shore.build(world,weather)
	reflection = Shore.Reflection.new()
	add_child(reflection)
	reflection.build(world,actors,shore.quay.solid)
	sound.pool.actors = actors
	sound.setup(self,true)
	_present()


func _present() -> void:
	var split := 0.0
	match world.phase:
		Room.OPEN: split = smoothstep(5,Room.OPEN_TICKS,world.age)
		Room.PLAY: split = 1.0
		Room.FOLD: split = 1.0-smoothstep(10,Room.FOLD_TICKS,world.age)
	# Retain the party axes for mouse and positional audio throughout the tilt.
	camera.advance(Room.DT)
	var pitch := deg_to_rad(32-4*split+9*sin(PI*split))
	var back := Vector3.UP*sin(pitch)-Room.PartyFrame.ahead()*cos(pitch)
	var up := Vector3.UP*cos(pitch)+Room.PartyFrame.ahead()*sin(pitch)
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var tall := maxf(lerpf(9.7 if world.teams.size()>1 else 8.56,reflection.height*2,split),reflection.width/maxf(aspect,0.01))
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = tall
	var focus := Vector3.UP*0.79+up*tall*0.25*split
	camera.global_transform = Transform3D(Basis(Room.PartyFrame.right(),up,back),focus+back*Camera.DISTANCE)
	for view in actors:
		view.present(Room.DT,camera.global_basis.z)
	shore.present(world,split)
	reflection.present(world,actors,split)
	weather.follow(camera,camera.mix)
	sound.pool.frame(world.battle)
	for f in world.fighters:
		sound.pool.foot(f.global_position,f.last_motion.length(),f.slot,"")
	for e in world.events:
		match e.kind:
			&"engage": sound.play("pick",e.at,-5.0,0.68)
			&"marked": sound.play("pick",e.at,-7.5,0.86)
			&"reached": sound.play("undertow",e.at,-5.0,1.13)
			&"breach": sound.play("wash",e.at,-2.0,0.88)
			&"landed":
				sound.play("wood",e.at,-5.0,0.88)
				camera.shake(0.069)
			&"claimed": sound.play("clasp",e.at,-6.0)
	if world.phase == Room.OPEN:
		if world.age == 10:
			sound.play("wash",Vector3.ZERO,-4.0,0.68)
		if world.age == 48:
			sound.play("wash",Vector3.ZERO,-9.0,1.24)
	if world.phase == Room.RISE and world.age in [34,49]:
		sound.play("drop",Room.point(world.lands[-1 if world.age == 49 else 0]),-12.0)
	for i in world.teams.size():
		if world.taken_at[i] < 0:
			continue
		var age := world.ticks-int(world.taken_at[i])
		if age == Shore.Treasure.RELEASE:
			sound.play("shower",Room.point(world.lands[i]),-3.0)
		if age == Shore.Treasure.RELEASE+14:
			sound.play("wood",Room.point(world.lands[i]),-10.0,1.16)
		if age == 67:
			sound.play("pick",world.fighters[world.winners[i]].global_position,-7.0,1.24)
