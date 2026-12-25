extends Node3D
## 把 Pose 套到带骨骼的模型上。模型静止时面向 +Z。

const Pose = preload("pose.gd")
const FLIP := Basis(Vector3.UP, PI)
const SIDES := [".L", ".R"]
const SPRINGS := [
	["cloak_2.C", "cloak_4.C", 0.9, 0.35], ["cloak_2.L", "cloak_4.L", 0.9, 0.35], ["cloak_2.R", "cloak_4.R", 0.9, 0.35],
	["hair_1.L", "hair_2.L", 1.6, 0.4], ["hair_1.R", "hair_2.R", 1.6, 0.4]]

var skeleton: Skeleton3D
var meshes: Array[MeshInstance3D] = []


func setup(model: Node3D) -> void:
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		meshes.append(mesh)
	_add_springs()


func _add_springs() -> void:
	var usable := SPRINGS.filter(func(s: Array) -> bool: return skeleton.find_bone(s[0]) >= 0)
	if usable.is_empty():
		return
	var springs := SpringBoneSimulator3D.new()
	skeleton.add_child(springs)
	springs.setting_count = usable.size()
	for i in usable.size():
		springs.set_root_bone_name(i, usable[i][0])
		springs.set_end_bone_name(i, usable[i][1])
		springs.set_stiffness(i, usable[i][2])
		springs.set_drag(i, usable[i][3])
		springs.set_gravity(i, 0.35)


func apply(pose: Pose) -> void:
	var hips := pose.hips.basis * FLIP
	var chest := pose.chest.basis * FLIP
	var head := pose.head * FLIP
	var pelvis := skeleton.find_bone("pelvis")
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(pelvis))
	skeleton.set_bone_pose_position(pelvis, parent.affine_inverse() * (skeleton.global_transform.affine_inverse() * pose.hips.origin))
	_turn("pelvis", hips)
	_turn("spine_01", hips.slerp(chest, 0.33))
	_turn("spine_02", hips.slerp(chest, 0.66))
	_turn("chest", chest)
	_turn("neck", chest.slerp(head, 0.5))
	_turn("head", head)
	for i in 2:
		var side: String = SIDES[i]
		var knees := pose.sole[i] * Vector3.FORWARD
		_aim("thigh" + side, "shin" + side, pose.knee[i] - pose.hip[i], Vector3.BACK, knees)
		_aim("shin" + side, "foot" + side, pose.ankle[i] - pose.knee[i], Vector3.BACK, knees)
		_turn("foot" + side, pose.sole[i] * FLIP)
		var bulge := pose.elbow[i] - (pose.shoulder[i] + pose.wrist[i]) * 0.5
		if bulge.length() < 0.02:
			bulge = pose.chest.basis.z
		_aim("upper_arm" + side, "forearm" + side, pose.elbow[i] - pose.shoulder[i], Vector3.FORWARD, bulge)
		var lower := _aim("forearm" + side, "hand" + side, pose.wrist[i] - pose.elbow[i], Vector3.FORWARD, bulge)
		_turn("hand" + side, lower)


func _turn(bone_name: String, delta: Basis) -> void:
	var bone := skeleton.find_bone(bone_name)
	var parent := skeleton.get_bone_parent(bone)
	var above := skeleton.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	var local := above.inverse() * skeleton.global_basis.inverse() * delta * skeleton.get_bone_global_rest(bone).basis
	skeleton.set_bone_pose_rotation(bone, local.get_rotation_quaternion())


## 让骨头指向给定方向，并用弯曲侧控制扭转。返回相对静止姿势的旋转。
func _aim(bone_name: String, child_name: String, direction: Vector3, rest_pole: Vector3, pole: Vector3) -> Basis:
	var a := skeleton.get_bone_global_rest(skeleton.find_bone(bone_name)).origin
	var b := skeleton.get_bone_global_rest(skeleton.find_bone(child_name)).origin
	var delta := _frame(direction, pole) * _frame(b - a, rest_pole).transposed()
	_turn(bone_name, delta)
	return delta


static func _frame(along: Vector3, pole: Vector3) -> Basis:
	var y := along.normalized()
	var x := y.cross(pole)
	x = x.normalized() if x.length() > 0.001 else y.cross(Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))
