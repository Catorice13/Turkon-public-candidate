extends RefCounted

const Models = preload("../../whitebox_room/view/models.gd")
const GILT = preload("gilt.gdshader")
var coin: Mesh
var ingot: Mesh
var gilt := ShaderMaterial.new()


func _init(small := false) -> void:
	gilt.shader = GILT
	gilt.set_shader_parameter("game_distance",small)
	coin = _read("CoinPlay" if small else "Coin", Vector3(.36946,.04758,.36946))
	ingot = _read("IngotPlay" if small else "Ingot", Vector3(.65016,.14471,.32336))


func _read(id: String, expected: Vector3) -> Mesh:
	var src := Models.read("rewards/mint/exports/"+id+".glb")
	var part := src.find_child(id, true, false) as MeshInstance3D
	var mesh := part.mesh
	var bounds := mesh.get_aabb()
	var pose := part.transform
	src.free()
	assert(pose.is_equal_approx(Transform3D.IDENTITY))
	assert(bounds.get_center().length() < .0001 and bounds.size.distance_to(expected) < .0001)
	assert(mesh.get_surface_count() == 1 and mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR)
	print("MINT ", id, " ", bounds, " faces=",mesh.get_faces().size()/3)
	return mesh


func make(bar := false) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = ingot if bar else coin
	item.material_override = gilt
	return item


static func orient(bar: bool, angle: float) -> Basis:
	return Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, .38 if bar else PI*.5-.14)
