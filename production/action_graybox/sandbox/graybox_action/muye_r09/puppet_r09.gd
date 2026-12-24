extends "../puppet.gd"
## Display adapter. The original puppet still solves the pose, shoe/weapon
## channels and contact phase. This skin only reads those results.

const FLIP := Basis(Vector3.UP, PI) # R09 glTF faces +Z; puppet faces -Z.
const SIDES := [".L", ".R"]
const SOLES := ["Heel", "Ball", "Toe"]
const MODEL := "res://sandbox/graybox_action/muye_r09/muye_r09.glb"
const DATA := "res://sandbox/graybox_action/muye_r09/asset.json"
const ArmRecovery = preload("arm_recovery.gd")

var model: Node3D
var skeleton: Skeleton3D
var mesh: MeshInstance3D
var skin_enabled := true
var samples: Dictionary = {}
var _bones := {}
var _rest := {}
var _metadata := {}
var _skin_material: Material
var _solver_segments := {}
var _inverse_space := Transform3D.IDENTITY
var _arm_recovery := ArmRecovery.new()
var _buffer_arms := true
var _last_arms: Array = []
var _last_arm_root := Vector3.ZERO
var _last_arm_tick := -1
var _hit_arm_pose: Array = []


func _ready() -> void:
	super._ready()
	_buffer_arms = "--r09-arms=legacy" not in OS.get_cmdline_user_args()
	var document := GLTFDocument.new()
	var gltf := GLTFState.new()
	if document.append_from_file(MODEL, gltf) != OK:
		push_error("Cannot read the sandbox's R09 GLB.")
		return
	model = document.generate_scene(gltf)
	add_child(model)
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if skeletons.size() != 1 or meshes.size() != 1:
		push_error("R09 preview expected one skin and one skeleton.")
		return
	skeleton = skeletons[0]
	mesh = meshes[0]
	var paint := ShaderMaterial.new()
	paint.shader = preload("preview_paint.gdshader")
	_skin_material = paint
	_metadata = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	for i in range(skeleton.get_bone_count()):
		var bone := skeleton.get_bone_name(i)
		_bones[bone] = i
		_rest[bone] = skeleton.global_transform * skeleton.get_bone_global_rest(i)
	present({"pos": global_position, "facing": Vector3.FORWARD, "whitebox":true}, 0.0)


func toggle_skin() -> void:
	skin_enabled = not skin_enabled


func clear_pose() -> void:
	super.clear_pose()
	_arm_recovery.reset()
	_last_arms.clear()
	_hit_arm_pose.clear()
	_last_arm_tick = -1


func _segment(part: StringName, a: Vector3, b: Vector3, forward: Vector3, overlap := 0.0) -> void:
	_solver_segments[part] = PackedVector3Array([a, b])
	super._segment(part, a, b, forward, overlap)


func present(s: Dictionary, delta: float) -> void:
	super.present(s, delta)
	if skeleton == null:
		return
	model.visible = skin_enabled
	for part: MeshInstance3D in _parts.values():
		part.visible = not skin_enabled
	if not skin_enabled:
		return
	mesh.material_override = _silhouette_material if bool(s.get("silhouette", false)) else _skin_material
	_inverse_space = skeleton.global_transform.affine_inverse()
	var hip_part: Node3D = _parts[&"hip_blocks"]
	var hip_delta := hip_part.global_basis * FLIP
	var chest_delta: Basis = _parts[&"chest"].global_basis * FLIP
	var head_delta: Basis = _parts[&"head"].global_basis * FLIP
	var origin := hip_part.global_position + Vector3.UP * (_point("pelvis").y - HIP_HEIGHT)
	var feet := _feet(s)
	# R09 legs are shorter than the whitebox's. Fit only mesh pelvis height
	# over the solved contact; no actor/root or foot-anchor writeback.
	var drop := 0.0
	for i in range(2):
		var side: String = SIDES[i]
		if not feet[i].planted:
			continue
		var offset: Vector3 = origin + hip_delta * (_point("thigh" + side) - _point("pelvis")) - feet[i].ankle
		var reach: float = _length("thigh", "shin", side) + _length("shin", "foot", side) - 0.016
		var high := sqrt(maxf(reach * reach - Vector2(offset.x, offset.z).length_squared(), 0.0))
		drop = maxf(drop, offset.y - high)
	drop = clampf(drop, 0.0, 0.135)
	origin.y -= drop
	_set_world("pelvis", origin, hip_delta)
	_turn("spine_01", hip_delta.slerp(chest_delta, 0.32))
	_turn("spine_02", hip_delta.slerp(chest_delta, 0.65))
	_turn("chest", chest_delta)
	_turn("neck", chest_delta.slerp(head_delta, 0.63))
	_turn("head", head_delta)
	var foot_rows := []
	var arm_rows := []
	var arm_commands: Array = []
	var display := bool(s.get("r09_display", not s.has("tick")))
	var root: Vector3 = s.get("pos", Vector3.ZERO)
	var tick := int(s.get("tick", 0))
	if _buffer_arms:
		var gait := _arm_gait(s)
		if display:
			var source := []
			if float(s.get("t", -1.0)) >= 0.0 and int(s.get("attack_id", -1)) != _arm_recovery.action:
				source = _visible_arm_source(chest_delta, root, gait)
			arm_commands = _arm_recovery.sample(s, _authored_arms(s, chest_delta, gait), gait, source)
			var contact := bool(s.get("view_contact", false))
			if not contact:
				_hit_arm_pose = []
			if _arm_recovery.phase == "Attack" or (_arm_recovery.phase == "Hold" and _arm_recovery.elapsed == 0.0):
				if contact and not _hit_arm_pose.is_empty():
					arm_commands = _hit_arm_pose
				elif source.is_empty():
					var tag := str(s.get("recipe", {}).get("pose_tag", ""))
					var two_hands := tag in ["charge_slash", "charge_slam"]
					arm_commands = _limit_attack_wrists(arm_commands, chest_delta, root, tick, two_hands)
					if contact:
						_hit_arm_pose = arm_commands
		else:
			arm_commands = _arm_recovery.last_commands(gait)
	for i in range(2):
		var side: String = SIDES[i]
		foot_rows.append(_leg(i, side, hip_delta, feet[i]))
		arm_rows.append(_arm(i, side, chest_delta, arm_commands[i] if arm_commands.size() == 2 else {}))
	if display:
		_last_arms = arm_rows
		_last_arm_root = root
		_last_arm_tick = tick
		if _buffer_arms:
			_arm_recovery.capture_finish(arm_commands)
	_secondary(hip_delta, chest_delta, head_delta)
	samples = {"bone_count":_bones.size(), "skin_hip_drop_m":drop, "skin_hip":origin,
		"weapon_guide":weapon_anchor(), "feet":foot_rows, "arms":arm_rows,
		"arm_phase":_arm_recovery.phase if _buffer_arms else "Legacy",
		"arm_progress":_arm_recovery.progress, "arm_elapsed_s":_arm_recovery.elapsed}


func _feet(s: Dictionary) -> Array:
	var result := []
	var gait: Dictionary = s.get("gait", {})
	var skill: Dictionary = s.get("skill_pose", {})
	var active := float(s.get("t", -1.0)) >= 0.0 or str(s.get("phase", "")) == "Dodge"
	var frames: Array = skill.get("feet_frames", []) if not skill.is_empty() else gait.get("feet_frames", [])
	var use_frames: bool = frames.size() == 2 and (not skill.is_empty() or (
		not active and gait.get("candidate", false) and gait.get("state") != "Suspended"))
	var planted: Array = s.get("planted", [true, true])
	for i in range(2):
		var side: String = SIDES[i]
		var f: Dictionary = frames[i] if use_frames else {}
		var shoe: Basis = _parts[_limb(&"boot", i)].global_basis
		var d := shoe * FLIP
		var fixed := bool(f.get("planted", planted[i] if i < planted.size() else true))
		var ball := _socket("Sole_Ball" + side)
		var centre := ball - Vector3(0, 0, 0.093)
		var ankle := visual_feet[i] + d * (_point("foot" + side) - centre)
		if fixed:
			# Match height at the lowest R09 sole marker. Its shorter heel/toe
			# spacing cannot share the proxy's XZ footprint point for point.
			var lowest := INF
			for marker: String in SOLES:
				lowest = minf(lowest, (d * (_socket("Sole_" + marker + side) - _point("foot" + side))).y)
			var target_contact: Vector3 = f.get("anchor", visual_contacts[i])
			ankle.y = target_contact.y - lowest
		elif use_frames and skill.is_empty() and f.has("strike_total") and float(gait.walk_run_blend) > 0.0:
			var swing := _running_foot(s, f, side, d, ankle)
			d = swing.delta
			ankle = swing.ankle
		result.append({"ankle":ankle,"delta":d,"planted":fixed,
			"pivot":f.get("pivot", "ball"),"anchor":f.get("anchor", visual_contacts[i])})
	return result


func _running_foot(s: Dictionary, f: Dictionary, side: String, shoe: Basis, ankle: Vector3) -> Dictionary:
	var gait: Dictionary = s.gait
	# The outgoing shoe is free during flight, before the planner starts
	# its next swing. Use that shoe's last strike, not a new animation clock.
	var age := _stride_distance(gait) - float(f.strike_total)
	var run := float(gait.walk_run_blend) * float(gait.pose_weight)
	var lift := smoothstep(0.33, 0.63, age) * (1.0 - smoothstep(0.70, 1.015, age))
	var tuck := smoothstep(0.35, 0.54, age) * (1.0 - smoothstep(0.60, 0.85, age))
	var weight := run * (1.0 - smoothstep(0.0, 0.10, float(gait.stop_age_s)) if gait.state == "Stopping" else 1.0)
	var travel: Vector3 = s.travel
	var forward := smoothstep(0.0, 0.85, travel.dot(f.forward))
	var pitch := -deg_to_rad(21.0) * tuck * weight * forward
	var d := shoe.rotated(Vector3(f.forward).cross(Vector3.UP), pitch)
	var foot := _point("foot" + side)
	var low := INF
	for marker: String in SOLES:
		low = minf(low, (d * (_socket("Sole_" + marker + side) - foot)).y)
	# Roll off the toe, fold the heel toward the hip, then lead with
	# the knee. Fade into the original landing without moving a stance shoe.
	var root: Vector3 = s.pos
	var lag := (root - ankle).dot(travel)
	ankle += travel * (maxf(0.0, lag - 0.285) * tuck * weight)
	var floor_y := root.y + 0.255 * lift + 0.075 * tuck - low
	ankle.y = lerpf(ankle.y, maxf(ankle.y, floor_y), weight)
	return {"ankle":ankle, "delta":d}


func _stride_distance(gait: Dictionary) -> float:
	# Render interpolation updates the cyclic fraction, not the physics total.
	var total := float(gait.phase_total)
	return total + wrapf(float(gait.phase) - total, -0.5, 0.5)


func _leg(i: int, side: String, hip_delta: Basis, foot: Dictionary) -> Dictionary:
	var thigh := "thigh" + side
	var shin := "shin" + side
	var boot := "foot" + side
	var hip := _world(thigh).origin
	var l1 := _length("thigh", "shin", side)
	var l2 := _length("shin", "foot", side)
	var proxy: PackedVector3Array = _solver_segments[_limb(&"thigh", i)]
	var proxy_shin: PackedVector3Array = _solver_segments[_limb(&"calf", i)]
	var pole := _bend(proxy[0], proxy[1], proxy_shin[1], hip_delta.z)
	var goal: Vector3 = foot.ankle
	var ankle := hip + (goal - hip).limit_length(l1 + l2 - 0.003)
	var knee := _elbow_or_knee(hip, ankle, l1, l2, pole)
	var leg_delta := hip_delta.slerp(foot.delta, 0.45)
	var foot_delta: Basis = foot.delta
	_aim(thigh, shin, hip, knee, leg_delta)
	_aim(shin, boot, knee, ankle, leg_delta)
	_set_world(boot, ankle, foot_delta)
	var markers := {}
	var min_y := INF
	for marker: String in SOLES:
		var at := ankle + foot_delta * (_socket("Sole_" + marker + side) - _point(boot))
		markers[marker.to_lower()] = at
		min_y = minf(min_y, at.y)
	return {"planted":foot.planted,"pivot":foot.pivot,"anchor":foot.anchor,"native_ankle":ankle,
		"reach_residual_m":goal.distance_to(ankle),"markers":markers,
		"ground_error_m":min_y - Vector3(foot.anchor).y if foot.planted else 0.0}


func _arm_gait(s: Dictionary) -> Array:
	var gait: Dictionary = s.get("gait", {})
	var phase := float(gait.get("phase", 0.0)) * TAU
	var move: Vector3 = s.get("move", Vector3.ZERO)
	var moving := float(gait.get("pose_weight", 0.0)) * smoothstep(0.04, 1.15, move.length())
	var speed := smoothstep(0.05, 2.60, move.length())
	var twist := smoothstep(0.05, 0.40, absf(float(gait.get("chest_aim_yaw", 0.0))))
	twist = maxf(twist, smoothstep(0.0, 0.23, float(gait.get("start_load", 0.0))))
	var run := float(gait.get("walk_run_blend", 0.0)) * moving
	var frames: Array = gait.get("feet_frames", [])
	var swing := sin(phase)
	if frames.size() == 2 and gait.get("state") != "Suspended":
		# Hands oppose the actual foot lead, including after a restart or
		# a shortened step. The free-running cycle need not start on the left.
		var lead: Vector3 = frames[1].sole - frames[0].sole
		swing = clampf(lead.dot(gait.body_heading) / lerpf(0.46, 0.62, run), -1.0, 1.0)
		if run > 0.0 and frames[0].has("strike_total") and frames[1].has("strike_total"):
			var newest := 1 if frames[1].strike_total > frames[0].strike_total else 0
			var since := _stride_distance(gait) - float(frames[newest].strike_total)
			var direction := clampf(Vector3(s.travel).dot(gait.body_heading) * 1.25, -1.0, 1.0)
			var wave := (1.0 if newest == 1 else -1.0) * cos(TAU * since) * direction
			swing = lerpf(swing, wave, run)
	var commands := []
	for i in range(2):
		var side := 1.0 if i == 0 else -1.0 # Native R09 axis, before FLIP.
		var pump := side * swing * moving
		var rest_width := absf(_point("hand" + SIDES[i]).x - _point("upper_arm" + SIDES[i]).x)
		var width := rest_width + 0.015 + 0.027 * speed + 0.034 * twist
		var walk_wrist := Vector3(side * width, -0.360 + 0.021 * twist + 0.018 * pump * pump, 0.075 + 0.080 * pump)
		var run_wrist := Vector3(side * (0.211 + 0.022 * twist - 0.036 * pump),
			-0.182 + 0.065 * pump, 0.100 + 0.155 * pump)
		# Rotate both IK inputs about chest-local Z: tuck the elbow without
		# shortening the fore-aft stroke or changing elbow flexion.
		var tuck := Basis(Vector3.BACK, -side * deg_to_rad(5.5) * run)
		var pole := Vector3(side * lerpf(-0.23, -0.12 - 0.17 * pump, run), -0.36, -1.0)
		commands.append({"wrist":tuck * walk_wrist.lerp(run_wrist, run),
			"pole":tuck * pole.normalized(),
			"lift":Vector3(side * 0.25, -0.97, 0.28 * pump).normalized(),
			"hand":Basis.IDENTITY, "lead":lerpf(0.018, 0.052, run)})
	return commands


func _authored_arms(s: Dictionary, chest: Basis, relaxed: Array) -> Array:
	var result := []
	var recipe: Dictionary = s.get("recipe", {})
	var tag := str(recipe.get("pose_tag", ""))
	var t := float(s.get("t", -1.0))
	var inverse := chest.transposed()
	for i in range(2):
		var upper: PackedVector3Array = _solver_segments[_limb(&"upper_arm", i)]
		var fore: PackedVector3Array = _solver_segments[_limb(&"forearm", i)]
		var wrist := inverse * (fore[1] - upper[0])
		var dir := (inverse * (upper[1] - upper[0])).normalized()
		var pole := inverse * _bend(upper[0], upper[1], fore[1], -chest.z)
		var hand: Basis = _parts[_limb(&"hand", i)].global_basis
		var cmd := {"wrist":wrist,"lift":dir,"pole":pole,"hand":inverse * hand * FLIP,"lead":0.11}
		if i == 1 and recipe.get("module") == "LineThrust":
			# A pole taken from a nearly straight proxy elbow can flip across
			# the wrist axis as the torso turns through a thrust.
			cmd.pole = Vector3(-0.54, -0.98, -0.26).normalized()
		if i == 0 and tag != "charge_slash" and tag != "charge_slam":
			# One-handed blows only need a counterweight. Quiet the far hand
			# without keeping it at exactly the same point through the stroke.
			var balance := 0.30
			wrist = relaxed[i].wrist.lerp(wrist, balance)
			cmd.wrist = wrist
			cmd.lift = Vector3(relaxed[i].lift).lerp(dir, balance).normalized()
			cmd.pole = Vector3(relaxed[i].pole).lerp(pole, balance).normalized()
			cmd.lead = 0.048
		if i == 1 and tag == "double_thrust" and recipe.has("strike_windows"):
			# Two clear extensions, but the second is primed from a partial
			# draw-back instead of hauling the wrist from the hip again.
			var windows: Array = recipe.strike_windows
			var first: Array = windows[0]
			var second: Array = windows.back()
			var carry := smoothstep(float(first[1]), float(first[2]), t)
			var aft := 1.0 - smoothstep(float(second[1]), float(second[1]) + 0.065, t)
			cmd.wrist.z = lerpf(wrist.z, maxf(wrist.z, 0.12), carry * aft)
		result.append(cmd)
	return result


func _visible_arm_source(chest: Basis, root: Vector3, relaxed: Array) -> Array:
	if _last_arms.is_empty():
		return relaxed
	var carry := []
	var inverse := chest.transposed()
	for i in range(2):
		var side: String = SIDES[i]
		var last: Dictionary = _last_arms[i]
		var clavicle := "clavicle" + side
		var upper := "upper_arm" + side
		var torso_delta := chest * (last.basis as Basis).transposed()
		var lift: Vector3 = inverse * (last.elbow - last.shoulder).normalized()
		var a := _world(clavicle).origin
		var aim := _clavicle_dir(clavicle, upper, chest, chest * lift, float(last.lead))
		var shoulder := a + aim * _point(clavicle).distance_to(_point(upper))
		var wrist := Vector3(last.wrist) + root - _last_arm_root
		var pole := inverse * _bend(last.shoulder, last.elbow, last.wrist, -chest.z)
		var hand: Basis = inverse * torso_delta * last.hand_delta
		carry.append({"wrist":inverse * (wrist - shoulder), "lift":lift,
			"pole":pole, "hand":hand, "lead":last.lead})
	return carry


func _clavicle_dir(clavicle: String, upper: String, chest: Basis, lift: Vector3, weight: float) -> Vector3:
	return (chest * _point(clavicle).direction_to(_point(upper))).lerp(lift, weight).normalized()


func _limit_attack_wrists(commands: Array, chest: Basis, root: Vector3, tick: int, two_hands: bool) -> Array:
	if _last_arms.is_empty() or _last_arm_tick < 0:
		return commands
	var dt := float(maxi(0, tick - _last_arm_tick)) / Engine.physics_ticks_per_second
	var result := []
	for i in range(2):
		var cmd: Dictionary = commands[i].duplicate()
		var side: String = SIDES[i]
		var clavicle := "clavicle" + side
		var upper := "upper_arm" + side
		var aim := _clavicle_dir(clavicle, upper, chest, chest * Vector3(cmd.lift), float(cmd.lead))
		var shoulder := _world(clavicle).origin + aim * _point(clavicle).distance_to(_point(upper))
		var previous := Vector3(_last_arms[i].wrist) + root - _last_arm_root
		var local: Vector3 = cmd.wrist
		var outward := 1.0 if i == 0 else -1.0
		if two_hands:
			# The two guides can cross the chest. Carry them with the turning
			# shoulders so a world-space speed cap cannot drag them through it.
			var last: Dictionary = _last_arms[i]
			var carried := Basis(last.basis).transposed() * (Vector3(last.wrist) - Vector3(last.shoulder))
			previous = shoulder + chest * carried
			var front := 1.0 - smoothstep(0.02, 0.15, outward * local.x)
			local.z = lerpf(local.z, maxf(local.z, 0.26), front)
		else:
			var waist := 1.0 - smoothstep(0.12, 0.24, local.z)
			var lane := 0.19 if i == 0 else 0.15
			local.x = outward * lerpf(outward * local.x, maxf(outward * local.x, lane), waist)
		var goal := shoulder + chest * local
		# The guide can strike sharply, but not teleport as the torso unwinds.
		# Root translation is already paid for by the game; cap only arm travel.
		var cap := (2.9 if i == 0 else 6.8) * dt
		var limited := chest.transposed() * (previous.move_toward(goal, cap) - shoulder)
		if not two_hands and i == 1 and limited.x > -0.12 and absf(limited.z) < 0.22:
			# Spend part of the same per-step travel budget on clearing the
			# rib cage before advancing, including when the chest has rotated.
			var start := chest.transposed() * (previous - shoulder)
			var edge := -0.12 * (1.0 - smoothstep(0.12, 0.22, absf(limited.z)))
			if limited.x > edge:
				var dx := clampf(edge - start.x, -cap, cap)
				var yz := Vector2(start.y, start.z).move_toward(Vector2(local.y, local.z), sqrt(maxf(0.0, cap * cap - dx * dx)))
				limited = Vector3(start.x + dx, yz.x, yz.y)
		cmd.wrist = limited
		result.append(cmd)
	return result


func _arm(i: int, side: String, chest_delta: Basis, command: Dictionary) -> Dictionary:
	var upper := "upper_arm" + side
	var lower := "forearm" + side
	var hand := "hand" + side
	var clavicle := "clavicle" + side
	var part: PackedVector3Array = _solver_segments[_limb(&"upper_arm", i)]
	var fore: PackedVector3Array = _solver_segments[_limb(&"forearm", i)]
	var goal: Vector3 = fore[1]
	var a := _world(clavicle).origin
	var shoulder := _world(upper).origin
	var upper_motion := (part[1] - part[0]).normalized()
	var lead := float(command.get("lead", 0.16))
	var shoulder_dir := _clavicle_dir(clavicle, upper, chest_delta,
		chest_delta * Vector3(command.lift) if not command.is_empty() else upper_motion, lead)
	if command.is_empty():
		shoulder_dir = (shoulder - a).normalized().lerp(upper_motion, lead).normalized()
	_aim(clavicle, upper, a, a + shoulder_dir, chest_delta)
	shoulder = _world(upper).origin
	if not command.is_empty():
		goal = shoulder + chest_delta * Vector3(command.wrist)
	var l1 := _length("upper_arm", "forearm", side)
	var l2 := _length("forearm", "hand", side)
	var wrist := shoulder + (goal - shoulder).limit_length(l1 + l2 - 0.008)
	var pole := _bend(part[0], part[1], goal, -chest_delta.z) if command.is_empty() else chest_delta * Vector3(command.pole)
	var elbow := _elbow_or_knee(shoulder, wrist, l1, l2, pole)
	_aim(upper, lower, shoulder, elbow, chest_delta)
	var lower_delta := _aim(lower, hand, elbow, wrist, chest_delta)
	var hand_basis: Basis = _parts[_limb(&"hand", i)].global_basis
	var hand_delta := lower_delta.slerp(hand_basis * FLIP, 0.23)
	if not command.is_empty():
		hand_delta = lower_delta.slerp(chest_delta * Basis(command.hand), 0.23)
	_set_world(hand, wrist, hand_delta)
	_turn("cuff_1" + side, chest_delta.slerp(_world(upper).basis * _rest[upper].basis.inverse(), 0.53))
	_turn("cuff_2" + side, lower_delta.slerp(chest_delta, 0.47))
	return {"wrist":wrist,"proxy_wrist":goal,"wrist_error_m":goal.distance_to(wrist),
		"elbow":elbow,"shoulder":shoulder,"basis":chest_delta,"lead":lead,"hand_delta":hand_delta,
		"upper_from_down_deg":rad_to_deg((elbow - shoulder).angle_to(-chest_delta.y)),
		"upper_out_deg":rad_to_deg(asin(clampf(absf(shoulder.direction_to(elbow).dot(chest_delta.x)),0.0,1.0))),
		"palm":wrist + hand_delta * (_socket("WindGuide_Palm" + side) - _point(hand))}


func _secondary(hip: Basis, chest: Basis, head: Basis) -> void:
	var cap: PackedVector3Array = _solver_segments[&"cape_tail"]
	var sway := (cap[1] - cap[0]).normalized().slide(chest.y)
	var flow := clampf((sway.dot(chest.z) + 0.36) * 0.45, -0.14, 0.24)
	var side_flow := clampf(sway.dot(chest.x) * 0.40, -0.17, 0.17)
	for suffix: String in [".C", ".L", ".R"]:
		for j in range(1, 5):
			var u := float(j - 1) / 3.0
			var d := chest.slerp(hip, u * 0.68)
			d = d.rotated(d.x, -flow * u).rotated(d.z, side_flow * u)
			_turn("cloak_%d%s" % [j, suffix], d)
	for side: String in SIDES:
		_turn("hair_1" + side, head.rotated(head.z, side_flow * 0.20))
		_turn("hair_2" + side, head.rotated(head.z, side_flow * 0.34))


func _length(a: String, b: String, side: String) -> float:
	return _point(a + side).distance_to(_point(b + side))


func _point(name_: String) -> Vector3:
	return _rest[name_].origin


func _socket(name_: String) -> Vector3:
	var v: Array = _metadata.sockets[name_].p
	return Vector3(v[0], v[1], v[2])


func _world(name_: String) -> Transform3D:
	return skeleton.global_transform * skeleton.get_bone_global_pose(_bones[name_])


func _turn(name_: String, delta: Basis) -> void:
	_set_world(name_, _world(name_).origin, delta)


func _set_world(name_: String, at: Vector3, delta: Basis) -> void:
	var rest: Transform3D = _rest[name_]
	skeleton.set_bone_global_pose(_bones[name_], _inverse_space * Transform3D(delta * rest.basis, at))


func _aim(bone: String, child: String, origin: Vector3, end: Vector3, frame: Basis) -> Basis:
	var original := frame * _point(bone).direction_to(_point(child))
	var want := origin.direction_to(end)
	var d := Basis(Quaternion(original, want)) * frame if not want.is_zero_approx() else frame
	_set_world(bone, origin, d)
	return d


func _bend(a: Vector3, b: Vector3, c: Vector3, fallback: Vector3) -> Vector3:
	var axis := a.direction_to(c)
	var v := (b - a).slide(axis)
	return v.normalized() if v.length_squared() > 0.000001 else fallback
