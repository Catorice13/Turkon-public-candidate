extends Node3D
## 青团肚子里的馅：一汪浓稠发亮的黑芝麻酱，中间鼓起，慢慢打着旋，偶尔冒个泡，面上散着一粒粒真的黑白芝麻。
## 旋纹做在网格里，整汪慢慢转；芝麻是单独的小粒，跟着一起转。只管画面。

const Dough = preload("dough.gd")
const Models = preload("../models.gd")
const Sesame = preload("../sesame.gd")
const SHADER = preload("filling.gdshader")

const DT := 1.0 / 60.0
const RINGS := 30
const AROUND := 84
## 中间比边上鼓高多少，旋纹有多深，单位米。
const DOME := 0.085
const FOLD := 0.030
## 每秒转多少弧度。
const SPIN := 0.32
const GRAINS := 78
const PALE := Color("f3e7cc")
const DARK := Color("3a302a")
## 馅比皮慢半拍的弹簧：多硬、多稳；皮猛地一停，中间鼓起来几成，最多几成。
const SLOSH := Vector2(17.0, 0.20)
const HEAVE := 0.16
const MOST := 0.75
## 一个泡从冒头到破要几步，隔多少步冒下一个。
const BUBBLE := 46
const EVERY := 104

static var _mesh: ArrayMesh
static var _lay: Array[Transform3D] = []
static var _tint := PackedColorArray()

var surface: MeshInstance3D
var grains := MultiMeshInstance3D.new()

var _swirl := Node3D.new()
var _paint := ShaderMaterial.new()
var _age := 0
## 中间比平时鼓了几成；往前后堆了多少。
var _heave := 0.0
var _heave_speed := 0.0
var _slide := 0.0
var _slide_speed := 0.0
var _was := Vector2(INF, 0.0)


func _init() -> void:
	name = "Filling"
	if _mesh == null:
		_bake()
	_paint.shader = SHADER
	surface = Models.part(_mesh, _paint)
	surface.name = "Filling"
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.set_meta(&"skip_edge", true)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = Sesame.grain()
	many.instance_count = _lay.size()
	for i in _lay.size():
		many.set_instance_transform(i, _lay[i])
		many.set_instance_color(i, _tint[i])
	var seed_paint := Models.paint(Color.WHITE, 0.38)
	seed_paint.vertex_color_use_as_albedo = true
	seed_paint.vertex_color_is_srgb = true
	grains.multimesh = many
	grains.material_override = seed_paint
	grains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_swirl)
	_swirl.add_child(surface)
	_swirl.add_child(grains)


## high 是液面边上离地多高，across 是那里碗里有多宽，slide 是碗往前后歪了多少，酱跟着堆过去。
## age 是规则走过几步，停住时酱也不转。world 是液面离地面多高，算晃荡用。
func present(age: int, high: float, across: float, slide: float, world: float) -> void:
	if age != _age:
		_swing(slide, world)
	_age = age
	transform = Transform3D(Basis(Vector3.RIGHT, _slide * 0.34), Vector3(0, high, _slide * 0.10))
	_swirl.transform = Transform3D(Basis(Vector3.UP, _age * DT * SPIN) * Basis.from_scale(Vector3(across, 1.0 + _heave, across)), Vector3.ZERO)
	var t := _age % EVERY
	var k := (_age / EVERY) as float
	var grow := smoothstep(0.0, 1.0, float(t) / BUBBLE) if t < BUBBLE else 0.0
	var turn := k * 2.4
	var far := 0.28 + 0.34 * fposmod(k * 0.618, 1.0)
	_paint.set_shader_parameter("bubble", Vector4(cos(turn) * far, sin(turn) * far, 0.07 + 0.09 * grow, 0.085 * grow))


## 皮停了，酱还在走：往下砸时中间先凹，再鼓起来，晃几下才平。
func _swing(slide: float, world: float) -> void:
	if not is_finite(_was.x):
		_was = Vector2(world, 0.0)
		_slide = slide
	var climb := (world - _was.x) / DT
	_heave_speed -= clampf((climb - _was.y) * HEAVE * SLOSH.x, -14.0, 14.0)
	_was = Vector2(world, climb)
	_heave_speed -= (SLOSH.x * SLOSH.x * _heave + 2.0 * SLOSH.y * SLOSH.x * _heave_speed) * DT
	_heave = clampf(_heave + _heave_speed * DT, -MOST, MOST)
	_slide_speed += (SLOSH.x * SLOSH.x * (slide - _slide) - 2.0 * SLOSH.y * SLOSH.x * _slide_speed) * DT
	_slide = clampf(_slide + _slide_speed * DT, -0.5, 0.7)


# --- 模型 ---------------------------------------------------------------

## 半径按 1 米写，高是真的米。中间鼓，外沿贴着皮微微往上爬，一道道折子往中间旋。
static func _high(p: Vector2) -> float:
	var r := p.length()
	var turn := p.angle()
	var phase := turn * 2.0 + 9.5 * pow(r + 0.04, 0.62) + 0.35 * sin(turn * 3.0 + r * 4.0)
	# 折子一边缓一边陡，像勺子搅过。
	var fold := sin(phase) + 0.32 * sin(phase * 2.0 + 0.9)
	return DOME * (1.0 - smoothstep(0.0, 1.0, r)) + FOLD * fold * smoothstep(0.02, 0.22, r) * (1.0 - 0.75 * smoothstep(0.72, 1.0, r)) + 0.03 * smoothstep(0.86, 1.0, r)


static func _bake() -> void:
	var points := PackedVector3Array()
	var indices := PackedInt32Array()
	var row := AROUND + 1
	for i in RINGS + 1:
		for j in row:
			var p := Vector2.from_angle(TAU * (j % AROUND) / AROUND) * (float(i) / RINGS)
			points.append(Vector3(p.x, _high(p), p.y))
	for i in RINGS:
		for j in AROUND:
			var a := i * row + j
			indices.append_array([a, a + row, a + 1, a + 1, a + row, a + row + 1])
	var normals := Dough.lean(points, indices)
	for i in RINGS + 1:
		var seam := normals[i * row] + normals[i * row + AROUND]
		normals[i * row] = seam
		normals[i * row + AROUND] = seam
	for i in normals.size():
		normals[i] = Vector3.UP if i < row else normals[i].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# 芝麻一粒粒撒上去，挑离别的远的地方落，不排成行，也不挤成堆。
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var taken := PackedVector2Array()
	for i in GRAINS:
		var best := Vector2.ZERO
		var room := -1.0
		for k in 5:
			var p := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 0.90
			var near := 9.0
			for other in taken:
				near = minf(near, other.distance_to(p))
			if near > room:
				room = near
				best = p
		taken.append(best)
		var size := rng.randf_range(0.030, 0.041)
		var turn := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25))
		# 外面的转盘横着缩到碗里那么宽，这里先放大回来，芝麻才不会被压扁。
		_lay.append(Transform3D(Basis.from_scale(Vector3(1.0 / 0.60, 1.0, 1.0 / 0.60)) * turn * Basis.from_scale(Vector3.ONE * size), Vector3(best.x, _high(best) + size * 0.16, best.y)))
		_tint.append(PALE.darkened(rng.randf() * 0.16) if i % 5 < 3 else DARK)
