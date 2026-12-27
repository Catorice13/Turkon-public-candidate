extends RefCounted
## 给导入的甜筒补上 GLB 带不过来的材质设置，并切换状态。材质按名字认：Cream、Cone、Ink、White、Eye、Snowball。

## 商场的灯光会把奶粉色洗成白色，和浅地砖混在一起，这里压掉一点绿和蓝。换别的房间要重看。
const TINT := Vector3(1.0, 0.76, 0.67)


static func body(root: Node3D, folder: String) -> void:
	var shader := Shader.new()
	shader.code = FileAccess.get_file_as_string(folder + "cream.gdshader")
	var smear := ImageTexture.create_from_image(Image.load_from_file(folder + "cream_spin.png"))
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var paint := mesh.mesh.surface_get_material(0) as StandardMaterial3D
		match paint.resource_name:
			"Cream":
				var cream := ShaderMaterial.new()
				cream.shader = shader
				cream.set_shader_parameter("smear", smear)
				cream.set_shader_parameter("tint", TINT)
				cream.set_shader_parameter("striped", mesh.name == "Swirl")
				mesh.material_override = cream
			"Snowball":
				paint.albedo_color = Color(TINT.x, TINT.y, TINT.z).linear_to_srgb()
			"Cone":
				var wafer := ShaderMaterial.new()
				wafer.shader = Shader.new()
				wafer.shader.code = FileAccess.get_file_as_string(folder + "wafer.gdshader")
				wafer.set_shader_parameter("knob", mesh.name == "Knob")
				mesh.material_override = wafer
			"Ink", "White":
				paint.vertex_color_use_as_albedo = true
	var skirt := root.find_child("Skirt", true, false) as Node3D
	if skirt != null: # 雪球也用这个函数，它没有裙摆
		skirt.visible = false


## 蓄力：上半截后仰拧紧，小尖弯成托住雪球的钩子。
static func lean(root: Node3D, amount: float) -> void:
	_key(root, "Swirl", "Lean", amount)


## 陀螺：open 是裙摆张开多少，blur 是转得多快。转起来以后五官淡掉，只剩一道横带。
static func spin(root: Node3D, open: float, blur: float) -> void:
	var skirt := root.find_child("Skirt", true, false) as MeshInstance3D
	skirt.visible = open > 0.001
	_key(root, "Skirt", "Open", open)
	(root.find_child("Swirl", true, false) as MeshInstance3D).material_override.set_shader_parameter("spin", blur)
	for part: String in ["Eye_L", "Eye_R", "Pupil_L", "Pupil_R", "Mouth"]:
		var mesh := root.find_child(part, true, false) as MeshInstance3D
		mesh.transparency = smoothstep(0.6, 0.95, blur) # 五官到快转满时才淡，免得慢转时发灰
		mesh.visible = blur < 0.94


## 转晕：小尖耷拉，嘴变成小波浪，两只眼珠朝不同方向。
static func dizzy(root: Node3D, amount: float) -> void:
	_key(root, "Swirl", "Droop", amount)
	_key(root, "Mouth", "Wave", amount)
	for eye: Array in [["Pupil_L", Vector3(0.018, -0.020, 0.0)], ["Pupil_R", Vector3(0.016, 0.022, 0.0)]]:
		var pupil := root.find_child(eye[0], true, false) as Node3D
		pupil.position = eye[1] * amount
		pupil.scale = Vector3.ONE.lerp(Vector3(0.70, 0.70, 0.86), amount)


static func _key(root: Node3D, part: String, key: String, amount: float) -> void:
	var mesh := root.find_child(part, true, false) as MeshInstance3D
	mesh.set_blend_shape_value(mesh.find_blend_shape_by_name(key), amount)
