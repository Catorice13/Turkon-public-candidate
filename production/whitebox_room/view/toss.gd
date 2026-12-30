extends MultiMeshInstance3D
## 抛出去就不用再管的小东西：水珠、芝麻、结晶碎渣各有一份。抛的那一步写好从哪里、多快、多大、活多久，
## 之后怎么飞、落地弹不弹、什么时候没，都由着色器按时刻算，不用每步去改每一粒。
## 时刻由外面推进，规则停住时它们也停在半空。

const SHADER = preload("toss.gdshader")

var _now := 1.0
## 最晚的一粒到什么时候没。
var _until := 0.0
var _next := 0


## looks 直接写给着色器：颜色、重力、弹几成、转多快、顺着飞拉多长。
func _init(mesh: Mesh, count: int, looks: Dictionary) -> void:
	top_level = true
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = count
	# 位置由着色器算，不为裁剪反复重算范围。
	multimesh.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800))
	for i in count:
		multimesh.set_instance_color(i, Color(0, 0, 0, 0))
	var paint := ShaderMaterial.new()
	paint.shader = SHADER
	for key: String in looks:
		paint.set_shader_parameter(key, looks[key])
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## size 是模型的几倍；tone 从浅到深 0 到 1；low 是那里的地面多高。备用的用完就盖掉最早的一粒。
func throw(at: Vector3, speed: Vector3, size: float, life: float, tone := 0.0, low := 0.0) -> void:
	# 大小、转到哪和时刻借变换的前两列带过去，着色器再拆开。
	multimesh.set_instance_transform(_next, Transform3D(Vector3(size, fposmod(_next * 2.4, TAU), 0), Vector3(_now, 0, 0), Vector3.ZERO, at))
	multimesh.set_instance_custom_data(_next, Color(speed.x, speed.y, speed.z, 0.0))
	multimesh.set_instance_color(_next, Color(tone, low, 0.0, life))
	_next = (_next + 1) % multimesh.instance_count
	_until = maxf(_until, _now + life)


## 一圈往外抛。wide 是起点离中心多远，out、up 是往外、往上多快，每粒各差一点。
func ring(at: Vector3, wide: float, count: int, out: float, up: float, size: float, life: float, low := 0.0) -> void:
	var turn := _next * 0.7
	for i in count:
		var way := Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * (i + 0.6 * odd(i)) / count)
		throw(at + way * wide, way * out * (0.6 + 0.8 * odd(i + 7)) + Vector3.UP * up * (0.55 + 0.7 * odd(i + 3)), size * (0.6 + 0.8 * odd(i + 5)), life, odd(i + 11), low)


## 每粒都差一点，但不用真的随机数，重放时一样。
func odd(i: int) -> float:
	return fposmod(sin((_next * 7 + i * 13) * 12.9898) * 43758.5453, 1.0)


func present(delta: float) -> void:
	_now += delta
	visible = _until > _now
	if visible:
		material_override.set_shader_parameter("now", _now)


func rest() -> void:
	_until = 0.0
	visible = false
	material_override.set_shader_parameter("cut", _now + 0.001)
	_now += 0.002
