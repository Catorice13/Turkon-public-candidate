extends Node3D
## 织丝者的占位木偶：与木叶不同的剪影和配色，等正式模型。

const Pose = preload("res://players/look/pose.gd")
const Models = preload("models.gd")

var meshes: Array[MeshInstance3D] = []
var _parts := {}


func _init() -> void:
	var robe := Models.paint(Color("8d86b8"), 0.65)
	var pale := Models.paint(Color("ece4f2"), 0.6)
	var skin := Models.paint(Color("f0cdb8"), 0.6)
	var hair := Models.paint(Color("e9e6f5"), 0.45)
	var ink := Models.paint(Color("2d2a44"), 0.5)
	_add("head", Models.ball(0.135), skin)
	_add("bun", Models.ball(0.085), hair)
	_add("hair", Models.ball(0.150), hair)
	for i in 2:
		_add("eye%d" % i, Models.ball(0.020), ink)
	_add("chest", _tube(0.105, 0.135, 0.26), robe)
	_add("sash", _tube(0.125, 0.112, 0.09), pale)
	_add("skirt", _tube(0.115, 0.26, 0.40), robe)
	for i in 2:
		_add("thigh%d" % i, _tube(0.055, 0.065, 1.0), ink)
		_add("shin%d" % i, _tube(0.045, 0.055, 1.0), pale)
		_add("foot%d" % i, _box(Vector3(0.09, 0.07, 0.22)), ink)
		_add("upper%d" % i, _tube(0.045, 0.040, 1.0), robe)
		_add("lower%d" % i, _tube(0.036, 0.075, 1.0), pale)
		_add("hand%d" % i, Models.ball(0.045), skin)


func _tube(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 20
	return mesh


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _add(id: String, mesh: Mesh, material: Material) -> void:
	var node := Models.part(mesh, material)
	add_child(node)
	meshes.append(node)
	_parts[id] = node


func apply(pose: Pose) -> void:
	var neck := pose.chest * Vector3(0, 0.13, 0)
	var crown := Transform3D(pose.head, neck + pose.head.y * 0.17)
	_parts.head.global_transform = crown
	_parts.hair.global_transform = crown.translated_local(Vector3(0, 0.030, 0.030))
	_parts.bun.global_transform = crown.translated_local(Vector3(0, 0.175, 0.05))
	for i in 2:
		_parts["eye%d" % i].global_transform = crown.translated_local(Vector3(-0.05 + 0.10 * i, -0.015, -0.128))
	_parts.chest.global_transform = pose.chest.translated_local(Vector3(0, -0.02, 0))
	_parts.sash.global_transform = Transform3D(pose.hips.basis.slerp(pose.chest.basis, 0.5), pose.hips.origin.lerp(pose.chest.origin, 0.42))
	_parts.skirt.global_transform = pose.hips.translated_local(Vector3(0, -0.10, 0))
	for i in 2:
		_stretch("thigh%d" % i, pose.knee[i], pose.hip[i])
		_stretch("shin%d" % i, pose.ankle[i], pose.knee[i])
		_parts["foot%d" % i].global_transform = Transform3D(pose.sole[i], pose.ankle[i]).translated_local(Vector3(0, -0.10, -0.045))
		_stretch("upper%d" % i, pose.elbow[i], pose.shoulder[i])
		_stretch("lower%d" % i, pose.wrist[i], pose.elbow[i])
		_parts["hand%d" % i].global_position = pose.wrist[i] + (pose.wrist[i] - pose.elbow[i]).normalized() * 0.04


func _stretch(id: String, bottom: Vector3, top: Vector3) -> void:
	var up := top - bottom
	var length := maxf(up.length(), 0.01)
	var y := up / length
	var x := y.cross(Vector3.FORWARD)
	x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT
	_parts[id].global_transform = Transform3D(Basis(x, y * length, x.cross(y)), (top + bottom) * 0.5)
