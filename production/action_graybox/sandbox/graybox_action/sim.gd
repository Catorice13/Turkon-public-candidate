extends RefCounted
const Foot = preload("foot_contact.gd")
const Trajectory = preload("trajectory.gd")
const Assist = preload("combat_assist.gd")
const EPS := 0.000001
const MARKS := ["Release", "ContactOpen", "ContactPeak", "ContactClose", "FollowThrough", "RecoverControl", "ChainOpen", "RecoverEnd"]
var cfg: Dictionary
var recipes: Array[Dictionary] = []
var body: CharacterBody3D
var feet := Foot.new()
var events: Array[Dictionary] = []
var tick := 0
var mode := 0
var p: Dictionary
var clock := -1.0
var serial := 0
var facing := Vector3.FORWARD
var attack_dir := Vector3.FORWARD
var input_v := Vector3.ZERO
var lunge_v := Vector3.ZERO
var external_v := Vector3.ZERO
var actual := Vector3.ZERO
var last_delta := Vector3.ZERO
var last_requested := Vector3.ZERO
var lunge_requested := 0.0
var lunge_actual := 0.0
var last_lunge_actual := 0.0
var last_collision_loss := Vector3.ZERO
var foot_root_correction_m := 0.0
var move_age := 0.0
var dodge_age := -1.0
var dodge_cool := 0.0
var dodge_dir := Vector3.ZERO
var buffer: Dictionary = {}
var sent: Dictionary = {}
var probe_targets: Dictionary = {}
var struck_targets: Dictionary = {}
var hitstop := 0.0
var hit_serial := 0
var hit_point := Vector3.ZERO
var hit_direction := Vector3.ZERO
var hit_started_tick := -1
var hit_pose_strike := 0
var contact_error_m := 0.0
var hit_pose_t := -1.0
var hit_tip := Vector3.ZERO
var hit_origin := Vector3.ZERO
var hit_facing := Vector3.FORWARD
var phase_name := "Idle"
var target := Vector3.ZERO
var target_radius := 0.32
var effects := true
var external_enabled := true
var whitebox := false
var combat_slice := false
var camera_forward := Vector3.FORWARD
var assist_target := {}
var assist_yaw := 0.0
var assist_out := Vector3.FORWARD
var assist_extra := 0.0
var assist_spent := 0.0
var assist_blocked := false
var hold_grade := 1
var shim_strike := 0
var slice_pulsed := false
var slice_hold := {}
var last_chain_end := -1
var variant := 0
var white_data: Dictionary
var matrix_recipes: Dictionary = {}
var forced_recipe := ""
var combo_index := 0
var charge_s := 0.0
var charge_ratio := 0.0
var charge_held := false
var release_now := false
var peak_now := false
var module_trace: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var last_projectile_catch := {}

func setup(b: CharacterBody3D) -> void:
	body = b
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sandbox/graybox_action/recipes.json"))
	cfg = data.archetype
	for raw: Dictionary in data.recipes:
		recipes.append(_compile_recipe(raw.duplicate()))
	if whitebox:
		white_data = JSON.parse_string(FileAccess.get_file_as_string("res://sandbox/graybox_action/whitebox_recipes.json"))
		for raw in recipes:
			var copy := raw.duplicate()
			copy.merge(white_data.overrides.get(raw.id, {}), true)
			matrix_recipes[raw.id] = copy
		for raw: Dictionary in white_data.recipes:
			var copy: Dictionary = matrix_recipes[raw.base].duplicate()
			copy.merge(raw, true)
			matrix_recipes[raw.id] = _compile_recipe(copy)
		if combat_slice:
			var tuning: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sandbox/graybox_action/combat_slice_recipes.json"))
			for id in tuning.overrides:
				matrix_recipes[id].merge(tuning.overrides[id], true)
			for raw: Dictionary in tuning.recipes:
				var next: Dictionary = matrix_recipes[raw.base].duplicate()
				next.merge(raw, true)
				matrix_recipes[raw.id] = _compile_recipe(next)
			white_data.variants[0].sequence = ["light","thrust","double_thrust","heavy"]
			white_data.variants[2] = {"label":"连续点刺","sequence":["double_thrust"]}
			white_data.variants[3].sequence = ["charge_slash"]
			white_data.variants[3].label = "蓄力斩"
			white_data.variants[4] = {"label":"重扫","sequence":["heavy"]}
	p = recipes[0]

func _compile_recipe(r: Dictionary) -> Dictionary:
	r.arc = deg_to_rad(r.arc_deg)
	var w: float = r.windup
	var a: float = r.active
	var rec: float = r.recovery
	r.markers = {"Release":w, "ContactOpen":w+a*r.contact_open_phase, "ContactPeak":w+a*r.contact_peak_phase, "ContactClose":w+a*r.contact_close_phase, "FollowThrough":w+a+rec*r.follow_phase, "RecoverControl":w+a+rec*r.move_cancel_phase, "ChainOpen":w+a+rec*r.chain_phase, "RecoverEnd":w+a+rec}
	if r.has("strike_windows"):
		r.markers.ContactOpen = r.strike_windows[0][0]
		r.markers.ContactPeak = r.strike_windows[0][1]
		r.markers.ContactClose = r.strike_windows[-1][2]
	r.contact_peak = r.markers.ContactPeak
	r.release = r.markers.Release
	r.follow_through = r.markers.FollowThrough
	return r

func select_recipe(id: String) -> void:
	if not whitebox or (not id.is_empty() and not matrix_recipes.has(id)):
		return
	forced_recipe = id
	combo_index = 0
	if clock < 0.0:
		p = _white_recipe()

func _white_recipe() -> Dictionary:
	if not forced_recipe.is_empty():
		return matrix_recipes[forced_recipe]
	var sequence: Array = white_data.variants[variant].sequence
	return matrix_recipes[sequence[combo_index % sequence.size()]]

func reset(origin: Vector3, aim: Vector3, new_mode: int, dummy: Vector3) -> void:
	body.global_position = origin
	body.reset_physics_interpolation()
	body.velocity = Vector3.ZERO
	target = dummy
	mode = new_mode
	p = recipes[2 if mode == 4 else mode >> 1]
	if whitebox:
		combo_index = 0
		p = _white_recipe()
		charge_s = 0.0
		charge_ratio = 0.0
		release_now = false
		peak_now = false
		projectiles.clear()
		module_trace.clear()
		last_projectile_catch = {}
	tick = 0
	serial = 0
	clock = -1.0
	facing = aim
	attack_dir = aim
	_clear_assist()
	slice_hold = {}
	last_chain_end = -1
	input_v = Vector3.ZERO
	lunge_v = Vector3.ZERO
	external_v = Vector3.ZERO
	actual = Vector3.ZERO
	last_delta = Vector3.ZERO
	last_requested = Vector3.ZERO
	lunge_requested = 0.0
	lunge_actual = 0.0
	last_lunge_actual = 0.0
	last_collision_loss = Vector3.ZERO
	foot_root_correction_m = 0.0
	move_age = 0.0
	dodge_age = -1.0
	dodge_cool = 0.0
	buffer.clear()
	sent.clear()
	events.clear()
	probe_targets.clear()
	struck_targets.clear()
	hitstop = 0.0
	hit_serial = 0
	hit_started_tick = -1
	hit_pose_strike = 0
	hit_direction = Vector3.ZERO
	contact_error_m = 0.0
	phase_name = "Idle"
	hit_pose_t = -1.0
	feet.reset(origin, aim)

func event(name: String, value: String = "") -> void:
	events.append({"tick":tick,"action_id":serial,"strike_id":serial if serial > 0 else 0,"name":name,"value":value,"clock":clock,"hitstop":hitstop})

# Optional whitebox laboratory motion provider. Called after the existing
# input and external velocities have been resolved, before the single move.
var skill_motion := Callable()

func step(dt: float, move: Vector3, aim: Vector3, attack: bool, dodge: bool, charge := false) -> void:
	tick += 1
	events.clear()
	if whitebox:
		charge_held = charge
		release_now = false
		peak_now = false
		module_trace.clear()
	hitstop = maxf(0.0, hitstop - dt)
	dodge_cool = maxf(0.0, dodge_cool - dt)
	if aim.length_squared() > 0.01 and (clock < 0.0 or clock < float(p.windup) - EPS) and dodge_age < 0.0:
		facing = facing.lerp(aim, minf(1.0, dt * (16.0 if clock < 0.0 else 12.0))).normalized()
	if attack:
		_queue("attack", dt)
	if dodge:
		_queue("dodge", dt)
	for kind in buffer.keys():
		if tick > int(buffer[kind]):
			event("BufferExpired", kind)
			buffer.erase(kind)
	if dodge_age < 0.0 and clock < 0.0:
		_arbitrate(move)
	var previous := clock
	if clock >= 0.0:
		if combat_slice and not sent.has("Release"):
			_update_assist(dt)
		if whitebox and p.has("charge_cap_s") and not sent.has("Release"):
			var gate: float = p.windup - dt * 0.5
			if charge_held and clock + dt >= gate and (p.id == "charge_slash" or charge_s < float(p.charge_cap_s) - EPS):
				if charge_s <= EPS:
					event("ChargeBegin")
				charge_s = minf(float(p.charge_cap_s), charge_s + dt)
				charge_ratio = charge_s / float(p.charge_cap_s)
				clock = gate
				if combat_slice and charge_ratio >= 1.0 - EPS and not sent.has("ChargeFull"):
					sent.ChargeFull = true
					event("ChargeFull")
			else:
				clock += dt
		else:
			clock += dt
		for marker: String in MARKS:
			var due: float = p.markers[marker]
			if clock + EPS >= due and not sent.has(marker):
				sent[marker] = true
				if marker == "Release":
					attack_dir = assist_out if combat_slice else facing
					if combat_slice:
						_plan_assist()
						combo_index += 1
					event("CommitPoint")
					if whitebox:
						release_now = true
						if p.has("charge_cap_s"):
							event("ChargeRelease", "%.4f" % charge_ratio)
							if external_enabled:
								external_v -= attack_dir * float(p.recoil_mps) * lerpf(0.40, 1.0, charge_ratio)
				if whitebox and marker == "ContactPeak":
					peak_now = true
				event(marker)
		if combat_slice and p.has("strike_windows"):
			for i in range(2):
				var w: Array = p.strike_windows[i]
				for j in range(3):
					var label: String = ["Open", "Peak", "Close"][j]
					label = "Strike%d%s" % [i + 1, label]
					if clock + EPS >= float(w[j]) and not sent.has(label):
						sent[label] = true
						event(label)
						events[-1].strike_id = serial * 4 + i + 1
	var before := body.global_position
	_update_movement(dt, move, previous)
	if skill_motion.is_valid():
		var skill_delta: Vector3 = skill_motion.call(before, (input_v + external_v) * dt)
		lunge_v = skill_delta / dt
		last_requested = input_v + lunge_v + external_v
	body.velocity = last_requested
	body.move_and_slide()
	last_delta = body.global_position - before
	actual = last_delta / dt
	last_collision_loss = last_requested * dt - last_delta
	if combat_slice and lunge_v.length_squared() > EPS and last_collision_loss.dot(attack_dir) > 0.002:
		assist_blocked = true
	last_lunge_actual = 0.0
	if lunge_v.length_squared() > EPS:
		var lunge_step := lunge_v.length() * dt
		var forward_loss := maxf(0.0, last_collision_loss.dot(attack_dir))
		last_lunge_actual = maxf(0.0, lunge_step - forward_loss)
		lunge_actual += last_lunge_actual
	phase_name = _phase()
	if whitebox:
		_step_projectiles(dt)
	if clock >= 0.0:
		if not whitebox or p.module not in ["Projectile", "Boomerang"]:
			if combat_slice and p.has("strike_windows"):
				for i in range(2):
					var w: Array = p.strike_windows[i]
					if clock + EPS < float(w[0]) or previous > float(w[2]) + EPS:
						continue
					if shim_strike != i:
						shim_strike = i
						struck_targets = {}
					_test_hit(previous, before, w, serial * 4 + i + 1)
			else:
				_test_hit(previous, before)
		if whitebox:
			if release_now and p.module in ["Projectile", "Boomerang"]:
				_spawn_module(p.module, body.global_position)
			if peak_now and p.get("delivery", "") == "Shockwave":
				var impact := Trajectory.point(body.global_position, attack_dir, p, _contact_phase(clock))
				var ray := PhysicsRayQueryParameters3D.create(body.global_position + Vector3.UP * 0.28, impact + Vector3.UP * 0.28, 1)
				if body.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
					_spawn_module("Shockwave", impact)
				else:
					event("DeliveryOccluded", "Shockwave")
		_arbitrate(move)
		if clock >= 0.0 and sent.has("RecoverEnd"):
			clock = -1.0
			last_chain_end = tick
	phase_name = _phase()
	if dodge_age >= float(cfg.dodge_time) - EPS:
		dodge_age = -1.0
		external_v = Vector3.ZERO
		event("DodgeEnd")
	var solved_root := body.global_position
	var blocked := body.get_slide_collision_count() > 0 and last_collision_loss.length() > 0.002
	var suspended_distance := previous >= 0.0 or lunge_v.length_squared() > EPS or external_v.length_squared() > EPS
	var pose_facing := assist_out if combat_slice and clock >= 0.0 else facing
	feet.update(solved_root, dodge_dir if phase_name == "Dodge" else pose_facing, actual, cfg, phase_name, dt, move,
		blocked, suspended_distance, clock, attack_dir if clock >= float(p.windup) - EPS else pose_facing)
	foot_root_correction_m = body.global_position.distance_to(solved_root)
	for name: String in feet.events:
		event("Foot", name)

func _queue(kind: String, dt: float) -> void:
	var lifetime: float = p.buffer
	buffer[kind] = tick + floori((lifetime + EPS) / dt)
	event("BufferQueued", "%s:%d" % [kind, buffer[kind]])

func _arbitrate(move: Vector3) -> void:
	if dodge_age >= 0.0:
		return
	var early := combat_slice and p.has("dodge_cancel_s") and clock >= float(p.get("dodge_cancel_s", INF))
	if buffer.has("dodge") and dodge_cool <= EPS and (clock < 0.0 or sent.has(p.dodge_anchor) or early):
		if clock >= 0.0:
			event("Cancel", "dodge")
			last_chain_end = tick if sent.has("Release") else -1
			slice_hold = {}
		clock = -1.0
		dodge_dir = move if move.length_squared() > 0.01 else facing
		dodge_age = 0.0
		dodge_cool = cfg.dodge_cooldown
		event("BufferConsumed", "dodge")
		event("DodgeStart")
		buffer.erase("dodge")
		return
	if buffer.has("attack") and (clock < 0.0 or sent.has("ChainOpen")):
		if clock >= 0.0:
			event("Cancel", "chain")
		buffer.erase("attack")
		if whitebox:
			if combat_slice and clock < 0.0 and last_chain_end >= 0 and tick - last_chain_end > 32:
				combo_index = 0
			p = _white_recipe()
			if not combat_slice:
				combo_index += 1
			charge_s = 0.0
			charge_ratio = 0.0
		serial += 1
		clock = 0.0
		lunge_requested = 0.0
		lunge_actual = 0.0
		attack_dir = facing
		if combat_slice:
			_clear_assist()
			shim_strike = 0
			slice_pulsed = false
			slice_hold = {}
		if whitebox:
			# Detached deliveries retain their original strike's hit set.
			struck_targets = {}
		else:
			struck_targets.clear()
		sent.clear()
		move_age = minf(move_age, cfg.walk_ramp)
		event("BufferConsumed", "attack")
		event("Windup")
		return
	if clock >= 0.0 and sent.has("RecoverControl") and move.length_squared() > 0.01:
		event("Cancel", "move")
		clock = -1.0
		last_chain_end = tick

func _update_movement(dt: float, move: Vector3, old_clock: float) -> void:
	lunge_v = Vector3.ZERO
	if dodge_age >= 0.0:
		var old := dodge_age
		dodge_age += dt
		var distance: float = cfg.dodge_distance * (_ease_distance(dodge_age / cfg.dodge_time) - _ease_distance(old / cfg.dodge_time))
		input_v = Vector3.ZERO
		external_v = dodge_dir * (distance / dt)
	else:
		external_v = external_v.move_toward(Vector3.ZERO, 60.0 * dt) if external_enabled else Vector3.ZERO
		if move.length_squared() < 0.01:
			move_age = 0.0
		else:
			move_age += dt
		if clock >= 0.0:
			move_age = minf(move_age, cfg.walk_ramp)
		var ramp := clampf(move_age / float(cfg.walk_ramp), 0.0, 1.0)
		var speed := lerpf(float(cfg.walk) * float(cfg.initial_speed_fraction), cfg.walk, ramp)
		if move_age > float(cfg.run_after):
			speed = lerpf(cfg.walk, cfg.run, smoothstep(0.0, 1.0, (move_age - cfg.run_after) / cfg.run_ramp))
		var factor := 1.0
		if clock >= 0.0:
			if clock < float(p.windup) - EPS:
				factor = p.wind_move
			elif clock < float(p.markers.ContactClose) - EPS:
				factor = _active_factor()
			else:
				factor = lerpf(p.recover_move, 1.0, smoothstep(0.0, 1.0, (clock - p.markers.ContactClose) / p.recovery))
			var d0: float = _ease_distance((old_clock - p.windup) / p.lunge_time) * p.lunge
			var d1: float = _ease_distance((clock - p.windup) / p.lunge_time) * p.lunge
			if combat_slice and d1 > d0 and assist_extra > 0.0 and not assist_blocked:
				var extra_step := assist_extra * (d1 - d0) / maxf(float(p.lunge), EPS)
				var space := Assist.safe_extra(body.global_position, attack_dir, _targets(), target_radius)
				var room := maxf(0.0, space - (d1 - d0) - maxf(0.0, (input_v + external_v).dot(attack_dir)) * dt)
				extra_step = minf(extra_step, room)
				d1 += extra_step
				assist_spent += extra_step
			lunge_v = attack_dir * ((d1 - d0) / dt)
			lunge_requested += d1 - d0
		var goal := move * speed * factor
		var accel: float = cfg.return_accel if goal.length_squared() > input_v.length_squared() else cfg.brake
		if clock >= 0.0 and clock < float(p.markers.ContactClose) and goal.length_squared() < input_v.length_squared():
			accel = cfg.attack_brake
		input_v = input_v.move_toward(goal, accel * dt)
	last_requested = input_v + lunge_v + external_v

func _active_factor() -> float:
	return float(p.active_limit) if mode in [1, 3, 4] else 1.0

func _targets() -> Dictionary:
	var candidates := probe_targets.duplicate()
	candidates["dummy"] = target
	return candidates

func _clear_assist() -> void:
	assist_target = {}
	assist_yaw = 0.0
	assist_out = facing
	assist_extra = 0.0
	assist_spent = 0.0
	assist_blocked = false

func _update_assist(dt: float) -> void:
	assist_target = Assist.candidate(body.global_position, facing, _targets(), target_radius, p, body.get_world_3d().direct_space_state)
	var cap := deg_to_rad(float(p.get("assist_yaw_deg", 0.0)))
	var requested := clampf(float(assist_target.get("yaw", 0.0)), -cap, cap)
	assist_yaw = move_toward(assist_yaw, requested, deg_to_rad(float(p.get("assist_rate_deg_s", 0.0))) * dt)
	assist_out = facing.rotated(Vector3.UP, assist_yaw)

func _plan_assist() -> void:
	if assist_target.is_empty() or float(p.get("assist_lunge_m", 0.0)) <= 0.0:
		return
	var offset: Vector3 = assist_target.position - body.global_position
	offset.y = 0.0
	var along := offset.dot(attack_dir)
	var lateral := (offset - along * attack_dir).length()
	if lateral > float(p.assist_axis_m) or along <= 0.0:
		return
	var base_end := float(p.reach) + float(p.lunge) + target_radius + float(p.strike_width)
	var gap := along - base_end
	if gap > 0.0 and gap <= float(p.assist_lunge_m):
		assist_extra = minf(gap + 0.025, float(p.assist_lunge_m))
		event("AssistPlan", "%.4f" % assist_extra)

func _ease_distance(value: float) -> float:
	var x := clampf(value, 0.0, 1.0)
	return 1.0 - (1.0 - x) * (1.0 - x)

func _phase() -> String:
	if dodge_age >= 0.0:
		return "Dodge"
	if clock < 0.0:
		return "Run" if move_age > float(cfg.run_after) else ("Walk" if actual.length() > 0.12 else "Idle")
	if clock < float(p.windup) - EPS:
		return "Windup"
	if clock < float(p.markers.ContactClose) - EPS:
		return "Active"
	return "Recovery"

func _contact_phase(t: float) -> float:
	return Trajectory.phase_at(t, p)

func _test_hit(old_clock: float, old_pos: Vector3, window: Array = [], strike := 0) -> void:
	var opens: float = p.markers.ContactOpen if window.is_empty() else window[0]
	var closes: float = p.markers.ContactClose if window.is_empty() else window[2]
	if clock + EPS < opens or old_clock > closes + EPS:
		return
	var candidates := _targets()
	var pending_hits: Dictionary = {}
	# Every sample uses a paired origin and normalized swing phase inside the contact
	# interval. The lunge can move the origin considerably during a single step.
	var tick_span := maxf(clock - old_clock, EPS)
	var first_fraction := clampf((opens - old_clock) / tick_span, 0.0, 1.0)
	var last_fraction := clampf((closes - old_clock) / tick_span, 0.0, 1.0)
	var max_contact_distance: float = target_radius + float(p.strike_width)
	for i in range(25):
		var f := lerpf(first_fraction, last_fraction, float(i) / 24.0)
		var sample_t := clampf(lerpf(old_clock, clock, f), opens, closes)
		var origin := old_pos.lerp(body.global_position, f)
		var local_phase := _contact_phase(sample_t) if window.is_empty() else (sample_t - opens) / (closes - opens)
		var tip := Trajectory.point(origin, attack_dir, p, local_phase)
		var radius := float(p.strike_width)
		if combat_slice:
			var ray_dir := origin.direction_to(tip)
			radius = Assist.width(p, ray_dir, target_radius, camera_forward)
			var terminal := smoothstep(0.35, 0.60, local_phase)
			tip += ray_dir * float(p.get("tip_tolerance_m", 0.0)) * terminal
			max_contact_distance = target_radius + radius
		if (tip - origin).length_squared() <= EPS:
			continue
		var start := Trajectory.segment_start(origin, tip, p)
		if whitebox:
			var wall_query := PhysicsRayQueryParameters3D.create(origin + Vector3.UP * 0.55, tip + Vector3.UP * 0.55, 1)
			var obstruction := body.get_world_3d().direct_space_state.intersect_ray(wall_query)
			if not obstruction.is_empty():
				tip = obstruction.position - Vector3.UP * 0.55
			# An orbit or slam sample cut before its eligible geometry has
			# no collision. The diagnostic still shows the clipped end.
			if tip.distance_squared_to(origin) + EPS < start.distance_squared_to(origin):
				if i == 24:
					module_trace.append({"from":tip,"to":tip,"id":serial,"module":p.module,"radius":radius,"occluded":true})
				continue
			if i == 24:
				module_trace.append({"from":start,"to":tip,"id":serial,"module":p.module,"radius":radius})
		for id: String in candidates:
			if struck_targets.has(id) or pending_hits.has(id):
				continue
			var point: Vector3 = candidates[id]
			var closest := Geometry3D.get_closest_point_to_segment(point, start, tip)
			var distance := point.distance_to(closest)
			if distance > max_contact_distance:
				continue
			var query := PhysicsRayQueryParameters3D.create(origin + Vector3.UP * 0.55, point + Vector3.UP * 0.55, 1)
			if not body.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
				continue
			pending_hits[id] = {"pos": point, "t": sample_t, "origin": origin, "tip": tip, "contact_gap_m": distance}
		if not whitebox and pending_hits.size() + struck_targets.size() >= candidates.size():
			break
	if pending_hits.is_empty():
		return
	var starts_pulse := not slice_pulsed if combat_slice else struck_targets.is_empty()
	if starts_pulse:
		var first: Dictionary = pending_hits.values()[0]
		hit_serial += 1
		hit_started_tick = tick
		hit_pose_strike = serial
		hit_point = first.pos
		hit_pose_t = first.t
		hit_origin = first.origin
		hit_tip = first.tip
		hit_facing = attack_dir
		hit_direction = hit_origin.direction_to(hit_point)
		if hit_direction == Vector3.ZERO:
			hit_direction = attack_dir
		contact_error_m = first.contact_gap_m
		if combat_slice:
			slice_pulsed = true
			var steps: Array = p.get("hold_steps", [])
			if not steps.is_empty():
				var hold := clampi(int(steps[hold_grade]), 0, 5)
				slice_hold = {"tick":tick, "steps":hold, "t":hit_pose_t, "tip":hit_tip - hit_origin}
				event("VisualContact", "%d:%d" % [tick,hold])
		if effects:
			hitstop = maxf(hitstop, float(p.hitstop))
	for id: String in pending_hits:
		struck_targets[id] = true
		event("Hit", id)
		if strike > 0:
			events[-1].strike_id = strike
		var sample: Dictionary = pending_hits[id]
		events[-1].contact_t = sample.t
		events[-1].contact_gap_m = sample.contact_gap_m
		events[-1].contact_tip = sample.tip
		events[-1].contact_origin = sample.origin
	if starts_pulse and effects:
		event("HitStopStart", str(p.hitstop))

func _spawn_module(module: String, origin: Vector3) -> void:
	var id := serial
	var direction := attack_dir
	var reach_scale := lerpf(0.77, 1.12, charge_ratio)
	var spawn_offset := direction * float(p.get("spawn_forward", 0.0))
	var spawn_clipped := false
	if spawn_offset.length_squared() > EPS:
		var approach := _projectile_shape(origin, float(p.projectile_radius))
		approach.motion = spawn_offset
		var fraction := body.get_world_3d().direct_space_state.cast_motion(approach)
		if fraction.size() > 0 and fraction[0] < 1.0:
			spawn_clipped = true
			origin += spawn_offset * fraction[0]
		else:
			origin += spawn_offset
	var shot := {"id":id, "module":module, "position":origin, "previous":origin, "direction":direction,
		"radius":float(p.projectile_radius), "age":0.0, "ttl":float(p.projectile_ttl_s),
		"speed":float(p.projectile_speed) * reach_scale, "return_after":float(p.get("return_after_s", INF)),
		"returning":false, "hits":struck_targets, "hitstop_s":float(p.hitstop),
		"projectile_style":p.projectile_style}
	_projectile_event("ProjectileSpawn", shot, module)
	if spawn_clipped or not body.get_world_3d().direct_space_state.intersect_shape(_projectile_shape(origin, shot.radius), 1).is_empty():
		_projectile_event("ProjectileWall", shot, "spawn_overlap")
		_projectile_event("ProjectileExpire", shot, "wall")
		return
	projectiles.append(shot)

func _projectile_shape(center: Vector3, radius: float) -> PhysicsShapeQueryParameters3D:
	var shape := SphereShape3D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, center + Vector3.UP * 0.28)
	query.collision_mask = 1
	return query

func _projectile_event(kind: String, shot: Dictionary, value: String) -> void:
	event(kind, value)
	events[-1].action_id = shot.id
	events[-1].strike_id = shot.id
	events[-1].module = shot.module
	events[-1].projectile_id = shot.id

func _step_projectiles(dt: float) -> void:
	var still_live: Array[Dictionary] = []
	for shot in projectiles:
		shot.age += dt
		if shot.age > float(shot.ttl) + EPS:
			_projectile_event("ProjectileExpire", shot, "ttl")
			continue
		if not shot.returning and shot.age + EPS >= shot.return_after:
			shot.returning = true
			_projectile_event("ProjectileReturn", shot, "turn")
		var from: Vector3 = shot.position
		var to := from + Vector3(shot.direction) * float(shot.speed) * dt
		if shot.returning:
			to = from.move_toward(body.global_position, float(shot.speed) * dt)
		var query := _projectile_shape(from, shot.radius)
		query.motion = to - from
		var space := body.get_world_3d().direct_space_state
		var fraction := space.cast_motion(query)
		var blocked := fraction.size() > 0 and fraction[0] < 1.0
		if blocked:
			to = from.lerp(to, fraction[0])
		shot.previous = from
		shot.position = to
		module_trace.append({"from":from,"to":to,"id":shot.id,"module":shot.module,"radius":shot.radius})
		_shot_hits(shot, from, to)
		if blocked:
			_projectile_event("ProjectileWall", shot, "wall")
			_projectile_event("ProjectileExpire", shot, "wall")
		elif shot.returning and to.distance_to(body.global_position) <= 0.28:
			_projectile_event("ProjectileExpire", shot, "caught")
			last_projectile_catch = {"id":shot.id, "tick":tick, "position":to, "radius":shot.radius}
		else:
			still_live.append(shot)
	projectiles = still_live

func _shot_hits(shot: Dictionary, from: Vector3, to: Vector3) -> void:
	var candidates := probe_targets.duplicate()
	candidates["dummy"] = target
	var hits: Dictionary = shot.hits
	for id: String in candidates:
		if hits.has(id):
			continue
		var point: Vector3 = candidates[id]
		var closest := Geometry3D.get_closest_point_to_segment(point, from, to)
		var gap := closest.distance_to(point)
		if gap > float(shot.radius) + target_radius:
			continue
		var ray := PhysicsRayQueryParameters3D.create(closest + Vector3.UP * 0.28, point + Vector3.UP * 0.28, 1)
		if not body.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		var pulse := hits.is_empty()
		hits[id] = true
		if pulse:
			hit_serial += 1
			hit_started_tick = tick
			hit_pose_strike = shot.id
			hit_point = point
			hit_origin = from
			hit_tip = to
			hit_facing = shot.direction
			hit_pose_t = clock
			hit_direction = shot.direction
			contact_error_m = gap
			if effects:
				hitstop = maxf(hitstop, float(shot.hitstop_s))
		_projectile_event("Hit", shot, id)
		events[-1].contact_t = clock
		events[-1].contact_gap_m = gap
		events[-1].contact_tip = to
		events[-1].contact_origin = from
		if pulse and effects:
			_projectile_event("HitStopStart", shot, str(shot.hitstop_s))

func snapshot() -> Dictionary:
	var f := attack_dir if clock >= float(p.windup) - EPS else facing
	if combat_slice and clock >= 0.0 and not sent.has("Release"):
		f = assist_out
	var pos := body.global_position
	var active := clock >= float(p.markers.ContactOpen) - EPS and clock <= float(p.markers.ContactClose) + EPS
	if combat_slice and p.has("strike_windows"):
		active = p.strike_windows.any(func(w): return clock >= float(w[0]) - EPS and clock <= float(w[2]) + EPS)
	var arc_phase := _contact_phase(clock)
	var tip := Trajectory.point(pos, f, p, arc_phase)
	if clock < 0.0:
		tip = pos + f * float(p.reach) * 0.67 + f.cross(Vector3.UP) * 0.28
	var result := {
		"pos": pos, "facing": f, "move": actual, "t": clock, "recipe": p,
		"feet": feet.feet.duplicate(), "planted": feet.planted.duplicate(),
		"gait": feet.gait_snapshot(), "travel": feet.travel,
		"tip": tip, "sector": Trajectory.outline(pos, f, p), "effective": active,
		"hold_pose": hitstop > 0.0 and clock >= 0.0 and hit_pose_strike == serial,
		"hitstop": hitstop, "attack_id": serial, "hit_pose_t": hit_pose_t,
		"hit_tip": hit_tip, "hit_origin": hit_origin, "hit_facing": hit_facing,
		"hit_pulse": hit_serial, "hit_point": hit_point, "hit_direction": hit_direction,
		"hit_started_tick": hit_started_tick, "hit_target_ids": struck_targets.keys(),
		"contact_error_m": contact_error_m, "tick": tick, "phase": phase_name,
	}
	if whitebox:
		result.whitebox = true
		if combat_slice:
			result.combat_slice = true
			result.view_t = clock
			result.view_contact = false
			result.view_contact_mix = 0.0
			result.assist = {"target":assist_target.get("id", ""), "yaw_deg":rad_to_deg(assist_yaw), "planned_m":assist_extra,
				"requested_m":assist_spent,"blocked":assist_blocked}
		result.pose_resume_age_s = feet.locomotor.resume_age
		result.launch_point = pos + f * float(p.get("spawn_forward", 0.0))
		result.charge_ratio = charge_ratio
		result.module_trace = module_trace.duplicate(true)
		result.projectiles = projectiles.duplicate(true)
		result.last_projectile_catch = last_projectile_catch.duplicate()
		result.released = sent.has("Release") and clock >= 0.0
		for segment in module_trace:
			if active and segment.module == p.module and p.module not in ["Projectile", "Boomerang"]:
				result.tip = segment.to
		if combat_slice and clock >= 0.0 and not slice_hold.is_empty():
			var age := tick - int(slice_hold.tick)
			var steps := int(slice_hold.steps)
			var h := float(tick - int(slice_hold.tick) - steps + 1) / 60.0
			var start_t := float(slice_hold.t)
			var live_after_hold := maxf(0.0,h)
			# Integral of a one-step ease-in; catch-up pays the time offset
			# over the follow-through instead of jumping to the new tip.
			var forward_t := start_t + maxf(0.0, live_after_hold - 1.0/120.0)
			var clear_time: float = p.markers.ContactClose if not p.has("strike_windows") else p.strike_windows[0][2]
			var after_close := maxf(0.0, forward_t - clear_time)
			var catchup := 0.59 * (after_close - minf(after_close, 0.016) * 0.5) * smoothstep(0.0, 0.016, after_close)
			var sampled_t := minf(clock, forward_t + catchup)
			if sampled_t < clock - EPS:
				var held_tip: Vector3 = pos + slice_hold.tip
				var moving_tip := Trajectory.point(pos, f, p, _contact_phase(sampled_t))
				var leading := pos.direction_to(moving_tip)
				moving_tip += leading * float(p.get("tip_tolerance_m", 0.0)) * smoothstep(0.35, 0.60, _contact_phase(sampled_t))
				# One frozen relative axis; locomotion may continue. The debug
				# overlay still uses the current, independent authority trace.
				result.view_t = sampled_t
				result.view_contact = age < steps
				result.view_contact_mix = 1.0 - smoothstep(0.0, 0.10, maxf(0.0,h))
				var contact_tip := Trajectory.point(pos, f, p, _contact_phase(start_t))
				var contact_dir := pos.direction_to(contact_tip)
				contact_tip += contact_dir * float(p.get("tip_tolerance_m", 0.0)) * smoothstep(0.35, 0.60, _contact_phase(start_t))
				result.view_tip = moving_tip + (held_tip - contact_tip) * (1.0 - smoothstep(0.0, 0.045, maxf(0.0,h)))
				var trace := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.55, result.view_tip + Vector3.UP * 0.55, 1)
				var clipped := body.get_world_3d().direct_space_state.intersect_ray(trace)
				if not clipped.is_empty():
					result.view_tip = clipped.position - Vector3.UP * 0.55
	return result
