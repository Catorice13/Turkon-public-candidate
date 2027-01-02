extends "morning.gd"
## 潜水肉夹馍、旋风春卷、烫嘴糖三角共用：模型在另一个文件夹，多几种材质，软的地方靠形变。

const FOLDER := "../morning_three_more/"
const MATTE := {"Glaze_Paper": 0.86, "Glaze_Sauce": 0.48, "Glaze_Sugar": 0.34}
## 嵌在身子里的小东西不描边。
const PLAIN := ["Meat", "Seam", "Blush", "Sugar"]

## "零件/形变" → 第几个。
var _shapes := {}


## tints：材质名 → 整体压一层什么颜色。
func _init(file: String, tints := {}) -> void:
	super(FOLDER + file)
	for key: String in part:
		var mesh := part[key] as MeshInstance3D
		if mesh == null:
			continue
		for i in mesh.mesh.get_surface_count():
			var paint := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if paint != null and MATTE.has(paint.resource_name):
				paint.roughness = MATTE[paint.resource_name]
			if paint != null and tints.has(paint.resource_name):
				paint.albedo_color = tints[paint.resource_name]
		for bit: String in PLAIN:
			if key.begins_with(bit):
				mesh.set_meta(&"skip_edge", true)


func flex(key: String, shape: String, amount: float) -> void:
	var mesh: MeshInstance3D = part[key]
	var word := key + "/" + shape
	if not _shapes.has(word):
		_shapes[word] = mesh.find_blend_shape_by_name(shape)
	if _shapes[word] >= 0:
		mesh.set_blend_shape_value(_shapes[word], amount)


## 一条通道往左往右用两个形变：正的用前一个，负的用后一个。
func sway(key: String, plus: String, minus: String, amount: float) -> void:
	flex(key, plus, maxf(amount, 0.0))
	flex(key, minus, maxf(-amount, 0.0))
