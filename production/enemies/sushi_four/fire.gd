extends Node3D
## 狂暴的火：贴着身子从脚下往上烧，外圈透、里圈实，火尖把后面的画面推歪；进狂暴那一下猛地窜高，再推出去一圈热浪。
##   var fire := Fire.new()          挂在寿司身上，原点放在脚下
##   fire.burst()                    爆开那一下
##   fire.present(旺到几成, 往反方向拖多少, delta)   每个画面步
## 火的样子在 flame.gdshaderinc。时刻由这里推进，规则停住时火也停。

const FLAME = preload("fire.gdshader")
const HAZE = preload("haze.gdshader")
const EMBER = preload("ember.gdshader")
const FLOOR = preload("fire_floor.gdshader")
const EMBERS := 18
## 推出去的那一圈走多久、多大。
const WAVE_SECONDS := 0.55
const WAVE_WIDE := 9.0

var heat := 0.0
var _speed := 0.0
var _age := 9.0
var _clock := 0.0
var _back := MeshInstance3D.new()
var _front := MeshInstance3D.new()
var _embers := MultiMeshInstance3D.new()
var _floor := MeshInstance3D.new()
var _haze := MeshInstance3D.new()
var _wave := MeshInstance3D.new()
var _lamp := OmniLight3D.new()
## 都要知道火有多旺、走到哪一刻的几样。
var _lit: Array[GeometryInstance3D] = [_back, _front, _embers, _floor, _haze]

static var _paints := {}
static var _count := 0


static func paint(shader: Shader, priority: int) -> ShaderMaterial:
	if not _paints.has(shader):
		_paints[shader] = ShaderMaterial.new()
		_paints[shader].shader = shader
		_paints[shader].render_priority = priority
	return _paints[shader]


func _init() -> void:
	# 每一只从不同的时刻烧起，几只站在一起不会烧得一模一样。
	_count += 1
	_clock = 13.7 * (_count % 7)
	var quad := QuadMesh.new()
	var bent := QuadMesh.new()
	bent.subdivide_width = 14
	for node: MeshInstance3D in [_back, _front]:
		node.mesh = quad
		node.material_override = paint(FLAME, 5)
	# 一前一后同一份材质，前面那片总是后画，沿着脚边弯成半圈。
	_front.mesh = bent
	_front.sorting_offset = 1.0
	_front.set_instance_shader_parameter("front", 1.0)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = quad
	many.instance_count = EMBERS
	for i in EMBERS:
		many.set_instance_transform(i, Transform3D.IDENTITY)
		many.set_instance_custom_data(i, Color(fposmod(i * 0.618, 1.0), fposmod(i * 0.381 + 0.2, 1.0), fposmod(i * 0.755 + 0.4, 1.0)))
	_embers.multimesh = many
	_embers.material_override = paint(EMBER, 6)
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE * 5.6
	_floor.mesh = sheet
	_floor.material_override = paint(FLOOR, -7)
	_haze.mesh = quad
	_wave.mesh = quad
	_haze.material_override = paint(HAZE, -6)
	_wave.material_override = paint(HAZE, -6)
	_wave.scale = Vector3(WAVE_WIDE, WAVE_WIDE, 1.0)
	_wave.position = Vector3(0, 0.8, 0)
	for node: GeometryInstance3D in _lit + [_wave]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.set_meta(&"skip_edge", true)
		node.set_meta(&"skip_overlay", true)
		# 大小由着色器摆，裁剪用的盒子按最旺的时候给足。
		node.custom_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 9, 8)) if node != _wave else AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
		add_child(node)
	_floor.custom_aabb = AABB()
	_lamp.light_color = Color("ffb030")
	_lamp.omni_range = 5.5
	_lamp.omni_attenuation = 1.3
	_lamp.light_specular = 0.3
	_lamp.position = Vector3(0, 1.5, 0)
	add_child(_lamp)
	hide()


## 猛地窜高，推出去一圈热浪。
func burst() -> void:
	_speed += 16.0
	_age = 0.0


func present(want: float, drift: Vector3, delta: float) -> void:
	_speed += ((want - heat) * 90.0 - _speed * 11.0) * delta
	heat = maxf(heat + _speed * delta, 0.0)
	_age += delta
	# 烧得越旺窜得越快。
	_clock += delta * lerpf(0.7, 1.0, minf(heat, 1.8))
	visible = heat > 0.01 or _age < WAVE_SECONDS
	if not visible:
		return
	_tell(heat, drift)
	# 地上那摊光贴着地，不跟着身子跳起来，离地越高越淡。
	var high := maxf(global_position.y, 0.0)
	_floor.global_transform = Transform3D(Basis.IDENTITY, Vector3(global_position.x, 0.021, global_position.z))
	_floor.set_instance_shader_parameter("blaze", heat / (1.0 + high))
	_wave.visible = _age < WAVE_SECONDS
	_wave.set_instance_shader_parameter("ring", clampf(_age / WAVE_SECONDS, 0.0, 1.0))
	_lamp.light_energy = heat * (1.3 + 0.25 * sin(_clock * 17.0) + 0.15 * sin(_clock * 41.0))


func _tell(blaze: float, drift: Vector3) -> void:
	for node in _lit:
		node.set_instance_shader_parameter("blaze", blaze)
		node.set_instance_shader_parameter("clock", _clock)
		node.set_instance_shader_parameter("drift", drift)


## 预热用：几样都亮出来。
func show_off() -> void:
	show()
	_tell(1.0, Vector3.ZERO)
	_wave.show()
	_wave.set_instance_shader_parameter("ring", 0.4)


static func forget() -> void:
	_paints.clear()
