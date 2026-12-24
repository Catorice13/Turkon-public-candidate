extends Node3D
const BreadPath = preload("continuous_bread.gd")
const SkillPose = preload("skill_pose.gd")
## The picture can be replaced without changing a single foot contact event.
## All geometry is meter-scale and generated here; no Player or import dependency.

const HEIGHT := 1.68
const HEAD_HEIGHT := 0.40
const HIP_HEIGHT := 0.81
const GAIT_HIP_HEIGHT := 0.762
const THIGH_LENGTH := 0.385
const SHIN_LENGTH := 0.375
const ANKLE_HEIGHT := 0.105
const BOOT_HEIGHT := 0.17
const SOLE_OFFSET := 0.055
const WHITE_HEAD_RISE := HEIGHT - GAIT_HIP_HEIGHT - 0.67 - HEAD_HEIGHT * 0.50
const PLASTER := Color("dedbd1")
const PLASTER_LIGHT := Color("ebe8de")
const PLASTER_MID := Color("bcb8ad")
const PLASTER_DARK := Color("9b988e")

# Rounds are 8-sided cross sections, with deliberate changes in taper
# rather than the same capsule pasted onto each limb. Values: normalized
# height, width, and depth. Segment transforms still own joint locations.
const TORSO_PROFILE := [
	Vector3(-0.5, 0.66, 0.76), Vector3(-0.36, 0.86, 0.90),
	Vector3(0.14, 1.0, 1.0), Vector3(0.39, 0.94, 0.89), Vector3(0.5, 0.74, 0.72),
]
const HEAD_PROFILE := [
	Vector3(-0.5, 0.59, 0.67), Vector3(-0.38, 0.82, 0.88), Vector3(-0.04, 0.97, 1.0),
	Vector3(0.25, 1.0, 0.97), Vector3(0.40, 0.87, 0.87), Vector3(0.5, 0.61, 0.71),
]
const LIMB_PROFILE := [
	Vector3(-0.5, 0.68, 0.70), Vector3(-0.36, 0.83, 0.84), Vector3(0.18, 1.0, 1.0),
	Vector3(0.42, 0.96, 0.94), Vector3(0.5, 0.77, 0.78),
]
const BOOT_PROFILE := [
	Vector3(-0.5, 0.88, 1.0), Vector3(-0.38, 1.0, 1.0),
	Vector3(0.05, 1.0, 0.96), Vector3(0.36, 0.91, 0.80), Vector3(0.5, 0.76, 0.70),
]
const CLOTH_PROFILE := [
	Vector3(-0.5, 0.62, 0.57), Vector3(-0.35, 0.91, 1.0),
	Vector3(0.20, 1.0, 0.85), Vector3(0.5, 0.85, 0.64),
]

const INK := Color("263249")
const INK_LIGHT := Color("4c6277")
const CLOTH := Color("ce7449")
const CLOTH_LIGHT := Color("edac68")
const SKIN := Color("f6d6af")
const HAIR := Color("363451")
const ACCENT := Color("5bb1a6")
const TOE := Color("c2b0a0")

var upper_pose_sample_s := -1.0
var contact_accent := 0.0
var chest_compression_m := 0.0
var visual_feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var visual_contacts: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _parts: Dictionary = {}
var _materials: Dictionary = {}
var _block_meshes: Dictionary = {}
var _white_meshes: Dictionary = {}
var _white_materials: Dictionary = {}
var _whitebox := false
var _silhouette_material: StandardMaterial3D
var _silhouette := false
var _cape_follow := Vector3.ZERO
var _last_pose := Vector3.ZERO  # crouch, twist, follow-through
var _attack_weight := 0.0
var _anchor := Vector3.ZERO
var _skill_metrics := {}


func _ready() -> void:
	_add(&"waist", Vector3(0.31, 0.19, 0.24), INK_LIGHT)
	_add(&"hip_blocks", Vector3(0.41, 0.16, 0.26), INK)
	_add(&"chest", Vector3(0.44, 0.29, 0.29), CLOTH)
	_add(&"collar", Vector3(0.30, 0.08, 0.23), ACCENT)
	_add(&"head", Vector3(0.37, HEAD_HEIGHT, 0.35), SKIN)
	_add(&"hair_cap", Vector3(0.40, 0.12, 0.38), HAIR)
	_add(&"hair_back", Vector3(0.36, 0.26, 0.095), HAIR)
	_add(&"eye_left", Vector3(0.043, 0.029, 0.016), INK)
	_add(&"eye_right", Vector3(0.043, 0.029, 0.016), INK)
	_add(&"cape_upper", Vector3(0.39, 1.0, 0.055), ACCENT)
	_add(&"cape_tail", Vector3(0.32, 1.0, 0.045), INK_LIGHT)
	_add(&"braid_top", Vector3(0.10, 1.0, 0.10), HAIR)
	_add(&"braid_tip", Vector3(0.085, 1.0, 0.085), CLOTH_LIGHT)
	for index in range(2):
		_add(_limb(&"shoulder", index), Vector3(0.16, 0.14, 0.17), CLOTH_LIGHT)
		_add(_limb(&"upper_arm", index), Vector3(0.125, 1.0, 0.125), CLOTH)
		_add(_limb(&"forearm", index), Vector3(0.124, 1.0, 0.12), INK_LIGHT)
		_add(_limb(&"hand", index), Vector3(0.152, 0.154, 0.134), SKIN)
		_add(_limb(&"thigh", index), Vector3(0.164, 1.0, 0.19), INK)
		_add(_limb(&"knee", index), Vector3(0.181, 0.122, 0.154), INK_LIGHT)
		_add(_limb(&"calf", index), Vector3(0.179, 1.0, 0.181), INK_LIGHT)
		_add(_limb(&"boot", index), Vector3(0.202, BOOT_HEIGHT, 0.348), INK)
		_add(_limb(&"boot_toe", index), Vector3(0.185, 0.068, 0.145), TOE)
	present({"pos": global_position, "facing": Vector3.FORWARD}, 0.0)


func clear_pose() -> void:
	_cape_follow = Vector3.ZERO
	_last_pose = Vector3.ZERO
	_attack_weight = 0.0


func weapon_anchor() -> Vector3:
	return _anchor

func skill_pose_metrics() -> Dictionary:
	return _skill_metrics.duplicate(true)

func torso_guard() -> Array[Vector3]:
	return [_parts[&"waist"].global_position, _parts[&"chest"].global_position,
		_parts[&"collar"].global_position]


func whitebox_neutral_metrics() -> Dictionary:
	# Report nominal dimensions AND the bounds of the authored meshes; the
	# measured proxy is the neutral pose, not its compressed attack shape.
	var crown_y := 0.0
	var jaw_y := 0.0
	var boot_y := 0.0
	if _whitebox:
		crown_y = _parts[&"hair_cap"].to_global(Vector3(0, _white_meshes[&"hair_cap"].get_aabb().end.y, 0)).y
		jaw_y = _parts[&"head"].to_global(Vector3(0, _white_meshes[&"head"].get_aabb().position.y, 0)).y
		boot_y = _parts[&"boot_left"].to_global(Vector3(0, _white_meshes[&"boot_left"].get_aabb().position.y, 0)).y
	var measured_height := crown_y - boot_y
	var measured_head := crown_y - jaw_y
	return {"height_h_m":measured_height,"head_m":measured_head,
		"head_count":measured_height / measured_head if measured_head > 0.001 else 0.0,
		"parts":_white_meshes.size(),"effective_leg_seed_m":0.80}


func set_silhouette(enabled: bool) -> void:
	if enabled == _silhouette:
		return
	_silhouette = enabled
	if _silhouette_material == null:
		_silhouette_material = StandardMaterial3D.new()
		_silhouette_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_silhouette_material.albedo_color = Color("131821")
	for key in _parts:
		var part: MeshInstance3D = _parts[key]
		part.material_override = _silhouette_material if enabled else (_white_materials[key] if _whitebox else _materials[key])


func present(snapshot: Dictionary, delta: float) -> void:
	if _parts.is_empty():
		return
	_set_whitebox(bool(snapshot.get("whitebox", false)))
	set_silhouette(bool(snapshot.get("silhouette", _silhouette)))
	var skill_pose: Dictionary = snapshot.get("skill_pose", {})
	if not skill_pose.is_empty():
		_present_skill(snapshot, skill_pose)
		return
	_skill_metrics.clear()
	var at: Vector3 = snapshot.get("pos", Vector3.ZERO)
	var facing: Vector3 = snapshot.get("facing", Vector3.FORWARD)
	facing.y = 0.0
	facing = facing.normalized() if facing.length_squared() > 0.01 else Vector3.FORWARD
	var move: Vector3 = snapshot.get("move", Vector3.ZERO)
	move.y = 0.0
	var feet: Array = snapshot.get("feet", [])
	var planted: Array = snapshot.get("planted", [])
	var recipe: Dictionary = snapshot.get("recipe", {})
	var t: float = snapshot.get("t", -1.0)
	contact_accent = float(snapshot.get("contact_accent", 0.0)) if t >= 0.0 else 0.0
	var gait: Dictionary = snapshot.get("gait", {})
	var shoe_frames: Array = gait.get("feet_frames", [])
	var candidate: bool = bool(gait.get("candidate", false)) and t < 0.0 and snapshot.get("phase") != "Dodge" and gait.get("state") != "Suspended" and shoe_frames.size() == 2
	var run := float(gait.get("walk_run_blend", 0.0))
	var walk := float(gait.get("walk_blend", 0.0))
	var start := float(gait.get("start_load", 0.0))
	var travel: Vector3 = snapshot.get("travel", facing)
	var gait_only := 0.0 if snapshot.get("phase") == "Dodge" else 1.0
	var speed_blend := clampf(move.length() / 4.16, 0.0, 1.0)
	var pose_id := str(recipe.get("id", "light"))
	var heavy := pose_id == "heavy"
	var thrust := pose_id == "thrust"
	var pose_tag := StringName(str(recipe.get("pose_tag", ""))) if _whitebox else &""
	var wide_turn := pose_tag in [&"spin", &"charge_slam", &"charge_slash"] or (heavy and bool(snapshot.get("combat_slice", false)))
	var charge := clampf(float(snapshot.get("charge_ratio", 0.0)), 0.0, 1.0)
	var pose_clock := t
	var handoff_from := facing
	if t >= 0.0:
		_last_pose = _attack_sample(t, recipe, heavy, thrust, pose_tag, charge)
		upper_pose_sample_s = t
		_attack_weight = 1.0
	elif gait.get("candidate", false) and snapshot.get("phase") != "Dodge" and gait.has("attack_resume_weight"):
		upper_pose_sample_s = -1.0
		_attack_weight = float(gait.attack_resume_weight)
		pose_clock = float(gait.attack_resume_t)
		if wide_turn and pose_clock >= 0.0:
			# A broad pose turn gets a longer visual handoff. It samples
			# the same physical clock and cannot delay control or foot release.
			_attack_weight = 1.0 - smoothstep(0.0, 0.28, float(snapshot.get("pose_resume_age_s", 1.0)))
		_last_pose = _attack_sample(pose_clock, recipe, heavy, thrust, pose_tag, charge) if _attack_weight > 0.0 else Vector3.ZERO
		if _attack_weight > 0.0:
			var attack_facing: Vector3 = gait.get("attack_resume_facing", facing)
			handoff_from = attack_facing
			facing = facing.slerp(attack_facing, _attack_weight).normalized()
	else:
		upper_pose_sample_s = -1.0
		# Cancel owns control immediately. Release the presentation accent gradually.
		_attack_weight = move_toward(_attack_weight, 0.0, delta * 23.0)
	var pose := _last_pose * _attack_weight
	var whitebox_handoff := candidate and wide_turn and _attack_weight > 0.0
	var right := facing.cross(Vector3.UP).normalized()
	var gait_mix := (1.0 - _attack_weight) * gait_only
	var cycle := float(gait.get("phase", 0.0)) * TAU
	var step_pulse := sin(cycle)
	var gait_drive := walk * smoothstep(0.04, 1.1, move.length()) * gait_mix
	var push := start * (1.0 - walk) * gait_mix
	var stance: Vector3 = gait.get("stance_heading", travel)
	if candidate:
		gait_drive = float(gait.get("pose_weight", 0.0)) * gait_mix
		push = start * (1.0 - gait_drive) * gait_mix
	var aligned := facing.rotated(Vector3.UP, facing.signed_angle_to(stance, Vector3.UP) * gait_drive)
	var aim_offset := aligned.signed_angle_to(facing, Vector3.UP)
	var shoulder_heading := aligned.rotated(Vector3.UP, clampf(aim_offset, -0.40, 0.40) * gait_drive)
	var straight_ahead := smoothstep(0.10, 0.86, facing.dot(travel))
	var pulse := 0.5 - 0.5 * cos(cycle * 2.0)
	var flight_arc := 0.5 + 0.5 * cos(cycle * 2.0 - TAU * 0.89)
	var steady_lift := -0.039 * push + gait_drive * lerpf(0.014 * pulse, 0.034 * flight_arc, run)
	var hip_y := HIP_HEIGHT + steady_lift - pose.x
	var hip_world := at + Vector3.UP * hip_y + facing * (pose.z * 0.094 - maxf(-pose.y, 0.0) * 0.038)
	var foot_right := aligned.cross(Vector3.UP)
	hip_world += travel * push * 0.056 + foot_right * step_pulse * gait_drive * lerpf(0.013, 0.018, run)
	var counter_twist := step_pulse * gait_drive * lerpf(0.08, 0.14, run) * lerpf(0.68, 1.0, straight_ahead)
	var torso_forward := shoulder_heading.rotated(Vector3.UP, pose.y + counter_twist)
	var torso_basis := Basis.looking_at(torso_forward, Vector3.UP)
	# Keep hips/sole targets on the live pose. A short chest and elbow load is
	# layered above them, never stored in the pose used by cancellation.
	chest_compression_m = contact_accent * (0.090 if heavy else 0.064)
	var chest_height_scale := 1.0 - chest_compression_m / 0.67
	var bend := pose.z * (0.24 if heavy else 0.17) + pose.x * 0.72 - contact_accent * (0.18 if heavy else 0.12)
	var travel_right := travel.cross(Vector3.UP).normalized()
	var hip_basis := Basis.looking_at(aligned.rotated(Vector3.UP, pose.y * 0.37 - counter_twist * 0.76), Vector3.UP)
	hip_basis = hip_basis.rotated(travel_right, -deg_to_rad(gait_drive * lerpf(5.5, lerpf(10.0, 13.0, straight_ahead), run)))
	hip_basis = hip_basis.rotated(aligned, -step_pulse * gait_drive * lerpf(0.023, 0.046, run))
	torso_basis = torso_basis.rotated(torso_basis.x, -bend)
	torso_basis = torso_basis.rotated(travel_right, -deg_to_rad(10.0 * push + lerpf(3.8, lerpf(5.5, 7.5, straight_ahead), run) * gait_drive))
	torso_basis = torso_basis.rotated(aligned, step_pulse * gait_drive * lerpf(0.017, 0.026, run))
	# Place the upper mass over the available soles. This is a visual
	# balance offset only; flight has no support plane and the root is live.
	if not candidate and bool(gait.get("cycle_active", false)):
		hip_world += _support_shift(hip_world + torso_basis.y * 0.28, aligned, feet, planted) * gait_drive
		if bool(gait.get("flight", false)) and run > 0.65:
			var half := fposmod(float(gait.get("phase", 0.0)) * 2.0, 1.0)
			var takeoff := float(gait.get("duty_factor", 0.40)) * 2.0
			var transfer := smoothstep(takeoff - 0.03, 1.0, half)
			hip_world += travel * lerpf(-0.079, 0.10, transfer) * gait_drive * run
	var load_foot := int(gait.get("start_foot", -1))
	var push_foot := 1 - load_foot if load_foot >= 0 else -1
	if not candidate:
		hip_world.y -= _grounded_hip_drop(hip_world, hip_basis, aligned, feet, planted, push_foot, push)
	var settle_detail := 0.0
	if candidate:
		var settle_weight := float(gait.get("settle_weight", 0.0)) * gait_mix
		var settle_load := float(gait.get("settle_load", 0.0)) * gait_mix
		settle_detail = settle_load  # Long variant's extra bounded finishing gesture.
		# Pose is sampled from the physics phase and filtered gains. The
		# planted feet and IK never determine the candidate pelvis transform.
		var body_dir: Vector3 = gait.get("body_heading", stance)
		var movement_mix := maxf(gait_drive, settle_weight * 0.25)
		var loading := 0.5 + 0.5 * cos(cycle * 2.0 - TAU * 0.16)
		var rise := lerpf(0.010 * pulse, 0.022 * flight_arc - 0.009 * loading, run)
		var hip_offset := travel * (push * 0.027 + settle_load * 0.024)
		var hip_sway := -step_pulse * gait_drive * lerpf(0.008, 0.009, run)
		hip_offset += body_dir.cross(Vector3.UP) * hip_sway
		var candidate_height := lerpf(GAIT_HIP_HEIGHT, HIP_HEIGHT, _attack_weight) + gait_drive * rise - push * 0.016 - settle_load * 0.013
		hip_world = at + hip_offset + Vector3.UP * (candidate_height - pose.x) + facing * (pose.z * 0.094 - maxf(-pose.y, 0.0) * 0.038)

		# Lanes can be lateral or rearward. Pelvis follows the stance heading;
		# chest steers only part of the way to aim, and head stays upright.
		aligned = facing.rotated(Vector3.UP, facing.signed_angle_to(body_dir, Vector3.UP) * gait_mix)
		if whitebox_handoff:
			# Blend the fixed attack heading directly into the planted stance.
			# Using already-blended facing here delayed most of the turn.
			aligned = handoff_from.rotated(Vector3.UP, handoff_from.signed_angle_to(body_dir, Vector3.UP) * gait_mix)
		foot_right = aligned.cross(Vector3.UP)
		var hip_gait_yaw := -step_pulse * movement_mix * lerpf(0.039, 0.065, run)
		var hip_heading := aligned.rotated(Vector3.UP, pose.y * 0.37 + hip_gait_yaw)
		var chest_yaw := float(gait.get("chest_aim_yaw", 0.0)) * gait_mix - hip_gait_yaw
		chest_yaw = clampf(chest_yaw + step_pulse * movement_mix * 0.067, -0.49, 0.49)
		torso_forward = hip_heading.rotated(Vector3.UP, chest_yaw + pose.y * 0.63)
		var retreat_bias := 1.4 * smoothstep(0.60, 0.95, -facing.dot(travel))
		var travel_pitch := gait_drive * (lerpf(4.0, lerpf(5.2, 7.7, straight_ahead), run) + retreat_bias)
		var chest_pitch := deg_to_rad(travel_pitch + 6.5 * push + 5.4 * settle_load)
		var hip_pitch := deg_to_rad(gait_drive * lerpf(5.0, lerpf(7.6, 11.0, straight_ahead), run) + 3.0 * push + 3.0 * settle_load)
		hip_basis = Basis.looking_at(hip_heading, Vector3.UP).rotated(travel_right, -hip_pitch)
		hip_basis = hip_basis.rotated(aligned, -step_pulse * gait_drive * lerpf(0.016, 0.025, run))
		torso_basis = Basis.looking_at(torso_forward, Vector3.UP)
		torso_basis = torso_basis.rotated(torso_basis.x, -bend).rotated(travel_right, -chest_pitch)
		torso_basis = torso_basis.rotated(aligned, step_pulse * movement_mix * 0.013)
	var yield_to_bread := BreadPath.yield_weight(recipe, t) if int(snapshot.get("bread_stage", 0)) > 0 else 0.0
	if yield_to_bread > 0.0:
		# The right guide stays fixed in attack space. Let the torso and
		# elbow make room while the solved feet and game heading stay put.
		var tuck := 1.0 if str(recipe.get("module", "")) == "LineThrust" else 0.64
		hip_world -= right * (0.039 * tuck * yield_to_bread)
		hip_basis = hip_basis.rotated(Vector3.UP, 0.055 * yield_to_bread)
		torso_basis = torso_basis.rotated(facing, -0.117 * tuck * yield_to_bread)
		torso_basis = torso_basis.rotated(torso_basis.x, 0.045 * yield_to_bread)
	_put(&"hip_blocks", hip_world, hip_basis)
	var waist_basis := torso_basis.slerp(hip_basis, gait_drive * 0.60)
	_put(&"waist", hip_world + waist_basis * Vector3(0.0, 0.115 * chest_height_scale, 0.0), waist_basis)
	_put(&"chest", hip_world + torso_basis * Vector3(0.0, 0.292 * chest_height_scale, -0.015), torso_basis)
	_put(&"collar", hip_world + torso_basis * Vector3(0.0, 0.452 * chest_height_scale, -0.019), torso_basis)

	var look := shoulder_heading.rotated(Vector3.UP, clampf(shoulder_heading.signed_angle_to(facing, Vector3.UP), -0.55, 0.55) + pose.y * 0.28)
	look = facing.rotated(Vector3.UP, pose.y * 0.28).lerp(look, gait_drive).normalized()
	var head_point := hip_world + torso_basis * Vector3(0.0, 0.67 - chest_compression_m, -0.016) - travel * (0.039 * gait_drive * run)
	if candidate:
		look = torso_forward.rotated(Vector3.UP, float(gait.get("head_aim_yaw", 0.0)) * gait_mix)
		look = look.slerp(facing.rotated(Vector3.UP, pose.y * 0.28), _attack_weight)
		if whitebox_handoff:
			# The head makes its own turn between the attack and gait goals;
			# it must not blend an orientation already eased by the hips.
			var attack_look := handoff_from.rotated(Vector3.UP, _last_pose.y * 0.28)
			var gait_look: Vector3 = gait.get("body_heading", stance)
			var hip_swing := -step_pulse * gait_drive * lerpf(0.039, 0.065, run)
			var gait_yaw := hip_swing + clampf(float(gait.get("chest_aim_yaw", 0.0)) - hip_swing
				+ step_pulse * gait_drive * 0.067, -0.49, 0.49)
			gait_look = gait_look.rotated(Vector3.UP, gait_yaw + float(gait.get("head_aim_yaw", 0.0)))
			look = attack_look.rotated(Vector3.UP, attack_look.signed_angle_to(gait_look, Vector3.UP) * gait_mix)
		var neck := hip_world + torso_basis * Vector3(0.0, 0.457, -0.017)
		# Neck follows upper chest, but head's upright offset isn't pitched
		# around the hips; keep head motion small on short taps and settling.
		var stable_head := neck + Vector3.UP * 0.213 - travel * (0.014 * gait_drive + 0.015 * push)
		head_point = head_point.lerp(stable_head, gait_mix)
	if _whitebox:
		# Raise only the head group; preserve pivots, soles and hand anchor.
		# The 0.40 m crown-to-jaw envelope then measures 4.2 heads at H=1.68.
		head_point += Vector3.UP * WHITE_HEAD_RISE
	var head_basis := Basis.looking_at(look, Vector3.UP)
	_put(&"head", head_point, head_basis)
	# Keep the cap's top above the head's top; coplanar boxes flickered
	# independently of the locomotion state or camera sampling.
	_put(&"hair_cap", head_point + head_basis * Vector3(0.0, 0.134 if _whitebox else 0.144, 0.005), head_basis)
	_put(&"hair_back", head_point + head_basis * Vector3(0.0, 0.022, 0.141), head_basis)
	var eye_depth := -0.185 if _whitebox else -0.177
	_put(&"eye_left", head_point + head_basis * Vector3(-0.084, -0.02, eye_depth), head_basis)
	_put(&"eye_right", head_point + head_basis * Vector3(0.084, -0.02, eye_depth), head_basis)
	if _whitebox:
		var collar_top := hip_world + torso_basis * Vector3(0.0, 0.464, -0.019)
		_segment(&"neck", head_point - Vector3.UP * 0.19, collar_top, torso_forward, 0.032)

	for index in range(2):
		var side := -1.0 if index == 0 else 1.0
		var hip := hip_world + hip_basis.x * side * 0.135
		var target := at + right * side * 0.19 + facing * side * 0.08
		if feet.size() > index:
			target = feet[index]
		var grounded := bool(planted[index]) if planted.size() > index else true
		var heel_push := push if grounded and index == push_foot else 0.0
		if candidate:
			_present_gait_foot(index, hip, shoe_frames[index], side)
		else:
			_present_foot(index, hip, target, aligned, foot_right, side, grounded, at.y, heel_push)
		var shoulder := hip_world + torso_basis * Vector3(side * 0.264, 0.378 * chest_height_scale, 0.003)
		var wrist := _wrist_target(shoulder, torso_basis, side, gait_drive, step_pulse, pose, heavy, thrust, run)
		if _attack_weight > 0.0 and pose_clock >= 0.0 and pose_tag in [&"thrust", &"double_thrust", &"spin", &"charge_slam", &"charge_slash", &"throw"]:
			var tagged_offset := _marker_wrist(pose_tag, recipe, side, pose_clock, charge)
			wrist = wrist.lerp(shoulder + torso_basis * tagged_offset, _attack_weight)
		if candidate and settle_detail > 0.0:
			# Elbows relax towards the ribs as the extended finish unloads.
			wrist += torso_basis * Vector3(-side * 0.028, -0.016, 0.023) * settle_detail
		wrist += torso_basis.z * chest_compression_m * (0.85 if index == 1 else 0.40)
		wrist += (Vector3.UP * 0.027 + right * 0.037) * yield_to_bread if index == 1 else Vector3.ZERO
		var arm_reach := 0.19 + 0.175 - 0.012
		if shoulder.distance_to(wrist) > arm_reach:
			wrist = shoulder + shoulder.direction_to(wrist) * arm_reach
		var arm_hint := torso_basis.x * side * 0.72 - torso_basis.y * 0.32 + torso_basis.z * 0.43
		var elbow := _elbow_or_knee(shoulder, wrist, 0.19, 0.175, arm_hint)
		_put(_limb(&"shoulder", index), shoulder, torso_basis)
		_segment(_limb(&"upper_arm", index), shoulder, elbow, torso_forward, 0.037)
		_segment(_limb(&"forearm", index), elbow, wrist, torso_forward, 0.025)
		_put(_limb(&"hand", index), wrist, torso_basis)
		if index == 1:
			_anchor = wrist + torso_forward * 0.065
			if _whitebox:
				match str(recipe.get("anchor_tag", "palm")):
					"shoulder": _anchor = wrist.lerp(shoulder, 0.32) + torso_forward * 0.065
					"chest": _anchor = wrist.lerp(hip_world + torso_basis * Vector3(0.09, 0.32, -0.08), 0.38) + torso_forward * 0.065
	if pose_tag == &"charge_slash" and t >= 0.0:
		_anchor = _parts[&"hand_left"].global_position.lerp(_parts[&"hand_right"].global_position, 0.67)

	var lag_target := (-move.limit_length(4.16) * (0.044 + run * gait_mix * 0.035) + right * pose.y * 0.15)
	_cape_follow = _cape_follow.lerp(lag_target, 1.0 - exp(-9.0 * delta))
	var cape_start := hip_world + torso_basis * Vector3(0.0, 0.392 * chest_height_scale, 0.155)
	var cape_bend := cape_start + Vector3.DOWN * (0.27 - 0.04 * speed_blend) - torso_forward * 0.13 + _cape_follow * 0.58
	var cape_tip := cape_bend + Vector3.DOWN * (0.31 - 0.12 * speed_blend) - torso_forward * 0.12 + _cape_follow * 0.77
	_segment(&"cape_upper", cape_start, cape_bend, torso_forward)
	_segment(&"cape_tail", cape_bend, cape_tip, torso_forward)
	var braid_start := head_point + head_basis * Vector3(-0.095, 0.03, 0.173)
	var braid_elbow := braid_start + Vector3.DOWN * 0.119 - facing * 0.09 + _cape_follow * 0.20
	var braid_end := braid_elbow + Vector3.DOWN * 0.117 - facing * 0.077 + _cape_follow * 0.27
	_segment(&"braid_top", braid_start, braid_elbow, facing)
	_segment(&"braid_tip", braid_elbow, braid_end, facing)


func _present_skill(s: Dictionary, recipe: Dictionary) -> void:
	var at: Vector3 = s.get("pos", Vector3.ZERO)
	var facing: Vector3 = s.get("facing", Vector3.FORWARD)
	var move: Vector3 = s.get("move", Vector3.ZERO)
	var pose := SkillPose.frame(at, facing, move, recipe)
	var blend: Basis = pose.hip
	var torso: Basis = pose.torso
	var head: Basis = pose.head
	var forward: Vector3 = pose.forward
	var center: Vector3 = pose.center
	var compression: float = pose.chest_compression_m
	upper_pose_sample_s = float(recipe.get("display_time_s", -1.0))
	contact_accent = float(recipe.get("contact_mix", 0.0))
	chest_compression_m = compression
	_put(&"hip_blocks", center, blend)
	var waist := blend.slerp(torso, 0.51)
	_put(&"waist", center + waist * Vector3(0.0, 0.110, 0.0), waist)
	_put(&"chest", center + torso * Vector3(0.0, 0.292 - compression * 0.45, -0.015), torso)
	var collar := center + torso * Vector3(0.0, 0.452 - compression, -0.019)
	_put(&"collar", collar, torso)

	var face := collar + head.y * 0.218 + Vector3.UP * (WHITE_HEAD_RISE if _whitebox else 0.0)
	_put(&"head", face, head)
	_put(&"hair_cap", face + head * Vector3(0.0, 0.134 if _whitebox else 0.144, 0.005), head)
	_put(&"hair_back", face + head * Vector3(0.0, 0.022, 0.141), head)
	var eye_depth := -0.185 if _whitebox else -0.177
	_put(&"eye_left", face + head * Vector3(-0.084, -0.02, eye_depth), head)
	_put(&"eye_right", face + head * Vector3(0.084, -0.02, eye_depth), head)
	if _whitebox:
		_segment(&"neck", face - head.y * 0.19, collar, forward, 0.043)

	var feet: Array = recipe.get("feet_frames", [])
	var wrists: Array[Vector3] = []
	var shoulders: Array[Vector3] = []
	var elbows: Array[Vector3] = []
	var residual := 0.0
	var height := float(recipe.get("height_m", 0.0))
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		var hip := center + blend.x * side * 0.135
		if feet.size() == 2:
			var contact: Dictionary = feet[i]
			_present_gait_foot(i, hip, contact, side)
			if contact.get("planted", false):
				residual = maxf(residual, visual_contacts[i].distance_to(contact.anchor))
		else:
			var sole := at + forward.cross(Vector3.UP) * side * 0.16 + forward * side * 0.060
			if height > 0.0:
				sole += Vector3.UP * (height + 0.16 + side * 0.045) - forward * 0.17
			_present_foot(i, hip, sole, forward, forward.cross(Vector3.UP), side, height <= 0.0, at.y, 0.0)
		var shoulder := center + torso * Vector3(pose.shoulders[i])
		var wrist := shoulder + torso * Vector3(pose.wrists[i])
		var hint := torso.x * side * 0.68 - torso.y * 0.47 + torso.z * 0.41
		var elbow := _elbow_or_knee(shoulder, wrist, 0.19, 0.175, hint)
		var roll: float = pose.rolls[i]
		var hand_axis := elbow.direction_to(wrist)
		var hand := torso.rotated(hand_axis, roll) if not hand_axis.is_zero_approx() else torso
		_put(_limb(&"shoulder", i), shoulder, torso)
		_segment(_limb(&"upper_arm", i), shoulder, elbow, forward, 0.037)
		_segment(_limb(&"forearm", i), elbow, wrist, forward, 0.025)
		_put(_limb(&"hand", i), wrist, hand)
		wrists.append(wrist)
		shoulders.append(shoulder)
		elbows.append(elbow)
	var lead := 1 if int(recipe.get("side", 1)) >= 0 else 0
	var anchors := {"palm":wrists[lead], "left":wrists[0], "right":wrists[1],
		"paired":wrists[1 - lead].lerp(wrists[lead], 0.64),
		"shoulder":wrists[lead].lerp(shoulders[lead], 0.37),
		"chest":wrists[lead].lerp(center + torso * Vector3(0.085, 0.325, -0.060), 0.40)}
	var anchor_target := _skill_anchor_target(anchors, recipe)
	var previous: Dictionary = recipe.get("previous", {})
	if not previous.is_empty():
		anchor_target = _skill_anchor_target(anchors, previous).lerp(anchor_target,
			smoothstep(0.0, 1.0, clampf(float(recipe.get("blend", 1.0)), 0.0, 1.0)))
	_anchor = anchor_target + forward * 0.061

	var cape_start := center + torso * Vector3(0.0, 0.389 - compression * 0.8, 0.155)
	var cape_bend := cape_start + Vector3.DOWN * 0.245 - forward * 0.138 + Vector3(pose.cape) * 0.54
	var cape_end := cape_bend + Vector3.DOWN * 0.288 - forward * 0.129 + Vector3(pose.cape) * 0.72
	_segment(&"cape_upper", cape_start, cape_bend, forward)
	_segment(&"cape_tail", cape_bend, cape_end, forward)
	var braid_start := face + head * Vector3(-0.095, 0.03, 0.173)
	var braid_elbow := braid_start + Vector3.DOWN * 0.119 - forward * 0.09 + Vector3(pose.braid) * 0.28
	var braid_end := braid_elbow + Vector3.DOWN * 0.117 - forward * 0.077 + Vector3(pose.braid) * 0.42
	_segment(&"braid_top", braid_start, braid_elbow, forward)
	_segment(&"braid_tip", braid_elbow, braid_end, forward)
	_skill_metrics = {"hips":center,"head":face,"elbows":elbows,"wrists":wrists,"shoulders":shoulders,"anchor":_anchor,
		"chest_twist_deg":pose.chest_twist_deg,"hip_pitch_deg":rad_to_deg(asin(clampf(blend.y.dot(facing), -1.0, 1.0))),
		"support_error_m":residual,"rear_push":pose.rear_push,"hip_drive":pose.hip_drive,"chest_drive":pose.chest_drive,
		"shoulder_drive":pose.shoulder_drive,"elbow_drive":pose.elbow_drive,"wrist_drive":pose.wrist_drive,
		"follow":pose.follow,"cape_tip":cape_end,"braid_tip":braid_end}


func _skill_anchor_target(anchors: Dictionary, recipe: Dictionary) -> Vector3:
	var default_anchor := "paired" if recipe.get("upper", "") in ["PairedGuide","PoleVault"] else "palm"
	var from: Vector3 = anchors.get(recipe.get("anchor_from", default_anchor), anchors.palm)
	var to: Vector3 = anchors.get(recipe.get("anchor_to", default_anchor), anchors.palm)
	return from.lerp(to, smoothstep(0.0, 1.0, clampf(float(recipe.get("anchor_u", 1.0)), 0.0, 1.0)))


func _attack_sample(t: float, recipe: Dictionary, heavy: bool, thrust: bool, tag: StringName = &"", charge: float = 0.0) -> Vector3:
	var w := maxf(float(recipe.get("windup", 0.10)), 0.001)
	var a := maxf(float(recipe.get("active", 0.08)), 0.001)
	var r := maxf(float(recipe.get("recovery", 0.16)), 0.001)
	# Semantic times are seconds from Attack Action start.
	# Defaults keep the renderer usable in an isolated scene with only phase lengths.
	var markers: Dictionary = recipe.get("markers", {})
	var release := clampf(float(markers.get("Release", w)), 0.001, w + a - 0.002)
	var contact_peak := clampf(float(markers.get("ContactPeak", w + a * 0.50)), release + 0.001, w + a - 0.001)
	var follow := clampf(float(markers.get("FollowThrough", w + a + r * 0.21)), contact_peak + 0.001, w + a + r - 0.001)
	var yaw_scale := 0.18 if thrust else (1.06 if heavy else 0.71)
	var compression := 0.163 if heavy else 0.095
	var load_pose := Vector3(compression * 0.85, -yaw_scale, -0.32)
	var contact_pose := Vector3(compression, yaw_scale * 0.39, 1.0)
	var carry := Vector3(compression * 0.53, yaw_scale * 0.93, 0.70)
	match tag:
		&"double_thrust":
			var drive := _double_drive(t, recipe)
			var settle := 1.0 - smoothstep(follow,end_time(recipe),t)
			return Vector3(lerpf(0.06,0.108,drive), lerpf(-0.36,0.16,drive), lerpf(-0.46,0.95,drive)) * smoothstep(0.0, release, t) * settle
		&"charge_slash":
			load_pose = Vector3(0.07 + 0.084 * charge, -0.81 - 0.25 * charge, -0.65 - 0.20 * charge)
			contact_pose = Vector3(0.175, 0.59, 1.18)
			carry = Vector3(0.108, 1.20, 0.76)
			# Fully loaded before the gate. Release still follows the
			# unchanged authority timestamp when the player lets go.
			if t < release:
				return Vector3.ZERO.lerp(load_pose, smoothstep(0.0, release - 0.014, t))
		&"thrust":
			load_pose = Vector3(0.082, -0.35, -0.48)
			contact_pose = Vector3(0.095, 0.12, 0.87)
			carry = Vector3(0.049, 0.05, 0.45)
		&"spin":
			load_pose = Vector3(0.095, -1.07, -0.23)
			contact_pose = Vector3(0.070, 1.16, 0.29)
			carry = Vector3(0.037, 1.52, 0.22)
		&"charge_slam":
			load_pose = Vector3(0.075 + charge * 0.041, -0.29, -0.82)
			contact_pose = Vector3(0.184, 0.08, 1.08)
			carry = Vector3(0.119, 0.16, 0.81)
		&"throw":
			load_pose = Vector3(0.064 + charge * 0.026, -0.63, -0.46)
			var launch := Vector3(0.058, 0.30, 0.71)
			carry = Vector3(0.044, 0.51, 0.41)
			var recoil := clampf(release + 0.055, release + 0.001, follow - 0.001)
			if t < release * 0.68:
				return Vector3.ZERO.lerp(load_pose, smoothstep(0.0, release * 0.68, t))
			if t < release:
				return load_pose.lerp(launch, smoothstep(release * 0.68, release, t))
			if t < recoil:
				return launch.lerp(Vector3(0.082, 0.13, 0.14), smoothstep(release, recoil, t))
			if t < follow:
				return Vector3(0.082, 0.13, 0.14).lerp(carry, smoothstep(recoil, follow, t))
			return carry.lerp(Vector3.ZERO, smoothstep(follow, w + a + r, t))
	if t < release:
		return Vector3.ZERO.lerp(load_pose, smoothstep(0.0, release, t))
	if t < contact_peak:
		return load_pose.lerp(contact_pose, smoothstep(release, contact_peak, t))
	if t < follow:
		return contact_pose.lerp(carry, smoothstep(contact_peak, follow, t))
	return carry.lerp(Vector3.ZERO, smoothstep(follow, w + a + r, t))

func end_time(recipe: Dictionary) -> float:
	return float(recipe.markers.RecoverEnd)

func _double_drive(t: float, recipe: Dictionary) -> float:
	var pulse := 0.0
	for window: Array in recipe.strike_windows:
		var peak: float = window[1]
		var opens: float = window[0]
		pulse = maxf(pulse, smoothstep(opens - 0.014, peak, t) * (1.0 - smoothstep(peak, float(window[2]) + 0.016, t)))
	return pulse

func _marker_wrist(tag: StringName, recipe: Dictionary, side: float, t: float, charge: float) -> Vector3:
	var marks: Dictionary = recipe.get("markers", {})
	var release := maxf(0.002, float(marks.get("Release", recipe.get("windup", 0.1))))
	var contact := maxf(release + 0.002, float(marks.get("ContactPeak", release + 0.05)))
	var follow := maxf(contact + 0.002, float(marks.get("FollowThrough", contact + 0.08)))
	var end := maxf(follow + 0.002, float(marks.get("RecoverEnd", follow + 0.16)))
	var rest := Vector3(side * 0.071, -0.237, -0.053)
	var load := rest
	var strike := rest
	var carry := rest
	match tag:
		&"double_thrust":
			load = Vector3(0.083,-0.13,0.225) if side > 0.0 else Vector3(-0.15,-0.14,-0.15)
			strike = Vector3(-0.036,-0.078,-0.338) if side > 0.0 else Vector3(-0.17,-0.11,0.105)
			return rest.lerp(load.lerp(strike, _double_drive(t, recipe)),
				smoothstep(0.0, release - 0.012, t) * (1.0 - smoothstep(follow, end, t)))
		&"charge_slash":
			load = Vector3(0.15,-0.24,0.12) if side > 0.0 else Vector3(0.225,-0.245,-0.20)
			strike = Vector3(-0.06,-0.134,-0.33) if side > 0.0 else Vector3(0.05,-0.12,-0.245)
			carry = Vector3(-0.255,0.035,-0.15) if side > 0.0 else Vector3(-0.115,-0.083,-0.21)
			if t < release:
				return rest.lerp(load, smoothstep(0.0, release - 0.014, t))
		&"thrust":
			load = Vector3(0.038, -0.145, 0.23) if side > 0.0 else Vector3(-0.15, -0.15, -0.17)
			strike = Vector3(-0.046, -0.072, -0.337) if side > 0.0 else Vector3(-0.18, -0.18, 0.113)
			carry = Vector3(0.018, -0.137, -0.211) if side > 0.0 else rest
		&"spin":
			load = Vector3(0.283, 0.026, 0.148) if side > 0.0 else Vector3(-0.105, -0.072, -0.23)
			strike = Vector3(0.266, 0.064, -0.182) if side > 0.0 else Vector3(-0.27, -0.061, 0.084)
			carry = Vector3(0.221, -0.133, -0.098) if side > 0.0 else Vector3(-0.23, -0.20, -0.03)
		&"charge_slam":
			load = Vector3(0.119, 0.275 + 0.065 * charge, -0.065) if side > 0.0 else Vector3(-0.18, 0.19, -0.092)
			strike = Vector3(0.048, -0.249, -0.233) if side > 0.0 else Vector3(-0.20, -0.18, -0.17)
			carry = Vector3(0.099, -0.197, -0.173) if side > 0.0 else Vector3(-0.16, -0.17, -0.10)
		&"throw":
			load = Vector3(0.153, 0.159 + 0.043 * charge, 0.197) if side > 0.0 else Vector3(-0.075, 0.006, -0.237)
			strike = Vector3(0.035, 0.074, -0.338) if side > 0.0 else Vector3(-0.216, -0.151, 0.113)
			carry = Vector3(0.153, -0.093, -0.121) if side > 0.0 else Vector3(-0.15, -0.181, 0.045)
			if t < release * 0.68:
				return rest.lerp(load, smoothstep(0.0, release * 0.68, t))
			if t < release:
				return load.lerp(strike, smoothstep(release * 0.68, release, t))
			if t < follow:
				return strike.lerp(carry, smoothstep(release, follow, t))
			return carry.lerp(rest, smoothstep(follow, end, t))
	if t < release:
		return rest.lerp(load, smoothstep(0.0, release, t))
	if t < contact:
		return load.lerp(strike, smoothstep(release, contact, t))
	if t < follow:
		return strike.lerp(carry, smoothstep(contact, follow, t))
	return carry.lerp(rest, smoothstep(follow, end, t))


func _wrist_target(shoulder: Vector3, body: Basis, side: float, speed: float, step: float, pose: Vector3, heavy: bool, thrust: bool, run: float) -> Vector3:
	var pump := side * step * speed
	var carry_bias := run * speed if side > 0.0 else 0.0
	var idle := Vector3(side * 0.075, -0.27 + run * speed * (0.065 + absf(pump) * 0.055) + carry_bias * 0.034,
		pump * lerpf(0.13, 0.22, run) * (1.0 - carry_bias * 0.28) - 0.056 - carry_bias * 0.038)
	var loaded := Vector3(side * 0.24, -0.08, 0.14)
	var contact_pose := Vector3(side * (0.075 if thrust else 0.28), -0.061, -0.30)
	var carried := Vector3(side * 0.17, -0.125, -0.23)
	if side < 0.0:
		loaded = Vector3(-0.13, -0.22, -0.20)
		contact_pose = Vector3(-0.23, -0.14, 0.063)
		carried = Vector3(-0.20, -0.22, 0.053)
	elif heavy:
		loaded.y = 0.10
	var attack_offset := loaded.lerp(contact_pose, clampf((pose.z + 0.32) / 1.32, 0.0, 1.0))
	var overshoot := clampf((pose.y - 0.2) * 2.0, 0.0, 0.65)
	attack_offset = attack_offset.lerp(carried, overshoot)
	return shoulder + body * idle.lerp(attack_offset, _attack_weight)


func _support_shift(center: Vector3, forward: Vector3, feet: Array, planted: Array) -> Vector3:
	var soles: Array[Vector3] = []
	for i in range(mini(2, mini(feet.size(), planted.size()))):
		if planted[i]:
			var point: Vector3 = feet[i]
			point.y = center.y
			soles.append(point)
	if soles.is_empty():
		return Vector3.ZERO
	var axis := forward.cross(Vector3.UP)
	var base := soles[0]
	if soles.size() == 2:
		# In the brief overlap, distribute extension instead of letting
		# whichever leg trails furthest pull the whole pelvis down.
		var along := soles[1] - soles[0]
		var u := clampf((center - soles[0]).dot(along) / maxf(along.length_squared(), 0.00001), 0.37, 0.63)
		base = soles[0].lerp(soles[1], u)
	var offset := center - base
	# Inner rectangle of the 0.202 x 0.348 m boot sole. In double stance
	# the rectangle can translate on the segment between the two soles.
	var fore := 0.164 if soles.size() == 1 else 0.048
	var clamped := axis * clampf(offset.dot(axis), -0.084, 0.084) + forward * clampf(offset.dot(forward), -fore, fore)
	return base + clamped - center


func _grounded_hip_drop(hip_world: Vector3, hip_basis: Basis, forward: Vector3, feet: Array, planted: Array, push_foot: int, push: float) -> float:
	var drop := 0.0
	var leg_reach := THIGH_LENGTH + SHIN_LENGTH - 0.009
	for index in range(mini(2, mini(feet.size(), planted.size()))):
		if not planted[index]:
			continue
		var side := -1.0 if index == 0 else 1.0
		var foot: Vector3 = feet[index]
		var to_ankle := Vector3.UP * ANKLE_HEIGHT - forward * SOLE_OFFSET
		if index == push_foot and push > 0.0:
			to_ankle = to_ankle.rotated(forward.cross(Vector3.UP), 0.20 * push)
		var ankle := foot + to_ankle
		var offset := hip_world + hip_basis.x * side * 0.135 - ankle
		var horizontal_squared := offset.x * offset.x + offset.z * offset.z
		var reachable_height := sqrt(maxf(leg_reach * leg_reach - horizontal_squared, 0.0))
		drop = maxf(drop, offset.y - reachable_height)
	return minf(drop, 0.135)


func _present_foot(index: int, hip: Vector3, logical_contact: Vector3, forward: Vector3, right: Vector3, side: float, planted: bool, ground_y: float, heel_push: float) -> void:
	# Drawing adapter only: an unreachable target shows a residual and never mutates
	# the logic anchor, its reach budget, or its plant / release events.
	var shoe_basis := Basis.looking_at(forward, Vector3.UP)
	if heel_push > 0.0:
		shoe_basis = shoe_basis.rotated(right, 0.20 * heel_push)
	if not planted:
		var lift_fraction := clampf((logical_contact.y - ground_y) / 0.10, 0.0, 1.0)
		shoe_basis = shoe_basis.rotated(right, -0.19 * lift_fraction)
	var ankle_to_sole := shoe_basis * Vector3(0.0, -ANKLE_HEIGHT, -SOLE_OFFSET)
	var desired_ankle := logical_contact - ankle_to_sole
	var along := desired_ankle - hip
	var ankle := hip + along.limit_length(THIGH_LENGTH + SHIN_LENGTH - 0.004)
	var knee := _elbow_or_knee(hip, ankle, THIGH_LENGTH, SHIN_LENGTH, forward + right * side * 0.16)
	_segment(_limb(&"thigh", index), hip, knee, forward, 0.03)
	_segment(_limb(&"calf", index), knee, ankle, forward, 0.032)
	_put(_limb(&"knee", index), knee, Basis.looking_at(forward, Vector3.UP))
	var sole_center := ankle + ankle_to_sole
	var boot_center := sole_center + shoe_basis.y * BOOT_HEIGHT * 0.5
	_put(_limb(&"boot", index), boot_center, shoe_basis)
	_put(_limb(&"boot_toe", index), sole_center + shoe_basis * Vector3(0.0, 0.041, -0.108), shoe_basis)
	visual_feet[index] = sole_center
	visual_contacts[index] = sole_center


func _present_gait_foot(index: int, hip: Vector3, frame: Dictionary, side: float) -> void:
	var forward: Vector3 = frame.forward
	var right := forward.cross(Vector3.UP)
	var shoe_basis := Basis.looking_at(forward, Vector3.UP).rotated(right, float(frame.pitch))
	var target_sole: Vector3 = frame.sole
	var pivot: Vector3 = frame.pivot_local
	var ankle_offset := Vector3(0.0, ANKLE_HEIGHT, SOLE_OFFSET)
	var ankle_goal := target_sole + shoe_basis * ankle_offset
	var ankle := hip + (ankle_goal - hip).limit_length(THIGH_LENGTH + SHIN_LENGTH - 0.004)
	var knee := _elbow_or_knee(hip, ankle, THIGH_LENGTH, SHIN_LENGTH, forward + right * side * 0.16)
	_segment(_limb(&"thigh", index), hip, knee, forward, 0.03)
	_segment(_limb(&"calf", index), knee, ankle, forward, 0.032)
	_put(_limb(&"knee", index), knee, Basis.looking_at(forward, Vector3.UP))
	var sole := ankle - shoe_basis * ankle_offset
	_put(_limb(&"boot", index), sole + shoe_basis.y * BOOT_HEIGHT * 0.5, shoe_basis)
	_put(_limb(&"boot_toe", index), sole + shoe_basis * Vector3(0.0, 0.041, -0.108), shoe_basis)
	visual_feet[index] = sole
	visual_contacts[index] = sole + shoe_basis * pivot


func _elbow_or_knee(origin: Vector3, target: Vector3, a: float, b: float, hint: Vector3) -> Vector3:
	var axis := origin.direction_to(target)
	if axis.is_zero_approx():
		axis = Vector3.DOWN
	var len := clampf(origin.distance_to(target), absf(a - b) + 0.001, a + b - 0.001)
	var along := (a * a - b * b + len * len) / (2.0 * len)
	var perpendicular := hint - axis * hint.dot(axis)
	if perpendicular.length_squared() < 0.001:
		var fallback := Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP
		perpendicular = fallback - axis * fallback.dot(axis)
	return origin + axis * along + perpendicular.normalized() * sqrt(maxf(a * a - along * along, 0.0))


func _limb(part_name: StringName, index: int) -> StringName:
	return StringName(String(part_name) + ("_left" if index == 0 else "_right"))


func _make_whitebox() -> void:
	# This neck links the raised head envelope without moving the shoulder
	# or changing the old rig; it is invisible in the legacy geometry.
	_add(&"neck", Vector3(0.139, 1.0, 0.14), PLASTER_MID)
	_parts[&"neck"].hide()
	_white(&"neck", Vector3(0.139, 1.0, 0.14), PLASTER_MID, LIMB_PROFILE)
	_white(&"waist", Vector3(0.27, 0.215, 0.235), PLASTER_MID, TORSO_PROFILE)
	_white(&"hip_blocks", Vector3(0.37, 0.195, 0.258), PLASTER_MID, TORSO_PROFILE)
	_white(&"chest", Vector3(0.465, 0.319, 0.292), PLASTER_LIGHT, TORSO_PROFILE)
	_white(&"collar", Vector3(0.306, 0.092, 0.244), PLASTER, TORSO_PROFILE)
	# Crown+face is one 0.40 m envelope from jaw to top of the hair cap.
	_white(&"head", Vector3(0.381, 0.394, 0.368), PLASTER_LIGHT, HEAD_PROFILE, Vector3.UP * -0.003)
	_white(&"hair_cap", Vector3(0.405, 0.132, 0.365), PLASTER_MID, HEAD_PROFILE)
	_white(&"hair_back", Vector3(0.352, 0.249, 0.132), PLASTER_MID, HEAD_PROFILE)
	_white(&"eye_left", Vector3(0.034, 0.025, 0.032), Color("736f64"), HEAD_PROFILE)
	_white(&"eye_right", Vector3(0.034, 0.025, 0.032), Color("736f64"), HEAD_PROFILE)
	_white(&"cape_upper", Vector3(0.427, 1.0, 0.056), PLASTER_DARK, CLOTH_PROFILE)
	_white(&"cape_tail", Vector3(0.35, 1.0, 0.048), PLASTER_MID, CLOTH_PROFILE)
	_white(&"braid_top", Vector3(0.107, 1.0, 0.102), PLASTER_DARK, LIMB_PROFILE)
	_white(&"braid_tip", Vector3(0.093, 1.0, 0.087), PLASTER_MID, LIMB_PROFILE)
	for i in range(2):
		_white(_limb(&"shoulder", i), Vector3(0.172, 0.155, 0.177), PLASTER, HEAD_PROFILE)
		_white(_limb(&"upper_arm", i), Vector3(0.136, 1.0, 0.137), PLASTER_MID, LIMB_PROFILE)
		_white(_limb(&"forearm", i), Vector3(0.147, 1.0, 0.138), PLASTER, LIMB_PROFILE)
		_white(_limb(&"hand", i), Vector3(0.167, 0.167, 0.143), PLASTER_LIGHT, HEAD_PROFILE)
		_white(_limb(&"thigh", i), Vector3(0.18, 1.0, 0.188), PLASTER_MID, LIMB_PROFILE)
		_white(_limb(&"knee", i), Vector3(0.166, 0.132, 0.155), PLASTER_DARK, HEAD_PROFILE)
		_white(_limb(&"calf", i), Vector3(0.184, 1.0, 0.187), PLASTER_MID, LIMB_PROFILE)
		_white(_limb(&"boot", i), Vector3(0.202, BOOT_HEIGHT, 0.348), PLASTER_DARK, BOOT_PROFILE)
		_white(_limb(&"boot_toe", i), Vector3(0.172, 0.085, 0.143), PLASTER_MID, HEAD_PROFILE)


func _white(key: StringName, size: Vector3, color: Color, profile: Array, offset := Vector3.ZERO) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	# x/z bevels keep distinct planar surfaces for cloth, leather, and
	# joints. The off-axis nose and bevel faces are legible at game size.
	var corners := [Vector2(0.34, -0.50), Vector2(0.50, -0.34), Vector2(0.50, 0.34), Vector2(0.34, 0.50),
		Vector2(-0.34, 0.50), Vector2(-0.50, 0.34), Vector2(-0.50, -0.34), Vector2(-0.34, -0.50)]
	var rings: Array[PackedVector3Array] = []
	for row: Vector3 in profile:
		var ring := PackedVector3Array()
		for c: Vector2 in corners:
			ring.append(Vector3(c.x * size.x * row.y, row.x * size.y, c.y * size.z * row.z) + offset)
		rings.append(ring)
	for j in range(rings.size() - 1):
		for k in range(corners.size()):
			var n := (k + 1) % corners.size()
			var a := rings[j][k]
			var b := rings[j][n]
			var c := rings[j + 1][n]
			var d := rings[j + 1][k]
			var radial := (a + b + c + d) * 0.25 - offset
			radial.y = 0.0
			_panel_triangle(mesh, a, b, c, radial)
			_panel_triangle(mesh, a, c, d, radial)
	for k in range(1, corners.size() - 1):
		_panel_triangle(mesh, rings[0][0], rings[0][k], rings[0][k + 1], Vector3.DOWN)
		var top := rings[-1]
		_panel_triangle(mesh, top[0], top[k], top[k + 1], Vector3.UP)
	_white_meshes[key] = mesh.commit()
	var clay := StandardMaterial3D.new()
	clay.albedo_color = color
	clay.roughness = 1.0
	_white_materials[key] = clay


func _panel_triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, exterior: Vector3) -> void:
	var n := (c - a).cross(b - a).normalized()
	if n.dot(exterior) < 0.0:
		_panel_triangle(st, a, c, b, exterior)
		return
	for point: Vector3 in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(point)


func _set_whitebox(value: bool) -> void:
	if _whitebox == value:
		return
	if value and _white_meshes.is_empty():
		_make_whitebox()
	_whitebox = value
	for key in _parts:
		var part: MeshInstance3D = _parts[key]
		part.mesh = _white_meshes[key] if value else _block_meshes[key]
		part.material_override = _silhouette_material if _silhouette else (_white_materials[key] if value else _materials[key])
	_parts[&"neck"].visible = value


func _add(part_name: StringName, dimensions: Vector3, color: Color) -> void:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	part.name = part_name
	part.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.19
	part.material_override = mat
	add_child(part)
	_parts[part_name] = part
	_materials[part_name] = mat
	_block_meshes[part_name] = box


func _put(part_name: StringName, at: Vector3, basis: Basis) -> void:
	var part: MeshInstance3D = _parts[part_name]
	part.global_transform = Transform3D(basis, at)


func _segment(part_name: StringName, a: Vector3, b: Vector3, forward: Vector3, overlap: float = 0.0) -> void:
	var segment := a - b
	var direction := segment.normalized() if segment.length_squared() > 0.000001 else Vector3.UP
	var back := -forward - direction * -forward.dot(direction)
	if back.length_squared() < 0.0001:
		back = Vector3.UP - direction * Vector3.UP.dot(direction)
	back = back.normalized()
	var basis := Basis(direction.cross(back), direction * (segment.length() + overlap), back)
	_put(part_name, (a + b) * 0.5, basis)
