extends Node3D
## 倒影翻转：踩进积水，世界绕着角色滚半圈，原本倒挂在头顶的地块落到脚下。
##
## 人和镜头都不转，转的是世界。先让人看见“天上倒挂着一块地，水里照出它正过来的样子”，
## 再把水里的那个样子变成真的，所以玩家知道自己为什么到了那里。
##
## 与目的地是什么主题无关，只需要：
##   leaving     要离开的地面，一组 Node3D
##   coming      目的地的地面，一组 Node3D，按翻完以后的真实位置摆好
##   pivot       踩进积水的位置
##   landing     翻完以后，pivot 落在目的地的哪里
## 目的地的地面要放在默认渲染层，积水里才照得到它（见 mirror.gd）。
##
## 转轴是镜头前方的水平线，高度在两块地正中间：画面上看是顺时针滚半圈，前后不错位，
## 两块地在最快的一刻都正好侧成一条线，不会糊住人。

const PartyFrame = preload("res://combat/party_frame.gd")
const Fighter = preload("res://combat/fighter.gd")
const Models = preload("../../whitebox_room/view/models.gd")
const Weather = preload("weather.gd")
const SPLASH = preload("splash.gdshader")
enum Stage { REST, GATHER, TURN, SETTLE }
## 倒挂的地面离脚下多高。
const HIGH := 4.2
## 走到多远开始看得见它，多近时完全降下来。
const NOTICE := 13.0
const CLOSE := 6.0
## 还没走近时藏在上方多高的雾里。
const HIDDEN := 5.5
const GATHER_SECONDS := 0.36
const TURN_SECONDS := 1.0
const SETTLE_SECONDS := 0.9
## 离开的地块一边转一边被甩开这么远，不会挡在人和镜头中间。
const FLUNG := 15.0
## 翻到一半时人浮起来多高。
const LIFT := 0.85
## 看得见倒挂地块时镜头拉远、下移：上方是倒挂的地块，下方是它在水里正过来的样子，人在正中间。
const WIDER := 0.30
const LOWER := 0.15

var stage := Stage.REST
## 0 是还没露面，1 是完全降到头顶。
var reveal := 0.0
var leaving: Array[Node3D] = []
var coming: Array[Node3D] = []
var pivot := Vector3.ZERO
var landing := Vector3.ZERO
## 翻完后要做的事，参数是各人的落脚点，与传进来的人同序。
var landed := Callable()

var _weather: Weather
var _age := 0.0
var _from: Array[Vector3] = []
var _wide := 0.0
var _rings: Array[Array] = []


func setup(weather: Weather) -> void:
	_weather = weather
	for i in 2:
		var parts: Array[ShaderMaterial] = []
		var ring := PlaneMesh.new()
		ring.size = Vector2(7.0, 7.0)
		var crown := CylinderMesh.new()
		crown.top_radius = 1.55
		crown.bottom_radius = 1.15
		crown.height = 1.3
		crown.cap_top = false
		crown.cap_bottom = false
		var root := Node3D.new()
		root.name = "Splash%d" % i
		root.visible = false
		add_child(root)
		for mesh: Mesh in [ring, crown]:
			var paint := ShaderMaterial.new()
			paint.shader = SPLASH
			paint.set_shader_parameter("cloud", Weather.cloud())
			paint.set_shader_parameter("ring", 1.0 if mesh == ring else 0.0)
			var node := Models.part(mesh, paint, Vector3.UP * (0.03 if mesh == ring else 0.60))
			node.name = "Ring" if mesh == ring else "Crown"
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(node)
			parts.append(paint)
		_rings.append([root, parts, INF])


## 换一组地块，或整个重来。
func aim(from: Array[Node3D], to: Array[Node3D], at: Vector3, down: Vector3) -> void:
	reset()
	leaving = from
	coming = to
	pivot = at
	landing = down


func reset() -> void:
	stage = Stage.REST
	reveal = 0.0
	_age = 0.0
	for node in leaving + coming:
		node.transform = Transform3D.IDENTITY
	for item in _rings:
		item[0].visible = false
		item[2] = INF
	_weather.level = 1.0
	_weather.still = 0.0
	_weather.surge = 0.0
	_weather.veil = 0.0
	_weather.roll = Transform3D.IDENTITY
	_weather.spin = 0.0
	_weather.shift = Vector2.ZERO
	_weather.ground_shift = Vector2.ZERO


func busy() -> bool:
	return stage == Stage.GATHER or stage == Stage.TURN


func start(fighters: Array[Fighter]) -> void:
	stage = Stage.GATHER
	_age = 0.0
	reveal = 1.0
	_from.clear()
	for fighter in fighters:
		_from.append(fighter.global_position)
	_splash(0, pivot)


## 围着中心站开，四个人也站得下。
static func ring_spot(i: int, count: int) -> Vector3:
	if count <= 1:
		return Vector3.ZERO
	var turn := TAU * i / count + PI * 0.25
	return (PartyFrame.right() * cos(turn) + PartyFrame.ahead() * sin(turn)) * (0.55 if count == 2 else 0.80)


## 每步调用一次，要在镜头走完之后、场景裁剪之前。规则此时停着，人的位置由这里决定。
func advance(delta: float, fighters: Array[Fighter], camera: Camera3D) -> void:
	_age += delta
	match stage:
		Stage.REST:
			var near := INF
			for fighter in fighters:
				if fighter.alive():
					near = minf(near, fighter.global_position.distance_to(pivot))
			var want := 1.0 - smoothstep(CLOSE, NOTICE, near) if not coming.is_empty() else 0.0
			reveal = move_toward(reveal, want, delta * 0.8)
		Stage.GATHER:
			var t := smoothstep(0.0, 1.0, _age / GATHER_SECONDS)
			for i in fighters.size():
				fighters[i].global_position = _from[i].lerp(pivot + ring_spot(i, fighters.size()), t)
			_weather.surge = 0.04 * t
			if _age >= GATHER_SECONDS:
				stage = Stage.TURN
				_age = 0.0
		Stage.TURN:
			var t := clampf(_age / TURN_SECONDS, 0.0, 1.0)
			for i in fighters.size():
				fighters[i].global_position = pivot + ring_spot(i, fighters.size()) + Vector3.UP * LIFT * sin(PI * t)
			if _age >= TURN_SECONDS:
				_land(fighters, camera)
		Stage.SETTLE:
			if _age >= SETTLE_SECONDS:
				stage = Stage.REST
				reveal = 0.0
				for node in leaving:
					node.transform = Transform3D.IDENTITY
				leaving = []
				coming = []
	_wide = move_toward(_wide, reveal if stage != Stage.SETTLE else 0.0, delta * 0.9)
	for item in _rings:
		if item[2] < 1.0:
			item[2] += delta / 0.75
			for paint: ShaderMaterial in item[1]:
				paint.set_shader_parameter("age", clampf(item[2], 0.0, 1.0))
			item[0].visible = item[2] < 1.0
	var over := pivot + PartyFrame.ahead() * 5.0
	_weather.aloft = Vector4(over.x, over.z, HIGH, 0.16 * reveal if stage == Stage.REST else 0.0)
	_weather.still = reveal if stage == Stage.REST or stage == Stage.GATHER else 0.0
	_mood()


## 镜头每步都会重新取景，在那之后再放宽一点。
func widen(camera: Camera3D) -> void:
	var t := smoothstep(0.0, 1.0, _wide)
	camera.size *= 1.0 + WIDER * t
	camera.v_offset -= LOWER * camera.size * t


func _land(fighters: Array[Fighter], camera: Camera3D) -> void:
	var move := landing - pivot
	var flat := Vector2(move.x, move.z)
	stage = Stage.SETTLE
	_age = 0.0
	var spots: Array[Vector3] = []
	for i in fighters.size():
		spots.append(landing + ring_spot(i, fighters.size()))
	landed.call(spots)
	# 人搬到了目的地的真实位置，镜头和花纹同步搬过去，画面上看不出跳了一下。
	camera._center += Vector2(PartyFrame.right().dot(move), PartyFrame.ahead().dot(move))
	camera.global_position += move
	_weather.shift -= flat
	_splash(1, landing)
	camera.shake(0.16)


func _splash(i: int, at: Vector3) -> void:
	_rings[i][0].position = at
	_rings[i][0].visible = true
	_rings[i][2] = 0.0


## 天、雾、倒影跟着翻转变化。
func _mood() -> void:
	match stage:
		Stage.TURN:
			var t := clampf(_age / TURN_SECONDS, 0.0, 1.0)
			_weather.level = maxf(1.0 - smoothstep(0.0, 0.14, t), smoothstep(0.90, 1.0, t))
			_weather.surge = lerpf(0.04, 0.06, sin(PI * t))
			_weather.veil = 0.85 * smoothstep(0.20, 0.48, t) * (1.0 - smoothstep(0.52, 0.85, t))
			var angle := _angle()
			# 水、天和城只有一份：转到侧成一条线时换成另一边的，差的正好是半圈。
			_weather.spin = angle if angle < PI * 0.5 else angle - PI
			_weather.hub = pivot + Vector3.UP * HIGH * 0.5
			_weather.roll = _rolled(pivot, _weather.spin)
			_weather.ground_shift = Vector2.ZERO if angle < PI * 0.5 else Vector2(landing.x - pivot.x, landing.z - pivot.z)
		Stage.SETTLE:
			var t := clampf(_age / SETTLE_SECONDS, 0.0, 1.0)
			_weather.level = 1.0
			_weather.veil = 0.0
			_weather.surge = 0.04 * (1.0 - smoothstep(0.0, 0.8, t))
			_weather.roll = Transform3D.IDENTITY
			_weather.spin = 0.0
			_weather.ground_shift = Vector2.ZERO
		Stage.REST:
			_weather.surge = 0.0


## 世界已经转了多少，0 到 π。先慢后快再慢，落地前略微冲过头再回来。
func _angle() -> float:
	var t := clampf(_age / TURN_SECONDS, 0.0, 1.0)
	return PI * smoothstep(0.0, 1.0, t) + deg_to_rad(5.0) * sin(PI * t) * sin(PI * t) * t


static func _rolled(at: Vector3, angle: float) -> Transform3D:
	var middle := at + Vector3.UP * HIGH * 0.5
	return Transform3D(Basis.IDENTITY, middle) * Transform3D(Basis(PartyFrame.ahead(), angle), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -middle)


## 离开的那块：转过去的同时往外飞，方向始终是它自己的“下面”。
static func _away(at: Vector3, angle: float) -> Transform3D:
	var out := FLUNG * smoothstep(0.22, 0.95, angle / PI)
	return Transform3D(Basis.IDENTITY, Vector3.DOWN.rotated(PartyFrame.ahead(), angle) * out) * _rolled(at, angle)


## 场景裁剪之后调用：把两块地摆到此刻的位置，并保证它们看得见。
func pose() -> void:
	if coming.is_empty():
		return
	var here := Transform3D(Basis.IDENTITY, pivot - landing)
	match stage:
		Stage.REST, Stage.GATHER:
			var hidden := HIDDEN * (1.0 - smoothstep(0.0, 1.0, reveal))
			for node in coming:
				node.transform = Transform3D(Basis.IDENTITY, Vector3.UP * hidden) * _rolled(pivot, PI) * here
				node.visible = reveal > 0.01
		Stage.TURN:
			var angle := _angle()
			for node in coming:
				node.transform = _rolled(pivot, angle + PI) * here
				node.visible = true
			for node in leaving:
				node.transform = _away(pivot, angle)
				node.visible = true
		Stage.SETTLE:
			# 从此按目的地的真实位置算：来的地块归位，离开的那块倒挂在头顶，升进雾里。
			var t := clampf(_age / SETTLE_SECONDS, 0.0, 1.0)
			for node in coming:
				node.transform = Transform3D.IDENTITY
				node.visible = true
			for node in leaving:
				node.transform = Transform3D(Basis.IDENTITY, Vector3.UP * HIDDEN * t) * _away(landing, PI) * here.affine_inverse()
				node.visible = true
