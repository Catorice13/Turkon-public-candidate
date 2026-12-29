extends Node3D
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
const DT := 1.0/60.0
var live := DisplayServer.get_name() != "headless"
var world: Encounter
var camera: Camera
var devices: Devices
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
var ticks := 0
var _before := -1


func build() -> void:
	add_child(weather)
	add_child(flip)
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
		effects.setup(world.battle)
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


func step(frames: Array) -> void:
	ticks += 1
	world.advance(frames)
	_present()


func _present() -> void:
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
