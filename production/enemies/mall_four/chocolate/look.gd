extends RefCounted
## 给导入的巧克力模型补上 GLB 带不过来的材质设置。材质按名字认：Chocolate、Foil、Eye、Ink。


static func body(root: Node3D) -> void:
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var paint := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			match paint.resource_name:
				"Chocolate", "Ink":
					paint.vertex_color_use_as_albedo = true
					# 商场的画面调色会把棕色压暗、推红（色相从 20 掉到 12 左右），这里补回来
					paint.albedo_color = Color(1.10, 1.31, 1.19)
					paint.roughness = 0.27
					paint.clearcoat_enabled = true
					paint.clearcoat = 0.4
					paint.clearcoat_roughness = 0.16 # 再低，格子的窄边会闪碎亮点
				"Foil":
					# 商场的反射偏灰蓝，金色会被带得发绿发暗，所以底色偏暖，再加一点点自发光。
					# 褶皱要加强：平的锡纸只反射一个方向，看着像饼干，不像金属。
					paint.albedo_color = Color(1.0, 0.79, 0.44)
					paint.metallic = 0.92
					paint.roughness = 0.2
					paint.normal_scale = 2.2
					paint.emission_enabled = true
					paint.emission = Color(1.0, 0.62, 0.2)
					paint.emission_energy_multiplier = 0.06


static func phantom(root: Node3D, folder: String, strength := 1.0) -> void:
	var depth := ShaderMaterial.new()
	depth.shader = _shader(folder + "phantom_depth.gdshader")
	var colour := _shader(folder + "phantom.gdshader")
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var old := mesh.mesh.surface_get_material(0) as StandardMaterial3D
		var paint := ShaderMaterial.new()
		paint.shader = colour
		paint.render_priority = 1
		paint.set_shader_parameter("kind", {"Chocolate": 0, "Foil": 1, "Ink": 2, "Eye": 3}[old.resource_name])
		paint.set_shader_parameter("picture", old.albedo_texture)
		paint.set_shader_parameter("creases", old.normal_texture)
		mesh.material_override = depth.duplicate()
		mesh.material_override.next_pass = paint
		mesh.set_instance_shader_parameter("strength", strength)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _shader(path: String) -> Shader:
	var shader := Shader.new()
	shader.code = FileAccess.get_file_as_string(path)
	return shader
