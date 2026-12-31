extends RefCounted
## 泗寿司的正式模型：读入 GLB，把 GLB 带不过来的材质补上。材质按名字认，着色器都在这个文件夹里。
##   var one := Look.figure(&"mango_sushi")     一只寿司，正面朝 +Z，原点在脚下
##   Look.mood(one, &"Ready")                     换表情：Calm Ready Dizzy Rage Blank
##   Look.bare(one, true)                         头上的料掉了，只剩一点碎料（Scraps），表情自动换成 Blank
##   Look.rage(one, 1.0)                          料的边缘烤焦、透出火光
##   Look.bend(one, 左端, 右端, 压平)             只有鳗鱼用：两端往上弹多少（可以是负的），压平成冲浪板多少
##   var bit := Look.piece(&"BigRoe")             飞行物和餐罩，名字见 README

const FILES := {&"mango_sushi": "Mango", &"roe_sushi": "Roe", &"eel_sushi": "Eel", &"avocado_sushi": "Avocado"}
const MOODS: Array[StringName] = [&"Calm", &"Ready", &"Dizzy", &"Rage", &"Blank"]
const RICE = preload("rice.gdshader")
const FUZZ = preload("fuzz.gdshader")
const FLESH = preload("flesh.gdshader")
const ROE = preload("roe.gdshader")
const EEL = preload("eel.gdshader")
const NORI = preload("nori.gdshader")
const VEIL = preload("nori_veil.gdshader")
const EYE = preload("eye.gdshader")
const PIT = preload("pit.gdshader")
const AMBER = preload("amber.gdshader")
const DOME = preload("dome.gdshader")

## 海苔外面再叠几层半透明的噪点，0 是普通单层。换这个数要在第一次读模型之前。
static var veils := 0

## 饭团外面的短绒撑几层。
const FUZZ_LAYERS := 6

static var _scenes := {}
static var _paints := {}
static var _pictures := {}


static func figure(kind: StringName) -> Node3D:
	var out: Node3D = _scene(FILES[kind]).duplicate()
	bare(out, false)
	return out


static func piece(word: StringName) -> Node3D:
	var out: Node3D = _scene("Pieces").find_child(word, true, false).duplicate()
	out.transform = Transform3D.IDENTITY
	return out


static func mood(root: Node3D, word: StringName) -> void:
	for part: MeshInstance3D in root.find_child("Face", true, false).find_children("*", "MeshInstance3D", true, false):
		var at := String(part.name).rfind("_")
		part.visible = String(part.name).substr(at + 1) == word


static func bare(root: Node3D, off: bool) -> void:
	root.find_child("Topping", true, false).visible = not off
	root.find_child("Scraps", true, false).visible = off
	mood(root, &"Blank" if off else &"Calm")


static func rage(root: Node3D, amount: float) -> void:
	for part: MeshInstance3D in root.find_child("Topping", true, false).find_children("*", "MeshInstance3D", true, false):
		if part.material_override is ShaderMaterial:
			part.set_instance_shader_parameter("rage", amount)


static func bend(root: Node3D, left: float, right: float, flat := 0.0) -> void:
	for part: MeshInstance3D in root.find_child("Topping", true, false).find_children("*", "MeshInstance3D", true, false):
		if part.mesh.get_blend_shape_count() == 3:
			part.set("blend_shapes/Flat", flat)
			part.set("blend_shapes/LiftL", left)
			part.set("blend_shapes/LiftR", right)


static func forget() -> void:
	for scene: Node in _scenes.values():
		scene.free()
	_scenes.clear()
	_paints.clear()
	_pictures.clear()


static func _here() -> String:
	return ProjectSettings.globalize_path("res://").path_join("../production/enemies/sushi_four/").simplify_path() + "/"


static func _scene(file: String) -> Node3D:
	if not _scenes.has(file):
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		var got := document.append_from_file(_here() + file + ".glb", state)
		assert(got == OK, "读不到 %s.glb" % file)
		var scene: Node3D = document.generate_scene(state)
		for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			var word := part.mesh.surface_get_material(0).resource_name
			part.material_override = paint(word)
			if word in ["Guard", "Coat", "Glass", "Lamp"]:
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if part.name == &"ShellOut":
				part.sorting_offset = 0.5
		_scenes[file] = scene
	return _scenes[file]


static func paint(word: String) -> Material:
	if not _paints.has(word):
		_paints[word] = _make(word)
	return _paints[word]


static func _make(word: String) -> Material:
	match word:
		"Rice":
			return _fuzzy(_shade(RICE, {"grains": _picture("rice")}))
		"RoeRice":
			# 军舰的脸嵌在海苔窗里，绒毛要短，不能从海苔里钻出来。
			return _fuzzy(_shade(RICE, {"grains": _picture("rice_tub")}), {"reach": 0.014, "cell": 0.024, "bare_size": Vector2(0.001, 0.001)})
		"Hand":
			return _fuzzy(_shade(RICE, {"grains": _picture("rice_hand")}), {"reach": 0.026, "cell": 0.028, "bare_size": Vector2(0.001, 0.001)})
		"Mango":
			return _shade(FLESH)
		"Avocado":
			return _shade(FLESH, {"avocado": true})
		"Eel":
			return _shade(EEL, {"skin": _picture("eel_color"), "bumps": _picture("eel_normal")})
		"Nori":
			var base := _shade(NORI, {"sheet": _picture("nori")})
			var last := base
			for i in veils:
				last.next_pass = _shade(VEIL, {"sheet": _picture("nori"), "layer": i + 1.0, "layers": float(veils)})
				last = last.next_pass
				last.render_priority = i + 1
			return base
		"Roe":
			return _shade(ROE)
		"SmallRoe":
			# 哑一点、暗一点的缎面，里面透着炭火一样的芯：周围全是镜面，反而一眼认得出。
			return _shade(ROE, {"body": Color("d93a08"), "deep": Color("6e1002"), "core": Color("ff7a14"), "glow": Color("ff5a0c"), "core_size": 0.40, "core_ink": 0.9, "drift": 0.18, "gloss": 0.38, "shine": 0.40, "inner": 0.45, "ember": 1.35})
		"BigRoe":
			return _shade(ROE, {"body": Color("ff4a10"), "core": Color("5a0602"), "core_size": 0.46, "core_ink": 0.92, "drift": 0.14, "inner": 0.8})
		"Eye":
			return _shade(EYE)
		"Pit":
			return _shade(PIT)
		"Guard":
			return _shade(AMBER)
		"Coat":
			return _shade(AMBER, {"coat": true})
		"Glass":
			return _shade(DOME)
	var plain := StandardMaterial3D.new()
	match word:
		"Ink":
			_tone(plain, Color("24110a"), 0.16)
		"Mouth":
			_tone(plain, Color("4a0d0a"), 0.14)
		"Tooth":
			_tone(plain, Color("fffaf0"), 0.16)
			plain.emission_enabled = true
			plain.emission = Color("fff4e4")
			plain.emission_energy_multiplier = 0.10
		"Chrome":
			_tone(plain, Color("e6ebf0"), 0.09)
			plain.metallic = 0.95
		"Tyre":
			_tone(plain, Color("efe6d4"), 0.38)
		"Sauce":
			_tone(plain, Color("7a2a0c"), 0.10)
			plain.clearcoat_enabled = true
			plain.clearcoat = 1.0
		"Pulp":
			_tone(plain, Color("ff9d12"), 0.16)
			plain.clearcoat_enabled = true
		"Mash":
			_tone(plain, Color("a5bf38"), 0.30)
		"Skin":
			_tone(plain, Color("35641c"), 0.30)
			plain.clearcoat_enabled = true
			plain.clearcoat = 0.6
			plain.clearcoat_roughness = 0.12
		"Sesame":
			_tone(plain, Color("f3e2b8"), 0.35)
		"Star":
			_tone(plain, Color("ffc928"), 0.14)
			plain.emission_enabled = true
			plain.emission = Color("ffb400")
			plain.emission_energy_multiplier = 0.55
		"Lamp":
			_tone(plain, Color("cfeeff"), 0.3)
			plain.emission_enabled = true
			plain.emission = Color("bfe6ff")
			plain.emission_energy_multiplier = 1.8
	return plain


static func _tone(on: StandardMaterial3D, tint: Color, rough: float) -> void:
	on.albedo_color = tint
	on.roughness = rough


static func _shade(shader: Shader, values := {}) -> ShaderMaterial:
	var out := ShaderMaterial.new()
	out.shader = shader
	for key: String in values:
		out.set_shader_parameter(key, values[key])
	return out


## 给饭团套上短绒：一层层往外撑的 next_pass。
static func _fuzzy(base: ShaderMaterial, values := {}) -> ShaderMaterial:
	var last := base
	for i in FUZZ_LAYERS:
		var next := _shade(FUZZ, values)
		next.set_shader_parameter("layer", (i + 1.0) / FUZZ_LAYERS)
		last.next_pass = next
		last = next
	return base


static func _picture(word: String) -> ImageTexture:
	if not _pictures.has(word):
		var image := Image.load_from_file(_here() + "textures/" + word + ".png")
		image.generate_mipmaps()
		_pictures[word] = ImageTexture.create_from_image(image)
	return _pictures[word]
