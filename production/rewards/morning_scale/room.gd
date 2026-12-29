extends "view.gd"
## No overlays or playback controls. The review driver lives only in tests/.
const Weapon = preload("res://combat/weapon_instance.gd")
const BODY = preload("res://combat/content/fighter_default.tres")
const BREAD = preload("res://combat/content/baguette.tres")
var _order: Array[int] = []
var _rng := RandomNumberGenerator.new()
var _change := -1


func _ready() -> void:
	camera = Camera.new()
	devices = Devices.new()
	add_child(camera)
	camera.make_current()
	add_child(devices)
	devices.pointer = func(): return camera.ground_point(get_viewport().get_mouse_position())
	devices.joined.connect(_join)
	if live:
		get_viewport().msaa_3d = Viewport.MSAA_4X
		_setup_weather()
	_rng.randomize()
	_open(_next(-1))


func _next(last: int) -> int:
	if _order.is_empty():
		_order = Room.Layout.draw(_rng,last)
	return _order.pop_front()


func _open(index: int) -> void:
	if is_instance_valid(_round):
		if live:
			sound.pool.reset()
			weather.wet.erase(quay.stone)
		actors.clear()
		prints.clear()
		remove_child(_round)
		_round.queue_free()
	_round = Node3D.new()
	add_child(_round)
	world = Room.new()
	_round.add_child(world)
	world.setup(index)
	for i in devices.seats.size():
		_join(i)
	camera.members = world.fighters
	camera.snap()
	camera.mix = 1.0
	camera.fighting = true
	_frame()
	if live:
		_build_quay()


func _join(slot: int) -> void:
	var f := Room.Fighter.new()
	f.setup(slot,BODY,Weapon.new(BREAD))
	world.add_fighter(f,Room.point(world.layout.spawn(slot)))
	f.facing = Room.PartyFrame.ahead()
	f.aim = f.facing
	if live:
		var actor := Actor.new()
		_round.add_child(actor)
		actor.setup(f,slot%2)
		actors.append(actor)
		_bind_ink(actor)
		if is_instance_valid(balance) and balance.get_parent() == _round and balance.pans.size() != world.layout.pads.size():
			balance.hide()
			balance.queue_free()
			_build_scale()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_F2: devices.join(Devices.Source.KEYBOARD_ARROWS)
			KEY_R: _change = world.layout.index
			KEY_N:
				if world.taken >= 52 and _change < 0:
					_change = _next(world.layout.index)


func _physics_process(_delta: float) -> void:
	if _change >= 0:
		_open(_change)
		_change = -1
		return
	var frames := []
	for f in world.fighters:
		var tapped := devices.seats[f.slot].tapped.has("interact")
		var input := devices.read(f.slot,f.global_position)
		input.interact_held = input.interact_held or tapped
		frames.append(input)
	advance(frames)


func advance(frames: Array) -> void:
	world.step(frames)
	if live:
		_present()
	else:
		_frame()


func _exit_tree() -> void:
	if live:
		sound.pool.reset()
		Actor.Models.forget()
