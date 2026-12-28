extends Node3D
## Production-only stage. R restarts; 1/2/3 select a review route, 0 returns to live draws.
const Encounter = preload("encounter.gd")
const Draw = Encounter.Draw
const Frame = Encounter.PartyFrame
const Fighter = Encounter.Fighter
const Stage = preload("stage.gd")
const Mascot = preload("mascot.gd")
const Weather = Stage.Weather
const Flip = preload("../../morning_room/view/flip.gd")
const Actor = preload("../../whitebox_room/view/actor_view.gd")
const FoeView = preload("../../whitebox_room/view/foe_view.gd")
const Effects = preload("../../whitebox_room/view/effects_view.gd")
const Foley = preload("sound.gd")
const Ink = preload("ink.gd")
const Gauge = preload("gauge.gd")
const Camera = preload("res://players/party_camera.gd")
const Devices = preload("res://players/device_input.gd")
const Weapon = preload("res://combat/weapon_instance.gd")
const BODY = preload("res://combat/content/fighter_default.tres")
const BREAD = preload("res://combat/content/baguette.tres")
const CORN = preload("res://combat/content/corn.tres")
const DT := 1.0/60.0
const ROUTES := ["random", "gifts", "battle", "elite"]
static var override_route := ""

var live := DisplayServer.get_name() != "headless"
var world := Encounter.new()
var camera := Camera.new()
var devices := Devices.new()
var weather := Weather.new()
var flip := Flip.new()
var stage: Stage
var bao: Mascot
var effects: Effects
var ink: Ink
var gauge: Gauge
var actors: Array[Actor] = []
var views := {}
var sound := Foley.new()
var demo := false
var ticks := 0
var _before := -1
var _end := 0
var _route := "random"
var _seed := 0
var _crew := 1
var _corn := false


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
	add_child(weather)
	add_child(flip)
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
	if not Weather.noise_ready():
		Weather.keep_noise(Weather.make_noise())
	weather.setup()
	if live:
		get_viewport().msaa_3d = Viewport.MSAA_4X
		stage = Stage.new()
		add_child(stage)
		stage.setup(world,weather)
		bao = Mascot.new()
		add_child(bao)
		bao.setup(stage)
		ink = Ink.new()
		add_child(ink)
		ink.setup()
		effects = Effects.new()
		add_child(effects)
		effects.setup(world)
		sound.pool.actors = actors
		sound.setup(self,true)
		var layer := CanvasLayer.new()
		add_child(layer)
		gauge = Gauge.new()
		layer.add_child(gauge)
		gauge.world = world
		gauge.camera = camera
	flip.setup(weather)
	flip.landed = _arrive
	flip.water_contact.connect(func(at: Vector3): sound.play("wash",at,-2.0,0.91))
	camera.members = world.fighters
	camera.advance(DT)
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


func step(frames: Array) -> void:
	ticks += 1
	world.advance(frames)
	var draw := world.draw
	if draw.phase != _before:
		print(ticks," phase=",draw.phase," used=",draw.used," outcome=",draw.outcome)
		_before = draw.phase
		if draw.phase == Draw.CAMEO:
			devices.set_process_unhandled_input(false)
		elif draw.waiting():
			devices.set_process_unhandled_input(true)
		if draw.phase in [Draw.DIVE,Draw.RETURN]:
			_turn(draw.phase == Draw.RETURN)
	camera.fighting = world.below
	camera.advance(DT)
	_shot(draw)
	flip.advance(DT,world.fighters,camera)
	flip.widen(camera)
	if not live:
		return
	stage.front.visible = not world.below
	if is_instance_valid(stage.back):
		stage.back.visible = world.below
		if flip.stage == Flip.Stage.REST and (draw.phase == Draw.DONE or draw.phase == Draw.PRIZE and (draw.used == 3 or draw.outcome >= Draw.MOB)):
			stage.back.queue_free()
			weather.wet.erase(stage.pool)
	stage.present(world)
	flip.pose()
	weather.follow(camera,camera.mix)
	sound.present(world)
	if draw.burst_now():
		ink.burst(world.last_down if world.below else Vector3.ZERO,world.below,draw.phase == Draw.PREP)
		camera.shake(0.14)
	ink.advance()
	for e in world.events:
		match e.kind:
			&"afterimage": actors[e.fighter.slot].afterimage(e.at.direction_to(e.to))
			&"hit":
				if e.dealt and e.target is Fighter:
					actors[e.target.slot].performer.flinch()
					camera.shake(0.10)
			&"foe_down":
				if views.has(e.foe):
					views[e.foe].queue_free()
					views.erase(e.foe)
			&"knock": camera.shake(0.085)
	for f in world.fighters:
		actors[f.slot].present(DT,camera.global_basis.z)
		if not flip.busy():
			sound.pool.foot(f.global_position,f.last_motion.length(),f.slot,"wood" if world.below else "")
	for enemy in world.foes:
		if enemy is Encounter.Idol or enemy is Encounter.Champion:
			continue
		if not views.has(enemy):
			var view := FoeView.new()
			add_child(view)
			view.setup(enemy)
			views[enemy] = view
		views[enemy].present(DT)
	bao.present(world,stage,flip)
	effects.present(DT)
	gauge.visible = not flip.busy()
	gauge.queue_redraw()


func _shot(draw: Draw) -> void:
	# Keep the party camera's spring intact. Offsets are reset by advance each tick.
	var t := float(draw.age)
	var focus := 0.0
	var zoom := 1.0
	if draw.phase == Draw.REVEALING:
		focus = 0.62*smoothstep(21,78,t)*(1.0-smoothstep(165,210,t))
	elif draw.phase == Draw.PREP:
		focus = 0.52*smoothstep(0,35,t)*(1.0-smoothstep(250,300,t))
	elif draw.phase == Draw.CAMEO:
		focus = smoothstep(0,34,t)*(1.0-smoothstep(117,150,t))
		zoom = 1.0-0.37*smoothstep(29,86,t)*(1.0-smoothstep(98,144,t))
		if draw.age == 131:
			camera.shake(0.23)
	if focus <= 0.0:
		return
	var center := Vector3.UP * draw.diameter*(0.38 if draw.phase == Draw.CAMEO else 0.43)
	var target := camera.to_local(center)
	camera.h_offset += target.x*focus
	camera.v_offset += target.y*focus
	camera.size *= zoom


func _turn(home: bool) -> void:
	var from: Array[Node3D] = []
	var to: Array[Node3D] = []
	if live:
		from.append(stage.back if home else stage.front)
		to.append(stage.front if home else stage.back)
	flip.aim(from,to,Encounter.ARENA if home else Vector3.ZERO,Vector3.ZERO if home else Encounter.entry(),home)
	flip.start(world.fighters,true)
	sound.play("undertow",flip.pivot,-1.0,0.98 if home else 1.0)
	devices.set_process_unhandled_input(false)


func _arrive(spots: Array[Vector3]) -> void:
	sound.carry_water(flip.landing - flip.pivot)
	world.arrive(spots)
	devices.set_process_unhandled_input(true)
	for actor in actors:
		actor.snap()
