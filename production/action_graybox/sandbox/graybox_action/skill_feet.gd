extends RefCounted
## Fixed-step skill foot contacts. Read the resolved root; never own motion.
## A shoe is a world sole plus a local rolling pivot, just like locomotion.

const Pose = preload("skill_pose.gd")
const HEEL := Vector3(0.0, 0.0, 0.13)
const BALL := Vector3(0.0, 0.0, -0.036)
const TOE := Vector3(0.0, 0.0, -0.143)
const MAX_REACH := 0.747

var feet: Array[Dictionary] = []
var support := -1
var airborne := false
var orbit_distance := 0.0
var previous_id := ""
var previous_leg := ""
var phase := 0.0
var swing_from := Vector3.ZERO
var swing_index := -1
var finished_swing := false
var planted_on_entry := false
var release_count := 0
var events: Array[String] = []
var posed_hips: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var posed_available := false


func reset(root: Vector3, facing: Vector3, prior_frames: Array = []) -> void:
	var f := _heading(facing)
	feet.clear()
	for i in range(2):
		var point := _station(root, f, i)
		var shoe := {"sole":point,"forward":f,"pivot":"ball","pivot_local":BALL,
			"pitch":0.0,"anchor":point + Basis.looking_at(f, Vector3.UP) * BALL,"planted":true,
			"phase":"Stance","pivot_jump_m":0.0}
		if prior_frames.size() == 2 and prior_frames[i].has("pivot_local"):
			shoe.merge(prior_frames[i], true)
		feet.append(shoe)
	support = 0 if feet[0].planted else (1 if feet[1].planted else -1)
	airborne = false
	orbit_distance = 0.0
	previous_id = ""
	previous_leg = ""
	swing_index = -1
	finished_swing = false
	planted_on_entry = false
	phase = 0.0
	release_count = 0
	posed_available = false
	events.clear()


func _station(root: Vector3, facing: Vector3, index: int) -> Vector3:
	var s := -1.0 if index == 0 else 1.0
	return root + facing.cross(Vector3.UP) * (s * 0.16) + facing * (s * 0.060)


func _heading(v: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized() if v.length_squared() > 0.00001 else Vector3.FORWARD


func _basis(f: Dictionary) -> Basis:
	var forward: Vector3 = f.forward
	return Basis.looking_at(forward, Vector3.UP).rotated(forward.cross(Vector3.UP), f.pitch)


func _pitch(i: int, value: float) -> void:
	var f := feet[i]
	f.pitch = value
	if f.planted:
		f.sole = f.anchor - _basis(f) * Vector3(f.pivot_local)


func _release(i: int, why: String) -> void:
	if feet[i].planted:
		events.append("%d:Release:%s:%s" % [i, feet[i].pivot, why])
	feet[i].planted = false
	feet[i].phase = "Swing" if not airborne else "Air"


func _land(i: int, sole: Vector3, heading: Vector3, why: String, heel := false) -> void:
	var value := HEEL if heel else BALL
	if feet[i].planted:
		_release(i, why)
	var f := feet[i]
	f.forward = heading
	f.pitch = 0.0
	f.sole = _within_reach(i, sole, _basis(f))
	f.pivot = "heel" if heel else "ball"
	f.pivot_local = value
	f.anchor = f.sole + _basis(f) * value
	f.planted = true
	f.phase = "Loading" if heel else "Stance"
	if swing_index == i:
		# Reach recovery can take over a foot before its scheduled swing
		# ends. Invalidate the swing on the same tick as the new anchor.
		swing_index = -1
		finished_swing = true
	events.append("%d:Plant:%s:%s" % [i, f.pivot, why])


func _restore_support(root: Vector3, heading: Vector3, motion: Vector3) -> void:
	if support >= 0:
		return
	if feet[0].planted or feet[1].planted:
		support = 0 if feet[0].planted else 1
		return
	var reserve := motion.limit_length(0.092) * 2.2
	var shoe_basis := Basis.looking_at(heading, Vector3.UP)
	var toe_offset := shoe_basis * Vector3(0.0, 0.105, 0.055)
	var best := INF
	var landing := Vector3.ZERO
	for i in range(2):
		var previous_sole: Vector3 = feet[i].sole
		var floor_sole := Vector3(previous_sole.x, root.y, previous_sole.z)
		var future_hip := posed_hips[i] + reserve
		var ankle := floor_sole + toe_offset
		var horizontal := Vector3(ankle.x - future_hip.x, 0.0, ankle.z - future_hip.z)
		var dy := ankle.y - future_hip.y
		var horizon := sqrt(maxf(MAX_REACH * MAX_REACH - dy * dy, 0.0)) * 0.80
		var prospective := Vector3(future_hip.x, ankle.y, future_hip.z) + horizontal.limit_length(horizon) - toe_offset
		prospective = _within_reach(i, prospective, shoe_basis)
		var cost := prospective.distance_to(previous_sole) + (0.05 if i != swing_index else 0.0)
		if cost < best:
			best = cost
			support = i
			landing = prospective
	_land(support, landing, heading, "SupportRecovery")


func _within_reach(i: int, desired: Vector3, basis: Basis) -> Vector3:
	if not posed_available:
		return desired
	var offset := basis * Vector3(0.0, 0.105, 0.055)
	var hip := posed_hips[i]
	var ankle := desired + offset
	var horizontal := Vector3(ankle.x - hip.x, 0.0, ankle.z - hip.z)
	var dy := ankle.y - hip.y
	var limit := sqrt(maxf(MAX_REACH * MAX_REACH - dy * dy, 0.0))
	var reached := Vector3(hip.x, ankle.y, hip.z) + horizontal.limit_length(limit)
	return reached - offset


func _pivot(i: int, key: String, local: Vector3) -> void:
	var f := feet[i]
	if not f.planted or key == f.pivot:
		return
	# Current pitch remains fixed; shoe transform on both sides is identical.
	var before: Vector3 = f.sole
	events.append("%d:Unload:%s" % [i, f.pivot])
	f.pivot = key
	f.pivot_local = local
	f.anchor = before + _basis(f) * local
	f.sole = f.anchor - _basis(f) * local
	f.pivot_jump_m = before.distance_to(f.sole)
	events.append("%d:Takeover:%s" % [i, key])


func _begin_swing(i: int, name: String) -> void:
	swing_from = feet[i].sole
	swing_index = i
	_release(i, name)


func _swing(root: Vector3, heading: Vector3, leg: String, u: float, actual_delta: Vector3) -> void:
	if swing_index < 0:
		return
	var i := swing_index
	if feet[i].planted:
		swing_index = -1
		finished_swing = true
		return
	var side := -1.0 if i == 0 else 1.0
	var right := heading.cross(Vector3.UP)
	var goal := _station(root, heading, i)
	var step_dir := _heading(actual_delta) if actual_delta.length_squared() > 0.000001 else heading
	match leg:
		"LungeStep": goal += heading * 0.29
		"CrossStep": goal += right * (-side * 0.16) + step_dir * 0.14
		"SideStep": goal += right * side * 0.12
		"BackStep": goal -= heading * 0.20
		"OrbitLeanDash": goal += heading * 0.22 - right * (0.08 * side)
		"PushOff": goal += heading * 0.14
		"Settle": goal += step_dir * 0.03
	var f := feet[i]
	var weight := smoothstep(0.0, 1.0, u)
	var incoming: Vector3 = f.forward
	var turn := incoming.signed_angle_to(heading, Vector3.UP)
	f.forward = incoming.rotated(Vector3.UP, clampf(turn, -0.17, 0.17))
	f.pitch = deg_to_rad(8.0) * _lift(u)
	goal = _within_reach(i, goal, _basis(f))
	f.sole = swing_from.lerp(goal, weight) + Vector3.UP * (sin(u * PI) * (0.109 if leg in ["LungeStep","OrbitLeanDash"] else 0.082))
	f.phase = "Swing"
	if u >= 1.0:
		_land(i, f.sole, heading, leg, true)
		support = i
		swing_index = -1
		finished_swing = true


func _lift(u: float) -> float:
	return sin(u * PI * 2.0)


func _report() -> Dictionary:
	var drift := 0.0
	var pivot_jump := 0.0
	for f in feet:
		if f.planted:
			var actual: Vector3 = f.sole + _basis(f) * Vector3(f.pivot_local)
			drift = maxf(drift, actual.distance_to(f.anchor))
		pivot_jump = maxf(pivot_jump, float(f.get("pivot_jump_m", 0.0)))
	return {"feet_frames":feet.duplicate(true),"support":support,"events":events.duplicate(),
		"contact_drift_m":drift,"pivot_jump_m":pivot_jump,"reach_release_count":release_count,
		"airborne":airborne,"stride_phase":fposmod(orbit_distance / 0.42, 1.0)}


func step(root: Vector3, heading: Vector3, pose: Dictionary, actual_delta: Vector3) -> Dictionary:
	var fwd := _heading(heading)
	if feet.size() != 2:
		reset(root, fwd)
	events.clear()
	for shoe in feet:
		shoe.pivot_jump_m = 0.0
	var leg := str(pose.get("legs", "Settle"))
	var id := str(pose.get("segment_id", leg))
	var was_airborne := airborne
	var was_finished := finished_swing
	var u := clampf(float(pose.get("phase", 0.0)), 0.0, 1.0)
	var h := maxf(0.0, float(pose.get("height_m", 0.0)))
	airborne = not bool(pose.get("grounded", h <= 0.0001))
	if h > 0.0001:
		airborne = true
	if id != previous_id or previous_leg != leg or u + 0.03 < phase:
		swing_index = -1
		finished_swing = false
		planted_on_entry = false
		if leg != "OrbitLeanDash" or previous_leg != leg:
			orbit_distance = 0.0
	previous_id = id
	previous_leg = leg
	phase = u
	if not airborne:
		var shaped_pose := pose.duplicate()
		var step_dist := Vector2(actual_delta.x, actual_delta.z).length()
		shaped_pose.stride_phase = fposmod((orbit_distance + step_dist) / 0.42, 1.0) if leg == "OrbitLeanDash" else 0.0
		var shape := Pose.frame(root, fwd, actual_delta * 60.0, shaped_pose)
		var pelvis: Vector3 = shape.center
		var across: Vector3 = Basis(shape.hip).x
		for i in range(2):
			posed_hips[i] = pelvis + across * (-0.135 if i == 0 else 0.135)
		posed_available = true
	else:
		posed_available = false
	if airborne:
		support = -1
		swing_index = -1
		for i in range(2):
			_release(i, "Takeoff")
			var s := -1.0 if i == 0 else 1.0
			var tuck := smoothstep(0.03, 0.33, u) if leg == "Takeoff" else (1.0 - smoothstep(0.25, 1.0, u) if leg in ["Settle","LandAbsorb"] else 0.8)
			var f := feet[i]
			f.sole = _station(root, fwd, i) + Vector3.UP * (h + tuck * (0.15 + 0.064 * s)) - fwd * (0.047 + tuck * (0.12 + 0.05 * s))
			f.forward = fwd
			f.pitch = deg_to_rad(-5.0 - 14.0 * tuck)
		return _report()
	if was_airborne:
		for i in range(2):
			var under: Vector3 = feet[i].sole
			under.y = root.y
			var goal := root + (under - root).limit_length(0.30)
			_land(i, goal, fwd, "Landing", true)
		support = clampi(int(pose.get("support", 0)), 0, 1)
		planted_on_entry = true
	# Release an overreached footprint before solving. The root has already
	# moved; this only updates contacts, never compensates locomotion.
	for i in range(2):
		var shoe := feet[i]
		if not shoe.planted:
			continue
		var ankle := Vector3(shoe.sole) + _basis(shoe) * Vector3(0.0, 0.105, 0.055)
		if ankle.distance_to(posed_hips[i]) > MAX_REACH:
			_release(i, "Reach")
			release_count += 1
			if support == i:
				support = -1
	_restore_support(root, fwd, actual_delta)
	if leg == "OrbitLeanDash":
		var distance := Vector2(actual_delta.x, actual_delta.z).length()
		var old_cycle := floori(orbit_distance / 0.42)
		orbit_distance += distance
		var cycle := floori(orbit_distance / 0.42)
		if distance > 0.00001 and (swing_index < 0 or cycle != old_cycle):
			if cycle != old_cycle and swing_index >= 0:
				_swing(root, fwd, leg, 1.0, actual_delta)
			_begin_swing(1 - support, leg)
		if distance > 0.00001:
			var orbit_u := fposmod(orbit_distance / 0.42, 1.0)
			if orbit_u >= 0.65:
				_pivot(support, "toe", TOE)
				_pitch(support, -deg_to_rad(13.0) * smoothstep(0.65, 1.0, orbit_u))
			_swing(root, fwd, leg, orbit_u, actual_delta)
	elif leg in ["LungeStep","PushOff","CrossStep","SideStep","BackStep","Settle"]:
		if not finished_swing and not planted_on_entry and u >= 0.10:
			if swing_index < 0:
				_begin_swing(1 - support, leg)
			if leg in ["PushOff","LungeStep"] and u >= 0.34 and support >= 0:
				_pivot(support, "toe", TOE)
				_pitch(support, -deg_to_rad(16.0) * smoothstep(0.34, 0.70, u))
			_swing(root, fwd, leg, clampf((u - 0.10) / 0.66, 0.0, 1.0), actual_delta)
		if not was_finished and finished_swing and leg in ["PushOff","LungeStep"] and feet[1 - support].pivot == "toe":
			_release(1 - support, "DriveTransfer")
	elif leg in ["Takeoff","PoleVaultPlant"] and u >= 0.19:
		_pivot(support, "toe", TOE)
		_pitch(support, -deg_to_rad(16.0) * smoothstep(0.19, 0.42, u))
	else:
		for i in range(2):
			if feet[i].planted:
				_pitch(i, move_toward(float(feet[i].pitch), 0.0, 0.08))
				if absf(feet[i].pitch) < 0.001:
					_pivot(i, "ball", BALL)
			elif swing_index < 0:
				_land(i, _station(root, fwd, i), fwd, "SettleGround")
	# Toe roll and contact handoff are allowed to consume reach. Recheck
	# after the roll: the renderer never silently slides a fixed footprint.
	for i in range(2):
		var shoe := feet[i]
		if shoe.planted:
			var ankle := Vector3(shoe.sole) + _basis(shoe) * Vector3(0.0, 0.105, 0.055)
			if ankle.distance_to(posed_hips[i]) > MAX_REACH:
				_release(i, "RollReach")
				release_count += 1
				if support == i:
					support = -1
	_restore_support(root, fwd, actual_delta)
	# A released trailing shoe collects continuously instead of hanging at
	# its old world point until a new authored step starts.
	for i in range(2):
		var shoe := feet[i]
		if not shoe.planted and i != swing_index:
			var gather := _within_reach(i, _station(root, fwd, i), Basis.looking_at(fwd, Vector3.UP))
			var old: Vector3 = shoe.sole
			shoe.sole = old.move_toward(gather, 0.067)
			shoe.pitch = move_toward(float(shoe.pitch), 0.0, 0.078)
			if Vector3(shoe.sole).distance_to(gather) < 0.013:
				_land(i, gather, fwd, "Collect")
	return _report()
