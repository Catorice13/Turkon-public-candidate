extends Node3D
## 墨影：把任意一组模型此刻的样子留在原地，过一会儿散掉。
## 不认角色也不认招式，谁要用就调 leave()。影分身冲刺用它，以后道具的残影和木偶分身也用它。
## 影子共用原来的网格，只另存一份骨架姿势；备好以后反复使用，不新建东西。

const INK = preload("shade.gdshader")
## 同时最多几道，再多就收回最早的。
const MOST := 8

class Shade:
	extends RefCounted
	var parts: Array[MeshInstance3D] = []
	## 原来的模型，和各自的骨架副本（没有骨架的是空）。
	var from: Array[MeshInstance3D] = []
	var bones := {}
	var age := INF
	## 先原样留多久，再用多久散开（秒）。
	var stay := 0.0
	var fade := 0.3

var _shades: Array[Shade] = []
var _next := 0
static var _paint: ShaderMaterial


## 留下一道影子。meshes 是要照着留影的模型；先留 stay 秒，再用 fade 秒散开。
func leave(meshes: Array[MeshInstance3D], stay: float, fade := 0.35, tint := Color(0.17, 0.23, 0.26)) -> void:
	var shade := _take(meshes)
	shade.age = 0.0
	shade.stay = stay
	shade.fade = maxf(fade, 0.02)
	for skeleton: Skeleton3D in shade.bones:
		var copy: Skeleton3D = shade.bones[skeleton]
		copy.global_transform = skeleton.global_transform
		for i in skeleton.get_bone_count():
			copy.set_bone_pose(i, skeleton.get_bone_pose(i))
	for i in shade.parts.size():
		if shade.from[i].skin == null:
			shade.parts[i].global_transform = shade.from[i].global_transform
		shade.parts[i].visible = true
		shade.parts[i].set_instance_shader_parameter(&"tint", tint)
		shade.parts[i].set_instance_shader_parameter(&"age", 0.0)


func present(delta: float) -> void:
	for shade in _shades:
		if gone(shade):
			continue
		shade.age += delta
		for part in shade.parts:
			part.visible = not gone(shade)
			part.set_instance_shader_parameter(&"age", clampf((shade.age - shade.stay) / shade.fade, 0.0, 1.0))


static func gone(shade: Shade) -> bool:
	return shade.age >= shade.stay + shade.fade


## 现在有几道还看得见。
func count() -> int:
	return _shades.filter(func(s: Shade) -> bool: return not gone(s)).size()


func clear() -> void:
	for shade in _shades:
		shade.age = INF
		for part in shade.parts:
			part.visible = false


func _take(meshes: Array[MeshInstance3D]) -> Shade:
	if _shades.size() < MOST:
		_shades.append(_build(meshes))
		return _shades[-1]
	_next = (_next + 1) % MOST
	if _shades[_next].from != meshes:
		# 换了衣服或武器，照新的重做一份。
		for node: Node in _shades[_next].parts + _shades[_next].bones.values():
			node.queue_free()
		_shades[_next] = _build(meshes)
	return _shades[_next]


func _build(meshes: Array[MeshInstance3D]) -> Shade:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = INK
	var shade := Shade.new()
	shade.from = meshes.duplicate()
	for mesh in meshes:
		var part := MeshInstance3D.new()
		part.mesh = mesh.mesh
		part.material_override = _paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visible = false
		shade.parts.append(part)
		var skeleton := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D if mesh.skin != null else null
		if skeleton == null:
			add_child(part)
			continue
		if not shade.bones.has(skeleton):
			shade.bones[skeleton] = _copy(skeleton)
			add_child(shade.bones[skeleton])
		shade.bones[skeleton].add_child(part)
		part.transform = skeleton.global_transform.affine_inverse() * mesh.global_transform
		part.skin = mesh.skin
		part.skeleton = NodePath("..")
	return shade


static func _copy(skeleton: Skeleton3D) -> Skeleton3D:
	var copy := Skeleton3D.new()
	for i in skeleton.get_bone_count():
		copy.add_bone(skeleton.get_bone_name(i))
	for i in skeleton.get_bone_count():
		copy.set_bone_parent(i, skeleton.get_bone_parent(i))
		copy.set_bone_rest(i, skeleton.get_bone_rest(i))
	copy.motion_scale = skeleton.motion_scale
	return copy
