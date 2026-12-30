extends RefCounted
## 花生酱凝成的结晶：上下两头尖、腰上宽的菱形，有切面。屏障的每一片、崩出去的碎渣、小青团头顶那片都是它；花生之心的水晶壳也用这个外形，另换透明的材质。
## 中心在原点，半高 0.72 米，腰上半宽 0.43 米。

const SHADER = preload("crystal.gdshader")
const TALL := 0.72
const WIDE := 0.43
## 从上到下几圈：[离中心多高, 多宽]，都是占满时的几成。中间那道窄棱是腰，上下各折一次，切面才分得出层次。
const RINGS := [[0.52, 0.58], [0.07, 1.0], [-0.07, 1.0], [-0.60, 0.50]]
## 四条竖棱各削掉一窄条，左右各偏多少弧度。
const BEVEL := 0.19

static var _mesh: ArrayMesh


static func mesh() -> ArrayMesh:
	if _mesh == null:
		_mesh = _cut()
	return _mesh


static func skin() -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = SHADER
	return paint


static func _cut() -> ArrayMesh:
	var rows: Array[PackedVector3Array] = []
	for ring: Array in RINGS:
		var row := PackedVector3Array()
		for k in 8:
			var turn := PI * 0.5 * (k / 2) + PI * 0.25 + (BEVEL if k % 2 == 1 else -BEVEL)
			# 每条棱差一点，不像车出来的。
			var off := 1.0 + 0.035 * sin(k * 2.7 + ring[0] * 5.0)
			row.append(Vector3(cos(turn) * WIDE * ring[1] * off, ring[0] * TALL, sin(turn) * WIDE * ring[1] * off))
		rows.append(row)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var face := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		var out := (c - a).cross(b - a).normalized()
		points.append_array([a, b, c])
		normals.append_array([out, out, out])
	for k in 8:
		var n := (k + 1) % 8
		face.call(Vector3.UP * TALL, rows[0][k], rows[0][n])
		for i in rows.size() - 1:
			face.call(rows[i][k], rows[i + 1][k], rows[i][n])
			face.call(rows[i][n], rows[i + 1][k], rows[i + 1][n])
		face.call(rows[-1][k], Vector3.DOWN * TALL, rows[-1][n])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
