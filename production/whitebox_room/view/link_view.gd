extends MeshInstance3D
## 手与武器之间的牵引：木叶是风带，织丝者是丝线。只作画面。

const Performer = preload("res://players/look/performer.gd")
const LINK = preload("link.gdshader")
const STEPS := 9

var performer: Performer
var threads := false
static var _wind: ArrayMesh
static var _silk: ArrayMesh
var _paint := ShaderMaterial.new()
var _show := 0.0


func setup(owner_performer: Performer, use_threads: bool) -> void:
	performer = owner_performer
	threads = use_threads
	if _wind == null:
		_wind = _bundle(4)
		_silk = _bundle(6)
	mesh = _silk if threads else _wind
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint.shader = LINK
	_paint.set_shader_parameter("threads", threads)
	material_override = _paint
	hide()


func present(delta: float, toward_camera: Vector3) -> void:
	var fighter := performer.fighter
	var busy := fighter.state == fighter.State.ATTACK or fighter.state == fighter.State.CHARGE
	_show = move_toward(_show, 1.0 if busy else (0.45 if threads else 0.18), delta * 6.0)
	visible = fighter.alive()
	if not visible:
		return
	var weapon := performer.weapon
	var hands := performer.pose.wrist
	custom_aabb = AABB(weapon.hub, Vector3.ZERO).expand(weapon.tip).expand(hands[0]).expand(hands[1]).grow(0.2)
	_paint.set_shader_parameter("wrist_a", hands[0])
	_paint.set_shader_parameter("wrist_b", hands[1])
	_paint.set_shader_parameter("hub", weapon.hub)
	_paint.set_shader_parameter("tip", weapon.tip)
	_paint.set_shader_parameter("eye", toward_camera)
	_paint.set_shader_parameter("motion", Vector3(_show, performer.clock, float(busy)))


## 顶点只存进度、左右边和线号。每个角色用自己的手腕与武器位置展开。
static func _bundle(count: int) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for strand in count:
		for i in STEPS + 1:
			var k := vertices.size()
			vertices.append(Vector3(float(i) / STEPS, -1, strand))
			vertices.append(Vector3(float(i) / STEPS, 1, strand))
			if i < STEPS:
				indices.append_array([k, k+1, k+3, k, k+3, k+2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var bundle := ArrayMesh.new()
	bundle.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return bundle
