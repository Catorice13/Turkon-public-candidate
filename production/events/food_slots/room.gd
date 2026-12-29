extends "view.gd"
## Standalone production preview. The guided tour uses normal seeds and inputs.
const Weapon = preload("res://combat/weapon_instance.gd")
const BODY = preload("res://combat/content/fighter_default.tres")
const BREAD = preload("res://combat/content/baguette.tres")
const CHOCOLATE = preload("res://combat/content/chocolate.tres")
const LASAGNA = preload("res://combat/content/lasagna.tres")
const SEEDS := [-1,313128,0,14,146,17]
static var selection := -1
var demo := false
var _duet := false
var _outro := 0
var _end := 0


func _init() -> void:
	world = Room.new()
	camera = Camera.new()
	devices = Devices.new()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_duet = "duet" in args
	demo = "demo" in args or _duet
	var s := 146 if _duet else (313128 if demo else randi())
	for arg in args:
		if arg.begins_with("seed="):
			s = int(arg.trim_prefix("seed="))
	if selection >= 0:
		demo = false
		_duet = false
		s = SEEDS[selection] if selection else randi()
	add_child(world)
	world.setup(s)
	if (demo and s == 313128) or selection == 1:
		world.set_menu([&"snow",&"layers",&"pearl"])
	add_child(camera)
	camera.make_current()
	add_child(devices)
	devices.pointer = func(): return camera.ground_point(get_viewport().get_mouse_position())
	devices.joined.connect(_join)
	_join(0)
	if "duo" in args or _duet:
		devices.join(Devices.Source.KEYBOARD_ARROWS)
	build()
	print("Food slots: seed=",s," guided=",demo," menu=",world.items.map(func(row): return row.id))


func _exit_tree() -> void:
	if live:
		Actor.Models.forget()


func _join(i: int) -> void:
	var player := Room.Fighter.new()
	player.setup(i,BODY,Weapon.new(BREAD))
	player.gold = 20
	world.add_fighter(player,Room.spawn(i))
	player.facing = Room.PartyFrame.ahead()
	player.aim = player.facing
	if live:
		var actor := Actor.new()
		add_child(actor)
		actor.setup(player,i%2)
		actors.append(actor)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode
		if key == KEY_F2:
			devices.join(Devices.Source.KEYBOARD_ARROWS)
		elif key == KEY_F5:
			var ids := []
			for item in world.items:
				ids.append(Room.FOODS[(Room.FOODS.find(item)+1)%Room.FOODS.size()].id)
			world.set_menu(ids)
		elif key == KEY_F6:
			_spar()
		elif key == KEY_R or key >= KEY_0 and key <= KEY_5:
			if key != KEY_R:
				selection = key-KEY_0
			get_tree().reload_current_scene()


func _spar() -> void:
	if world.phase != Room.READY or world.enemies_left() or not world.shots.is_empty():
		return
	world.add_foe(CHOCOLATE,Room.point(2.5,3.72))
	world.add_foe(LASAGNA,Room.point(3.97,5.05))


func _pilot(player: Room.Fighter) -> Room.InputFrame:
	var frame := Room.InputFrame.new()
	var to_counter := Room.spawn(player.slot)-player.global_position
	frame.aim = player.global_position.direction_to(Vector3.ZERO)
	if _duet:
		if player.slot == 1:
			frame.interact_held = world.ticks == 97
			if _end >= 15 and _end < 92:
				frame.move = Room.point(-0.84,0.54)
			elif _end >= 92 and _end < 135:
				frame.move = Room.point(-1,0)
		return frame
	if player.slot > 0:
		return frame
	match world.phase:
		Room.READY:
			if not world.closed() and world.age >= (64 if world.m.used == 0 else 33):
				frame.interact_held = world.age%12 == 0
		Room.TRAY:
			frame.interact_held = world.age == 80
		Room.FUSE:
			if world.age == 47:
				frame.move = -Room.PartyFrame.right()
				frame.dodge = true
		Room.SETTLE:
			if world.m.result == Room.M.BAD and world.age >= 14 and to_counter.length() > 0.09:
				frame.move = to_counter.normalized()
	if world.phase == Room.READY and not world.closed() and to_counter.length() > 0.15:
		frame.move = to_counter.normalized()
	if _end > 0:
		frame.aim = Room.PartyFrame.right()
		if _end >= 92 and _end < 155:
			frame.move = -Room.PartyFrame.ahead()
		if _end > 242 and not world.foes.is_empty():
			var toward := world.foes[0].global_position-player.global_position
			frame.aim = toward.normalized()
			if toward.length() > 1.47:
				frame.move = frame.aim
			elif _end%23 == 0:
				frame.attack = true
	return frame


func _physics_process(_delta: float) -> void:
	if _outro:
		_outro -= 1
		if not _outro:
			get_tree().quit(0 if _end else 1)
		return
	var frames := []
	for f in world.fighters:
		var pressed := devices.seats[f.slot].tapped.has("interact")
		var input := devices.read(f.slot,f.global_position)
		input.interact_held = input.interact_held or pressed
		frames.append(_pilot(f) if demo else input)
	world.step(frames)
	for e in world.events:
		if e.kind == &"receipt":
			print(world.ticks," pull=",world.m.used," result=",e.result," faces=",world.m.faces," gold=",world.payer.gold)
		elif demo and e.kind in [&"pet_hit",&"puff",&"relit"]:
			print(world.ticks," ",e.kind," hp=",world.pets[world.payer.slot].hp)
	if live:
		_present()
	if demo:
		if (world.closed() or _duet and world.m.used == 1) and world.phase == Room.READY:
			_end += 1
			if _end == (147 if _duet else 31) and not world.pets.is_empty():
				_spar()
		if _end > (677 if _duet else (485 if not world.pets.is_empty() else 77)) or world.ticks > 2540:
			print("End: plays=",world.m.used," hp=",world.fighters[0].hp," pets=",world.pets.size()," end=",_end)
			sound.pool.reset()
			_outro = 12
