extends Node3D
const Room = preload("encounter.gd")
const Shore = preload("shore.gd")
const Weather = Shore.Weather
const Actor = Shore.Reflection.Double.Actor
const Sound = preload("sound.gd")
const Camera = preload("res://players/party_camera.gd")
const Devices = preload("res://players/device_input.gd")
const Weapon = preload("res://combat/weapon_instance.gd")
const BODY = preload("res://combat/content/fighter_default.tres")
const BREAD = preload("res://combat/content/baguette.tres")
static var _order: Array[int] = []
static var _index := 0
static var _first := true
static var _pad := -1
static var guests := [-1] # -1 is the second keyboard seat.
static var seat_order: Array = []
var pairs := "pairs" in OS.get_cmdline_user_args()
var actors: Array[Actor] = []
var world := Room.new()
var camera := Camera.new()
var devices := Devices.new()
var player := Room.Fighter.new()
var live := DisplayServer.get_name() != "headless"
var weather: Weather
var shore: Shore
var reflection: Shore.Reflection
var sound := Sound.new()


func _ready() -> void:
	if pairs:
		for id in guests:
			if id < 0:
				devices.join(Devices.Source.KEYBOARD_ARROWS)
			else:
				devices.join(Devices.Source.PAD,id)
		if seat_order.size() != devices.seats.size():
			var draw := RandomNumberGenerator.new()
			draw.randomize()
			seat_order = Room.Twin.draw(devices.seats.size(),draw)
		world.pair_up(seat_order)
	add_child(world)
	world.setup(_index)
	for i in devices.seats.size():
		var f := player if i == 0 else Room.Fighter.new()
		f.setup(i,BODY,Weapon.new(BREAD))
		var entry := Room.ENTRY
		if pairs:
			entry = Vector2((i-(devices.seats.size()-1)*0.5)*1.66,2.52)
		world.add_fighter(f,Room.point(entry))
		f.facing = Room.PartyFrame.ahead()
		f.aim = f.facing
	add_child(devices)
	if _pad >= 0 and _pad in Input.get_connected_joypads():
		devices.seats[0].device = _pad
		devices.seats[0].source = Devices.Source.PAD
	add_child(camera)
	camera.make_current()
	camera.members = world.fighters
	camera.fighting = true
	camera.mix = 1.0
	devices.pointer = func(): return camera.ground_point(get_viewport().get_mouse_position())
	if not live:
		return
	get_viewport().msaa_3d = Viewport.MSAA_4X
	weather = Weather.new()
	add_child(weather)
	if not Weather.noise_ready():
		Weather.keep_noise(Weather.make_noise())
	weather.setup()
	for f in world.fighters:
		var view := Actor.new()
		add_child(view)
		view.setup(f,Actor.Look.MUYE)
		actors.append(view)
	shore = Shore.new()
	add_child(shore)
	shore.build(world,weather)
	reflection = Shore.Reflection.new()
	add_child(reflection)
	reflection.build(world,actors,shore.quay.solid)
	sound.pool.actors = actors
	sound.setup(self,true)
	_present()


func _input(event: InputEvent) -> void:
	if not event is InputEventJoypadButton or not event.pressed or event.button_index != JOY_BUTTON_START:
		return
	# Consume Start before DeviceInput creates a seat outside this room's roster.
	get_viewport().set_input_as_handled()
	if not pairs:
		_pad = event.device
		devices.seats[0].device = event.device
		devices.seats[0].source = Devices.Source.PAD
	elif world.phase == Room.WAIT and not event.device in guests and guests.size() < 3:
		guests.append(event.device)
		get_tree().reload_current_scene()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_N and world.phase == Room.TAKEN:
			if _order.is_empty():
				_order = Room.Scale.Layout.draw(RandomNumberGenerator.new(),-1 if _first else _index)
				if _first:
					_order.pop_front()
					_first = false
			_index = _order.pop_front()
			seat_order = []
			get_tree().reload_current_scene()
		elif event.physical_keycode == KEY_R:
			if pairs:
				guests = guests.filter(func(id): return id < 0 or id in Input.get_connected_joypads())
				if guests.is_empty():
					guests.append(-1)
			get_tree().reload_current_scene()
		elif pairs and event.physical_keycode == KEY_F2 and world.phase == Room.WAIT:
			if -1 in guests and guests.size() > 1:
				guests.erase(-1)
				get_tree().reload_current_scene()
			elif not -1 in guests and guests.size() < 3:
				guests.push_front(-1)
				get_tree().reload_current_scene()
		elif pairs and event.physical_keycode == KEY_ENTER and -1 in guests:
			devices.seats[1].tapped["interact"] = true
		elif pairs and event.physical_keycode == KEY_SHIFT and event.location == KEY_LOCATION_RIGHT and -1 in guests:
			devices.seats[1].tapped["dodge"] = true
		elif event.physical_keycode in [KEY_W,KEY_A,KEY_S,KEY_D]:
			_pad = -1
			devices.seats[0].source = Devices.Source.KEYBOARD_MOUSE


func _physics_process(_delta: float) -> void:
	var frames := []
	for f in world.fighters:
		var tap := devices.seats[f.slot].tapped.has("interact")
		var cmd := devices.read(f.slot,f.global_position)
		cmd.interact_held = cmd.interact_held or tap
		frames.append(cmd)
	advance_party(frames)


func advance(input: Room.InputFrame) -> void:
	advance_party([input])


func advance_party(frames: Array) -> void:
	world.step(frames)
	if live:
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
	var tall := maxf(lerpf(9.7 if pairs else 8.56,reflection.height*2,split),reflection.width/maxf(aspect,0.01))
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = tall
	var focus := Vector3.UP*0.79+up*tall*0.25*split
	camera.global_transform = Transform3D(Basis(Room.PartyFrame.right(),up,back),focus+back*Camera.DISTANCE)
	for view in actors:
		view.present(Room.DT,camera.global_basis.z)
	shore.present(world,split)
	reflection.present(world,actors,split)
	weather.follow(camera,camera.mix)
	sound.pool.frame(world)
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


func _exit_tree() -> void:
	if live:
		sound.pool.reset()
		Actor.Models.forget()
