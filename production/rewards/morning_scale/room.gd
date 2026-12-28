extends Node3D
## No overlays or playback controls. The review driver lives only in tests/.
const Room = preload("encounter.gd")
const Quay = preload("quay.gd")
const Balance = preload("balance.gd")
const Imprint = preload("imprint.gd")
const Sound = preload("sound.gd")
const Actor = Imprint.Actor
const Weather = Quay.Weather
const Camera = preload("res://players/party_camera.gd")
const Devices = preload("res://players/device_input.gd")
const Weapon = preload("res://combat/weapon_instance.gd")
const BODY = preload("res://combat/content/fighter_default.tres")
const BREAD = preload("res://combat/content/baguette.tres")
var live := DisplayServer.get_name() != "headless"
var world: Room
var camera := Camera.new()
var devices := Devices.new()
var weather: Weather
var sound := Sound.new()
var actors: Array[Actor] = []
var prints: Array[Imprint] = []
var quay: Quay
var balance: Balance
var _round: Node3D
var _order: Array[int] = []
var _rng := RandomNumberGenerator.new()
var _change := -1


func _ready() -> void:
	add_child(camera)
	camera.make_current()
	add_child(devices)
	devices.pointer = func(): return camera.ground_point(get_viewport().get_mouse_position())
	devices.joined.connect(_join)
	if live:
		get_viewport().msaa_3d = Viewport.MSAA_4X
		weather = Weather.new()
		add_child(weather)
		if not Weather.noise_ready():
			Weather.keep_noise(Weather.make_noise())
		weather.setup()
		sound.setup(self,actors)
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
		quay = Quay.new()
		_round.add_child(quay)
		quay.build(world.layout,weather)
		_build_scale()
		weather.follow(camera,camera.mix)


func _build_scale() -> void:
	balance = Balance.new()
	_round.add_child(balance)
	balance.build(world.layout,quay.solid)
	balance.present(world)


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
		var ink := Imprint.new()
		_round.add_child(ink)
		ink.bind(actor)
		prints.append(ink)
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


func _frame() -> void:
	camera.advance(Room.DT)
	# Keep the whole quay within the common camera even at opposite corners.
	var target := camera.to_local(Vector3.UP*0.98)
	camera.h_offset += target.x*0.93
	camera.v_offset += target.y*0.92
	camera.size = 8.08*(Room.PartyFrame.ASPECT if camera.keep_aspect == Camera3D.KEEP_WIDTH else 1.0)


func advance(frames: Array) -> void:
	world.step(frames)
	_frame()
	if live:
		quay.present(world.ticks*Room.DT)
		balance.present(world)
		for e in world.events:
			if e.kind == &"afterimage":
				actors[e.fighter.slot].afterimage(e.at.direction_to(e.to))
		for f in world.fighters:
			actors[f.slot].present(Room.DT,camera.global_basis.z)
			prints[f.slot].present(world)
		weather.follow(camera,camera.mix)
		sound.present(world)


func _exit_tree() -> void:
	if live:
		sound.pool.reset()
		Actor.Models.forget()
