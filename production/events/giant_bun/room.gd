extends "view.gd"
## Production-only stage. R restarts; 1/2/3 select a review route, 0 returns to live draws.
const Weapon = preload("res://combat/weapon_instance.gd")
const BODY = preload("res://combat/content/fighter_default.tres")
const BREAD = preload("res://combat/content/baguette.tres")
const CORN = preload("res://combat/content/corn.tres")
const ROUTES := ["random", "gifts", "battle", "elite"]
static var override_route := ""

var demo := false
var _end := 0
var _route := "random"
var _seed := 0
var _crew := 1
var _corn := false


func _init() -> void:
	world = Encounter.new()
	camera = Camera.new()
	devices = Devices.new()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_seed = randi()
	for arg in args:
		if arg in ROUTES:
			_route = arg
		if arg.begins_with("seed="):
			_seed = int(arg.trim_prefix("seed="))
		if arg.begins_with("crew="):
			_crew = clampi(int(arg.trim_prefix("crew=")),1,4)
	if override_route != "":
		_route = override_route
	_corn = "weapon=corn" in args
	demo = "demo" in args
	if "duo" in args:
		_crew = 2
	add_child(world)
	add_child(camera)
	add_child(devices)
	camera.make_current()
	devices.pointer = func(): return camera.ground_point(get_viewport().get_mouse_position())
	devices.joined.connect(_join)
	_join(0)
	for i in range(1,_crew):
		devices.join(Devices.Source.KEYBOARD_ARROWS if i == 1 else Devices.Source.PAD, 0 if i == 1 else i+100)
	world.setup(_seed,_route)
	for f in world.fighters:
		f.position = world.spawn(f.slot)
		f.facing = -f.position.normalized()
		f.aim = f.facing
	build()
	print("Giant bun: ", _route, " seed=", _seed, " diameter=",world.draw.diameter)


func _exit_tree() -> void:
	if live:
		Stage.Models.forget()


func _join(slot: int) -> void:
	var f := Fighter.new()
	f.setup(slot,BODY,Weapon.new(CORN if _corn else BREAD))
	world.add_fighter(f,world.spawn(slot) if world.draw != null else Vector3.ZERO)
	if live:
		var actor := Actor.new()
		add_child(actor)
		actor.setup(f,slot%2)
		actors.append(actor)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode
		if key == KEY_F2 and devices.is_processing_unhandled_input():
			devices.join(Devices.Source.KEYBOARD_ARROWS)
			return
		if key >= KEY_0 and key <= KEY_3:
			override_route = ROUTES[key - KEY_0]
		elif key != KEY_R:
			return
		get_tree().reload_current_scene()


func _physics_process(_delta: float) -> void:
	var frames := []
	for f in world.fighters:
		var input := devices.read(f.slot, f.global_position)
		frames.append(pilot(f) if demo else input)
	step(frames)
	if demo:
		if world.draw.phase == Draw.DONE or world.living().is_empty():
			_end += 1
		if _end > 62 or ticks > 2100:
			print("End: ",world.draw.phase," paid=",world.draw.paid," hp=",world.fighters[0].hp)
			get_tree().quit(0 if world.draw.phase == Draw.DONE else 1)


func pilot(f: Fighter) -> Encounter.InputFrame:
	var input := Encounter.InputFrame.new()
	var draw := world.draw
	var p := f.global_position
	input.aim = -p.normalized()
	if draw.phase == Draw.READY:
		input.attack = draw.age == (68 if draw.used == 0 else 42) or draw.age > 70 and ticks%30 == 0
	elif draw.waiting():
		# Stagger the demo players so the first can wait visibly for the others.
		var offset := Frame.right() * (f.slot - (world.fighters.size()-1)*0.5) * 0.90
		var toward := world.pool_center() + offset - p
		if draw.age >= 22 + 51*f.slot and toward.length() > 0.22:
			input.move = toward.normalized()
	elif draw.phase == Draw.PRIZE:
		var away := world.drop-p
		if away.length() > 1.04 and draw.age >= 35:
			input.move = away.normalized()
		elif draw.age >= 63:
			input.interact_held = draw.age%26 == 11
	elif draw.phase == Draw.FIGHT and not world.foes.is_empty():
		var target := world.foes[0]
		for enemy in world.foes:
			if p.distance_to(enemy.global_position) < p.distance_to(target.global_position):
				target = enemy
		var away := target.global_position-p
		input.aim = away.normalized()
		if away.length() > target.radius()+1.02:
			input.move = input.aim
		if away.length() < target.radius()+1.39 and ticks%21 == 0:
			input.attack = true
		if target is Encounter.Champion and target.run != null and target.run.clock >= 31 and target.run.clock <= 49:
			input.move = input.aim.cross(Vector3.UP)
			input.dodge = true
	return input
