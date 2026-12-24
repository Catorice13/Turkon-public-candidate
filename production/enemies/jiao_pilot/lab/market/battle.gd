extends "res://mixed/trial.gd"
## The final mixed trial supplies the combat. This scene owns the quay, waves and camera.

const QUAY = preload("res://market/scenery/quay.gd")
const REVIEW = "res://../../../environments/morning_market_wash/review/"
const BRIDGE_END := -12.
const WAVE_ONE := 4
const TOTAL := 7
const STALLS := {"Stick": "Fry", "Soy": "Soy", "Milk": "Milk"}
const DEFAULT_LOW_PITCH_DEGREES := 13
const MIN_LOW_PITCH_DEGREES := 1
const MAX_LOW_PITCH_DEGREES := 31
const LOW_SIZE := 6.3
const LOW_SCREEN_OFFSET := Vector2(.42, .49)
const CAMERA_TRANSITION := .55
const FOLLOW_FREQUENCY := 7.8
const FOLLOW_DAMPING := .66
const BASELINE_WALK_SPEED := .054 * 60.
const BASELINE_WALK_ACCEL := 15.5
const WALK_RAMP_TICKS := 48
const RUN_RAMP_TICKS := 18
const WALK_BRAKE := 22.
const WALK_TURN_ACCEL := 44.
const DASH_ECHO_TICKS := 19
const DASH_ATTACK_BUFFER_TICKS := 5
const DODGE_BUFFER_TICKS := 6
const SETTINGS_PATH := "user://market_controls.cfg"
const MOVEMENT_TUNING := {
	"walk_speed": {"label": "行走", "default": 2.60, "min": 1.5, "max": 5.0, "step": .05, "format": "%.2f m/s"},
	"run_boost": {"label": "跑速", "default": 60., "min": 0., "max": 80., "step": 5., "format": "+%.0f%%"},
	"run_delay": {"label": "起跑", "default": 2.50, "min": 1., "max": 6., "step": .25, "format": "%.2f s"},
	"dash_distance": {"label": "闪避", "default": 2.75, "min": 2., "max": 5., "step": .25, "format": "%.2f m"},
}
var quay
var spawn_rng := RandomNumberGenerator.new()
var ground: PackedVector2Array
var wave := 1
var reinforcement_parent := 0
var camera_mix := 1.
var low_pitch_degrees := DEFAULT_LOW_PITCH_DEGREES
var camera_override := false
var override_low := false
var camera_phase := "approach"
var camera_delta := 0.
var followed_position := Vector3.ZERO
var follow_velocity := Vector3.ZERO
var walk_velocity := Vector3.ZERO
var walk_input_ticks := 0
var run_eligible_ticks := 0
var running := false
var movement_tuning := {}
var tuning_labels := {}
var baseline_movement := false
var dash_attack_edges: Array[Dictionary] = []
var dodge_buffer_ticks := 0
var mouse_heading := Vector3.RIGHT
var yaw := QUAY.AZ
var run_seed := -1
var review_take := ""
var review: RefCounted
var camera_hint: Label
var aim_setting: OptionButton
var pitch_value: Label
var pitch_minus: Button
var pitch_plus: Button
var speed_label: Label
var control_settings := ConfigFile.new()


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--market-seed="): run_seed = int(arg.trim_prefix("--market-seed="))
		if arg.begins_with("--market-review="): review_take = arg.trim_prefix("--market-review=")
		if arg == "--market-baseline": baseline_movement = true
	if run_seed >= 0:
		spawn_rng.seed = run_seed
	else:
		spawn_rng.randomize()
	quay = QUAY.new()
	quay.scenery_only = true
	var outline := PackedVector2Array()
	for point in JSON.parse_string(FileAccess.get_file_as_string(quay.scenery_path + "outline.json")):
		outline.append(Vector2(point[0], point[1]))
	ground = Geometry2D.convex_hull(outline)
	super()
	crowd = false
	take = ""
	verifier = null
	improved = true
	apply_readability()
	landscape.hide()
	get_node("TrialLight").queue_free()
	for child in get_children():
		if child is DirectionalLight3D:
			child.queue_free()
	floor_card.hide()
	quay.cam = camera
	add_child(quay)
	build_colliders()
	for pickup in pickups:
		pickup.anchor.queue_free()
	pickups.clear()
	hero.position = QUAY.HOME
	followed_position = hero.position
	rig.last_pos = Vector3.INF
	make_pickup("breakfast", "早市五味", hero.position + Vector3(-.35, 0., .64), breakfast())
	cam_yaw = -yaw
	mantle.enabled = true
	edges_on = true
	if not baseline_movement:
		body_echo.dash_life_ticks = DASH_ECHO_TICKS
	setup_camera_controls()
	camera_step()
	if review_take.is_empty():
		add_child(preload("res://market/entry_menu.gd").new())
	if not review_take.is_empty():
		review = load("res://market/check.gd").new()
		review.setup(self, review_take)


func setup_camera_controls() -> void:
	if review_take.is_empty() and control_settings.load(SETTINGS_PATH) == OK:
		look_mode = bool(control_settings.get_value("controls", "mouse_aim", true))
		low_pitch_degrees = clampi(int(control_settings.get_value("camera", "low_pitch", DEFAULT_LOW_PITCH_DEGREES)),
			MIN_LOW_PITCH_DEGREES, MAX_LOW_PITCH_DEGREES)
	for key in MOVEMENT_TUNING:
		var item: Dictionary = MOVEMENT_TUNING[key]
		movement_tuning[key] = clampf(float(control_settings.get_value("movement", key, item.default)), item.min, item.max)
	var options := VBoxContainer.new()
	bag.get_parent().add_child(options)
	options.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	options.offset_left = -270.
	options.offset_right = -18.
	options.offset_top = 16.
	options.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camera_hint = Label.new()
	camera_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	camera_hint.add_theme_constant_override("outline_size", 6)
	camera_hint.add_theme_color_override("font_outline_color", Color("263e35"))
	options.add_child(camera_hint)
	var pitch_row := HBoxContainer.new()
	pitch_row.size_flags_horizontal = Control.SIZE_SHRINK_END
	pitch_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	options.add_child(pitch_row)
	pitch_minus = make_pitch_button("−", -1, "低机位俯角减 1°")
	pitch_row.add_child(pitch_minus)
	pitch_value = Label.new()
	pitch_value.custom_minimum_size.x = 88.
	pitch_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pitch_value.add_theme_constant_override("outline_size", 5)
	pitch_value.add_theme_color_override("font_outline_color", Color("263e35"))
	pitch_row.add_child(pitch_value)
	pitch_plus = make_pitch_button("+", 1, "低机位俯角加 1°")
	pitch_row.add_child(pitch_plus)
	update_pitch_controls()
	aim_setting = OptionButton.new()
	aim_setting.add_item("鼠标方向攻击")
	aim_setting.add_item("移动方向攻击")
	aim_setting.select(0 if look_mode else 1)
	aim_setting.size_flags_horizontal = Control.SIZE_SHRINK_END
	aim_setting.focus_mode = Control.FOCUS_NONE
	aim_setting.tooltip_text = "攻击方向设置"
	aim_setting.item_selected.connect(change_aim_mode)
	options.add_child(aim_setting)
	speed_label = Label.new()
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_label.add_theme_constant_override("outline_size", 6)
	speed_label.add_theme_color_override("font_outline_color", Color("263e35"))
	options.add_child(speed_label)
	if not baseline_movement:
		setup_movement_tuning(options)
	var bindings := {&"market_camera_override": KEY_V, &"market_aim_mode": KEY_M}
	for action_key in bindings:
		if InputMap.has_action(action_key): continue
		InputMap.add_action(action_key)
		var key := InputEventKey.new()
		key.physical_keycode = bindings[action_key]
		InputMap.action_add_event(action_key, key)


func change_aim_mode(index: int) -> void:
	look_mode = index == 0
	aim_setting.select(index)
	if review_take.is_empty():
		control_settings.set_value("controls", "mouse_aim", look_mode)
		control_settings.save(SETTINGS_PATH)

func setup_movement_tuning(options: VBoxContainer) -> void:
	var toggle := Button.new()
	toggle.text = "移动调试"
	toggle.toggle_mode = true
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_END
	options.add_child(toggle)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_SHRINK_END
	card.hide()
	options.add_child(card)
	toggle.toggled.connect(card.set_visible)
	var rows := VBoxContainer.new()
	card.add_child(rows)
	for key in MOVEMENT_TUNING:
		var item: Dictionary = MOVEMENT_TUNING[key]
		var row := HBoxContainer.new()
		rows.add_child(row)
		var name_label := Label.new()
		name_label.text = item.label
		row.add_child(name_label)
		var value := Label.new()
		value.custom_minimum_size.x = 85.
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(make_adjust_button("−", adjust_movement_tuning.bind(key, -1), "降低" + item.label))
		row.add_child(value)
		row.add_child(make_adjust_button("+", adjust_movement_tuning.bind(key, 1), "提高" + item.label))
		tuning_labels[key] = value
		value.text = item.format % movement_tuning[key]


func adjust_movement_tuning(key: String, delta: int) -> void:
	var item: Dictionary = MOVEMENT_TUNING[key]
	var value := clampf(snappedf(float(movement_tuning[key]) + delta * float(item.step), item.step), item.min, item.max)
	movement_tuning[key] = value
	tuning_labels[key].text = item.format % value
	if review_take.is_empty():
		control_settings.set_value("movement", key, value)
		control_settings.save(SETTINGS_PATH)


func make_pitch_button(symbol: String, delta: int, tooltip: String) -> Button:
	return make_adjust_button(symbol, adjust_low_pitch.bind(delta), tooltip)


func make_adjust_button(symbol: String, apply: Callable, tooltip: String) -> Button:
	var button := Button.new()
	button.text = symbol
	button.tooltip_text = tooltip
	button.custom_minimum_size = Vector2(34., 30.)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(apply)
	return button


func adjust_low_pitch(delta: int) -> void:
	low_pitch_degrees = clampi(low_pitch_degrees + delta, MIN_LOW_PITCH_DEGREES, MAX_LOW_PITCH_DEGREES)
	# Show the result even when the current automatic or manual view is 32°.
	camera_override = camera_phase == "battle"
	override_low = camera_override
	update_pitch_controls()
	if review_take.is_empty():
		control_settings.set_value("camera", "low_pitch", low_pitch_degrees)
		control_settings.save(SETTINGS_PATH)


func update_pitch_controls() -> void:
	pitch_value.text = "低机位 %d°" % low_pitch_degrees
	pitch_minus.disabled = low_pitch_degrees <= MIN_LOW_PITCH_DEGREES
	pitch_plus.disabled = low_pitch_degrees >= MAX_LOW_PITCH_DEGREES


func spawn_residents() -> CharacterBody3D:
	var places: Array[Vector3] = []
	# Keep two residents discoverable from the bridge and give the other two room to wander.
	for bounds in [Rect2(-10.5, -4.5, 4.5, 9.), Rect2(-10.5, -4.5, 4.5, 9.),
			Rect2(-5.5, -5., 14.5, 10.), Rect2(-5.5, -5., 14.5, 10.)]:
		places.append(random_ground(bounds, places, false))
	var first := spawn_enemy("Bao", true, places[0], spawn_rng.randi())
	add_resident("Jiao", places[1])
	spawn_enemy("Bao2", true, places[2], spawn_rng.randi())
	add_resident("Jiao2", places[3])
	return first


func add_resident(key: String, point: Vector3) -> void:
	var actor: CharacterBody3D
	if key.begins_with("Jiao"):
		actor = Jiao.new()
	else:
		actor = {"Stick": Stick, "Soy": Soy, "Milk": Milk}[key].new()
	actor.name = key
	actor.position = point
	add_child(actor)
	if actor is Soy or actor is Milk:
		actor.setup(self, spawn_rng.randi())
	else:
		actor.setup(self, false, spawn_rng.randi())
	targets.append(actor)
	enemy_hints[actor] = actor
	crusts[actor] = []


func build_colliders() -> void:
	passage.hide()
	for child in passage.get_children():
		if child is StaticBody3D: child.collision_layer = 0
	passage.barrier.position = Vector3(BRIDGE_END, .8, 0.)
	passage.barrier.get_child(0).shape.size = Vector3(.20, 1.6, 3.4)
	var stage := Node3D.new()
	stage.name = "MarketColliders"
	add_child(stage)
	for key in quay.layout:
		var part: Array = quay.layout[key]
		var height := .83 if key in ["Cart", "Milk"] else 1.35
		block(stage, Vector3(part[0], height*.5, part[1]), Vector3(part[3]*2., height, part[4]*2.), deg_to_rad(part[2]))
	for site in quay.cargo:
		block(stage, Vector3(site[0], .34, site[1]), Vector3(site[2]*1.5, .68, site[2]*1.5))
	for tree in quay.trees:
		block(stage, Vector3(tree[0], .72, tree[1]), Vector3(.65, 1.44, .65))
	# Match the low rails already modelled along the west bridge.
	for side in [-1., 1.]:
		block(stage, Vector3(-15.5,.32,1.62*side), Vector3(7.,.64,.25))


func block(parent: Node3D, center: Vector3, size: Vector3, angle := 0.) -> void:
	var solid := StaticBody3D.new()
	solid.collision_layer = 2
	solid.collision_mask = 0
	solid.position = center
	solid.rotation.y = angle
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	solid.add_child(collision)
	parent.add_child(solid)


func entry_edge() -> float:
	return BRIDGE_END + .47


func exit_edge() -> float:
	return BRIDGE_END - .47


func hero_destination(point: Vector3) -> Vector3:
	if point.x < BRIDGE_END:
		if result != "battle":
			return Vector3(clampf(point.x, -18.68, BRIDGE_END), 0., clampf(point.z, -1.22, 1.22))
		# Clamp here as well as sealing the entrance body, including on the seal tick.
		point.x = BRIDGE_END + .39
	if result != "battle" and absf(point.z) <= 1.22 and point.x < BRIDGE_END+.29:
		return Vector3(point.x, 0., point.z)
	return project_ground(point, .29)


func enemy_ground(point: Vector3, margin: float) -> Vector3:
	return project_ground(point, margin)


func project_ground(point: Vector3, margin: float) -> Vector3:
	var clipped := Vector2(point.x, point.z)
	for pass_index in 2:
		for i in ground.size()-1:
			var edge := ground[i+1]-ground[i]
			var inward := Vector2(-edge.y, edge.x).normalized()
			var d := (clipped-ground[i]).dot(inward)
			if d < margin: clipped += inward*(margin-d)
	return Vector3(clipped.x, 0., clipped.y)


func ground_normal(point: Vector3) -> Vector3:
	var closest := INF
	var normal := Vector2.ZERO
	for i in ground.size()-1:
		var edge := ground[i+1]-ground[i]
		var inward := Vector2(-edge.y,edge.x).normalized()
		var gap := absf((Vector2(point.x,point.z)-ground[i]).dot(inward))
		if gap < closest:
			closest = gap
			normal = inward
	return Vector3(normal.x,0.,normal.y)


func in_frame(point: Vector3) -> bool:
	# Use an expanded screen rectangle and the resident's body height.
	# A partial sprite at the edge still counts as on screen.
	var screen := get_viewport().get_visible_rect().grow(55.)
	for height in [.12, .78, 1.55]:
		var sample := point + Vector3.UP*float(height)
		if not camera.is_position_behind(sample) and screen.has_point(camera.unproject_position(sample)):
			return true
	return false


func clear_spawn(point: Vector3, occupied: Array[Vector3], hero_gap: float) -> bool:
	if point.distance_to(project_ground(point, .72)) > .015:
		return false
	if point.distance_to(hero.position) < hero_gap:
		return false
	for previous in occupied:
		if point.distance_to(previous) < 1.62: return false
	for key in quay.layout:
		var info: Array = quay.layout[key]
		var local := (point-Vector3(info[0],0.,info[1])).rotated(Vector3.UP,-deg_to_rad(info[2]))
		if absf(local.x) < info[3]+.57 and absf(local.z) < info[4]+.57:
			return false
	for site in quay.cargo:
		if point.distance_to(Vector3(site[0],0.,site[1])) < site[2]+.55: return false
	for tree in quay.trees:
		if point.distance_to(Vector3(tree[0],0.,tree[1])) < 1.: return false
	return true


func random_ground(bounds: Rect2, occupied: Array[Vector3], offscreen: bool) -> Vector3:
	for attempt in 360:
		var point := Vector3(spawn_rng.randf_range(bounds.position.x,bounds.end.x), 0.,
			spawn_rng.randf_range(bounds.position.y,bounds.end.y))
		if clear_spawn(point, occupied, 2.15) and (not offscreen or not in_frame(point)):
			return point
	# Edge cases go through the same checks, including when the viewport is resized.
	var candidates: Array[Vector3] = []
	for x in range(ceili(bounds.position.x), floori(bounds.end.x)+1):
		for z in range(ceili(bounds.position.y), floori(bounds.end.y)+1):
			var point := Vector3(x,0.,z)
			if clear_spawn(point, occupied, 2.15) and (not offscreen or not in_frame(point)):
				candidates.append(point)
	return Vector3.INF if candidates.is_empty() else candidates[spawn_rng.randi_range(0,candidates.size()-1)]


func reach_clear(death: Dictionary) -> void:
	if wave == 1 and defeated == WAVE_ONE:
		reinforcement_parent = int(death.id)
		return
	super(death)


func summon_reinforcements() -> void:
	var occupied: Array[Vector3] = []
	var placements := []
	for key in STALLS:
		var preferred: Vector3 = quay.sockets[STALLS[key]].global_position
		var source := STALLS[key] as String
		var point := preferred
		if not in_frame(preferred) or not clear_spawn(preferred, occupied, 2.15):
			source = ""
			point = random_ground(Rect2(-11.25,-7.25,22.5,14.5), occupied, true)
		if point == Vector3.INF:
			for tag in quay.sockets:
				var nearby: Vector3 = quay.sockets[tag].global_position
				if in_frame(nearby) and clear_spawn(nearby, occupied, 1.18):
					point = nearby
					source = tag
					break
		# Retry when the player moves if there is no safe and valid set of locations.
		if point == Vector3.INF: return
		occupied.append(point)
		placements.append({"key":key, "point":point, "stall":source, "in_frame":in_frame(point)})
	wave = 2
	for placement in placements:
		add_resident(placement.key, placement.point)
		log_event("market_reinforcement", {"target":placement.key, "stall":placement.stall,
			"in_frame":placement.in_frame, "position":str(placement.point), "parent":reinforcement_parent})
	log_event("market_wave_started", {"wave":wave, "enemies":placements.size(), "parent":reinforcement_parent})
	reinforcement_parent = 0
	apply_readability()
	sound("page",-20.,1.09)


func _physics_process(dt: float) -> void:
	if review: review.before_tick(self)
	camera_delta = dt
	if reinforcement_parent > 0 and result == "battle":
		summon_reinforcements()
	if not baseline_movement:
		update_dodge_buffer()
		update_dash_attack_buffer()
	super(dt)
	# Failed runs bypass the parent's camera step.
	if camera_delta > 0.: camera_step()
	if state in ["Dodge", "Hit Reaction"] or result == "failed" or (baseline_movement and style != "idle"):
		walk_velocity = Vector3.ZERO
		walk_input_ticks = 0
		reset_run()
	if review: review.after_tick(self)


func update_dodge_buffer() -> void:
	if pending_dodge:
		dodge_buffer_ticks = DODGE_BUFFER_TICKS
		pending_dodge = false
	if pending_hurt or bag.visible or result not in ["approach", "battle", "cleared"]:
		dodge_buffer_ticks = 0
	if dodge_buffer_ticks == 0: return
	dodge_buffer_ticks -= 1
	if dash_ticks > 0 or dash_recharge > .00001: return
	if style != "idle" and not can_dodge_attack(): return
	dodge_buffer_ticks = 0
	pending_dodge = true


func update_dash_attack_buffer() -> void:
	if pending_dodge or pending_hurt or bag.visible or result not in ["battle", "cleared"] or state == "Hit Reaction":
		dash_attack_edges.clear()
		return
	if dash_ticks > DASH_ATTACK_BUFFER_TICKS: return
	if dash_ticks > 0:
		for edge in mouse_edges:
			if edge.down and dash_attack_edges.is_empty():
				dash_attack_edges.append(edge)
			elif not edge.down and dash_attack_edges.size() == 1:
				dash_attack_edges.append(edge)
		mouse_edges.clear()
	elif not dash_attack_edges.is_empty():
		dash_attack_edges.append_array(mouse_edges)
		mouse_edges.assign(dash_attack_edges)
		dash_attack_edges.clear()


func movement_input() -> Vector2:
	return move_override if review else super()


func apply_attack_displacement(pursuit_step: float) -> float:
	if baseline_movement:
		return super(pursuit_step)
	step_walk(1.)
	if pursuit_step <= 0.: return 0.
	var before := hero.position
	step_hero(shot_dir * pursuit_step)
	return clampf((hero.position - before).dot(shot_dir), 0., pursuit_step)


func in_final_attack_recovery() -> bool:
	if style == "idle" or not committed: return false
	var windows: Array = STEPS[style][2]
	return not windows.is_empty() and tick >= int(windows.back()[1])


func can_dodge_attack() -> bool:
	return (not baseline_movement and in_final_attack_recovery()) or super()


func cancel_attack_stroke(fact: Dictionary) -> void:
	if not baseline_movement and in_final_attack_recovery() and not ink.stroke.is_empty():
		var tail_time := maxi(0, int(ink.stroke.end) - tick) * ENEMY.TICK_SECONDS
		ink.cancel_stroke(fact, tail_time)
	else:
		super(fact)


func run_delay_ticks() -> int:
	return roundi(float(movement_tuning.run_delay) / ENEMY.TICK_SECONDS)


func reset_run() -> void:
	run_eligible_ticks = 0
	running = false


func hurt_probe() -> void:
	if not baseline_movement and dash_ticks == 0:
		dodge_buffer_ticks = 0
		reset_run()
	super()


func begin_dodge() -> void:
	if not baseline_movement and dash_ticks == 0 and dash_recharge <= .00001:
		dash_step_metres = float(movement_tuning.dash_distance) / DASH_DURATION_TICKS
	super()


func locomote() -> void:
	var was_dodging := state == "Dodge"
	super()
	if baseline_movement or not was_dodging or state != "Idle" or heading_input == Vector3.ZERO:
		return
	# Carry speed out of the final dodge tick if the player is still steering.
	walk_input_ticks = WALK_RAMP_TICKS
	run_eligible_ticks = run_delay_ticks() + RUN_RAMP_TICKS
	running = true
	walk_velocity = heading_input * float(movement_tuning.walk_speed) * (1. + float(movement_tuning.run_boost) / 100.)


func step_walk(gain: float) -> void:
	if state == "Hit Reaction":
		walk_velocity = Vector3.ZERO
		walk_input_ticks = 0
		reset_run()
		super(gain)
		return
	if baseline_movement:
		step_baseline_walk(gain)
		return
	var dt := ENEMY.TICK_SECONDS
	var slippery := soy_fx.on_stain(hero.position, false)
	var walk_speed := float(movement_tuning.walk_speed)
	if heading_input == Vector3.ZERO:
		walk_input_ticks = 0
		reset_run()
		if slippery:
			walk_velocity = ground_step_toward(walk_velocity * dt, Vector3.ZERO) / dt
		else:
			walk_velocity *= exp(-WALK_BRAKE * dt)
		if walk_velocity.length_squared() < .07 * .07: walk_velocity = Vector3.ZERO
	else:
		walk_input_ticks = mini(walk_input_ticks + 1, WALK_RAMP_TICKS)
		var run_delay := run_delay_ticks()
		if style != "idle" or charge_ticks >= 0:
			if running: walk_velocity = walk_velocity.limit_length(walk_speed)
			reset_run()
		else:
			run_eligible_ticks = mini(run_eligible_ticks + 1, run_delay + RUN_RAMP_TICKS)
			running = run_eligible_ticks > run_delay
		var startup := float(walk_input_ticks) / WALK_RAMP_TICKS
		var pace := walk_speed * lerpf(.26, 1., 1. - pow(1. - startup, 2.0))
		var run_mix := smoothstep(0., 1., float(run_eligible_ticks - run_delay) / RUN_RAMP_TICKS)
		pace *= 1. + run_mix * float(movement_tuning.run_boost) / 100.
		var desired := heading_input * pace
		if slippery:
			walk_velocity = ground_step_toward(walk_velocity * dt, desired * dt) / dt
		elif walk_velocity.is_zero_approx() or walk_velocity.normalized().dot(heading_input) > .999:
			walk_velocity = desired
		else:
			walk_velocity = walk_velocity.move_toward(desired, WALK_TURN_ACCEL * dt).limit_length(pace)
	var start := hero.position
	step_hero(walk_velocity * dt)
	if blocked_step:
		walk_velocity = ((hero.position - start) / dt).limit_length(walk_velocity.length())
		if heading_input != Vector3.ZERO and walk_velocity.dot(heading_input) < .12:
			walk_input_ticks = 0
			reset_run()


func foot_heading(input: Vector3) -> Vector3:
	# The new profile applies the shared soy response directly to its velocity.
	return super(input) if baseline_movement else input


func step_baseline_walk(gain: float) -> void:
	if soy_fx.on_stain(hero.position, false):
		walk_velocity = Vector3.ZERO
		super.step_walk(gain)
		return
	var dt := ENEMY.TICK_SECONDS
	var desired := heading_input * BASELINE_WALK_SPEED
	var response := WALK_BRAKE if heading_input == Vector3.ZERO else BASELINE_WALK_ACCEL
	walk_velocity = walk_velocity.lerp(desired, 1. - exp(-response*dt))
	if walk_velocity.length_squared() < .07*.07: walk_velocity = Vector3.ZERO
	var start := hero.position
	step_hero(walk_velocity * dt * gain)
	if blocked_step:
		walk_velocity = ((hero.position-start)/(dt*gain)).limit_length(BASELINE_WALK_SPEED)


func update_move_facing() -> void:
	if not look_mode:
		super()
		return
	if bag.visible or aim_setting.get_popup().visible: return
	var pixel := pointer_position()
	if not get_viewport().get_visible_rect().has_point(pixel): return
	var ground_hit: Variant = Plane(Vector3.UP, 0.).intersects_ray(
		camera.project_ray_origin(pixel), camera.project_ray_normal(pixel))
	if ground_hit != null and hero.position.distance_squared_to(ground_hit) > .17*.17:
		mouse_heading = hero.position.direction_to(ground_hit)
	facing = mouse_heading


func pose_facing(visual_key: String) -> Vector3:
	if look_mode and visual_key in ["idle", "guard", "return"]:
		return mouse_heading
	return super(visual_key)


func wants_low_view() -> bool:
	return override_low if camera_override else camera_phase != "battle"


func camera_step() -> void:
	# The combat base boots its camera before the quay is in the tree.
	if not is_instance_valid(quay) or not quay.is_inside_tree():
		super()
		return
	if result in ["approach", "battle", "cleared"] and camera_phase != result:
		camera_phase = result
		camera_override = false
	var dt := camera_delta
	camera_delta = 0.
	camera_mix = move_toward(camera_mix, 1. if wants_low_view() else 0., dt / CAMERA_TRANSITION)
	# Keep momentum when the hero stops. A lightly underdamped spring crosses
	# the rest point once by a small amount, then settles back.
	var error := hero.position - followed_position
	var acceleration := error * (FOLLOW_FREQUENCY*FOLLOW_FREQUENCY) \
		- follow_velocity * (2.*FOLLOW_DAMPING*FOLLOW_FREQUENCY)
	follow_velocity += acceleration * dt
	followed_position += follow_velocity * dt
	if error.length_squared() < .002*.002 and follow_velocity.length_squared() < .014*.014:
		followed_position = hero.position
		follow_velocity = Vector3.ZERO
	var blend := smoothstep(0.,1.,camera_mix)
	var pitch := lerpf(QUAY.EL, deg_to_rad(low_pitch_degrees), blend)
	var forward: Vector3 = quay.fwd
	var right := forward.cross(Vector3.UP)
	var up := Vector3.UP*cos(pitch) + forward*sin(pitch)
	var low_offset := Vector3.UP*.84 + right*LOW_SCREEN_OFFSET.x + up*LOW_SCREEN_OFFSET.y
	var high_offset := Vector3.UP*.61 + forward*.96
	var focus := followed_position + high_offset.lerp(low_offset, blend)
	camera.size = lerpf(9.15, LOW_SIZE, blend)
	camera.position = focus + (-forward*cos(pitch)+Vector3.UP*sin(pitch))*lerpf(38.,30.,blend)
	camera.look_at(focus)
	var envelope := shake*exp(-.35*shake_age)*cos(float(shake_age)*1.45)
	camera.h_offset = shake_vector.x*envelope
	camera.v_offset = shake_vector.y*envelope
	if dt > 0.: shake_age += 1
	if dough_shake < .22:
		var damp := .039*exp(-dough_shake*22.)
		camera.h_offset += damp*sin(dough_shake*69.)*.33
		camera.v_offset -= damp*cos(dough_shake*72.)
		dough_shake += dt
	quay.update_layers(focus)


func in_prep_area() -> bool:
	return result == "approach" and hero.position.x <= exit_edge()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"market_camera_override"):
		override_low = camera_phase == "battle"
		camera_override = not camera_override
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"market_aim_mode"):
		change_aim_mode(1 if look_mode else 0)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_H:
				quay.labels.visible = not quay.labels.visible
				return
			KEY_G:
				return # This comparison holds the previously reviewed effects constant.
	super(event)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		dash_attack_edges.clear()
		dodge_buffer_ticks = 0
		walk_input_ticks = 0
		reset_run()
		walk_velocity = Vector3.ZERO


func update_room_hud() -> void:
	super()
	if not is_instance_valid(camera_hint): return
	var status := "第 %d 波　%d / %d" % [wave, defeated if wave==1 else defeated-WAVE_ONE, WAVE_ONE if wave==1 else TOTAL-WAVE_ONE]
	if result == "approach": status = "沿西桥入市" if nearest_pickup().is_empty() else "F　取早市五味"
	if result == "cleared": status = "早市已清场"
	if result == "failed": status = "木叶倒下了　R 重试"
	var previous_text := room_state_label.text.split("\n")
	room_state_label.text = status + "\n" + previous_text[1]
	if previous_text.size() > 2:
		room_state_label.text += "\n" + previous_text[2]
	var camera_label := "%d° 低机位" % low_pitch_degrees if wants_low_view() else "32° 战斗"
	camera_hint.text = "V 切镜头　%s · %s" % [camera_label, "手动" if camera_override else "自动"]
	var speed := last_motion.length() / ENEMY.TICK_SECONDS if result != "failed" else 0.
	var gait := "旧版对照" if baseline_movement else ("奔跑" if running else "行走")
	if state == "Dodge" and result != "failed": gait = "闪避"
	speed_label.text = "%s  %.1f m/s" % [gait, speed]
