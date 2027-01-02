extends RefCounted
## 早市第二批三只共用：读正式模型、按名字找零件、迈步、头顶转圈的小东西。
## 模型只有顶点色，粗糙度在这里按材质名补上；顺带给小配料打上“不描边”的记号。

const M = preload("../models.gd")
const HOME := "enemies/morning_three/"
## 材质名 → 粗糙度。整体偏哑，只有汁、嫩豆腐和铁、铜略润。
const ROUGH := {"Glaze_Syrup": 0.36, "Glaze_Tofu": 0.46, "Glaze_Iron": 0.54, "Glaze_Brass": 0.46, "Glaze_Eye": 0.42}
## 名字里有这些的不描边：撒在面上的小东西、裂纹和平时藏着的零件。
const BITS := ["Sesame", "Crack", "Shard", "Osmanthus", "Scallion", "Shrimp", "Pickle", "Jujube", "Load", "Anise", "Leaf"]

var body: Node3D
## 名字 → 零件，和它原来的位置。
var part := {}
var rest := {}


func _init(file: String) -> void:
	body = M.read(HOME + file)
	if body == null:
		return
	for node: Node3D in body.find_children("*", "Node3D", true, false):
		var key := String(node.name)
		part[key] = node
		rest[key] = node.position
		var mesh := node as MeshInstance3D
		if mesh == null:
			continue
		for i in mesh.mesh.get_surface_count():
			var paint := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if paint != null and ROUGH.has(paint.resource_name):
				paint.roughness = ROUGH[paint.resource_name]
		for bit: String in BITS:
			if key.begins_with(bit):
				mesh.set_meta(&"skip_edge", true)


func show(key: String, on: bool) -> void:
	if part.has(key):
		part[key].visible = on


## 晕了就换成一圈圈的眼睛。
func dizzy(on: bool) -> void:
	show("EyesDizzy", on)
	show("Eyes", not on)
	show("EyeSpark", not on)


## 两只脚轮流抬。step 是 -1 到 1 的步子，tuck 是往身子里收几成。
func walk(step: float, high := 0.08, far := 0.07, tuck := 0.0) -> void:
	for side: float in [-1.0, 1.0]:
		var key := "FootL" if side > 0.0 else "FootR"
		var foot: Node3D = part[key]
		foot.visible = tuck < 0.95
		foot.position = rest[key] + Vector3(0, high * maxf(0.0, step * side), far * step * side) + Vector3(0, 0.22, 0) * tuck
		foot.scale = Vector3.ONE * (1.0 - 0.4 * tuck)


## 绕着头顶转的几个小东西，借用模型上已有的一块。
static func halo(source: MeshInstance3D, count: int, far: float, big: float) -> Node3D:
	var ring := Node3D.new()
	var mid := source.mesh.get_aabb().get_center()
	for i in count:
		var arm := Node3D.new()
		arm.position = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / count) * far
		arm.scale = Vector3.ONE * big
		var copy := MeshInstance3D.new()
		copy.mesh = source.mesh
		copy.position = -mid
		copy.set_meta(&"skip_edge", true)
		arm.add_child(copy)
		ring.add_child(arm)
	ring.hide()
	return ring


static func spin(ring: Node3D, time: float, high: float) -> void:
	ring.show()
	ring.position.y = high
	ring.rotation.y = time
	for i in ring.get_child_count():
		ring.get_child(i).position.y = 0.05 * sin(time * 1.7 + i * 2.1)
