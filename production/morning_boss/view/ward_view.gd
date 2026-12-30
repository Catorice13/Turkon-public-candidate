extends Node3D
## 透明护盾的画面。罩在哪、多大、挡了哪几下都读 ward.gd，这里只管成形、消散和受击处的能量。

const Ward = preload("../ward.gd")
const Models = preload("../../whitebox_room/view/models.gd")
const SHADER = preload("ward.gdshader")
const MOST := 8
## 成形、消散各要几秒。
const RISE := 0.45
const FALL := 0.40
## 一下打完过多少秒看不见。
const LIFE := 0.9
## 连着打在同一处的并成一下：方向差多少以内、前一下多久以内。光束就这样一直亮着。
const SAME := 0.95
const STILL := 0.35
## 并进去时盾片直接接在已经聚好的样子上，免得一闪一闪；荡开的圈走远了才另起一圈。
const HELD := 0.05
const AGAIN := 0.30

var presence := 0.0
## 正亮着的每一处：Vector4(方向, 荡开的那一圈走了几秒)、多重、离最近一次挨打几秒。
var blows := PackedVector4Array()
var powers := PackedFloat32Array()
var fresh := PackedFloat32Array()

var _ball: MeshInstance3D
var _paint := ShaderMaterial.new()
var _next := 0
var _now := 0.0


func _init() -> void:
	name = "Ward"
	blows.resize(MOST)
	powers.resize(MOST)
	fresh.resize(MOST)
	_paint.shader = SHADER
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 96
	mesh.rings = 48
	_ball = Models.part(mesh, _paint)
	_ball.name = "Shell"
	_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ball)
	rest()


func dress(cloud: Texture2D) -> void:
	_paint.set_shader_parameter("cloud", cloud)


func rest() -> void:
	presence = 0.0
	for i in MOST:
		blows[i] = Vector4(0, 1, 0, 9)
		fresh[i] = 9.0
	_ball.hide()


## ward 是现在的护盾，没有就是空的。fading 时规则里还挡着，画面先散掉。
func present(ward: Ward, fading: bool, delta: float) -> void:
	# 数太大时着色器里的小数会抖，满一小时从头数。
	_now = fmod(_now + delta, 3600.0)
	for i in MOST:
		blows[i].w = minf(blows[i].w + delta, 9.0)
		fresh[i] = minf(fresh[i] + delta, 9.0)
	if ward != null:
		_ball.position = ward.middle()
		_ball.scale = Vector3.ONE * ward.reach
		_paint.set_shader_parameter("reach", ward.reach)
		for blow: Dictionary in ward.blows:
			_strike(blow.at, blow.power)
		ward.blows.clear()
	var on := ward != null and not fading
	presence = move_toward(presence, 1.0 if on else 0.0, delta / (RISE if on else FALL))
	var lit := false
	for age in fresh:
		lit = lit or age < LIFE
	_ball.visible = presence > 0.0 or lit
	_paint.set_shader_parameter("presence", smoothstep(0.0, 1.0, presence))
	_paint.set_shader_parameter("blows", blows)
	_paint.set_shader_parameter("powers", powers)
	_paint.set_shader_parameter("fresh", fresh)
	_paint.set_shader_parameter("now", _now)


func _strike(at: Vector3, power: float) -> void:
	for i in MOST:
		var was := Vector3(blows[i].x, blows[i].y, blows[i].z)
		if fresh[i] < STILL and at.dot(was) > SAME:
			var to := was.lerp(at, 0.4).normalized()
			blows[i] = Vector4(to.x, to.y, to.z, 0.0 if blows[i].w > AGAIN else blows[i].w)
			powers[i] = maxf(lerpf(powers[i], power, 0.3), power)
			fresh[i] = minf(fresh[i], HELD)
			return
	blows[_next] = Vector4(at.x, at.y, at.z, 0.0)
	powers[_next] = power
	fresh[_next] = 0.0
	_next = (_next + 1) % MOST
