extends "view.gd"
const Weapon = preload("res://combat/weapon_instance.gd")
const BODY = preload("res://combat/content/fighter_default.tres")
const BREAD = preload("res://combat/content/baguette.tres")
const CORN = preload("res://combat/content/corn.tres")
static var guests := []
static var card: W.Card
static var draw := RandomNumberGenerator.new()
static var ranged := false


func _init() -> void:
	world = W.new()
	camera = Camera.new()
	devices = Devices.new()


func _ready() -> void:
	add_child(world)
	if card == null or card.seats != guests.size()+1:
		card = W.Card.draw(guests.size()+1,draw)
	world.setup(card)
	for id in guests:
		if id < 0:
			devices.join(Devices.Source.KEYBOARD_ARROWS)
		else:
			devices.join(Devices.Source.PAD,id)
	add_child(devices)
	add_child(camera)
	camera.make_current()
	camera.members = world.fighters
	camera.fighting = true
	camera.mix = 1.0
	devices.pointer = func(): return camera.ground_point(get_viewport().get_mouse_position())
	for i in devices.seats.size():
		var f := W.Fighter.new()
		f.setup(i,BODY,Weapon.new(CORN if ranged and i == 0 else BREAD))
		world.add_fighter(f,W.point((i-guests.size()*0.5)*1.28,5.63))
		f.facing = W.PartyFrame.ahead()
		f.aim = f.facing
		if live:
			var actor := Actor.new()
			add_child(actor)
			actor.setup(f,Actor.Look.MUYE)
			actors.append(actor)
			if not guests.is_empty():
				var mark := SeatMark.make(i)
				add_child(mark)
				marks.append(mark)
	if not live:
		return
	build()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START:
		get_viewport().set_input_as_handled()
		if world.phase == W.WAIT and not event.device in guests and guests.size() < 3:
			guests.append(event.device)
			get_tree().reload_current_scene()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode
	var finished := world.phase == W.TAKEN or (world.phase == W.RESULT and world.tier() == 0)
	if key == KEY_R or (key == KEY_N and (finished or world.phase == W.WAIT)):
		if key == KEY_N:
			card = W.Card.draw(card.seats,draw,card.variant)
		guests = guests.filter(func(id): return id < 0 or id in Input.get_connected_joypads())
		get_tree().reload_current_scene()
	elif world.phase == W.WAIT and key == KEY_F2:
		if -1 in guests:
			guests.erase(-1)
		elif guests.size() < 3:
			guests.push_front(-1)
		get_tree().reload_current_scene()
	elif world.phase == W.WAIT and key in [KEY_1,KEY_2]:
		ranged = key == KEY_2
		get_tree().reload_current_scene()
	elif world.phase == W.WAIT and key == KEY_F3:
		card = W.Card.new(card.seats,card.next_variant(),card.menu,draw.randi_range(2,3)+int(card.seats > 1))
		get_tree().reload_current_scene()
	elif -1 in guests:
		if key == KEY_ENTER:
			devices.seats[1].tapped["interact"] = true
		elif key == KEY_SHIFT and event.location == KEY_LOCATION_RIGHT:
			devices.seats[1].tapped["dodge"] = true
		elif key == KEY_SLASH:
			devices.seats[1].tapped["attack"] = true


func _physics_process(_delta: float) -> void:
	var inputs := []
	for f in world.fighters:
		var tapped := devices.seats[f.slot].tapped.has("interact")
		var cmd := devices.read(f.slot,f.global_position)
		cmd.interact_held = cmd.interact_held or tapped
		if cmd.soft_aim and cmd.attack:
			cmd.aim = W.PartyFrame.ahead()
		inputs.append(cmd)
	advance(inputs)


func advance(inputs: Array) -> void:
	world.step(inputs)
	if live:
		_present()


func _exit_tree() -> void:
	if live:
		sound.pool.reset()
		Actor.Models.forget()
