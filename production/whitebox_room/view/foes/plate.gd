extends RefCounted
## 屏障的一层：一块立着的花生酱色水晶片，高宽各 1 米，朝外是 +Z。
## 它本来就由六大块拼成，拼缝平时看不见；挨打时裂纹沿着拼缝亮起来，碎的时候就从这些缝里散开。
## 整片和碎块用同一份网格，由着色器挑出要画的那一块。

const SHADER = preload("plate.gdshader")
## 外圈六个角，从顶上顺着转。上尖下窄，左右不一样宽，像敲出来的。
const RIM := [Vector2(0.05, 0.50), Vector2(0.45, 0.20), Vector2(0.37, -0.27), Vector2(-0.05, -0.50), Vector2(-0.41, -0.22), Vector2(-0.44, 0.25)]
## 裂纹从这一点往外走，打在正中偏上。
const HUB := Vector2(0.03, 0.08)
## 正中、半路、边上各多厚；背面往里凹多少。
const THICK := Vector3(0.155, 0.105, 0.045)
const BACK := 0.05
## 半路那几个折点往旁边错开多少，裂纹才不是笔直的。
const JOG := [0.05, -0.04, 0.045, -0.05, 0.04, -0.045]
const PIECES := 6

static var _mesh: ArrayMesh
## 每块的重心，散开时绕着它翻。
static var _hearts: Array[Vector3] = []


static func mesh() -> ArrayMesh:
	if _mesh == null:
		_mesh = _cut()
	return _mesh


static func heart(piece: int) -> Vector3:
	mesh()
	return _hearts[piece]


static func skin() -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = SHADER
	return paint


static func _cut() -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	# 横：是哪一块；竖：外沿是 1，里面是 0，块与块之间的断面是 -1，整片时不画。
	var tags := PackedVector2Array()
	# 离这一块左右两条裂纹各多远。
	var cracks := PackedVector2Array()
	for k in PIECES:
		var n := (k + 1) % PIECES
		var mids: Array[Vector2] = [_mid(k), _mid(n)]
		var rims: Array[Vector2] = [RIM[k], RIM[n]]
		var add := func(corners: Array, cut := false) -> void:
			# 每个角写成 [平面位置, 多高, 是不是外沿]。
			var spots := corners.map(func(c: Array) -> Vector3: return Vector3(c[0].x, c[0].y, c[1]))
			var out: Vector3 = (spots[2] - spots[0]).cross(spots[1] - spots[0]).normalized()
			for i in 3:
				points.append(spots[i])
				normals.append(out)
				tags.append(Vector2(k, -1.0 if cut else corners[i][2]))
				cracks.append(Vector2(_off(corners[i][0], mids[0], rims[0]), _off(corners[i][0], mids[1], rims[1])))
		var hub := [HUB, THICK.x, 0.0]
		var hub_back := [HUB, -BACK, 0.0]
		var m := mids.map(func(p: Vector2) -> Array: return [p, THICK.y, 0.0])
		var r := rims.map(func(p: Vector2) -> Array: return [p, THICK.z, 1.0])
		var b := rims.map(func(p: Vector2) -> Array: return [p * 0.94, -BACK * 0.5, 1.0])
		# 正面：里面一小片，外面两片。
		add.call([hub, m[0], m[1]])
		add.call([m[0], r[0], r[1]])
		add.call([m[0], r[1], m[1]])
		# 侧边和背面。
		add.call([r[0], b[0], b[1]])
		add.call([r[0], b[1], r[1]])
		add.call([hub_back, b[1], b[0]])
		# 两边的断面。
		add.call([hub, hub_back, m[0]], true)
		add.call([m[0], hub_back, b[0]], true)
		add.call([m[0], b[0], r[0]], true)
		add.call([hub, m[1], hub_back], true)
		add.call([m[1], b[1], hub_back], true)
		add.call([m[1], r[1], b[1]], true)
		var middle: Vector2 = (HUB + mids[0] + mids[1] + rims[0] + rims[1]) / 5.0
		_hearts.append(Vector3(middle.x, middle.y, THICK.z))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV2] = tags
	arrays[Mesh.ARRAY_TEX_UV] = cracks
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


static func _mid(k: int) -> Vector2:
	var way: Vector2 = RIM[k] - HUB
	return HUB + way * 0.5 + way.orthogonal().normalized() * JOG[k]


## 一点离一条折了一下的裂纹多远。
static func _off(p: Vector2, mid: Vector2, rim: Vector2) -> float:
	return minf(p.distance_to(Geometry2D.get_closest_point_to_segment(p, HUB, mid)), p.distance_to(Geometry2D.get_closest_point_to_segment(p, mid, rim)))
