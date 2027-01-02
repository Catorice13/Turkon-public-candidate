extends RefCounted
## 复活演出里两个人的身体动作。每个部位各有一条曲线，按步数取值，所以动作是连着的，不会走一格停一下。
## 数字都在“人站着、脸朝 -z、两脚中间是原点”的坐标里，单位米和弧度。

const Pose = preload("res://players/look/pose.gd")
const Build = preload("res://players/look/build.gd")

## 倒影里的那个人：低头看着他，蹲下来用指尖碰水面，站直了翻上来，花开时浮起、张开手、抬头，再稳稳落下。
## drop 髋降多少，lean 上身前倾，nod 低头，lift 整个人离水多高；手脚是落点，toe 是脚尖往下绷多少。
const RISER := {
	"drop": [[0, 0.03], [40, 0.04], [52, 0.20], [61, 0.42], [68, 0.42], [78, 0.08], [90, 0.0], [118, 0.0], [133, 0.01], [140, 0.20], [145, 0.15], [156, 0.02]],
	"lean": [[0, 0.10], [40, 0.14], [61, 0.78], [68, 0.72], [80, -0.05], [104, -0.10], [118, -0.18], [131, -0.02], [140, 0.36], [156, 0.04]],
	"nod": [[0, 0.50], [22, 0.62], [44, 0.66], [61, 0.80], [68, 0.60], [82, -0.20], [104, -0.28], [118, -0.46], [131, -0.12], [140, 0.34], [156, 0.0]],
	"lift": [[0, 0.0], [99, 0.0], [108, 0.10], [119, 0.36], [126, 0.38], [134, 0.18], [139, 0.0], [156, 0.0]],
	"hand_r": [[0, Vector3(0.25, 0.77, 0.0)], [38, Vector3(0.25, 0.78, -0.03)], [51, Vector3(0.22, 0.50, -0.34)], [61, Vector3(0.11, 0.045, -0.50)], [68, Vector3(0.11, 0.045, -0.50)],
		[80, Vector3(0.29, 0.84, -0.12)], [93, Vector3(0.33, 0.92, 0.06)], [106, Vector3(0.43, 1.05, 0.04)], [118, Vector3(0.50, 1.30, 0.02)], [130, Vector3(0.47, 1.10, -0.06)], [140, Vector3(0.42, 0.78, -0.16)], [156, Vector3(0.25, 0.77, -0.02)]],
	"hand_l": [[0, Vector3(-0.25, 0.77, 0.0)], [38, Vector3(-0.25, 0.78, 0.0)], [51, Vector3(-0.22, 0.64, -0.14)], [61, Vector3(-0.16, 0.47, -0.27)], [68, Vector3(-0.16, 0.47, -0.27)],
		[80, Vector3(-0.29, 0.84, -0.06)], [93, Vector3(-0.33, 0.92, 0.08)], [106, Vector3(-0.43, 1.02, 0.05)], [118, Vector3(-0.51, 1.22, 0.04)], [130, Vector3(-0.47, 1.06, -0.04)], [140, Vector3(-0.42, 0.80, -0.10)], [156, Vector3(-0.25, 0.77, 0.0)]],
	"foot_r": [[0, Vector3(0.13, 0, 0.0)], [48, Vector3(0.13, 0, 0.05)], [61, Vector3(0.14, 0.02, 0.25)], [68, Vector3(0.14, 0.02, 0.25)], [80, Vector3(0.10, 0, 0.03)], [104, Vector3(0.08, -0.04, 0.05)], [118, Vector3(0.07, -0.10, 0.11)], [132, Vector3(0.10, -0.03, 0.03)], [140, Vector3(0.17, 0, 0.07)], [156, Vector3(0.13, 0, 0.0)]],
	"foot_l": [[0, Vector3(-0.13, 0, 0.0)], [48, Vector3(-0.13, 0, -0.04)], [61, Vector3(-0.13, 0, -0.17)], [68, Vector3(-0.13, 0, -0.17)], [80, Vector3(-0.10, 0, 0.0)], [104, Vector3(-0.08, -0.03, 0.0)], [118, Vector3(-0.07, -0.06, 0.03)], [132, Vector3(-0.10, -0.02, 0.0)], [140, Vector3(-0.17, 0, -0.09)], [156, Vector3(-0.13, 0, 0.0)]],
	"toe_r": [[0, 0.0], [48, 0.1], [61, 0.60], [68, 0.55], [80, 0.15], [104, 0.5], [118, 0.9], [132, 0.45], [140, 0.0], [156, 0.0]],
	"toe_l": [[0, 0.0], [68, 0.0], [80, 0.10], [104, 0.45], [118, 0.75], [132, 0.40], [140, 0.0], [156, 0.0]],
}
## 倒下的那个人：翻下去的时候整个人是松的，头垂着，手脚拖在后面。
const FALLEN := {
	"drop": [[0, 0.16], [30, 0.06]], "lean": [[0, 0.45], [30, 0.16]], "nod": [[0, 0.85], [30, 0.70]], "lift": [[0, 0.0]],
	"hand_r": [[0, Vector3(0.24, 0.62, -0.20)], [30, Vector3(0.34, 0.86, -0.05)]], "hand_l": [[0, Vector3(-0.24, 0.62, -0.16)], [30, Vector3(-0.36, 0.92, 0.02)]],
	"foot_r": [[0, Vector3(0.12, 0, 0.10)], [30, Vector3(0.09, -0.02, 0.05)]], "foot_l": [[0, Vector3(-0.12, 0, -0.03)], [30, Vector3(-0.10, -0.02, -0.02)]],
	"toe_r": [[0, 0.5], [30, 0.6]], "toe_l": [[0, 0.3], [30, 0.5]],
}


## 曲线在第 step 步的值。中间按速度连续地过渡，头尾停住。
static func along(keys: Array, step: float) -> Variant:
	if step <= keys[0][0]:
		return keys[0][1]
	if step >= keys[-1][0]:
		return keys[-1][1]
	var i := 0
	while step >= keys[i + 1][0]:
		i += 1
	var a: Array = keys[i]
	var b: Array = keys[i + 1]
	var span: float = b[0] - a[0]
	var t: float = (step - a[0]) / span
	# 两边一上一下的转折点速度为零，免得冲过头，手不会插进水里。
	var out_speed: Variant = _speed(keys, i) * span
	var in_speed: Variant = _speed(keys, i + 1) * span
	var t2 := t * t
	var t3 := t2 * t
	return a[1] * (2.0 * t3 - 3.0 * t2 + 1.0) + out_speed * (t3 - 2.0 * t2 + t) + b[1] * (3.0 * t2 - 2.0 * t3) + in_speed * (t3 - t2)


static func _speed(keys: Array, i: int) -> Variant:
	if i == 0 or i == keys.size() - 1:
		return keys[i][1] * 0.0
	var before: Variant = (keys[i][1] - keys[i - 1][1]) / float(keys[i][0] - keys[i - 1][0])
	var after: Variant = (keys[i + 1][1] - keys[i][1]) / float(keys[i + 1][0] - keys[i][0])
	if before is Vector3:
		return Vector3(_calm(before.x, after.x), _calm(before.y, after.y), _calm(before.z, after.z))
	return _calm(before, after)


static func _calm(before: float, after: float) -> float:
	return 0.0 if before * after <= 0.0 else 2.0 * before * after / (before + after)


## 照着曲线在第 step 步摆好身体。frame 是脚下那一点和脸朝的方向。
static func shape(pose: Pose, build: Build, curves: Dictionary, step: float, frame: Transform3D, sway := 0.0) -> void:
	var drop: float = along(curves.drop, step)
	var lean: float = along(curves.lean, step)
	var nod: float = along(curves.nod, step)
	var lift: float = along(curves.lift, step)
	var up := Vector3.UP * (lift + sway)
	var hips := up + Vector3(0, build.hip_height - 0.035 - drop, drop * 0.22)
	pose.hips = Transform3D(Basis(Vector3.RIGHT, -lean * 0.45), hips)
	var chest := Basis(Vector3.RIGHT, -lean)
	pose.chest = Transform3D(chest, hips + chest.y * (build.chest_height - build.hip_height))
	pose.head = Basis(Vector3.RIGHT, -nod)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var hand: Vector3 = along(curves.hand_l if i == 0 else curves.hand_r, step)
		var foot: Vector3 = along(curves.foot_l if i == 0 else curves.foot_r, step)
		var toe: float = along(curves.toe_l if i == 0 else curves.toe_r, step)
		pose.hip[i] = pose.hips * Vector3(side * build.hip_half, 0, 0)
		var leg := Pose.bend(pose.hip[i], up + foot + Vector3.UP * build.ankle, build.thigh, build.shin, Vector3(side * 0.18, 0, -1.0))
		pose.knee[i] = leg[0]
		pose.ankle[i] = leg[1]
		pose.sole[i] = Basis(Vector3.RIGHT, -toe)
		pose.shoulder[i] = pose.chest * Vector3(build.shoulder.x * side, build.shoulder.y, build.shoulder.z)
		var arm := Pose.bend(pose.shoulder[i], up + hand, build.upper_arm, build.forearm, Vector3(side * 0.35, -0.25, 1.0))
		pose.elbow[i] = arm[0]
		pose.wrist[i] = arm[1]
	carry(pose, frame)


## 整个人按 by 搬一下，绕水面翻转也靠它。
static func carry(pose: Pose, by: Transform3D) -> void:
	pose.hips = by * pose.hips
	pose.chest = by * pose.chest
	pose.head = by.basis * pose.head
	for i in 2:
		for part: Array in [pose.hip, pose.knee, pose.ankle, pose.shoulder, pose.elbow, pose.wrist]:
			part[i] = by * part[i]
		pose.sole[i] = by.basis * pose.sole[i]


## 从 pose 往 to 过渡 k 成，写回 pose。
static func blend(pose: Pose, to: Pose, k: float) -> void:
	pose.hips = pose.hips.interpolate_with(to.hips, k)
	pose.chest = pose.chest.interpolate_with(to.chest, k)
	pose.head = pose.head.orthonormalized().slerp(to.head.orthonormalized(), k)
	for i in 2:
		for pair: Array in [[pose.hip, to.hip], [pose.knee, to.knee], [pose.ankle, to.ankle], [pose.shoulder, to.shoulder], [pose.elbow, to.elbow], [pose.wrist, to.wrist]]:
			pair[0][i] = pair[0][i].lerp(pair[1][i], k)
		pose.sole[i] = pose.sole[i].orthonormalized().slerp(to.sole[i].orthonormalized(), k)


static func copy(from: Pose, to: Pose) -> void:
	blend(to, from, 1.0)
