extends RefCounted
## 玻璃花瓣的网格。只记每个点是哪片花瓣的哪里，真正的形状由着色器按开合算，见 petal.gdshaderinc。
## 点上带着：UV 是根到尖、左到右，UV2 是花瓣朝哪（弧度）和第几层，COLOR 的 r 是哪一面、g 是每片不同的一个数。

const PartyFrame = preload("res://combat/party_frame.gd")

static var _kept := {}


## 一朵大花：外层 8 片、里层 6 片，左右各占一半。镜头的方向不变，所以按从远到近排好，透明的前后才对。
static func blossom() -> ArrayMesh:
	if not _kept.has(&"blossom"):
		var rows: Array[Vector2] = []
		for i in 8:
			rows.append(Vector2(TAU * (i + 0.5) / 8.0, 0.0))
		for i in 6:
			rows.append(Vector2(TAU * (i + 0.5) / 6.0 + PI * 0.5, 1.0))
		_kept[&"blossom"] = weave(rows, 14, 6)
	return _kept[&"blossom"]


## 水上的一朵小花：外 6 里 4，面数少，一次画很多朵。
static func lily() -> ArrayMesh:
	if not _kept.has(&"lily"):
		var rows: Array[Vector2] = []
		for i in 6:
			rows.append(Vector2(TAU * i / 6.0, 0.0))
		for i in 4:
			rows.append(Vector2(TAU * (i + 0.5) / 4.0, 1.0))
		_kept[&"lily"] = weave(rows, 5, 2)
	return _kept[&"lily"]


## 单独一片，给碎瓣和浪尖用。
static func single() -> ArrayMesh:
	if not _kept.has(&"single"):
		_kept[&"single"] = weave([Vector2.ZERO] as Array[Vector2], 5, 2)
	return _kept[&"single"]


## rows 每行是一片花瓣：(朝哪, 第几层)。朝向从镜头的右边量起。
static func weave(rows: Array[Vector2], along: int, across: int) -> ArrayMesh:
	rows = rows.duplicate()
	# sin 大的离镜头远，先画。
	rows.sort_custom(func(a: Vector2, b: Vector2) -> bool: return sin(a.x) * (0.6 if a.y > 0.5 else 1.0) > sin(b.x) * (0.6 if b.y > 0.5 else 1.0))
	var points := PackedVector3Array()
	var ups := PackedVector3Array()
	var uvs := PackedVector2Array()
	var ids := PackedVector2Array()
	var tones := PackedColorArray()
	var index := PackedInt32Array()
	for k in rows.size():
		for side in 2:
			for i in along + 1:
				for j in across + 1:
					var u := float(i) / along
					var v := 2.0 * j / across - 1.0
					points.append(Vector3(u, 0.02 * side, v * 0.3))
					ups.append(Vector3.UP if side == 1 else Vector3.DOWN)
					uvs.append(Vector2(u, v))
					ids.append(rows[k])
					tones.append(Color(side, fposmod(k * 0.618, 1.0), 0.0))
					if i < along and j < across:
						var at := points.size() - 1
						var next := at + across + 1
						index.append_array([at, next, at + 1, at + 1, next, next + 1] if side == 1 else [at, at + 1, next, at + 1, next + 1, next])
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
