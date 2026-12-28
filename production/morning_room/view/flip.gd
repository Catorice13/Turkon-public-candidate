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
const LANDFALL = preload("landfall.gdshader")
const POUR = preload("pour.gdshader")
const UNDERTOW = preload("undertow.gdshader")
signal water_contact(at: Vector3)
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
## 以水触地为零时刻。首股水早于人 8 步到，余水沿新地面淌开。
const WATER_LEAD := 8.0 / 60.0
const FALL_SECONDS := 0.27
const DRAIN_SECONDS := 1.0
## 离开的地块一边转一边被甩开这么远，不会挡在人和镜头中间。
const FLUNG := 15.0
## 穿过水面后浮起来多高。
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
var _in_place := false
var _wide := 0.0
var _splash := Node3D.new()
var _ripples: Array[ShaderMaterial] = []
var _sheet: MeshInstance3D
var _runoff: MeshInstance3D
var _direction := 1.0
var _glass := ColorRect.new()
var _lens := ShaderMaterial.new()


func setup(weather: Weather) -> void:
	_weather = weather
	# A screen pass includes people, weapons and transparent FX. Keep the HUD above it.
	var layer := CanvasLayer.new()
	layer.layer = -1
	add_child(layer)
	layer.add_child(_glass)
	_glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lens.shader = UNDERTOW
	_lens.set_shader_parameter("cloud", Weather.cloud())
	_glass.material = _lens
	_glass.hide()
	add_child(_splash)
	_splash.hide()
	var ring := PlaneMesh.new()
	ring.size = Vector2(7.0, 7.0)
	var crown := CylinderMesh.new()
	crown.top_radius = 1.55
	crown.bottom_radius = 1.15
	crown.height = 0.52
	crown.cap_top = false
	crown.cap_bottom = false
	for mesh: Mesh in [ring, crown]:
		var paint := ShaderMaterial.new()
		paint.shader = SPLASH
		paint.set_shader_parameter("cloud", Weather.cloud())
		paint.set_shader_parameter("ring", 1.0 if mesh == ring else 0.0)
		var node := Models.part(mesh, paint, Vector3.UP * (0.03 if mesh == ring else 0.24))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_splash.add_child(node)
		_ripples.append(paint)
	var curtain := QuadMesh.new()
	curtain.size = Vector2(6.4, 5.6)
	curtain.subdivide_width = 112
	curtain.subdivide_depth = 28
	_sheet = _water_part(curtain, POUR)
	_sheet.material_override.set_shader_parameter("fall_seconds", FALL_SECONDS)
	_sheet.material_override.render_priority = 1
	var floor_water := PlaneMesh.new()
	floor_water.size = Vector2(8.8, 7.8)
	floor_water.subdivide_width = 104
	floor_water.subdivide_depth = 94
	_runoff = _water_part(floor_water, LANDFALL)


func _water_part(mesh: Mesh, shader: Shader) -> MeshInstance3D:
	var paint := ShaderMaterial.new()
	paint.shader = shader
	_weather.add_wet(paint)
	var node := Models.part(mesh, paint)
	node.layers = Weather.Mirror.REAL
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 3.5
	add_child(node)
	node.hide()
	return node


## 换一组地块，或整个重来。
func aim(from: Array[Node3D], to: Array[Node3D], at: Vector3, down: Vector3, reverse := false) -> void:
	reset()
	_direction = -1.0 if reverse else 1.0
	leaving = from
	coming = to
	pivot = at
	landing = down


func reset() -> void:
	stage = Stage.REST
	_glass.hide()
	_wide = 0.0
	reveal = 0.0
	_age = 0.0
	for node in leaving + coming:
		node.transform = Transform3D.IDENTITY
	_splash.hide()
	_sheet.hide()
	_runoff.hide()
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


func start(fighters: Array[Fighter], in_place := false) -> void:
	stage = Stage.GATHER
	_age = 0.0
	_in_place = in_place
	_from.clear()
	for fighter in fighters:
		_from.append(fighter.global_position)
	_splash.position = pivot
	_splash.show()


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
			reveal = maxf(reveal,t)
			if not _in_place:
				for i in fighters.size():
					fighters[i].global_position = _from[i].lerp(pivot + ring_spot(i, fighters.size()), t)
			_weather.surge = 0.04 * t
			if _age >= GATHER_SECONDS:
				stage = Stage.TURN
				_age = 0.0
		Stage.TURN:
			var t := clampf(_age / TURN_SECONDS, 0.0, 1.0)
			for i in fighters.size():
				var lift := LIFT * sin(PI * t) * lerpf(-0.82, 1.0, smoothstep(0.32, 0.66, t))
				var spot := pivot + ring_spot(i, fighters.size())
				# 全员已经站在水里时，等水雾盖住画面再过渡到安全落点。
				if _in_place:
					spot = _from[i].lerp(spot, smoothstep(0.34,0.58,t))
				fighters[i].global_position = spot + Vector3.UP * lift
			if _age >= TURN_SECONDS:
				_land(fighters, camera)
		Stage.SETTLE:
			if _age >= SETTLE_SECONDS:
				stage = Stage.REST
				_runoff.hide()
				_sheet.hide()
				reveal = 0.0
				for node in leaving:
					node.transform = Transform3D.IDENTITY
				leaving = []
				coming = []
	_wide = move_toward(_wide, reveal if stage != Stage.SETTLE else 0.0, delta * 0.9)
	if _splash.visible:
		var age := (_age + (GATHER_SECONDS if stage == Stage.TURN else 0.0)) / 0.75
		_splash.visible = age < 1.0 and busy()
		for paint in _ripples:
			paint.set_shader_parameter("age", minf(age, 1.0))
	var over := pivot + PartyFrame.ahead() * 5.0
	_weather.aloft = Vector4(over.x, over.z, HIGH, 0.16 * reveal if stage == Stage.REST else 0.0)
	_weather.still = reveal if stage == Stage.REST or stage == Stage.GATHER else 0.0
	_mood()
	_pour()


## 镜头每步都会重新取景，在那之后再放宽一点。
func widen(camera: Camera3D) -> void:
	var t := smoothstep(0.0, 1.0, _wide)
	camera.size *= 1.0 + WIDER * t
	camera.v_offset -= LOWER * Weather.view_height(camera) * t
	_glass.visible = busy()
	if not busy():
		return
	var p := (_age - GATHER_SECONDS) / TURN_SECONDS if stage == Stage.GATHER else _age / TURN_SECONDS
	var pull := smoothstep(-0.36, 0.36, p) * (1.0 - smoothstep(0.52, 1.0, p))
	var crest := smoothstep(0.08, 0.48, p) * (1.0 - smoothstep(0.52, 0.89, p))
	# Follow the receding waterline, then focus just beyond the emerging landing.
	camera.size *= 1.0 - 0.32 * pull
	camera.h_offset += pull * (0.68 * _direction * sin(p * PI * 2.0) - 0.48 * (1.0 - camera.mix))
	camera.v_offset += pull * lerpf(-0.45, 0.92, smoothstep(0.08, 0.6, p))
	var focus := pivot + Vector3.UP * (0.16 + 1.3 * smoothstep(0.36,0.67,p)) + PartyFrame.ahead() * (1.0 - crest)
	var uv := camera.unproject_position(focus) / camera.get_viewport().get_visible_rect().size
	_lens.set_shader_parameter("focus", uv)
	_lens.set_shader_parameter("phase", p)
	_lens.set_shader_parameter("direction", _direction)
	_lens.set_shader_parameter("pull", pull)
	_lens.set_shader_parameter("crest", crest)
	if _sheet.visible:
		var mouth := _sheet.position + Vector3.UP * HIGH
		_lens.set_shader_parameter("mouth", camera.unproject_position(mouth) / camera.get_viewport().get_visible_rect().size)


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


func _pour() -> void:
	if stage != Stage.TURN and stage != Stage.SETTLE:
		return
	var time := _age + WATER_LEAD - (TURN_SECONDS if stage == Stage.TURN else 0.0)
	_sheet.visible = time >= -FALL_SECONDS and time < 0.58
	var wet := time >= 0.0 and time < DRAIN_SECONDS
	var first_contact := wet and not _runoff.visible
	_runoff.visible = wet
	if not _sheet.visible and not _runoff.visible:
		return
	# The wood/stone rotates underneath the falling sheet. Only the runoff rotates with it.
	var frame := Basis(Vector3.UP, PartyFrame.YAW)
	var origin := pivot if stage == Stage.TURN else landing
	var pool := _weather.roll * Transform3D(frame, origin + frame * Vector3(-1.42*_direction, 0.07, -0.92))
	if _sheet.visible:
		_sheet.transform = Transform3D(frame, pool.origin)
		_sheet.material_override.set_shader_parameter("seconds", time)
		_sheet.material_override.set_shader_parameter("direction", _direction)
		_sheet.material_override.set_shader_parameter("grade", -tan(_weather.spin))
	if _runoff.visible:
		_runoff.transform = pool
		_runoff.material_override.set_shader_parameter("direction", _direction)
		_runoff.material_override.set_shader_parameter("age", time / DRAIN_SECONDS)
	if first_contact:
		water_contact.emit(pool.origin)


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
			_weather.spin = angle if absf(angle) < PI * 0.5 else angle - PI * _direction
			_weather.hub = pivot + Vector3.UP * HIGH * 0.5
			_weather.roll = _rolled(pivot, _weather.spin)
			_weather.ground_shift = Vector2.ZERO if absf(angle) < PI * 0.5 else Vector2(landing.x - pivot.x, landing.z - pivot.z)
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
	return _direction * (PI * smoothstep(0.0, 1.0, t) + deg_to_rad(5.0) * sin(PI * t) * sin(PI * t) * t)


static func _rolled(at: Vector3, angle: float) -> Transform3D:
	var middle := at + Vector3.UP * HIGH * 0.5
	return Transform3D(Basis.IDENTITY, middle) * Transform3D(Basis(PartyFrame.ahead(), angle), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -middle)


## 离开的那块：转过去的同时往外飞，方向始终是它自己的“下面”。
static func _away(at: Vector3, angle: float) -> Transform3D:
	var out := FLUNG * smoothstep(0.22, 0.95, absf(angle) / PI)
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
