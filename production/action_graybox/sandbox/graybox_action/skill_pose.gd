extends RefCounted
## Shared whitebox pose vocabulary. Entry/exit descriptions are authoring
## contracts; skill_feet.gd owns contact transitions and never writes root.
## No recipe identifiers are read here.

const LOWER := {
	"StartLoad": ["ground support", "loaded support or settle", "load, then release", "heel/ball", "intent"],
	"LungeStep": ["reachable front landing", "front support", "rear push to front absorb", "ball/toe to heel", "release"],
	"PushOff": ["weight on a shoe", "other support or takeoff", "bend, extend, unload", "ball/toe", "release"],
	"CrossStep": ["free step and crossing clearance", "opposite support", "one crossing swing", "ball to heel", "travel"],
	"SideStep": ["free reachable lateral step", "new side support", "weight transfer", "ball to heel", "travel"],
	"BackStep": ["free reachable rear step", "rear support", "rear swing, delayed load", "ball to heel", "aim"],
	"ChargeLoad": ["ground support", "charged support", "sink from current pose", "heel/ball", "aim"],
	"Takeoff": ["reachable support", "airborne", "sink, toe drive, tuck", "toe to free", "release"],
	"AirTuck": ["airborne", "airborne", "fold under pelvis", "free", "release"],
	"AirHangPose": ["airborne", "airborne or falling", "balance tuck and reach", "free", "release"],
	"LandAbsorb": ["ground crossing", "stable support", "extend to absorb and rise", "heel to ball", "travel"],
	"OrbitLeanDash": ["valid tangent and movement", "moving support or settle", "distance-driven running steps", "heel/ball/toe", "tangent"],
	"PoleVaultPlant": ["reachable plant and ground support", "airborne or settle", "press over plant and tuck", "ball/toe to free", "release"],
	"Settle": ["reachable support or trusted landing", "gait handoff", "collect free foot and recover", "heel/ball", "travel"],
}
const UPPER := {
	"Idle": ["neutral load", "neutral", "relaxed shoulders", "palm", "inherited"],
	"Drive": ["loaded hips or air balance", "extended then unloading", "hip/chest/shoulder/elbow/wrist", "push", "right rail"],
	"CounterDrive": ["absorbed force", "counter loaded then recover", "counterturn then send", "push", "right rail"],
	"Arc": ["loaded turning hip", "turn through", "shoulder then elbow and wrist", "guide", "declared arc"],
	"Down": ["raised guide or air balance", "low guide", "core counterturn, shoulder drop", "press", "declared down plane"],
	"Press": ["close guide", "brace then recover", "drop shoulder and close elbow", "press", "inherited"],
	"Scoop": ["hand free", "extended or released", "hip draw, shoulder open, wrist scoop", "scoop", "inherited"],
	"PairedGuide": ["both hands free", "paired or free", "both hands reach, primary leads", "paired", "right low"],
	"Flourish": ["guide free", "guide free", "shoulder turns then wrist roll", "guide", "declared arc"],
	"OrbitGuide": ["valid tangent", "outboard guide or release", "hip bank and outboard shoulder", "guide", "declared orbit"],
	"PoleVault": ["reachable pole plant", "unloaded or airborne", "two-arm press and hip rise", "paired", "declared vault plane"],
	"Recover": ["any actual pose", "neutral", "remove hand and shoulder drive", "blend", "inherited"],
}


static func _direction(v: Vector3, fallback: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized() if v.length_squared() > 0.00001 else fallback


static func _punch(u: float, enter: float, peak: float, tail: float) -> float:
	return smoothstep(enter, peak, u) * (1.0 - smoothstep(peak, tail, u))


static func _source(recipe: Dictionary, name: String, fallback: Vector3) -> Vector3:
	var candidate: Vector3 = recipe.get(name, fallback)
	return _direction(candidate, fallback)


static func lower(leg: String, u: float, bank: float, stride_phase: float) -> Vector4:
	# x: fore-aft shift; y: pelvis lift; z: pitch; w: bank.
	match leg:
		"StartLoad":
			return Vector4(0.065, -0.046, 0.13, 0.034) * _punch(u, 0.0, 0.35, 1.0)
		"LungeStep":
			return Vector4(0.089, -0.081, 0.24, 0.018) * _punch(u, 0.03, 0.45, 1.05)
		"PushOff":
			return Vector4(0.076, -0.041, 0.28, 0.025) * _punch(u, 0.0, 0.40, 1.03)
		"SideStep", "CrossStep":
			return Vector4(0.021, -0.049, 0.14, 0.095) * _punch(u, 0.0, 0.42, 1.0)
		"BackStep":
			return Vector4(-0.041, -0.037, 0.11, 0.035) * _punch(u, 0.02, 0.42, 1.03)
		"ChargeLoad":
			return Vector4(-0.065, -0.104, 0.15, 0.042) * smoothstep(0.0, 0.64, u)
		"Takeoff", "PoleVaultPlant":
			var drive := smoothstep(0.25, 0.82, u)
			return Vector4(0.064 * drive, -0.085 * _punch(u, 0.0, 0.27, 0.61) + 0.045 * drive, 0.23, bank * 0.09)
		"AirTuck", "AirHangPose":
			return Vector4(0.028, 0.028 - 0.019 * _punch(u, 0.15, 0.45, 0.85), 0.13, bank * 0.14)
		"LandAbsorb":
			return Vector4(0.055, -0.094, 0.18, bank * 0.09) * _punch(u, 0.0, 0.27, 1.0)
		"OrbitLeanDash":
			return Vector4(0.048, -0.046 + 0.038 * (1.0 - cos(stride_phase * TAU)), 0.28, -0.22 * bank)
		"Settle":
			return Vector4(0.019, -0.021, 0.071, 0.0) * _punch(u, 0.0, 0.29, 1.0)
	return Vector4.ZERO


static func sample(root: Vector3, facing: Vector3, move: Vector3, recipe: Dictionary) -> Dictionary:
	var f := _source(recipe, "facing", facing)
	var aim := _source(recipe, "aim", f)
	var upper := str(recipe.get("upper", "Idle"))
	var legs := str(recipe.get("legs", "StartLoad"))
	var u := clampf(float(recipe.get("phase", 0.0)), 0.0, 1.0)
	var v := clampf(float(recipe.get("upper_phase", u)), 0.0, 1.0)
	var mark := clampf(float(recipe.get("contact_mix", 0.0)), 0.0, 1.0)
	var side := 1.0 if int(recipe.get("side", 1)) >= 0 else -1.0
	var bank := clampf(float(recipe.get("bank", 0.0)), -1.0, 1.0)
	var stride := float(recipe.get("stride_phase", 0.0))
	var base := lower(legs, u, bank, stride)
	var mark_load := _punch(v, 0.0, 0.19, 0.38)
	var hip_drive := _punch(v, 0.12, 0.37, 0.88)
	var chest_drive := _punch(v, 0.19, 0.45, 0.93)
	var shoulder_send := _punch(v, 0.27, 0.51, 0.94)
	var arm_send := _punch(v, 0.30, 0.56, 0.97)
	var wrist_send := _punch(v, 0.35, 0.60, 0.99)
	var follow := _punch(v, 0.50, 0.72, 1.0)
	var gesture := str(recipe.get("gesture", UPPER.get(upper, UPPER.Idle)[3]))
	var armed := upper not in ["Idle", "Recover"]
	var broad := upper in ["Arc", "Flourish", "CounterDrive"]
	var drop := 0.0
	if upper in ["Press", "Down", "PoleVault"]:
		drop = 0.034 * shoulder_send
	var height := maxf(0.0, float(recipe.get("height_m", 0.0)))
	var turn := 0.0
	if armed:
		turn = side * (-0.16 * mark_load + (0.40 if broad else 0.25) * hip_drive + 0.12 * follow)
	var authored_hip := deg_to_rad(clampf(float(recipe.get("hip_yaw_deg", 0.0)), -52.0, 52.0))
	var hip_fwd := f.rotated(Vector3.UP, turn + authored_hip)
	var hip_right := hip_fwd.cross(Vector3.UP)
	var hip := Basis.looking_at(hip_fwd, Vector3.UP).rotated(hip_right, -base.z).rotated(hip_fwd, base.w)
	var twist_limit := deg_to_rad(clampf(float(recipe.get("yaw_limit_deg", 22.0)), 0.0, 55.0))
	var chest_twist := hip_fwd.signed_angle_to(aim, Vector3.UP) * 0.55
	if armed:
		chest_twist += side * ((0.24 if broad else 0.15) * chest_drive - 0.12 * mark_load)
	chest_twist = clampf(chest_twist, -twist_limit, twist_limit)
	var torso_fwd := hip_fwd.rotated(Vector3.UP, chest_twist)
	var lean := base.z * 0.72 + (0.10 * chest_drive if armed else 0.0) - 0.07 * mark
	var torso := Basis.looking_at(torso_fwd, Vector3.UP).rotated(torso_fwd.cross(Vector3.UP), -lean).rotated(torso_fwd, base.w * 0.70)
	var head_goal := torso_fwd.rotated(Vector3.UP, clampf(torso_fwd.signed_angle_to(aim, Vector3.UP), -0.43, 0.43))
	var head := Basis.looking_at(head_goal, Vector3.UP)
	head = head.rotated(head_goal.cross(Vector3.UP), -base.z * (0.45 if upper == "OrbitGuide" else 0.17))
	var center := root + Vector3.UP * (0.762 + height + base.y - (0.024 * mark_load if armed else 0.0))
	center += f * base.x + f.cross(Vector3.UP) * base.w * 0.20
	var compression := clampf(mark * (0.072 if upper in ["Arc", "Down"] else 0.049), 0.0, 0.072)
	var shoulders: Array[Vector3] = []
	var wrists: Array[Vector3] = []
	var wrist_rolls: Array[float] = []
	for i in range(2):
		var hand_side := -1.0 if i == 0 else 1.0
		var dominant := is_equal_approx(hand_side, side)
		var pair := gesture == "paired"
		var guide := shoulder_send * (1.0 if dominant or pair else 0.33)
		var extend := arm_send * (1.0 if dominant or pair else 0.36)
		var snap := wrist_send * (1.0 if dominant or pair else 0.32)
		var shift := Vector3(hand_side * (0.014 * guide), -drop * (1.0 if dominant or pair else 0.45), -0.044 * guide)
		var shoulder := Vector3(hand_side * 0.257, 0.375 - compression * 0.59, 0.001) + shift
		var arm := Vector3(hand_side * 0.024, -0.265, -0.049)
		var roll := 0.0
		if armed:
			match gesture:
				"push":
					arm += Vector3(hand_side * (0.055 * mark_load + 0.025 * extend), 0.214 * extend, -0.292 * extend + 0.09 * mark_load)
					roll = -hand_side * 0.28 * snap
				"press":
					arm += Vector3(-hand_side * 0.035 * guide, 0.116 * mark_load - 0.058 * extend, -0.236 * extend)
					roll = hand_side * 0.58 * snap
				"scoop":
					arm += Vector3(hand_side * (0.14 * mark_load + 0.08 * extend), 0.27 * arm_send - 0.06 * mark_load, -0.23 * extend)
					roll = -hand_side * 0.65 * snap
				"paired":
					arm += Vector3((side * 0.138 - hand_side * 0.15) * maxf(mark_load, extend), 0.14 * extend, -0.22 * extend + 0.075 * mark_load)
					roll = -hand_side * 0.29 * snap
				_:
					var swing := (-1.0 if broad else 1.0) * follow
					arm += Vector3(hand_side * (0.11 * extend + 0.075 * mark_load) + side * 0.072 * swing,
						0.157 * extend, -0.238 * extend + 0.08 * mark_load)
					roll = -hand_side * (0.42 * snap + 0.22 * follow)
			if upper == "OrbitGuide":
				arm = arm.lerp(Vector3(hand_side * (0.29 if dominant else 0.14), -0.075, -0.068), 0.76)
				roll += side * 0.31
			elif upper == "Down":
				arm += Vector3(hand_side * 0.06, 0.36 * mark_load - 0.063 * follow, -0.05)
			elif upper == "PoleVault":
				arm += Vector3(-hand_side * 0.025, -0.09 * follow, -0.064 * follow)
			elif upper == "Flourish":
				roll += side * sin(v * TAU) * 0.36
		arm += Vector3(0.0, 0.0, compression * (0.67 if dominant else 0.38))
		shoulders.append(shoulder)
		wrists.append(arm.limit_length(0.353))
		wrist_rolls.append(roll)
	var delayed_core := _punch(v - 0.13, 0.12, 0.40, 0.88) if armed else 0.0
	var tail := (-move.limit_length(5.0) * 0.044 + hip_right * side * delayed_core * 0.088).limit_length(0.23)
	var trail := (-move.limit_length(5.0) * 0.053 + hip_right * side * (_punch(v - 0.21, 0.12, 0.42, 0.85) if armed else 0.0) * 0.13).limit_length(0.27)
	return {"center":center,"hip":hip,"torso":torso,"head":head,"forward":torso_fwd,
		"shoulders":shoulders,"wrists":wrists,"rolls":wrist_rolls,
		"chest_compression_m":compression,"chest_twist_deg":rad_to_deg(chest_twist),"cape":tail,"braid":trail,
		"rear_push":(_punch(u, 0.06, 0.22, 0.58) if legs in ["PushOff","LungeStep","Takeoff","PoleVaultPlant"] else 0.0),
		"hip_drive":hip_drive if armed else 0.0,"chest_drive":chest_drive if armed else 0.0,"shoulder_drive":shoulder_send if armed else 0.0,
		"elbow_drive":arm_send if armed else 0.0,"wrist_drive":wrist_send if armed else 0.0,"follow":follow if armed else 0.0}


static func frame(root: Vector3, facing: Vector3, move: Vector3, recipe: Dictionary) -> Dictionary:
	var now := sample(root, facing, move, recipe)
	var previous: Dictionary = recipe.get("previous", {})
	var weight := smoothstep(0.0, 1.0, clampf(float(recipe.get("blend", 1.0)), 0.0, 1.0))
	if previous.is_empty() or weight >= 1.0:
		return now
	var source := previous.duplicate()
	# A transition blends relative shapes, not the authoritative altitude.
	source.height_m = recipe.get("height_m", 0.0)
	var old := sample(root, facing, move, source)
	for key in ["center","cape","braid"]:
		var p: Vector3 = old[key]
		now[key] = p.lerp(now[key], weight)
	for key in ["hip","torso","head"]:
		var b: Basis = old[key]
		now[key] = b.slerp(now[key], weight)
	# Slerping two whole-body orientations independently can momentarily
	# exceed the configured separation during a heading change. Clamp the
	# result relative to the blended hips, without moving the hips.
	var hip_f := _direction(-Basis(now.hip).z, facing)
	var chest_f := _direction(-Basis(now.torso).z, hip_f)
	var angle := hip_f.signed_angle_to(chest_f, Vector3.UP)
	var limit := deg_to_rad(clampf(float(recipe.get("yaw_limit_deg", 22.0)), 0.0, 55.0))
	var clamped := clampf(angle, -limit, limit)
	var torso: Basis = now.torso
	now.torso = torso.rotated(Vector3.UP, clamped - angle)
	now.forward = _direction(-Basis(now.torso).z, hip_f)
	now.chest_twist_deg = rad_to_deg(clamped)
	for i in range(2):
		var shoulder: Vector3 = old.shoulders[i]
		var wrist: Vector3 = old.wrists[i]
		now.shoulders[i] = shoulder.lerp(now.shoulders[i], weight)
		now.wrists[i] = wrist.lerp(now.wrists[i], weight)
		now.rolls[i] = lerpf(old.rolls[i], now.rolls[i], weight)
	now.chest_compression_m = lerpf(old.chest_compression_m, now.chest_compression_m, weight)
	return now
