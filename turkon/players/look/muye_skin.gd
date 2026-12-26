extends "skeletal_skin.gd"
## 木叶正式模型的套法。姿势还是同一份 Pose，只是多照顾三件事：
## 肩、肘、髋、膝各有一根只转一半的辅助骨，把弯折摊到更长一段布上；
## 手臂只摆不拧，抬手时锁骨先分担一部分，手腕位置不变；
## 飘带和头发带弹性，飘带会绕开大腿。
## 权重和这里的数字是成对调出来的，改这里要连同 production/characters/muye 的模型一起重调。

const Mantle = preload("mist_mantle.gd")
const MuyePaint = preload("muye_paint.gd")

## 辅助骨：名字、上一节、下一节、下一节的末端、弯折时往内侧收的距离（米）。
const HALVES := [
	["upper_arm_half", "clavicle", "upper_arm", "forearm", 0.02],
	["forearm_half", "upper_arm", "forearm", "hand", 0.05],
	["thigh_half", "pelvis", "thigh", "shin", 0.02],
	["shin_half", "thigh", "shin", "foot", 0.04]]
## 锁骨分担多少抬臂。
const CLAVICLE := 0.22
## 根骨、末骨、回弹、阻尼、重力、粗细、是否躲开大腿。
const SOFT := [
	["cloak_2.C", "cloak_4.C", 0.9, 0.35, 0.35, 0.0, false],
	["cloak_2.L", "cloak_4.L", 0.9, 0.35, 0.35, 0.0, false],
	["cloak_2.R", "cloak_4.R", 0.9, 0.35, 0.35, 0.0, false],
	["hair_1.L", "hair_2.L", 1.6, 0.4, 0.35, 0.0, false],
	["hair_1.R", "hair_2.R", 1.6, 0.4, 0.35, 0.0, false],
	["tie_1", "tie_1c", 0.5, 0.3, 0.8, 0.015, true],
	["tie_2", "tie_2c", 0.5, 0.3, 0.8, 0.015, true],
	["tie_3", "tie_3c", 0.5, 0.3, 0.8, 0.015, true]]

## 背后的墨雾披风。设为假就穿回那块硬布，方便对照。
var misty := true
var mantle: Mantle

var _bones := {}
var _rest := {}
## 每根骨头相对静止姿势转了多少（骨架坐标）。
var _delta := {}


func setup(model: Node3D) -> void:
	super(model)
	for i in skeleton.get_bone_count():
		_bones[skeleton.get_bone_name(i)] = i
		_rest[skeleton.get_bone_name(i)] = skeleton.get_bone_global_rest(i)
	var cloth := MuyePaint.back_cloak(model)
	if cloth != null:
		cloth.visible = not misty
	if misty:
		mantle = Mantle.new()
		add_child(mantle)
		mantle.setup(skeleton)


## 每帧摆好姿势以后调用，让墨雾跟上。
func flow(delta: float) -> void:
	if mantle != null:
		mantle.present(delta)


func snap() -> void:
	if mantle != null:
		mantle.snap()


func _add_springs() -> void:
	var springs := SpringBoneSimulator3D.new()
	skeleton.add_child(springs)
	springs.setting_count = SOFT.size()
	for i in SOFT.size():
		var s: Array = SOFT[i]
		springs.set_root_bone_name(i, s[0])
		springs.set_end_bone_name(i, s[1])
		springs.set_stiffness(i, s[2])
		springs.set_drag(i, s[3])
		springs.set_gravity(i, s[4])
		springs.set_radius(i, s[5])
		springs.set_enable_all_child_collisions(i, s[6])
	for side: String in SIDES:
		var a := skeleton.get_bone_global_rest(skeleton.find_bone("thigh" + side))
		var b := skeleton.get_bone_global_rest(skeleton.find_bone("shin" + side))
		var leg := SpringBoneCollisionCapsule3D.new()
		springs.add_child(leg)
		leg.bone_name = "thigh" + side
		leg.radius = 0.085
		leg.height = a.origin.distance_to(b.origin) + 0.12
		leg.position_offset = a.affine_inverse() * ((a.origin + b.origin) * 0.5)
		leg.rotation_offset = (a.basis.inverse() * Basis(Quaternion(Vector3.UP, (b.origin - a.origin).normalized()))).get_rotation_quaternion()


func apply(pose: Pose) -> void:
	_delta.clear()
	var world := skeleton.global_transform.affine_inverse()
	var hips := world.basis * pose.hips.basis * FLIP
	var chest := world.basis * pose.chest.basis * FLIP
	var head := world.basis * pose.head * FLIP
	var root := _at("root")
	skeleton.set_bone_pose_position(_bones["pelvis"], root.affine_inverse() * (world * pose.hips.origin))
	_set_turn("pelvis", hips)
	_set_turn("spine_01", hips.slerp(chest, 0.33))
	_set_turn("spine_02", hips.slerp(chest, 0.66))
	_set_turn("chest", chest)
	_set_turn("neck", chest.slerp(head, 0.5))
	_set_turn("head", head)
	for i in 2:
		_leg(SIDES[i], world.basis * (pose.knee[i] - pose.hip[i]), world.basis * (pose.ankle[i] - pose.knee[i]), world.basis * pose.sole[i])
		var bulge := pose.elbow[i] - (pose.shoulder[i] + pose.wrist[i]) * 0.5
		if bulge.length() < 0.02:
			bulge = pose.chest.basis.z
		_arm(SIDES[i], chest, world * pose.shoulder[i], world * pose.elbow[i], world * pose.wrist[i], world.basis * bulge)


## 左右轴始终跟着脚掌的左右。原来用“脚尖朝向”定扭转，大腿抬平时会突然翻面。
func _leg(side: String, thigh: Vector3, shin: Vector3, sole: Basis) -> void:
	var a := _hinge(thigh, sole.x) * _hinge(_span("thigh" + side, "shin" + side), Vector3.LEFT).transposed()
	var b := _hinge(shin, sole.x) * _hinge(_span("shin" + side, "foot" + side), Vector3.LEFT).transposed()
	_half(HALVES[2], side, a)
	_set_turn("thigh" + side, a)
	_half(HALVES[3], side, b)
	_set_turn("shin" + side, b)
	_set_turn("foot" + side, sole * FLIP)


func _arm(side: String, chest: Basis, shoulder: Vector3, elbow: Vector3, wrist: Vector3, bulge: Vector3) -> void:
	var rest := _span("upper_arm" + side, "forearm" + side).normalized()
	var turn := Basis(Quaternion.IDENTITY.slerp(_swing(rest, (chest.transposed() * (elbow - shoulder)).normalized()), CLAVICLE))
	var base := chest * turn
	_set_turn("clavicle" + side, base)
	# 肩点跟着锁骨挪了，手腕不动，手肘重新求解。
	var out := _span("clavicle" + side, "upper_arm" + side)
	var from := shoulder + chest * (turn * out - out)
	var solved := Pose.bend(from, wrist, (elbow - shoulder).length(), (wrist - elbow).length(), bulge)
	var upper := base * Basis(_swing(rest, (base.transposed() * (solved[0] - from)).normalized()))
	_half(HALVES[0], side, upper)
	_set_turn("upper_arm" + side, upper)
	var lower := upper * Basis(Quaternion(_span("forearm" + side, "hand" + side).normalized(), (upper.transposed() * (solved[1] - solved[0])).normalized()))
	_half(HALVES[1], side, lower)
	_set_turn("forearm" + side, lower)
	_set_turn("hand" + side, lower)


## 上臂从静止方向摆到 want，不带拧转。快到正上方时最短路径会来回跳，改成从身前抬上去。
static func _swing(rest: Vector3, want: Vector3) -> Quaternion:
	var angle := rest.angle_to(want)
	var axis := rest.cross(want) + rest.cross(Vector3.BACK).normalized() * 0.8 * smoothstep(1.75, 3.15, angle)
	if axis.length() < 0.000001:
		return Quaternion.IDENTITY
	var first := Quaternion(axis.normalized(), angle)
	return Quaternion((first * rest).normalized(), want) * first


func _half(half: Array, side: String, child: Basis) -> void:
	var name_: String = half[0] + side
	var above: String = half[1] if half[1] == "pelvis" else half[1] + side
	var parent: Basis = _delta[above]
	var local := (parent.transposed() * child).get_rotation_quaternion()
	_set_turn(name_, parent * Basis(Quaternion.IDENTITY.slerp(local, 0.5)))
	var limb := _span(half[2] + side, half[3] + side)
	var inward := parent * (local * limb - limb)
	var shift: Vector3 = inward.normalized() * half[4] * sin(local.get_angle() * 0.5) if inward.length() > 0.0001 else Vector3.ZERO
	var bone: int = _bones[name_]
	var frame := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone))
	skeleton.set_bone_pose_position(bone, skeleton.get_bone_rest(bone).origin + frame.basis.inverse() * shift)


func _set_turn(bone_name: String, delta: Basis) -> void:
	_delta[bone_name] = delta
	var bone: int = _bones[bone_name]
	var above := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis
	skeleton.set_bone_pose_rotation(bone, (above.inverse() * delta * _rest[bone_name].basis).get_rotation_quaternion())


func _at(bone_name: String) -> Transform3D:
	return skeleton.get_bone_global_pose(_bones[bone_name])


func _span(from: String, to: String) -> Vector3:
	return _rest[to].origin - _rest[from].origin


static func _hinge(along: Vector3, right: Vector3) -> Basis:
	var y := along.normalized()
	var x := (right - y * right.dot(y)).normalized()
	return Basis(x, y, x.cross(y))
