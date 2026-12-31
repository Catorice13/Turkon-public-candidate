extends Node3D
## 泗寿司招式特效的笔触，全部循环使用，战斗中不新建材质。什么时候用哪一笔由 sushi_view.gd 决定。
##   trail(谁, 在哪, 颜色, 多宽, 留几秒)          每步叫一次，身后拖出一道自己收尖的光弧
##   crown(在哪, 半径, 多高, 汁水, 往哪边倒)      溅起来的一圈汁冠：芒果、酱、鱼籽、果昔、木屑各一套颜色
##   splat(在哪, 半径, 汁水, 几秒)                地上一滩，马上从边缘往里收掉；只是样子，不伤人
##   shock(在哪, 半径, 颜色, 几秒, 多亮)          地上震开的一圈光纹
##   skim_*                                      鳗鱼踩板犁开的那道酱浪
##   encore(芒果, 拍子, 场地)                     聚光、整圈光、店里压暗
## 着色器在 ../../enemies/sushi_four/fx/。都不用红色：红色只留给出招前的预警。

const Models = preload("models.gd")
const Ground = preload("ground.gd")
const Strokes = preload("strokes.gd")
const Toss = preload("toss.gd")
const Look = preload("../../enemies/sushi_four/look.gd")
const Place = preload("../../sushi_shop/view/place.gd")
const STREAK = preload("../../enemies/sushi_four/fx/streak.gdshader")
const SHOCK = preload("../../enemies/sushi_four/fx/shock.gdshader")
const PUDDLE = preload("../../enemies/sushi_four/fx/puddle.gdshader")
const SKIM = preload("../../enemies/sushi_four/fx/skim.gdshader")
const ENCORE = preload("../../enemies/sushi_four/fx/encore.gdshader")
const BEAM = preload("../../enemies/sushi_four/fx/beam.gdshader")
const SPLASH = preload("splash.gdshader")

## 汁水的颜色：深处、薄处、沫，和地上那一滩的 [面上, 外沿, 果肉]。
const JUICES := {
	&"mango": [[Color("e07d00"), Color("ffb224"), Color("ffe27a")], [Color("ff9d12"), Color("8a4300"), Color("ffcf55")]],
	&"sauce": [[Color("3a1204"), Color("b4560f"), Color("ffb347")], [Color("7a2c08"), Color("280b02"), Color("c8731e")]],
	&"roe": [[Color("c43000"), Color("ff7417"), Color("ffc06a")], [Color("ff6410"), Color("8a2200"), Color("ffab52")]],
	&"green": [[Color("4f7d12"), Color("a9d13e"), Color("eaffa0")], [Color("9ac52c"), Color("35610d"), Color("e2f58a")]],
}
const SEGMENTS := 640
const CROWNS := 7
const CROWN_SECONDS := 0.42
const SPLATS := 5
const SHOCKS := 7
const SKIMS := 4
## 冲完以后那道酱还留多久，与 skim.gdshader 的 LAST 一致。
const SKIM_SECONDS := 0.85
## 安可时店里各样光压到几成。
const DIM_SUN := 0.34
const DIM_LAMP := 0.40
const DIM_AIR := 0.42

## 海苔碎片、木屑、鱼籽皮。
var flakes: Toss
var chips: Toss
var peel: Toss

var _now := 1.0
var _streaks := MultiMesh.new()
var _streak_node := MultiMeshInstance3D.new()
var _next := 0
## 谁 → [上一次在哪, 那时的时刻]。
var _last := {}

var _crowns: Array[MeshInstance3D] = []
var _splats: Array[MeshInstance3D] = []
var _shocks: Array[MeshInstance3D] = []
var _skims: Array[MeshInstance3D] = []
## 正画着的：节点 → {age, life, ...}。
var _live := {}
var _seed := 0
## 鳗鱼 → 它正在犁的那一道。
var _riding := {}

var _pool := Ground.plane(ENCORE)
var _beam := MeshInstance3D.new()
var _spot := SpotLight3D.new()
var _dim := 0.0
var _beat := 0.0
## 压暗以前各盏灯多亮：[灯, 多亮, 压到几成]。
var _lamps: Array[Array] = []
var _air: Environment
var _air_was := 0.0


func _init() -> void:
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE
	_streaks.transform_format = MultiMesh.TRANSFORM_3D
	_streaks.use_colors = true
	_streaks.mesh = sheet
	_streaks.instance_count = SEGMENTS
	_streak_node.multimesh = _streaks
	_streak_node.material_override = _paint(STREAK, 4)
	_streak_node.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800))
	_streak_node.top_level = true
	_streak_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_streak_node)
	_wipe_streaks()
	for i in CROWNS:
		var node := Models.part(Strokes.curtain_mesh(), _paint(SPLASH, 0))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-3.5, 0, -3.5), Vector3(7, 2.5, 7))
		node.material_override.set_shader_parameter("open", Ground.all_open())
		_crowns.append(node)
	for i in SPLATS:
		var node := Ground.plane(PUDDLE)
		node.material_override.render_priority = -1
		_splats.append(node)
	for i in SHOCKS:
		var node := Ground.plane(SHOCK)
		node.material_override.render_priority = 0
		_shocks.append(node)
	for i in SKIMS:
		var node := Models.part(Strokes.lane_mesh(), _paint(SKIM, -1))
		node.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 3, 26))
		_skims.append(node)
	for node: MeshInstance3D in _crowns + _splats + _shocks + _skims:
		node.hide()
		add_child(node)
	flakes = Toss.new(_scrap(0.72, 0.04, true), 90, {"pale": Color("52664a"), "dark": Color("0c1810"), "gravity": 3.4, "stretch": 0.0, "spin": 9.0, "bounce": 0.0, "roughness": 0.16, "glow": 0.10})
	chips = Toss.new(_scrap(0.34, 0.16), 120, {"pale": Color("f0c07a"), "dark": Color("7a431a"), "gravity": 9.0, "stretch": 0.0, "spin": 15.0, "bounce": 0.45, "roughness": 0.6, "glow": 0.30})
	peel = Toss.new(_scrap(0.80, 0.04), 50, {"pale": Color("ffb46a"), "dark": Color("ff4e0c"), "gravity": 7.0, "stretch": 0.0, "spin": 8.0, "bounce": 0.2, "roughness": 0.12, "glow": 0.55})
	for one: Toss in [flakes, chips, peel]:
		add_child(one)
	_pool.material_override.render_priority = -1
	add_child(_pool)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.55
	cone.bottom_radius = 2.3
	cone.height = 8.0
	cone.radial_segments = 40
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	_beam.mesh = cone
	_beam.material_override = _paint(BEAM, 3)
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.hide()
	add_child(_beam)
	_spot.basis = Basis.looking_at(Vector3.DOWN, Vector3.FORWARD)
	_spot.light_color = Color("ffd694")
	_spot.spot_range = 11.0
	_spot.spot_angle = 22.0
	_spot.spot_angle_attenuation = 0.6
	_spot.spot_attenuation = 0.4
	_spot.shadow_enabled = false
	_spot.hide()
	add_child(_spot)


func _paint(shader: Shader, priority: int) -> ShaderMaterial:
	var out := ShaderMaterial.new()
	out.shader = shader
	out.render_priority = priority
	return out


## 一片弯着的碎片，形状不规整：往外飞时一翻一翻地亮。wide 是宽和长的比，thick 是厚；square 是撕下来的方片，海苔用。
static func _scrap(wide: float, thick: float, square := false) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := [Vector2(1.0, 0.15), Vector2(0.55, 0.92), Vector2(-0.35, 0.70), Vector2(-1.0, 0.25), Vector2(-0.70, -0.80), Vector2(0.30, -1.0)]
	if square:
		rim = [Vector2(1.0, 0.95), Vector2(0.10, 0.86), Vector2(-0.95, 1.0), Vector2(-1.0, -0.90), Vector2(0.05, -1.0), Vector2(0.92, -0.86)]
	for face: float in [1.0, -1.0]:
		for i in rim.size():
			var a: Vector2 = rim[i]
			var b: Vector2 = rim[(i + 1) % rim.size()]
			var three := [Vector3(0, 0.16 + face * thick, 0), Vector3(a.x, face * thick * 0.4, a.y * wide), Vector3(b.x, face * thick * 0.4, b.y * wide)]
			if face > 0.0:
				three.reverse()
			var n: Vector3 = (three[2] - three[0]).cross(three[1] - three[0]).normalized()
			for p: Vector3 in three:
				tool.set_normal(n)
				tool.add_vertex(p)
	return tool.commit()


# --- 光弧 ---------------------------------------------------------------

func trail(who: Variant, at: Vector3, tint: Color, wide: float, life: float) -> void:
	if not _last.has(who):
		_last[who] = [at, _now]
		return
	var was: Array = _last[who]
	var way: Vector3 = at - was[0]
	var long := way.length()
	if long < 0.03 and _now - was[1] < 0.1:
		return
	_last[who] = [at, _now]
	# 隔得太远是瞬移，太近是停着，都不连。
	if long < 0.03 or long > 3.0:
		return
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var side := way.cross(camera.global_basis.z if camera != null else Vector3.UP).normalized()
	_streaks.set_instance_transform(_next, Transform3D(way * 1.02, Vector3(_now, _now - was[1], life), side * wide, (at + was[0]) * 0.5))
	_streaks.set_instance_color(_next, tint)
	_next = (_next + 1) % SEGMENTS


## 不再跟着谁画。
func drop(who: Variant) -> void:
	_last.erase(who)


func _wipe_streaks() -> void:
	for i in SEGMENTS:
		_streaks.set_instance_transform(i, Transform3D(Vector3.RIGHT * 0.001, Vector3(-99.0, 0.0, 0.01), Vector3.BACK * 0.001, Vector3.DOWN * 4.0))
		_streaks.set_instance_color(i, Color(0, 0, 0, 0))
	_last.clear()


# --- 溅起来的和震开的 ---------------------------------------------------

## 从一排里挑一个闲着的；都忙着就拿最老的。
func _pick(row: Array[MeshInstance3D], life: float) -> MeshInstance3D:
	var best := row[0]
	for node in row:
		if not _live.has(node):
			best = node
			break
		if _live[node].age / _live[node].life > _live[best].age / _live[best].life:
			best = node
	_seed += 1
	_live[best] = {"age": 0.0, "life": life}
	best.material_override.set_shader_parameter("seed", fposmod(_seed * 2.4, TAU))
	best.show()
	return best


func crown(at: Vector3, radius: float, tall: float, kind: StringName, lean := Vector2.ZERO, seconds := CROWN_SECONDS) -> void:
	var node := _pick(_crowns, seconds)
	node.global_position = Vector3(at.x, 0.012, at.z)
	var tints: Array = JUICES[kind][0]
	for pair: Array in [["radius", radius], ["tall", tall], ["lean", lean], ["age", 0.0], ["deep", tints[0]], ["clear", tints[1]], ["foam", tints[2]], ["ink", tints[0]], ["juicy", 0.55 if kind == &"sauce" else 0.9]]:
		node.material_override.set_shader_parameter(pair[0], pair[1])


func splat(at: Vector3, radius: float, kind: StringName, seconds := 0.75) -> void:
	var node := _pick(_splats, seconds)
	var half := radius * 1.12
	node.global_transform = Transform3D(Basis.from_scale(Vector3(half * 2.0, 1, half * 2.0)), Vector3(at.x, 0.0265 + 0.0003 * (_seed % 6), at.z))
	var tints: Array = JUICES[kind][1]
	for pair: Array in [["radius", radius], ["half_size", half], ["grown", 0.1], ["left", 1.0], ["rim", 0.10], ["body", tints[0]], ["edge", tints[1]], ["fleck", tints[2]]]:
		node.material_override.set_shader_parameter(pair[0], pair[1])


func shock(at: Vector3, radius: float, tint: Color, seconds := 0.45, strength := 1.0) -> void:
	var node := _pick(_shocks, seconds)
	node.global_transform = Transform3D(Basis.from_scale(Vector3(radius * 2.0, 1, radius * 2.0)), Vector3(at.x, 0.030 + 0.0004 * (_seed % 8), at.z))
	for pair: Array in [["tint", tint], ["age", 0.0], ["strength", strength]]:
		node.material_override.set_shader_parameter(pair[0], pair[1])


func _show_live(delta: float) -> void:
	for node: MeshInstance3D in _live.keys():
		var row: Dictionary = _live[node]
		row.age += delta
		var t: float = row.age / row.life
		if t >= 1.0:
			node.hide()
			_live.erase(node)
			continue
		var paint: ShaderMaterial = node.material_override
		if node in _splats:
			paint.set_shader_parameter("grown", ease(clampf(row.age / 0.13, 0.05, 1.0), 0.35))
			paint.set_shader_parameter("left", 1.0 - smoothstep(0.35, 1.0, t))
			paint.set_shader_parameter("clock", _now)
		else:
			paint.set_shader_parameter("age", t)


# --- 踩板的酱浪 ---------------------------------------------------------

func skim(who: Node3D, way: Vector3, speed: float) -> void:
	var at := Vector3(who.global_position.x, 0.0, who.global_position.z)
	if not _riding.has(who):
		var node := _skims[0]
		for one in _skims:
			if not one.visible:
				node = one
		for other: Variant in _riding.keys():
			if _riding[other].node == node:
				_riding.erase(other)
		_seed += 1
		node.material_override.set_shader_parameter("seed", fposmod(_seed * 3.7, 20.0))
		node.global_transform = Transform3D(Basis(Vector3.UP.cross(way), Vector3.UP, way), at)
		node.show()
		_riding[who] = {"node": node, "from": at, "since": 0.0, "speed": speed, "head": 0.0}
	var row: Dictionary = _riding[who]
	row.head = maxf(row.head, row.from.distance_to(at))
	row.speed = maxf(row.speed, speed)
	row.since = -1.0


## 正踩着板的都在 skim 里报过到；没报到的就是停下来了，让它自己摊平干掉。
func _show_skims(delta: float) -> void:
	for who: Variant in _riding.keys():
		var row: Dictionary = _riding[who]
		var stopped: bool = row.since >= 0.0
		row.since = maxf(row.since, 0.0)
		var paint: ShaderMaterial = row.node.material_override
		for pair: Array in [["head", maxf(row.head, 0.01)], ["since", row.since], ["speed", maxf(row.speed, 1.0)], ["clock", _now]]:
			paint.set_shader_parameter(pair[0], pair[1])
		if stopped and row.since > SKIM_SECONDS:
			row.node.hide()
			_riding.erase(who)
			continue
		row.since += delta


## 停下来了：下一次要另起一道。
func skim_end(who: Node3D) -> void:
	if _riding.has(who) and _riding[who].since >= 0.0:
		_riding[{}] = _riding[who]
		_riding.erase(who)


# --- 安可 ---------------------------------------------------------------

func beat() -> void:
	_beat = 1.0


## mango 是正在独奏的那只，没有就是 null；field 是 [场地正中, 半长半宽, 圆角]。
func encore(mango: Node3D, field: Array, place: Place, delta: float) -> void:
	_dim = move_toward(_dim, 1.0 if mango != null else 0.0, delta / (0.30 if mango != null else 0.45))
	_beat = maxf(_beat - delta * 3.6, 0.0)
	_house(place)
	var on := _dim > 0.001
	_beam.visible = on
	_spot.visible = on
	_spot.light_energy = 4.0 * _dim
	_beam.material_override.set_shader_parameter("strength", _dim * (0.85 + 0.5 * _beat))
	if mango != null:
		var at := Vector3(mango.global_position.x, 0.0, mango.global_position.z)
		_beam.global_position = at + Vector3.UP * 4.0
		_spot.global_position = at + Vector3.UP * 8.5
	_pool.visible = mango != null and mango.has_method("ringing")
	if not _pool.visible:
		return
	var radius: float = mango.ring_radius if mango.ringing() else 0.0
	var half: float = maxf(radius + 1.0, 3.6)
	_pool.global_transform = Transform3D(Basis.from_scale(Vector3(half * 2.0, 1, half * 2.0)), Vector3(mango.global_position.x, 0.033, mango.global_position.z))
	var way: Vector3 = mango.gap_way(0)
	for pair: Array in [["half_size", half], ["radius", radius if radius > 0.0 else -5.0], ["band", mango.def.ring_band], ["strength", _dim], ["beat", _beat], ["gap_turn", atan2(way.z, way.x)], ["gaps", float(mango.def.gaps)],
			["gap_half", deg_to_rad(mango.def.gap_deg) * 0.5], ["field_at", field[0]], ["field_half", field[1]], ["field_corner", field[2]]]:
		_pool.material_override.set_shader_parameter(pair[0], pair[1])


## 店里的灯暗下去，完了还原。环境是整个商场共用的一份，所以一定要还回去。
func _house(place: Place) -> void:
	if _dim > 0.0 and _lamps.is_empty() and place != null:
		for lamp: Light3D in place.find_children("*", "Light3D", true, false):
			_lamps.append([lamp, lamp.light_energy, DIM_SUN if lamp is DirectionalLight3D else DIM_LAMP])
		for world: WorldEnvironment in place.find_children("*", "WorldEnvironment", true, false):
			_air = world.environment
			_air_was = _air.ambient_light_energy
	for row in _lamps:
		if is_instance_valid(row[0]):
			row[0].light_energy = row[1] * lerpf(1.0, row[2], _dim)
	if _air != null:
		_air.ambient_light_energy = _air_was * lerpf(1.0, DIM_AIR, _dim)
	if _dim <= 0.0:
		_lamps.clear()
		_air = null


# --- 每一步 -------------------------------------------------------------

func present(delta: float) -> void:
	_now += delta
	_streak_node.material_override.set_shader_parameter("now", _now)
	_show_live(delta)
	_show_skims(delta)
	for one: Toss in [flakes, chips, peel]:
		one.present(delta)


func _all() -> Array:
	return _crowns + _splats + _shocks + _skims


func rest() -> void:
	for node: MeshInstance3D in _all():
		node.hide()
	_live.clear()
	_riding.clear()
	_wipe_streaks()
	_dim = 0.0
	_beat = 0.0
	_house(null)
	for node: Node3D in [_pool, _beam, _spot]:
		node.hide()
	for one: Toss in [flakes, chips, peel]:
		one.rest()


func _exit_tree() -> void:
	_dim = 0.0
	_house(null)


## 预热用：每种各亮一件。
func show_off(at: Vector3) -> void:
	for node: MeshInstance3D in [_crowns[0], _splats[0], _shocks[0], _skims[0], _pool, _beam]:
		node.show()
		node.global_position = at + Vector3.UP * 0.03
	_shocks[0].material_override.set_shader_parameter("age", 0.3)
	_crowns[0].material_override.set_shader_parameter("age", 0.3)
	_spot.show()
	_spot.global_position = at + Vector3.UP * 4.0
	_last[self] = [at, _now]
	trail(self, at + Vector3(0.5, 0.5, 0.0), Color(1, 0.6, 0.1, 1), 0.2, 9.0)
	for one: Toss in [flakes, chips, peel]:
		one.ring(at + Vector3.UP * 0.4, 0.2, 4, 0.2, 0.4, 0.05, 9.0)
		one.present(1.0 / 60.0)
