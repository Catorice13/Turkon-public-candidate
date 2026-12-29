extends "view.gd"
const Weapon = preload("res://combat/weapon_instance.gd")
const BODY = preload("res://combat/content/fighter_default.tres")
const BREAD = preload("res://combat/content/baguette.tres")
static var variant := -1
static var guests := []
var _switching := false
var route := -1


func _init() -> void:
	world = T.new()
	camera = Camera.new()
	devices = Devices.new()


func _ready() -> void:
	if variant<0:
		var args := OS.get_cmdline_user_args()
		variant = T.CATCH if "catch" in args else (T.DUSK if "dusk" in args else T.SHADE)
	for guest in guests:
		if guest==-1:
			devices.join(Devices.Source.KEYBOARD_ARROWS)
		else:
			devices.join(Devices.Source.PAD,guest)
	add_child(devices)
	add_child(world)
	world.setup(variant,devices.seats.size(),randi_range(0,13) if route<0 else route,
			"challenge" in OS.get_cmdline_user_args())
	for i in world.count:
		var f := T.Fighter.new()
		f.setup(i,BODY,Weapon.new(BREAD))
		world.add_fighter(f,T.point(world.entry(i)))
		f.facing = f.global_position.direction_to(T.point(world.pad))
		f.aim = f.facing
	add_child(camera)
	camera.make_current()
	camera.members = world.fighters
	camera.fighting = true
	camera.mix = 1.0
	if not live:
		return
	for f in world.fighters:
		var actor := Actor.new()
		add_child(actor)
		actor.setup(f,Actor.Look.MUYE)
		actors.append(actor)
	build()


func _restart(which: int) -> void:
	if _switching:
		return
	_switching = true
	world.stop()
	variant = which
	guests = guests.filter(func(id): return id<0 or id in Input.get_connected_joypads())
	get_tree().reload_current_scene()


func _input(e: InputEvent) -> void:
	if _switching:
		return
	if e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_START:
		get_viewport().set_input_as_handled()
		if world.phase==T.WAIT and not e.device in guests and guests.size()<3:
			guests.append(e.device)
			_restart(variant)
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_1: _restart(T.SHADE)
			KEY_2: _restart(T.DUSK)
			KEY_3: _restart(T.CATCH)
			KEY_R: _restart(variant)
			KEY_ESCAPE:
				world.stop()
				get_tree().quit()
			KEY_F2:
				if world.phase==T.WAIT:
					if -1 in guests:
						guests.erase(-1)
					elif guests.size()<3:
						guests.push_front(-1)
					_restart(variant)
			KEY_ENTER:
				if -1 in guests:
					devices.seats[1].tapped["interact"] = true
			KEY_SHIFT:
				if e.location==KEY_LOCATION_RIGHT and -1 in guests:
					devices.seats[1].tapped["dodge"] = true
			KEY_SLASH:
				if -1 in guests:
					devices.seats[1].tapped["attack"] = true


func _physics_process(_delta: float) -> void:
	var frames := []
	for f in world.fighters:
		var tap := devices.seats[f.slot].tapped.has("interact")
		var cmd := devices.read(f.slot,f.global_position)
		cmd.interact_held = cmd.interact_held or tap
		if variant==T.CATCH and f.slot==0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			cmd.attack_held = true
			cmd.aim = f.global_position.direction_to(camera.ground_point(get_viewport().get_mouse_position()))
			cmd.aim.y = 0
			cmd.aim = cmd.aim.normalized()
			cmd.soft_aim = false
		if f.slot==1 and -1 in guests:
			cmd.interact_held = cmd.interact_held or Input.is_physical_key_pressed(KEY_ENTER)
			cmd.attack_held = cmd.attack_held or Input.is_physical_key_pressed(KEY_SLASH)
		frames.append(cmd)
	advance(frames)


func advance(frames: Array) -> void:
	world.step(frames)
	if live:
		_present()


func _exit_tree() -> void:
	world.stop()
	if live:
		sound.pool.reset()
		Actor.Models.forget()
