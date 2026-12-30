extends RefCounted
## 青团家的外皮，青团、青团碗和小青团共用：同一套网格、同一种抹了油的艾草糯米皮、同一片裂缝。
## 网格是一个球，每种外形只写“球面上朝这边的那一点挪到哪里”，所以不管几种外形都能连续变过去。

const JADE = preload("jade.gdshader")
const RINGS := 44
const AROUND := 64
## 半径 1 米的团子有多高。
const TALL := 1.753
const LITTLE := {"dab": 0.0, "stroke": Vector2(0.44, 0.16), "rim_width": 0.26}


static var _lines: ImageTexture


## 糯米皮。颜色都在 jade.gdshader 里调。裂缝一直贴着，平时不亮；转换阶段时只调 crack，不换材质。
## thin 越大越透，给甩出去的小团用。little 是巴掌大的那些：油光只留一笔，粗一点才看得见。
static func skin(thin := 0.0, little := false) -> ShaderMaterial:
	if _lines == null:
		_lines = _cracks()
	var paint := ShaderMaterial.new()
	paint.shader = JADE
	paint.set_shader_parameter("cracks", _lines)
	paint.set_shader_parameter("crack", 0.0)
	paint.set_shader_parameter("thin", thin)
	if little:
		for key: String in LITTLE:
			paint.set_shader_parameter(key, LITTLE[key])
	return paint


## 一个团子，按半径 1 米写：底下软软地摊开压平，顶上收得慢，圆得不那么规矩，像手搓的。
static func ball(way: Vector3) -> Vector3:
	var y := way.y if way.y > -0.5 else -0.5 - 0.32 * (1.0 - exp((way.y + 0.5) / 0.32))
	var turn := atan2(way.x, way.z)
	var side := 1.0 - way.y * way.y
	var wide := 1.0 + 0.05 * (1.0 - way.y) + side * (0.016 * sin(turn * 2.0 + 0.7) + 0.011 * sin(turn * 3.0 + 2.2)) - 0.02 * side
	return Vector3(way.x * wide, y + 0.753, way.z * wide)


## 底下摊开：越靠下往外淌得越多，像一兜水坠到底。反过来就是底下收成一小撮。at 是皮上那一点，tall 是整个多高。
static func low(at: Vector3, tall: float) -> Vector3:
	var part := 1.0 - smoothstep(0.10, 0.80, at.y / tall)
	return Vector3(at.x, 0.0, at.z) * 0.32 * part


## 顶上往下坠、收窄一点。反过来就是顶上鼓圆。
static func high(at: Vector3, tall: float) -> Vector3:
	var part := smoothstep(0.30, 1.0, at.y / tall)
	return Vector3(-at.x * 0.13 * part, -tall * 0.10 * part, -at.z * 0.13 * part)


## low、high 各坠了这么多时，整个该放大或缩小多少，体积才和平时一样多：底下摊得越开，整团就收小一点。
## 两组数是量网格得来的：没裂开的团子、裂开的碗。依次是 low、low 的平方、high、两者相乘各让体积涨几成（取对数）。
const BULK := [Vector4(0.325, -0.013, -0.171, 0.039), Vector4(0.372, -0.020, -0.138, 0.035)]

static func even(low_part: float, high_part: float, torn := 0.0) -> float:
	var bulk: Vector4 = BULK[0].lerp(BULK[1], clampf(torn, 0.0, 1.0))
	return exp(-bulk.dot(Vector4(low_part, low_part * low_part, high_part, low_part * high_part)) / 3.0)


## 一侧挨了打，那里的皮往里陷，旁边挤得鼓起来一点。side 是 1 或 -1，high 是陷在多高的地方，深浅按米算。
## 底下不动，贴着地。
static func dent(way: Vector3, side: float, high: float) -> Vector3:
	var hub := Vector3(side * 0.86, high, 0.42).normalized()
	var off := way.angle_to(hub) / 0.5
	var pull := exp(-off * off) - 0.34 * exp(-pow((off - 1.75) / 0.6, 2.0))
	return -hub * 0.17 * pull * smoothstep(-0.92, -0.70, way.y)


## 团子的 low、high 两种外形。
static func layer(way: Vector3, key: StringName, radius: float) -> Vector3:
	var at := ball(way) * radius
	return at + (low(at, TALL * radius) if key == &"low" else high(at, TALL * radius))


static func plain(_i: int, _j: int) -> Color:
	return Color.WHITE


## 皮上朝 way 的那一点现在在哪。shape 和 mesh() 用的是同一个，weights 是各种外形各占几成，
## 所以贴在皮上的东西（眼睛）跟着皮一起变，不会滑脱。
static func at(shape: Callable, way: Vector3, weights: Dictionary) -> Vector3:
	var rest := 1.0
	var out := Vector3.ZERO
	for key: StringName in weights:
		var part: float = weights[key]
		if absf(part) > 0.0001:
			rest -= part
			out += shape.call(way, key) * part
	return out if absf(rest) < 0.0001 else out + shape.call(way, &"") * rest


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
static func mesh(shape: Callable, keys: Array[StringName] = [], even: Array[StringName] = [], tint := plain) -> ArrayMesh:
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
	var normals := lean(points, indices)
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


## 每个顶点朝外的方向，还没归一。
static func lean(points: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for t in range(0, indices.size(), 3):
		var a := points[indices[t]]
		var out := (points[indices[t + 2]] - a).cross(points[indices[t + 1]] - a)
		for k in 3:
			normals[indices[t + k]] += out
	return normals
