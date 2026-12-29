extends "view.gd"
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
var player := Room.Fighter.new()


func _init() -> void:
	world = Room.new()
	camera = Camera.new()
	devices = Devices.new()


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
	for f in world.fighters:
		var view := Actor.new()
		add_child(view)
		view.setup(f,Actor.Look.MUYE)
		actors.append(view)
	build()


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


func _exit_tree() -> void:
	if live:
		sound.pool.reset()
		Actor.Models.forget()
