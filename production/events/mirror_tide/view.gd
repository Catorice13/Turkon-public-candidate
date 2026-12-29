extends Node3D
const T = preload("tide.gd")
const Pier = preload("pier.gd")
const Weather = Pier.Weather
const Actor = preload("../../whitebox_room/view/actor_view.gd")
const Sound = preload("../water_gates/sound.gd")
const Camera = preload("res://players/party_camera.gd")
const Devices = preload("res://players/device_input.gd")
const Effects = preload("../../whitebox_room/view/effects_view.gd")
var effects: Effects
var world: T
var camera: Camera
var devices: Devices
var sound := Sound.new()
var actors: Array[Actor] = []
var weather: Weather
var pier: Pier
var live := DisplayServer.get_name()!="headless"
var _parts: Array[Array] = []


func build() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_4X
	if not Weather.noise_ready():
		Weather.keep_noise(Weather.make_noise())
	weather = Weather.new()
	add_child(weather)
	weather.setup()
	pier = Pier.new()
	add_child(pier)
	pier.setup(world,weather)
	if world.mode == T.CATCH:
		effects = Effects.new()
		add_child(effects)
		effects.setup(world.battle)
	for f in world.fighters:
		var actor := actors[f.slot]
		_parts.append(actor.find_children("*","GeometryInstance3D",true,false))
		if world.mode==T.SHADE:
			for part in _parts.back():
				part.layers = Weather.Mirror.REAL | Pier.SUNKEN
		pier.prompt_keys.append(["F","Enter","X"][devices.seats[f.slot].source])
	sound.pool.actors = actors
	sound.setup(self,true)
	_present()


func _present() -> void:
	camera.advance(T.DT)
	var pitch := deg_to_rad(37 if world.mode==T.SHADE else 42)
	var back := Vector3.UP*sin(pitch)-T.PartyFrame.ahead()*cos(pitch)
	var up := Vector3.UP*cos(pitch)+T.PartyFrame.ahead()*sin(pitch)
	var aspect := get_viewport().get_visible_rect().size.aspect()
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = maxf(9.92,18.18/maxf(0.01,aspect))
	var focus := Vector3.UP*(0.52 if world.mode==T.SHADE else 0.12)
	camera.global_transform = Transform3D(Basis(T.PartyFrame.right(),up,back),focus+back*Camera.DISTANCE)
	sound.pool.frame(world.battle)
	for e in world.events:
		match e.kind:
			&"begin",&"reset_pad": sound.play("pick",e.at,-5.0,0.72)
			&"ripple_cut": sound.play("ink",e.other,-3.0,1.34)
			&"save": sound.play("pick",e.at,-4.0,1.29)
			&"burn":
				actors[e.slot].snap()
				sound.play("dough",e.at,-3.0,0.78)
				sound.play("paper",e.at,-5.0,0.67)
			&"dive": sound.play("ink",e.at,-4.0,0.87)
			&"lift": sound.play("wash",e.at,-4.0,0.68)
			&"surface":
				if e.basket==0:
					sound.play("ink",e.center,-3.0,0.65 if e.final else 1.19)
			&"bonk":
				sound.play("wood",e.at,-1.5,0.84)
				sound.play("dough",e.at,-3.0,1.24)
			&"empty_lid": sound.play("clasp",e.at,-3.0,0.7)
			&"knock": sound.play("wood",e.at,-4.0,1.14)
			&"snatch": sound.play("paper",e.at,-4.0,1.27)
			&"surrender": sound.play("bronze",e.at,-4.0,0.93)
			&"lit": sound.play("pick",e.at,-3.0,1.07)
			&"ray": sound.play("wash",e.at,-10.0,0.75 if e.echo else 1.26)
			&"round": sound.play("bronze" if e.perfect else "wood",e.at,-9.0,1.09)
			&"result": sound.play("wash",e.at,-2.0,0.83)
			&"claimed": sound.play("clasp",e.at,-4.0)
	if world.phase==T.REVEAL and world.age==43:
		sound.play("wood",T.point(world.prize),-4.0)
	if world.phase==T.CLAIMED and world.age==Pier.Treasure.RELEASE:
		sound.play("shower",T.point(world.prize),-3.0)
	for actor in actors:
		var f := actor.fighter
		var i := f.slot
		actor.transform = Transform3D.IDENTITY
		actor.present(T.DT,back)
		if world.mode==T.DUSK:
			var remaining: int = world.turns[i]
			var was_below: bool = world.below[i] != (remaining>0 and remaining<=T.FLIP/2)
			var mix := smoothstep(0,T.FLIP,T.FLIP-remaining) if remaining else 0.0
			var amount := 1.0-mix if was_below else mix
			for part in _parts[i]:
				part.layers = Weather.Mirror.REAL if amount<0.5 else Pier.SUNKEN
			# Rotate this pose through the shared surface. Only the main camera
			# sees the opaque floor, so its depth separates the two halves.
			var turn := Basis(T.PartyFrame.right(),PI*amount)
			var at := f.global_position
			actor.transform = Transform3D(turn,at-turn*at)
		sound.pool.foot(f.global_position,f.last_motion.length(),i,"")
	pier.show_tide(world,camera)
	if effects:
		effects.present(T.DT)
	weather.follow(camera,camera.mix)
