extends RefCounted
## Distance clock and shoe contact targets. No dependency on the model, IK,
## camera, or CharacterBody; none of them can write back into this planner.
const HEEL := Vector3(0, 0, 0.163)
const BALL := Vector3(0, 0, -0.093)
const TOE := Vector3(0, 0, -0.169)
var variant := "candidate"
var allow_run := false
var state := "Idle"
var total := 0.0
var delta := 0.0
var distance := 0.0
var stride := 1.04
var duty := 0.56
var travel := Vector3.FORWARD
var heading := Vector3.FORWARD
var chest_yaw := 0.0
var head_yaw := 0.0
var frames: Array[Dictionary] = []
var events: Array[String] = []
var owned := false
var lead := 1
var swing := -1
var support := -1
var next_strike := 0.0
var swing_from := Vector3.ZERO
var swing_heading := Vector3.FORWARD
var swing_pitch := 0.0
var swing_at := 0.0
var hold := 0.0
var continuous_hold := 0.0
var gap := 9.0
var stop_age := 0.0
var settle_foot := -1
var settle_from := Vector3.ZERO
var settle_to := Vector3.ZERO
var settle_pitch := 0.0
var settle_age := 0.0
var stop_bias := 0.0
var pose := 0.0
var pose_v := 0.0
var load := 0.0
var load_v := 0.0
var run_on := false
var run_age := 0.0
var run_blend := 0.0
var cadence := 0.0
var settle_visible := 0.0
var settle_visible_v := 0.0
var resume_t := -1.0
var resume_age := 1.0
var resume_facing := Vector3.FORWARD
var flight := false

func reset(positions: Array[Vector3], facing: Vector3) -> void:
	state = "Idle"
	total = 0.0
	delta = 0.0
	distance = 0.0
	travel = facing
	heading = facing
	chest_yaw = 0.0
	head_yaw = 0.0
	frames.assign([_flat(positions[0], facing, true), _flat(positions[1], facing, true)])
	owned = true
	lead = 1
	swing = -1
	support = -1
	hold = 0.0
	continuous_hold = 0.0
	gap = 9.0
	stop_age = 0.0
	settle_foot = -1
	stop_bias = 0.0
	pose = 0.0
	pose_v = 0.0
	load = 0.0
	load_v = 0.0
	run_on = false
	run_age = 0.0
	run_blend = 0.0
	cadence = 0.0
	settle_visible = 0.0
	settle_visible_v = 0.0
	resume_t = -1.0
	resume_age = 1.0
	resume_facing = facing
	flight = false
	events.clear()

func suspend(attack_t: float, attack_facing: Vector3, dt: float) -> void:
	events.clear()
	if owned:
		events.append("gait_suspend")
	owned = false
	state = "Suspended"
	delta = 0.0
	distance = 0.0
	cadence = 0.0
	flight = false
	if attack_t >= 0.0:
		resume_t = attack_t
		resume_age = 0.0
		resume_facing = attack_facing
	else:
		resume_age += dt

func update(root: Vector3, aim: Vector3, root_step: Vector3, intent: Vector3, cfg: Dictionary, dt: float,
		blocked: bool, suppressed: bool, positions: Array[Vector3], contacts: Array[bool]) -> void:
	events.clear()
	delta = 0.0
	distance = 0.0
	var planar := Vector3(root_step.x, 0.0, root_step.z)
	var speed := planar.length() / dt
	var wants := intent.length_squared() > 0.01
	var moving := wants and speed > 0.055 and not suppressed
	var resumed := not owned
	if resumed:
		# Adopt the contact the attack adapter actually ended on. Keep the
		# distance clock and identity; no accumulated attack displacement.
		owned = true
		frames.assign([_flat(positions[0], aim, contacts[0]), _flat(positions[1], aim, contacts[1])])
		support = 0 if contacts[0] else (1 if contacts[1] else -1)
		var free := 1 - support if support >= 0 and not contacts[1 - support] else -1
		swing = -1
		if support < 0:
			support = 0 if positions[0].y <= positions[1].y else 1
			_land(support, _ground(positions[support], root.y), aim, false, "resume_support")
			free = 1 - support
		state = "Walk" if moving else "Stopping"
		hold = 0.14 if moving else 0.0
		continuous_hold = hold
		settle_foot = -1
		stop_age = 0.0
		if free >= 0:
			_begin_swing(free, total + 0.20, "resume_free")
		events.append("gait_resume")
	if not resumed:
		resume_age += dt
	for frame in frames:
		frame.pivot_jump_m = 0.0
		frame.phase = "Stance" if frame.planted else "Swing"

	if moving:
		hold = hold + dt if gap < 0.09 else dt
		continuous_hold += dt
		gap = 0.0
	else:
		continuous_hold = 0.0
		gap += dt
		if gap > 0.09:
			hold = 0.0
	var previous_travel := travel
	if speed > 0.075 and not suppressed:
		var toward := planar.normalized()
		var turn := travel.signed_angle_to(toward, Vector3.UP)
		travel = travel.rotated(Vector3.UP, clampf(turn, -12.0 * dt, 12.0 * dt))
	var direction := planar.normalized() if speed > 0.075 and not suppressed else travel
	var alignment := aim.dot(direction)
	# With both shoes resting, mouse movement can turn the shoulders/head
	# within their limits, not swivel the hips around fixed feet.
	var body_target := heading
	if moving:
		var step_facing := -direction if alignment < -0.70 else direction
		body_target = aim.rotated(Vector3.UP, clampf(aim.signed_angle_to(step_facing, Vector3.UP), -0.96, 0.96))
	heading = heading.rotated(Vector3.UP, clampf(heading.signed_angle_to(body_target, Vector3.UP), -5.6 * dt, 5.6 * dt))
	var aim_yaw := heading.signed_angle_to(aim, Vector3.UP)
	chest_yaw = move_toward(chest_yaw, clampf(aim_yaw, -0.42, 0.42), 3.8 * dt)
	head_yaw = move_toward(head_yaw, clampf(wrapf(aim_yaw - chest_yaw, -PI, PI), -0.55, 0.55), 4.8 * dt)
	var span := float(cfg.leg)
	var base_stride := minf(float(cfg.stride), span * 1.30)
	var run_stride := minf(base_stride * 1.58, span * 2.08)
	# Stage one deliberately keeps this branch disabled.
	if allow_run:
		run_age += dt
		if run_on and (not moving or blocked or (speed < 3.03 and run_age > 0.16)):
			run_on = false
			run_age = 0.0
			events.append("gait_run_exit")
		elif not run_on and moving and not blocked and hold >= 0.16 and speed >= 3.17 and run_age >= 0.16:
			run_on = true
			run_age = 0.0
			events.append("gait_run_enter")
	run_blend = move_toward(run_blend, float(run_on), 4.8 * dt)
	stride = lerpf(base_stride, run_stride, run_blend)
	# Direction and approach change pose/footprint, never the root speed.
	duty = lerpf(0.56, 0.40, run_blend)
	var should_cycle := moving and (continuous_hold >= 0.112 or state in ["Walk", "Run", "Stopping"])
	var stopped := not moving or (blocked and speed <= 0.10)
	if state in ["Walk", "Run"] and stopped:
		_begin_stop()
	if should_cycle and not stopped:
		var resume := state == "Stopping"
		if state in ["Idle", "StartLean", "Stopping"]:
			_prepare_cycle(root, direction, span, resume)
		state = "Run" if run_on else ("Run" if flight else "Walk")
	elif state in ["Idle", "StartLean"]:
		state = "StartLean" if moving or load > 0.002 else "Idle"
	if not suppressed and not (blocked and speed <= 0.10) and state in ["Walk", "Run", "Stopping"]:
		distance = planar.length() if speed > 0.003 else 0.0
		delta = distance / stride
		total += delta
	cadence = delta / dt
	if state in ["Walk", "Run"]:
		_cycle(root, direction, previous_travel, cfg, dt, blocked, moving, alignment)
	elif state == "Stopping":
		_settle(root, direction, speed, span, dt)

	var start_target := 0.64 if state == "StartLean" and (moving or gap < 0.07) else 0.0
	var spring := _critical(load, load_v, start_target, 24.0 if start_target > load else 18.0, dt)
	load = spring.x
	load_v = spring.y
	var pose_target := smoothstep(0.12, 2.25, speed) if state in ["Walk", "Run"] else 0.0
	spring = _critical(pose, pose_v, pose_target, 13.0, dt)
	pose = spring.x
	pose_v = spring.y
	var stop_target := 0.0
	if state == "Idle" and stop_bias > 0.0:
		stop_age += dt
	if state in ["Stopping", "Idle"] and stop_bias > 0.0:
		stop_target = stop_bias * (1.0 - smoothstep(0.07, 0.84, stop_age / _duration()))
	spring = _critical(settle_visible, settle_visible_v, stop_target, 15.0, dt)
	settle_visible = spring.x
	settle_visible_v = spring.y
	flight = not frames[0].planted and not frames[1].planted
	if flight and state == "Walk":
		# Exit to Walk only once an existing flight has finished.
		state = "Run"

func _prepare_cycle(root: Vector3, direction: Vector3, leg: float, resume: bool) -> void:
	var free := settle_foot if settle_foot >= 0 and not frames[settle_foot].planted else swing
	settle_foot = -1
	stop_bias = 0.0
	if free < 0 or frames[free].planted:
		# Advance with the lead leg on a fresh start; on re-press respect a
		# support that is already carrying weight.
		free = 1 - support if resume and support >= 0 else (0 if frames[0].sole.dot(direction) > frames[1].sole.dot(direction) else 1)
	if not frames[1 - free].planted:
		_land(1 - free, _ground(frames[1 - free].sole, root.y), heading, false, "resume_support")
	support = 1 - free
	var reserve := _flat_dist(root, frames[support].sole)
	var horizon := clampf((leg * 0.36 - reserve) / stride, 0.075, 0.18)
	_begin_swing(free, total + horizon, "restart" if resume else "first_step")

func _cycle(root: Vector3, direction: Vector3, previous: Vector3, cfg: Dictionary, dt: float, blocked: bool, moving: bool, alignment: float) -> void:
	var leg := float(cfg.leg)
	if swing < 0:
		tick_overlap(root, cfg)
		if swing < 0:
			return
	var turn := absf(previous.signed_angle_to(direction, Vector3.UP))
	var in_run := run_on and state == "Run" and run_blend > 0.68 and not blocked and moving and turn < 0.65
	var stance_u := 1.0
	if support >= 0 and frames[support].planted:
		var remaining := maxf(0.0, (next_strike - total) * stride)
		var footprint: Vector3 = frames[support].footprint
		var lag := (root - footprint).dot(direction)
		var scheduled := clampf(1.0 - (next_strike - total) / maxf(0.20, duty), 0.0, 1.0)
		if in_run:
			scheduled = clampf((total - float(frames[support].get("strike_total", total))) / duty, 0.0, 1.0)
		# Keep the push-off small when standing still or pivoting.
		stance_u = minf(scheduled, 0.69) if turn > 0.80 else scheduled
		_roll(support, stance_u, direction, in_run)
		var body_lane := root + heading.cross(Vector3.UP) * 0.135 * _side(support)
		var locked_ankle := _ankle(support)
		var local := _ground(locked_ankle - body_lane, 0.0)
		var rear := -local.dot(direction)
		var side_squared := maxf(0.0, local.length_squared() - rear * rear)
		var projected := sqrt(maxf(0.0, pow(leg * 0.418, 2.0) - side_squared)) - rear
		var can_release := in_run and (next_strike - total <= 0.5 - duty + 0.00001 or (projected <= distance * 0.52 and rear > 0.10))
		if not in_run:
			if projected < remaining and (rear > 0.04 or lag > leg * 0.34 or turn > 0.65):
				var old_due := next_strike
				next_strike = minf(old_due, total + maxf(0.0, projected - distance) / stride)
				if old_due - next_strike > 0.02:
					events.append("gait_reach_transfer")
		if can_release:
			_release(support, "run_toe_off")
			support = -1
	var until := maxf(0.0, (next_strike - total) * stride)
	var t := clampf((total - swing_at) / maxf(0.025, next_strike - swing_at), 0.0, 1.0)
	var free := swing
	var half_width := lerpf(0.12, 0.10, run_blend)
	# Side/back steps keep distinct lanes relative to the movement axis, not
	# the mouse. When retreating, body and shoe heading can still face aim.
	var lateral := direction.cross(Vector3.UP)
	var bodily_right := heading.cross(Vector3.UP)
	if lateral.dot(bodily_right) < 0.0:
		lateral = -lateral
	var lead_m := minf(stride * duty * 0.51, leg * lerpf(0.345, 0.385, run_blend))
	lead_m *= smoothstep(0.14, 1.55, distance / dt)
	var aim_side := 0.60 if absf(alignment) < 0.30 else 1.0
	var goal := root + direction * (until + lead_m) + lateral * half_width * _side(free) * aim_side
	goal.y = root.y
	var future_lane := root + direction * until + heading.cross(Vector3.UP) * (_side(free) * 0.135)
	var proposed_ankle_offset := heading * -0.055
	var intended_travel := goal + proposed_ankle_offset - future_lane
	intended_travel.y = 0.0
	var budget := leg * lerpf(0.37, 0.435, run_blend)
	goal = _ground(future_lane + intended_travel.limit_length(budget) - proposed_ankle_offset, root.y)
	var u := smoothstep(0.0, 1.0, t)
	var point := swing_from.lerp(goal, u)
	var radial := _ground(point - root, 0.0).limit_length(leg * 0.48)
	point = root + radial + Vector3.UP * (lerpf(swing_from.y - root.y, 0.026, u) + lerpf(0.085, 0.145, run_blend) * sin(t * PI))
	var shoe_dir := swing_heading.rotated(Vector3.UP, swing_heading.signed_angle_to(heading, Vector3.UP) * u)
	var strike_pitch := deg_to_rad(8.0) if alignment > -0.3 else 0.0
	_free(free, point, shoe_dir, lerpf(swing_pitch, strike_pitch, u))
	if total + 0.000002 >= next_strike:
		var old_support := support
		# Flat reference is at floor; rolling around its heel makes the sole
		# center rise by the same amount as the approach height.
		_land(free, goal, shoe_dir, strike_pitch > 0.0, "strike")
		support = free
		lead = free
		var other := 1 - free
		if old_support == other and frames[other].planted and not in_run:
			# Walk transfers load before toe-off. The outgoing shoe can
			# finish its roll in a short overlap, with both world anchors.
			frames[other].overlap_end = total + maxf(0.02, duty - 0.5)
			frames[other].overlap_start = total
			var lane := root + heading.cross(Vector3.UP) * 0.135 * _side(other)
			if _flat_dist(_ankle(other), lane) + distance >= leg * 0.427:
				_release(other, "walk_reach_toe_off")
		swing = -1
		next_strike = total + 0.50
	else:
		var other := 1 - free
		if other != support and frames[other].planted:
			# A catch or turn may still have two grounded shoes.
			_roll(other, stance_u * 0.85, direction)

func tick_overlap(root: Vector3, cfg: Dictionary) -> void:
	if swing >= 0 or state not in ["Walk", "Run"]:
		return
	var other := 1 - support
	if frames[other].planted:
		var switch_direction := travel
		var current: Vector3 = frames[support].sole
		var other_sole: Vector3 = frames[other].sole
		if (other_sole - current).dot(switch_direction) > 0.13:
			# During a reversal the prior lead can become the trailing leg
			# before it unloads. Both are already grounded: load the leg
			# on the new side, leaving the old anchor unchanged until release.
			var previous := support
			support = other
			other = previous
			events.append("gait_reverse_transfer")
		var end := float(frames[other].get("overlap_end", total))
		var begin := float(frames[other].get("overlap_start", total))
		var tail := clampf((total - begin) / maxf(0.01, end - begin), 0.0, 1.0)
		_roll(other, lerpf(0.82, 1.0, tail), travel)
		var lane := root + heading.cross(Vector3.UP) * 0.135 * _side(other)
		if total < end and _flat_dist(_ankle(other), lane) + distance < float(cfg.leg) * 0.427:
			return
	_begin_swing(other, maxf(total + 0.07, next_strike), "walk_toe_off")

func _begin_stop() -> void:
	state = "Stopping"
	stop_age = 0.0
	stop_bias = maxf(0.35, pose)
	settle_foot = -1
	events.append("gait_stopping")

func _settle(root: Vector3, direction: Vector3, speed: float, leg: float, dt: float) -> void:
	stop_age += dt
	if settle_foot < 0 and stop_age <= dt * 1.5:
		if swing >= 0 and not frames[swing].planted:
			settle_foot = swing
		elif not frames[0].planted or not frames[1].planted:
			settle_foot = 0 if not frames[0].planted else 1
		if settle_foot >= 0:
			settle_age = 0.0
			settle_from = frames[settle_foot].sole
			settle_pitch = frames[settle_foot].pitch
			var side := heading.cross(Vector3.UP)
			var braking := minf(speed * speed / 44.0, leg * 0.29)
			settle_to = root + side * 0.137 * _side(settle_foot) + direction * (braking + 0.035)
			settle_to.y = root.y
	if settle_foot >= 0:
		var f := settle_foot
		settle_age += dt
		var catch_step := false
		if support >= 0 and frames[support].planted:
			var stance_lane := root + heading.cross(Vector3.UP) * 0.135 * _side(support)
			catch_step = _flat_dist(_ankle(support), stance_lane + direction * distance) > leg * 0.411
		var t := clampf(settle_age / (0.102 if support < 0 else 0.19), 0.0, 1.0)
		var e := smoothstep(0.0, 1.0, t)
		var point := settle_from.lerp(settle_to, e) + Vector3.UP * (0.040 * sin(t * PI))
		if catch_step:
			# Brake still belongs to the root. Catch early with the free foot
			# near its current position, then unload the spent support.
			var lane := root + heading.cross(Vector3.UP) * 0.137 * _side(f)
			settle_to = lane + _ground(frames[f].sole - lane, 0.0).limit_length(leg * 0.27)
			settle_to.y = root.y
			events.append("gait_stop_reach_transfer")
			t = 1.0
		_free(f, point, frames[f].forward, lerpf(settle_pitch, 0.0, e))
		if t >= 1.0:
			_land(f, settle_to, frames[f].forward, false, "stop_land")
			if catch_step:
				_release(1 - f, "stop_reach")
			if not frames[1 - f].planted:
				support = f
				# Finish the other foot without advancing the distance clock
				# on its behalf or queuing a further step.
				settle_foot = 1 - f
				settle_age = 0.0
				settle_from = frames[settle_foot].sole
				settle_pitch = frames[settle_foot].pitch
				settle_to = root + heading.cross(Vector3.UP) * 0.137 * _side(settle_foot)
			else:
				support = f if support < 0 else support
				settle_foot = -1
				swing = -1
	# Once the first foot has settled, the prior support may be too far
	# behind to flatten its heel. Unload it before bringing it closer.
	if settle_foot < 0 and frames[0].planted and frames[1].planted and speed < 0.18:
		for i in range(2):
			var lane := root + heading.cross(Vector3.UP) * 0.135 * _side(i)
			if _flat_dist(frames[i].sole, lane) > leg * 0.32:
				support = 1 - i
				settle_foot = i
				settle_age = 0.0
				settle_from = frames[i].sole
				settle_pitch = frames[i].pitch
				settle_to = lane - direction * 0.063
				_release(i, "stop_rebalance")
				break
	for i in range(2):
		if frames[i].planted:
			var lane := root + heading.cross(Vector3.UP) * 0.135 * _side(i)
			if frames[i].pivot != "toe" or _flat_dist(frames[i].anchor - _sole_basis(frames[i].forward, 0.0) * TOE, lane) < leg * 0.30:
				_set_pitch(i, move_toward(float(frames[i].pitch), 0.0, 2.0 * dt))
	# The physical settle has one shared end condition. The long option
	# keeps only the visual envelope alive after this point.
	if settle_foot < 0 and speed < 0.075 and stop_age >= 0.32:
		state = "Idle"
		events.append("gait_idle")

func _duration() -> float:
	return 1.42 if variant == "long" else 0.32

func _begin_swing(i: int, due: float, why: String) -> void:
	swing = i
	next_strike = due
	swing_at = total
	swing_from = frames[i].sole
	swing_heading = frames[i].forward
	swing_pitch = frames[i].pitch
	_release(i, why)

func _release(i: int, why: String) -> void:
	if not frames[i].planted:
		return
	events.append("gait_unload_%d_%s" % [i, frames[i].pivot])
	events.append("release_%d_%s" % [i, why])
	frames[i].planted = false
	frames[i].phase = "PushOffRelease"

func _land(i: int, point: Vector3, shoe_dir: Vector3, heel_first: bool, why: String) -> void:
	var f := _flat(point, shoe_dir, true)
	if heel_first:
		f.pivot = "heel"
		f.pivot_local = HEEL
		f.anchor = point + _sole_basis(shoe_dir, 0.0) * HEEL
		f.pivots.heel = f.anchor
	frames[i] = f
	f.strike_total = total
	if heel_first:
		_set_pitch(i, deg_to_rad(8.0))
	frames[i].phase = "Contact"
	events.append("gait_takeover_%d_%s" % [i, f.pivot])
	events.append("land_%d_%s" % [i, why])

func _roll(i: int, u: float, direction: Vector3, running := false) -> void:
	var f := frames[i]
	var toe_at := 0.64 if running else 0.74
	if f.pivot == "heel" and u >= 0.25:
		_pivot(i, "ball", BALL)
	if f.pivot == "ball" and u >= toe_at and direction.dot(f.forward) > 0.28:
		_pivot(i, "toe", TOE)
	if f.pivot == "heel":
		_set_pitch(i, deg_to_rad(8.0) * (1.0 - smoothstep(0.0, 0.25, u)))
	elif f.pivot == "toe":
		var amount := smoothstep(toe_at, 0.98, u)
		_set_pitch(i, -deg_to_rad(15.0 if running else 11.0) * amount)
	f.phase = "ToeOff" if f.pivot == "toe" else ("Loading" if f.pivot == "heel" else "Stance")

func _pivot(i: int, name: String, local: Vector3) -> void:
	# Both marked points lie in the sole plane. The roll reaches flat at
	# the handoff; evaluate one shoe transform on both sides of the event.
	_set_pitch(i, 0.0)
	var f := frames[i]
	var before: Vector3 = f.sole
	events.append("gait_unload_%d_%s" % [i, f.pivot])
	f.pivot = name
	f.pivot_local = local
	f.anchor = before + _sole_basis(f.forward, 0.0) * local
	f.pivots[name] = f.anchor
	_set_pitch(i, 0.0)
	f.pivot_jump_m = _flat_dist(before, f.sole)
	events.append("gait_takeover_%d_%s" % [i, name])

func _set_pitch(i: int, pitch: float) -> void:
	var f := frames[i]
	f.pitch = pitch
	f.sole = f.anchor - _sole_basis(f.forward, pitch) * f.pivot_local

func _ankle(i: int) -> Vector3:
	var f := frames[i]
	return f.sole + _sole_basis(f.forward, f.pitch) * Vector3(0.0, 0.105, 0.055)

func _free(i: int, point: Vector3, shoe_dir: Vector3, pitch: float) -> void:
	var f := frames[i]
	f.sole = point
	f.forward = shoe_dir
	f.pitch = pitch
	f.phase = "Swing" if f.phase != "PushOffRelease" else f.phase

func snapshot() -> Dictionary:
	var settling := state in ["Stopping", "Idle"] and stop_bias > 0.0
	var tail := clampf(stop_age / _duration(), 0.0, 1.0)
	var extra := sin(PI * tail) * 0.25 * settle_visible if settling and variant == "long" else 0.0
	return {"candidate":true, "variant":variant, "state":state, "phase":fposmod(total, 1.0), "phase_total":total,
		"phase_delta":delta, "effective_displacement_m":distance, "stride_m":stride, "duty_factor":duty, "cadence_hz":cadence,
		"run_available":run_on, "walk_run_blend":run_blend, "walk_blend":pose, "pose_weight":pose,
		"start_load":load, "start_foot":-1, "flight":flight, "stance_heading":heading, "body_heading":heading,
		"chest_aim_yaw":chest_yaw, "head_aim_yaw":head_yaw,
		"cycle_active":state in ["Walk", "Run"], "feet_frames":frames.duplicate(true), "support_foot":support,
		"settle_weight":settle_visible, "settle_load":extra, "stop_age_s":stop_age, "stop_duration_s":_duration(),
		"attack_resume_weight":1.0 - smoothstep(0.0, 0.18, resume_age) if resume_t >= 0.0 else 0.0,
		"attack_resume_t":resume_t, "attack_resume_facing":resume_facing}

func _flat(point: Vector3, fwd: Vector3, is_planted: bool) -> Dictionary:
	return {"sole":point, "footprint":point, "forward":fwd, "pitch":0.0, "pivot_local":BALL,
		"pivot":"ball", "anchor":point + _sole_basis(fwd, 0.0) * BALL, "planted":is_planted,
		"pivots":{"heel":point + _sole_basis(fwd, 0.0) * HEEL, "ball":point + _sole_basis(fwd, 0.0) * BALL,
			"toe":point + _sole_basis(fwd, 0.0) * TOE}, "phase":"Stance", "pivot_jump_m":0.0}

func _sole_basis(fwd: Vector3, pitch: float) -> Basis:
	return Basis.looking_at(fwd, Vector3.UP).rotated(fwd.cross(Vector3.UP), pitch)

func _side(i: int) -> float:
	return -1.0 if i == 0 else 1.0

func _ground(v: Vector3, y: float) -> Vector3:
	return Vector3(v.x, y, v.z)

func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _critical(x: float, v: float, target: float, omega: float, dt: float) -> Vector2:
	var offset := x - target
	var slope := v + omega * offset
	var decay := exp(-omega * dt)
	var next := target + (offset + slope * dt) * decay
	if (next - target) * offset < 0.0:
		return Vector2(target, 0.0)
	return Vector2(next, (v - omega * slope * dt) * decay)
