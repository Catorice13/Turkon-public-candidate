extends RefCounted
## Planar contact intent. Neither the segments nor their IK are dependencies.
const Locomotion = preload("locomotion.gd")
var locomotor := Locomotion.new()
var gait_variant := "legacy"
var feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var planted: Array[bool] = [true, true]
var reason: String = "init"
var phase: float = 1.0
var from: Vector3
var step_index: int = 0
var events: Array[String] = []
var airborne := false
var gait_phase := 0.0
var run_blend := 0.0
var walk_blend := 0.0
var start_load := 0.0
var intent_age := 0.0
var stride_m := 0.0
var cadence_hz := 0.0
var gait_flight := false
const WALK_DUTY := 0.56
const RUN_DUTY := 0.40
var duty_factor := WALK_DUTY
var contact_phase: Array[String] = ["Rest", "Rest"]
var swing_origin: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var swing_start: Array[float] = [WALK_DUTY, WALK_DUTY]
var gait_owned := false
var gait_active := false
var start_foot := -1
var start_origin := Vector3.ZERO
var travel := Vector3.FORWARD
var stance_heading := Vector3.FORWARD
var backpedal := false

func reset(pos: Vector3, direction: Vector3) -> void:
	var right := direction.cross(Vector3.UP)
	feet.assign([pos - right * 0.16 - direction * 0.07, pos + right * 0.16 + direction * 0.07])
	planted.assign([true, true])
	phase = 1.0
	reason = "reset"
	airborne = false
	gait_phase = 0.0
	duty_factor = WALK_DUTY
	run_blend = 0.0
	walk_blend = 0.0
	start_load = 0.0
	intent_age = 0.0
	gait_flight = false
	gait_owned = false
	gait_active = false
	start_foot = -1
	travel = direction
	stance_heading = direction
	backpedal = false
	events.clear()
	locomotor.reset(feet, direction)

func update(pos: Vector3, direction: Vector3, motion: Vector3, cfg: Dictionary, attack_phase: String, dt: float, intent: Vector3,
		blocked := false, suppressed := false, attack_t := -1.0, attack_facing := Vector3.FORWARD) -> void:
	events.clear()
	var locomotion := attack_phase in ["Idle", "Walk", "Run"]
	if gait_variant != "legacy" and cfg.foot_policy != "NONE":
		if locomotion and not airborne:
			# Let the attack's reach-safe contact transfer finish if the
			# current anchor cannot carry the incoming locomotion rig.
			if not locomotor.owned:
				var lateral := direction.cross(Vector3.UP)
				var rest: Array[Vector3] = [pos - lateral * 0.16, pos + lateral * 0.16]
				var wide := false
				for i in range(2):
					if planted[i] and _planar_gap(feet[i] - direction * 0.055, pos + lateral * (float(i) * 0.27 - 0.135)).length() > float(cfg.leg) * 0.39:
						wide = true
				if suppressed or wide:
					locomotor.suspend(-1.0, direction, dt)
					_attack_feet(rest, motion, float(cfg.leg) * cfg.foot_reach_L, cfg, "Recovery", dt)
					events.append("gait_resume_wait_reach" if wide else "gait_resume_wait_authority")
					return
			locomotor.variant = gait_variant
			locomotor.update(pos, direction, motion * dt, intent, cfg, dt, blocked, suppressed, feet, planted)
			for i in range(2):
				var frame: Dictionary = locomotor.frames[i]
				feet[i] = frame.footprint if frame.planted else frame.sole
				planted[i] = frame.planted
			events.assign(locomotor.events)
			reason = events[-1] if not events.is_empty() else locomotor.state
			travel = locomotor.travel
			phase = 1.0
			gait_owned = false
			return
		if locomotor.owned:
			var right_side := direction.cross(Vector3.UP)
			var neutral_feet: Array[Vector3] = [pos - right_side * 0.16, pos + right_side * 0.16]
			var limit: float = cfg.leg * cfg.foot_reach_L
			if not planted[0] and not planted[1]:
				var contact := 0 if feet[0].y <= feet[1].y else 1
				feet[contact] = neutral_feet[contact] + _planar_gap(feet[contact], neutral_feet[contact]).limit_length(limit * 0.58)
				_plant(contact, "attack_support")
			if not planted[0] or not planted[1]:
				step_index = 1 if planted[0] else 0
				from = feet[step_index]
				phase = 0.0
		locomotor.suspend(attack_t, attack_facing, dt)
		events.append_array(locomotor.events)
	var moving := intent.length_squared() > 0.01 and motion.dot(intent) > 0.06
	intent_age = intent_age + dt if moving and locomotion else 0.0
	var speed := motion.length()
	var moving_heading := motion.normalized() if speed > 0.1 else intent
	if moving_heading.length_squared() > 0.1:
		# A turn must rotate the stance lanes, rather than lerping through a
		# zero-length heading on a 180-degree reversal.
		var turn := travel.signed_angle_to(moving_heading, Vector3.UP)
		travel = travel.rotated(Vector3.UP, clampf(turn, -dt * 13.0, dt * 13.0))
	if locomotion and moving:
		# Feet travel on the movement vector, but their stance can face
		# forward on a retreat. Hysteresis avoids switching the foot lanes
		# from side to side when a diagonal hovers near the threshold.
		var facing_dot := travel.dot(direction)
		backpedal = facing_dot < (-0.48 if backpedal else -0.74)
		var stance_axis := -travel if backpedal else travel
		var from_aim := direction.signed_angle_to(stance_axis, Vector3.UP)
		var desired := direction.rotated(Vector3.UP, clampf(from_aim, -0.93, 0.93))
		var stance_turn := stance_heading.signed_angle_to(desired, Vector3.UP)
		stance_heading = stance_heading.rotated(Vector3.UP, clampf(stance_turn, -dt * 12.0, dt * 12.0))
	var start_target := 1.0 if moving and locomotion and intent_age < 0.12 else 0.0
	start_load = move_toward(start_load, start_target, dt * (29.0 if start_target > start_load else 14.0))
	var walk_target := smoothstep(0.10, 0.18, intent_age) if locomotion else 0.0
	walk_blend = move_toward(walk_blend, walk_target, dt * 11.0)
	var run_target := smoothstep(float(cfg.walk), float(cfg.run) - 0.07, speed) if locomotion and (attack_phase == "Run" or run_blend > 0.0) and moving else 0.0
	run_blend = move_toward(run_blend, run_target, dt * 6.0)
	stride_m = lerpf(cfg.stride, minf(float(cfg.stride) * 1.60, float(cfg.leg) * 2.10), run_blend)
	cadence_hz = speed / stride_m if locomotion and speed > 0.08 else 0.0
	var previous_duty := duty_factor
	duty_factor = lerpf(WALK_DUTY, RUN_DUTY, run_blend)
	if cfg.foot_policy == "NONE":
		planted.assign([false, false])
		reason = "no_grounded_feet"
		_clear_gait()
		return
	var right := direction.cross(Vector3.UP)
	if attack_phase == "Dodge":
		if not airborne:
			for i in range(2):
				if planted[i]:
					events.append("release_%d_dodge" % i)
		airborne = true
		phase = 1.0
		planted.assign([false, false])
		feet.assign([pos - right * 0.17 - direction * 0.13 + Vector3.UP * 0.11, pos + right * 0.17 + direction * 0.14 + Vector3.UP * 0.19])
		reason = "dodge_airborne"
		_clear_gait()
		return
	if airborne:
		airborne = false
		planted.assign([true, true])
		feet.assign([pos - right * 0.17 - direction * 0.12, pos + right * 0.17 + direction * 0.13])
		reason = "dodge_land"
		events.append("land_0_dodge")
		events.append("land_1_dodge")
		return
	var neutral: Array[Vector3] = [pos - right * 0.16, pos + right * 0.16]
	var reach: float = cfg.leg * cfg.foot_reach_L
	if locomotion:
		_locomote(pos, neutral, motion, cfg, dt, moving, previous_duty)
		return
	if gait_owned:
		_leave_gait(neutral, reach)
	_attack_feet(neutral, motion, reach, cfg, attack_phase, dt)

func _attack_feet(neutral: Array[Vector3], motion: Vector3, reach: float, cfg: Dictionary, attack_phase: String, dt: float) -> void:
	var speed := motion.length()
	var swing_time: float = cfg.step_time
	if attack_phase == "Active" or speed > float(cfg.walk):
		swing_time *= 0.72
	if phase < 1.0:
		var support := 1 - step_index
		var support_out_of_reach := _planar_gap(feet[support], neutral[support]).length() >= reach
		phase = minf(phase + dt / swing_time, 1.0)
		var future := neutral[step_index] + (motion * swing_time * 0.75).limit_length(reach * 0.84)
		var swing_offset := _planar_gap(from.lerp(future, smoothstep(0.0, 1.0, phase)), neutral[step_index])
		if not support_out_of_reach and phase < 1.0:
			# Only the free foot follows this reachable corridor. A planted anchor never slides.
			feet[step_index] = neutral[step_index] + swing_offset.limit_length(reach) + Vector3.UP * (sin(phase * PI) * 0.13)
			return
		if support_out_of_reach and phase < 1.0:
			# A truncated swing is a valid transfer only if the new support has
			# room to carry the body. Locking the nearly unchanged old point here
			# makes both feet trade the same unreachable anchors every tick.
			feet[step_index] = neutral[step_index] + swing_offset.limit_length(reach * 0.58)
		else:
			feet[step_index] = future
		planted[step_index] = true
		phase = 1.0
		reason = "reach_transfer" if support_out_of_reach else "land"
		events.append("land_%d_%s" % [step_index, reason])
	var left_dist := _planar_gap(feet[0], neutral[0]).length()
	var right_dist := _planar_gap(feet[1], neutral[1]).length()
	var farthest := maxf(left_dist, right_dist)
	var trigger := minf(reach, float(cfg.stride) * (0.18 if speed > 3.1 else 0.20))
	# Keep the Active plant except when actual body motion will exhaust its reach.
	# Starting a step before the anchor is invalid gives the free foot time to lift.
	var next_offset := motion * dt
	var reach_soon := maxf(_planar_gap(feet[0], neutral[0] + next_offset).length(),
		_planar_gap(feet[1], neutral[1] + next_offset).length()) >= reach
	var step_distance := reach if attack_phase == "Active" else trigger
	if farthest < step_distance and not reach_soon:
		return
	step_index = 0 if left_dist > right_dist else 1
	from = feet[step_index]
	planted[step_index] = false
	phase = 0.0
	reason = "reach_limit" if farthest >= reach else ("reach_soon" if reach_soon else ("settle" if speed < 0.1 else "stride"))
	events.append("release_%d_%s" % [step_index, reason])

func _locomote(pos: Vector3, rest: Array[Vector3], motion: Vector3, cfg: Dictionary, dt: float, moving: bool, previous_duty: float) -> void:
	var reach := float(cfg.leg) * lerpf(0.45, 0.48, run_blend)
	var lane_right := stance_heading.cross(Vector3.UP)
	var half_width := lerpf(0.131, 0.094, run_blend)
	var lanes: Array[Vector3] = [pos - lane_right * half_width, pos + lane_right * half_width]
	var advancing := moving or motion.length() > 0.12
	if not gait_owned:
		gait_owned = true
		if phase < 1.0 and not planted[step_index]:
			_enter_cycle(step_index)
	if not gait_active:
		var left_gap := _planar_gap(feet[0], lanes[0] if advancing else rest[0]).length()
		var right_gap := _planar_gap(feet[1], lanes[1] if advancing else rest[1]).length()
		var danger := maxf(left_gap, right_gap)
		# Returning control after an attack can start with one foot already
		# far behind. Do not keep it as the start-load support.
		var fast_entry := advancing and motion.length() > 1.1 and danger + motion.length() * dt >= reach
		if intent_age >= 0.112 or (advancing and danger >= reach) or fast_entry:
			var rear := 0 if left_gap > right_gap else 1
			var next := start_foot if start_foot >= 0 and not fast_entry else rear
			if start_foot >= 0 and next != start_foot:
				# Complete the interrupted micro-lift before transferring load.
				feet[start_foot] = lanes[start_foot] + _planar_gap(feet[start_foot], lanes[start_foot]).limit_length(reach * 0.65)
				_plant(start_foot, "start_transfer")
			_enter_cycle(next)
		else:
			_start_step(rest, reach, moving)
			return
	var velocity_dir := motion.normalized() if motion.length_squared() > 0.04 else travel
	var last_cycle := gait_phase
	gait_phase = fposmod(gait_phase + dt * maxf(cadence_hz, 1.15 if advancing else 3.6), 1.0)
	# The root covers stride * duty in stance. Place slightly ahead of mid
	# stance, so the foot can sweep under the hips and finish behind them.
	var lead := minf(stride_m * duty_factor * 0.48, reach * 0.87)
	lead *= smoothstep(0.10, 2.1, motion.length()) if advancing else 0.0
	for i in range(2):
		var previous := fposmod(last_cycle + 0.5 * i, 1.0)
		var sample := fposmod(gait_phase + 0.5 * i, 1.0)
		var landing := lanes[i] + velocity_dir * lead if advancing else rest[i]
		var gap := _planar_gap(feet[i], lanes[i])
		if sample < previous and not planted[i]:
			feet[i] = landing
			_plant(i, "gait_strike")
			contact_phase[i] = "FootStrikeLock"
			continue
		var next_due := sample < duty_factor and sample + cadence_hz * dt >= duty_factor
		var early := gap.length() >= reach or (not next_due and _planar_gap(feet[i], lanes[i] + motion * dt).length() > reach * 1.04)
		var released := false
		if planted[i]:
			contact_phase[i] = "StanceBackSweep"
			var settle := not advancing and planted[1 - i] and _planar_gap(feet[i], rest[i]).length() > 0.13
			if (advancing and (sample >= duty_factor or early)) or settle:
				_release(i, "push_off" if advancing and sample >= duty_factor else ("gait_settle" if settle else "gait_reach"))
				swing_origin[i] = feet[i]
				# If duty changes across this tick, start from the real release,
				# not the new fraction of a swing that hasn't happened yet.
				swing_start[i] = minf(sample, maxf(previous_duty, duty_factor)) if not early and advancing else sample
				released = true
		if not planted[i]:
			contact_phase[i] = "PushOffRelease" if released else "Swing"
			var u := clampf((sample - swing_start[i]) / maxf(0.08, 1.0 - swing_start[i]), 0.0, 1.0)
			# Keep travel of free feet separate from fixed world anchors.
			# Swing uses a lower arc; extension comes from the stride, not from
			# lifting the knee towards the chest.
			var swing := swing_origin[i].lerp(landing, smoothstep(0.0, 0.94, u))
			var offset := _planar_gap(swing, lanes[i])
			var fore := offset.dot(velocity_dir)
			# After toe-off the rear foot folds towards the pelvis. No reach
			# extension onto the old anchor just as the other leg takes load.
			offset += velocity_dir * (maxf(fore, -reach * 0.72) - fore)
			var lift := lerpf(0.088, 0.148, run_blend) * sin(PI * u) + 0.028 * (1.0 - u)
			feet[i] = lanes[i] + offset.limit_length(reach) + Vector3.UP * lift
	gait_flight = not planted[0] and not planted[1]
	if not advancing and planted[0] and planted[1]:
		gait_active = false
		contact_phase.assign(["Rest", "Rest"])

func _start_step(neutral: Array[Vector3], reach: float, moving: bool) -> void:
	if start_foot < 0 and moving:
		start_foot = 0 if (feet[0] - feet[1]).dot(travel) >= 0.0 else 1
		start_origin = feet[start_foot]
		_release(start_foot, "start_load")
		contact_phase[start_foot] = "StartLoad"
	if start_foot < 0:
		return
	var offset := _planar_gap(start_origin, neutral[start_foot])
	feet[start_foot] = neutral[start_foot] + offset.limit_length(reach) + Vector3.UP * 0.039 * start_load
	if not moving and start_load <= 0.0:
		_plant(start_foot, "start_settle")
		contact_phase[start_foot] = "Rest"
		start_foot = -1

func _enter_cycle(index: int) -> void:
	gait_active = true
	start_foot = -1
	gait_phase = fposmod(duty_factor - 0.5 * index, 1.0)
	swing_start[index] = duty_factor
	swing_origin[index] = feet[index]
	_release(index, "gait_start")

func _leave_gait(neutral: Array[Vector3], reach: float) -> void:
	if not planted[0] and not planted[1]:
		var index := 0 if feet[0].y <= feet[1].y else 1
		feet[index] = neutral[index] + _planar_gap(feet[index], neutral[index]).limit_length(reach * 0.58)
		_plant(index, "attack_support")
	if not planted[0] or not planted[1]:
		step_index = 1 if planted[0] else 0
		from = feet[step_index]
		phase = 0.0
	else:
		phase = 1.0
	_clear_gait()

func _clear_gait() -> void:
	gait_owned = false
	gait_active = false
	gait_flight = false
	start_foot = -1
	contact_phase.assign(["Rest", "Rest"])

func _plant(index: int, why: String) -> void:
	planted[index] = true
	reason = why
	events.append("land_%d_%s" % [index, why])

func _release(index: int, why: String) -> void:
	if not planted[index]:
		return
	planted[index] = false
	reason = why
	events.append("release_%d_%s" % [index, why])

func gait_snapshot() -> Dictionary:
	if gait_variant != "legacy":
		return locomotor.snapshot()
	var state := "Idle"
	if run_blend >= 0.96:
		state = "Run"
	elif run_blend > 0.01:
		state = "Transition"
	elif walk_blend > 0.05:
		state = "Walk"
	elif start_load > 0.0:
		state = "Start"
	return {"state":state, "phase":gait_phase, "stride_m":stride_m, "cadence_hz":cadence_hz,
		"walk_run_blend":run_blend, "walk_blend":walk_blend, "start_load":start_load,
		"flight":gait_flight, "start_foot":start_foot, "intent_s":intent_age,
		"duty_factor":duty_factor, "contact_phase":contact_phase.duplicate(), "cycle_active":gait_active,
		"stance_heading":stance_heading, "backpedal":backpedal}

func _planar_gap(contact: Vector3, center: Vector3) -> Vector3:
	var gap := contact - center
	gap.y = 0.0
	return gap
