extends RefCounted
## 给木叶的模型换上手绘着色。模型自带的贴图照用，只换“怎么画”。
## 主题想要自己的画风时，把参数表传给 dress()，键名就是 muye_paint.gdshader 里的参数。

const PAINT = preload("muye_paint.gdshader")
const HEM = preload("muye_hem.gdshader")
const INK = preload("muye_ink.gdshader")
## 背后那块硬布披风，单独一件，可以整块拿掉。
const BACK_CLOAK := "Muye_BackCloak"
## 外衣两侧半透明的下摆，单独一件。
const COAT_HEM := "Muye_Hem"

static var _maps := {}


static func dress(model: Node3D, style := {}) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var source := mesh.mesh.surface_get_material(0) as BaseMaterial3D
		if source == null or source.albedo_texture == null:
			continue
		var paint := ShaderMaterial.new()
		var thin: bool = mesh.name == COAT_HEM
		paint.shader = HEM if thin else PAINT
		paint.set_shader_parameter("albedo_map", _map(source.albedo_texture, false))
		paint.set_shader_parameter("normal_map", _map(source.normal_texture, true))
		paint.set_shader_parameter("mask_map", _map(source.roughness_texture, false))
		var ink := ShaderMaterial.new()
		ink.shader = INK
		ink.set_shader_parameter("albedo_map", paint.get_shader_parameter("albedo_map"))
		for key: String in style:
			paint.set_shader_parameter(key, style[key])
			ink.set_shader_parameter(key, style[key])
		if style.get("width", 1.0) > 0.0 and not thin:
			paint.next_pass = ink
		mesh.material_override = paint


static func back_cloak(model: Node3D) -> MeshInstance3D:
	return model.find_child(BACK_CLOAK, true, false) as MeshInstance3D


## 运行时读进来的贴图没有逐级缩小的版本，缩到游戏大小会闪，这里补上。同一张只做一次。
static func _map(texture: Texture2D, bumps: bool) -> Texture2D:
	if texture == null:
		return null
	var image := texture.get_image()
	if image.has_mipmaps():
		return texture
	var key := texture.get_instance_id()
	if not _maps.has(key):
		image.generate_mipmaps(bumps)
		_maps[key] = ImageTexture.create_from_image(image)
	return _maps[key]


static func forget() -> void:
	_maps.clear()
