extends RefCounted
## 青团家的外皮，青团、青团碗和小青团共用：同一套网格、同一种翡翠色的糯米皮、同一片裂缝。
## 网格是一个球，每种外形只写“球面上朝这边的那一点挪到哪里”，所以不管几种外形都能连续变过去。

const JADE = preload("jade.gdshader")
const RINGS := 28
const AROUND := 44


static var _lines: ImageTexture


## 糯米皮。颜色都在 jade.gdshader 里调。裂缝一直贴着，平时不亮；转换阶段时只调 crack，不换材质。
## thin 越大越透，给甩出去的小团用。
static func skin(thin := 0.0) -> ShaderMaterial:
	if _lines == null:
		_lines = _cracks()
	var paint := ShaderMaterial.new()
	paint.shader = JADE
	paint.set_shader_parameter("cracks", _lines)
	paint.set_shader_parameter("crack", 0.0)
	paint.set_shader_parameter("thin", thin)
	return paint


## 一个团子，按半径 1 米写：底下压平一点，像搁在盘子里。
static func ball(way: Vector3) -> Vector3:
	var y := way.y if way.y > -0.5 else -0.5 - 0.32 * (1.0 - exp((way.y + 0.5) / 0.32))
	var wide := 1.0 + 0.05 * (1.0 - way.y)
	return Vector3(way.x * wide, y + 0.753, way.z * wide)


## 第 i 圈第 j 个顶点把皮的颜色压暗多少：散着几点艾草碎，看得出它在转、在变形。
static func herbs(i: int, j: int) -> Color:
	var grain := fposmod(sin((i * 37 + (j % AROUND) * 91) * 12.9898) * 43758.5453, 1.0)
	return Color.WHITE.lerp(Color(0.40, 0.46, 0.34), 0.8 if grain > 0.93 else 0.14 * grain)


## 裂缝：细胞噪声里挨近边界的地方，其余全黑。
static func _cracks() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	noise.frequency = 0.035
	var image := noise.get_seamless_image(128, 64)
	for x in image.get_width():
		for y in image.get_height():
			var edge := smoothstep(0.13, 0.05, image.get_pixel(x, y).r)
			image.set_pixel(x, y, Color(edge, edge, edge))
	return ImageTexture.create_from_image(image)


## shape(名字, 朝向) 返回那一点的位置，名字为空就是平时的样子；keys 是要带的几种形变。
## even 里的形变只伸长缩短，明暗照平时的。tint(圈, 列) 给颜色。
static func mesh(shape: Callable, keys: Array[StringName] = [], even: Array[StringName] = [], tint := herbs) -> ArrayMesh:
	var indices := PackedInt32Array()
	var row := AROUND + 1
	for i in RINGS:
		for j in AROUND:
			var a := i * row + j
			indices.append_array([a, a + row, a + 1, a + 1, a + row, a + row + 1])
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	for i in RINGS + 1:
		for j in row:
			colors.append(tint.call(i, j))
			uv.append(Vector2(float(j) / AROUND, float(i) / RINGS))
	var arrays := _surface(shape.bind(&""), indices)
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var out := ArrayMesh.new()
	out.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var shapes: Array[Array] = []
	for key in keys:
		out.add_blend_shape(key)
		var other := _surface(shape.bind(key), indices)
		if key in even:
			other[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
		shapes.append(other)
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
	return out


## 一种外形的顶点和法线。
static func _surface(shape: Callable, indices: PackedInt32Array) -> Array:
	var points := PackedVector3Array()
	for i in RINGS + 1:
		var down := PI * i / RINGS
		for j in AROUND + 1:
			var turn := TAU * (j % AROUND) / AROUND
			points.append(shape.call(Vector3(sin(down) * cos(turn), cos(down), sin(down) * sin(turn))))
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for t in range(0, indices.size(), 3):
		var a := points[indices[t]]
		var out := (points[indices[t + 2]] - a).cross(points[indices[t + 1]] - a)
		for k in 3:
			normals[indices[t + k]] += out
	# 接缝两侧和两极各自合成一个方向，不留折痕。
	for i in RINGS + 1:
		var first := i * (AROUND + 1)
		var seam := normals[first] + normals[first + AROUND]
		normals[first] = seam
		normals[first + AROUND] = seam
	for j in AROUND + 1:
		normals[j] = Vector3.UP
		normals[RINGS * (AROUND + 1) + j] = Vector3.DOWN
	for i in normals.size():
		normals[i] = normals[i].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	return arrays
