extends RefCounted
## 早市几件道具用到的网格：拼成护罩的锅盔饼片、上下两排馍牙、红糖三角冠。每样只造一份，怎么动都在着色器里。

static var _plates: ArrayMesh
static var _teeth: ArrayMesh
static var _crown: ArrayMesh
static var _petals: ArrayMesh

## 护罩一圈圈的饼片：离头顶多远（弧度）、几片、半片多高。最后一圈有一半埋在地里。
const RINGS := [[0.0, 1, 0.43], [0.80, 6, 0.37], [1.54, 8, 0.37], [2.26, 7, 0.35]]
const FINE := 8
const TEETH := 7
## 天赋“春”的花瓣有几片，每几片里夹一片嫩叶。
const PETALS := 110
const LEAF_EVERY := 9


## UV 是饼片里的位置（-1 到 1），UV2 是这一片朝哪（绕一圈、离头顶），COLOR 是半宽、半高、每片不同的数、从脚到头第几圈。
## 远处的先画，镜头方位固定，+z 朝镜头。
static func plates() -> ArrayMesh:
	if _plates != null:
		return _plates
	var list: Array[Array] = []
	for row in RINGS.size():
		var ring: Array = RINGS[row]
		for i in ring[1]:
			var turn: float = TAU * (i + 0.5 * (row % 2)) / ring[1] + 0.3 * row
			var wide: float = ring[2] if ring[1] == 1 else PI / ring[1] * sin(ring[0]) * 0.985
			list.append([sin(turn) * sin(ring[0]), turn, ring[0], wide, ring[2] * 0.985, fposmod(list.size() * 0.618, 1.0), 1.0 - float(row) / (RINGS.size() - 1)])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var mesh := Maker.new()
	for plate in list:
		var from := mesh.points.size()
		for i in FINE + 1:
			for j in FINE + 1:
				var q := Vector2(i, j) / FINE * 2.0 - Vector2.ONE
				# 方格收成圆角方块，越靠边格子越密，边上的厚度才圆。
				var r := maxf(absf(q.x), absf(q.y))
				if r > 0.0:
					var way := q / r
					q = way / pow(pow(absf(way.x), 4.0) + pow(absf(way.y), 4.0), 0.25) * (1.0 - pow(1.0 - r, 1.6))
				mesh.add(q, Vector2(plate[1], plate[2]), Color(plate[3], plate[4], plate[5], plate[6]))
		mesh.weave(from, FINE, FINE)
	_plates = mesh.done()
	return _plates


## 上下两排牙，各带一道弯着的馍边。UV 是（绕一圈, 从根到尖），UV2 是（沿着嘴的哪里 -1 到 1, 上 1 下 -1），
## COLOR 是每颗不同的数、多长、是不是馍边。
static func teeth() -> ArrayMesh:
	if _teeth != null:
		return _teeth
	var mesh := Maker.new()
	for jaw: float in [1.0, -1.0]:
		var from := mesh.points.size()
		for i in 17:
			for j in 9:
				mesh.add(Vector2(j / 8.0, 0.0), Vector2(i / 8.0 - 1.0, jaw), Color(0.0, 0.0, 1.0))
		mesh.weave(from, 16, 8)
		for k in TEETH:
			from = mesh.points.size()
			var along := (k + 0.5) / TEETH * 2.0 - 1.0
			# 两边第二颗是尖牙，特别长。
			var long := 1.0 if k in [1, TEETH - 2] else 0.62
			for i in 5:
				for j in 9:
					mesh.add(Vector2(j / 8.0, i / 4.0), Vector2(along, jaw), Color(fposmod(k * 0.618 + jaw * 0.21, 1.0), long, 0.0))
			mesh.weave(from, 4, 8)
	_teeth = mesh.done()
	return _teeth


## 一圈五个尖，有厚度。UV.x 绕一圈，UV.y 依次是外沿底、外沿顶、里沿顶、里沿底。
static func crown() -> ArrayMesh:
	if _crown != null:
		return _crown
	var mesh := Maker.new()
	for i in 101:
		for j in 7:
			mesh.add(Vector2(i / 100.0, j / 6.0), Vector2.ZERO, Color.WHITE)
	mesh.weave(0, 100, 6)
	_crown = mesh.done()
	return _crown


## 贴满一个罩子的花瓣。UV 是瓣里的位置（横 -1 到 1，竖 0 到 1），UV2 是贴在罩子的哪里（绕一圈、离头顶），
## COLOR 是两个每片不同的数、是不是嫩叶。
static func petals() -> ArrayMesh:
	if _petals != null:
		return _petals
	var mesh := Maker.new()
	for k in PETALS:
		var from := mesh.points.size()
		# 在球面上均匀铺开，最底下埋在地里的一截不铺。
		var id := Vector2(k * 2.39996, acos(1.0 - 1.72 * (k + 0.5) / PETALS))
		var tone := Color(fposmod(k * 0.618, 1.0), fposmod(k * 0.414 + 0.3, 1.0), 1.0 if k % LEAF_EVERY == 4 else 0.0)
		for i in 5:
			for j in 7:
				mesh.add(Vector2(i / 2.0 - 1.0, j / 6.0), id, tone)
		mesh.weave(from, 4, 6)
	_petals = mesh.done()
	return _petals


class Maker:
	var points := PackedVector3Array()
	var ups := PackedVector3Array()
	var uvs := PackedVector2Array()
	var ids := PackedVector2Array()
	var tones := PackedColorArray()
	var index := PackedInt32Array()

	func add(uv: Vector2, id: Vector2, tone: Color) -> void:
		points.append(Vector3(uv.x, 0, uv.y))
		ups.append(Vector3.UP)
		uvs.append(uv)
		ids.append(id)
		tones.append(tone)

	## 把 (across + 1) × (up + 1) 个点织成一块。
	func weave(from: int, across: int, up: int) -> void:
		for i in across:
			for j in up:
				var a := from + i * (up + 1) + j
				var b := a + up + 1
				index.append_array([a, a + 1, b, a + 1, b + 1, b])

	func done() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = ups
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_TEX_UV2] = ids
		arrays[Mesh.ARRAY_COLOR] = tones
		arrays[Mesh.ARRAY_INDEX] = index
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return out
