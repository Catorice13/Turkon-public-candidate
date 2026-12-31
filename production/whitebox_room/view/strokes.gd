extends Node3D
## 出手那一下由招式自己撑起的地面：红色预警收掉以后，这里接着画水墨的笔触和水花。不用红色。
## 跳压：一圈水冠加一团往外散的淡墨。拉丝弹射：身后犁开一道水痕，到头撞起一片水。撒芝麻：顺着泼出去的方向扫一笔飞白。
## 搓条横扫的扫痕跟着长条走，在 foes/qingtuan_marks.gd，这里只从两头甩水珠。
## 画到哪里就是打到哪里：范围、朝向、缺口、快慢都读规则。笔触按规则的步数走，出招的人顿住时一起停，被打断就收掉。

const Battle = preload("res://combat/battle.gd")
const Foe = preload("res://combat/foe.gd")
const StrikeDef = preload("res://combat/data/strike_def.gd")
const Ground = preload("ground.gd")
const Models = preload("models.gd")
const Pond = preload("pond.gd")
const Toss = preload("toss.gd")
const BLOT = preload("blot.gdshader")
const SPLASH = preload("splash.gdshader")
const FURROW = preload("furrow.gdshader")
const FLICK = preload("flick.gdshader")

const DT := 1.0 / 60.0
## 几步散完。都在半秒上下。
const LIFE := {BLOT: 32, SPLASH: 24, FURROW: 24, FLICK: 26}
## 被打断以后几步收掉。
const CUT := 5
## 压在红色预警底下，不挡下一次提示。
const UNDER := -1
## 地上的笔触离地多高，比预警低一点。
const HIGH := 0.024
## 水冠多高：伤人的半径的几成，最高多少米。
const TALL := Vector2(0.36, 0.56)
## 弹射到头那一片，正对着的一侧有多高。
const CREST := 0.66

## 这几只砸地不溅水：汁冠由 sushi_view.gd 画。
const DRY: Array[StringName] = [&"mango_sushi", &"avocado_sushi", &"eel_sushi", &"roe_sushi"]

## 正在画的一笔。until 是这一次出手到第几步才算打完，之前被打断就收掉；left 是还剩几成没收掉。
class Stroke:
	extends RefCounted
	var node: MeshInstance3D
	var kind: Shader
	var foe: Node3D
	var run: RefCounted
	var until := 0
	## 比别的多活几步：水痕从弹出去算起，要等最后一处也干透。
	var extra := 0
	var age := 0
	var power := 1.0
	var left := 1.0
	var from := Vector3.ZERO
	var strike: Resource

var shown: Array[Stroke] = []
## 溅起来的水珠，和冲击波共用一份。
var drops: Toss

var _idle := {}
var _seed := 0
## 正在犁的那一道：敌人 → 笔触。
var _ploughing := {}
## 敌人 → 上一次按时刻画过的 [哪一次出招, 第几步]，顿住时同一步不重复画。
var _done := {}

static var _grid: ArrayMesh
static var _curtain: ArrayMesh


# --- 每一步 -------------------------------------------------------------

## low 把场地上一点换成那里的地面。
func present(battle: Battle, low: Callable) -> void:
	for stroke: Stroke in shown.duplicate():
		_age(stroke)
	for e: Dictionary in battle.events:
		match e.kind:
			&"slam":
				if not e.foe.def.look in DRY:
					_slam(battle, e.foe, low.call(e.at), e.strike.reach, 1.0)
			&"splat":
				_arrive(battle, e.foe, low.call(e.at))
			&"seed_burst":
				_slam(battle, null, low.call(e.at), e.seed.def.radius, 0.75)
			&"restarted":
				rest()
	for foe: Foe in battle.foes:
		if foe.state != Foe.State.ATTACK or foe.run == null:
			continue
		if foe.has_method("slinging") and foe.slinging() == "thrust":
			_plough(foe, low)
		if foe.has_method("rolling") and foe.rolling():
			_flick_drops(foe, low)
		if _done.get(foe) == [foe.run.id, foe.run.clock]:
			continue
		_done[foe] = [foe.run.id, foe.run.clock]
		for i in foe.run.def.strikes.size():
			var strike: StrikeDef = foe.run.def.strikes[i]
			if strike.open_tick != foe.run.clock:
				continue
			if strike.fan != null:
				_pour(battle, foe, i, low.call(foe.global_position))
			elif strike.shape == StrikeDef.Shape.RING and foe.has_method("echoing"):
				# 小青团扑下来，同一套，小而淡。
				_slam(battle, foe, low.call(foe.global_position), strike.reach, 0.7)
				Pond.splash(foe.global_position, 0.30)
	for foe: Variant in _done.keys():
		if not is_instance_valid(foe) or not foe in battle.foes:
			_done.erase(foe)
			_ploughing.erase(foe)


## 出招的人顿住、冻住时停在那里。还没打完就被打断的，几步收掉。
func _age(stroke: Stroke) -> void:
	var there := is_instance_valid(stroke.foe)
	if there and stroke.foe.alive() and (stroke.foe.hold > 0 or stroke.foe.frozen > 0):
		return
	stroke.age += 1
	if stroke.run != null and stroke.run.clock < stroke.until and not (there and stroke.foe.run == stroke.run):
		stroke.left -= 1.0 / CUT
	if stroke.age >= LIFE[stroke.kind] + stroke.extra or stroke.left <= 0.0:
		_put_back(stroke)
		return
	_paint(stroke)


func _paint(stroke: Stroke) -> void:
	var paint: ShaderMaterial = stroke.node.material_override
	var age: float = float(stroke.age) / LIFE[stroke.kind]
	paint.set_shader_parameter("strength", stroke.power * stroke.left)
	match stroke.kind:
		BLOT:
			paint.set_shader_parameter("age", age)
			paint.set_shader_parameter("ticks", float(stroke.age))
		SPLASH:
			paint.set_shader_parameter("age", lerpf(1.0, age, stroke.left))
		FURROW:
			paint.set_shader_parameter("ticks", float(stroke.age))
		FLICK:
			paint.set_shader_parameter("age", age)
			paint.set_shader_parameter("front", stroke.strike.reach + stroke.strike.shot.speed * stroke.age * DT)


# --- 各招 ---------------------------------------------------------------

## 重重落地。reach 是伤人的半径；power 是浓淡，小的、轻的淡一点。lean 是往哪边撞的。
func _slam(battle: Battle, foe: Foe, at: Vector3, reach: float, power: float, lean := Vector2.ZERO, tall := 0.0) -> void:
	var open := Ground.open_ways(battle, at, reach + 0.2)
	var blot := _take(BLOT, foe, at)
	blot.power = power
	blot.node.global_transform = Transform3D(Basis.from_scale(Vector3(reach + 0.1, 0.5, reach + 0.1) * 2.0), at + Vector3.UP * HIGH)
	for pair: Array in [["radius", reach], ["half_size", reach + 0.1], ["open", open]]:
		blot.node.material_override.set_shader_parameter(pair[0], pair[1])
	_paint(blot)
	var crown := _take(SPLASH, foe, at)
	crown.node.global_transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.01)
	for pair: Array in [["radius", reach], ["tall", tall if tall > 0.0 else minf(reach * TALL.x, TALL.y)], ["lean", lean], ["open", open]]:
		crown.node.material_override.set_shader_parameter(pair[0], pair[1])
	_paint(crown)


## 弹过去的一路。起点在弹出去那一步定好，水痕只画到身子现在的地方。
func _plough(foe: Foe, low: Callable) -> void:
	var stroke: Stroke = _ploughing.get(foe)
	var part: int = foe.run.segment_index()
	var end: int = foe.run.def.segments[part + 1].from_tick if part + 1 < foe.run.def.segments.size() else foe.run.def.total_ticks
	if stroke == null or stroke.run != foe.run or stroke.until != end:
		stroke = _take(FURROW, foe, foe.takeoff)
		stroke.run = foe.run
		stroke.until = end
		stroke.extra = foe.run.segment_ticks()
		stroke.from = foe.takeoff
		_ploughing[foe] = stroke
		var ground: Vector3 = low.call(stroke.from)
		stroke.node.global_transform = Transform3D(Basis.IDENTITY, ground + Vector3.UP * HIGH)
		var way: Vector3 = foe.landing - foe.takeoff
		for pair: Array in [["from", Vector2.ZERO], ["to", Vector2(way.x, way.z)], ["half_widths", foe.lane_widths() * 0.5], ["flight", float(foe.run.segment_ticks())], ["dry_ticks", float(LIFE[FURROW])], ["snap", foe.SNAP]]:
			stroke.node.material_override.set_shader_parameter(pair[0], pair[1])
		_paint(stroke)
	var gone: float = stroke.from.distance_to(foe.global_position)
	stroke.node.material_override.set_shader_parameter("head", gone)
	if foe.hold > 0 or foe.frozen > 0 or gone < 0.1:
		return
	# 两边翻起来的水甩出水珠，水面跟着往两边荡。
	var along: Vector3 = (foe.landing - stroke.from).normalized()
	var wide: Vector2 = foe.lane_widths() * 0.5
	for side: float in [-1.0, 1.0]:
		var out := along.cross(Vector3.UP) * side
		var at: Vector3 = foe.global_position + out * lerpf(wide.x, wide.y, clampf(gone / maxf(stroke.from.distance_to(foe.landing), 0.01), 0.0, 1.0)) * 0.88
		var floor_at: Vector3 = low.call(at)
		if stroke.age % 3 == 1:
			Pond.splash(at, 0.24)
		for i in 2:
			_seed += 1
			drops.throw(floor_at + Vector3.UP * 0.12 - along * drops.odd(_seed) * 0.5, out * (0.5 + 0.7 * drops.odd(_seed + 3)) + along * 1.4 + Vector3.UP * (1.5 + 1.3 * drops.odd(_seed + 5)), 0.040 * (0.6 + 0.8 * drops.odd(_seed + 7)), 0.6, drops.odd(_seed + 9), floor_at.y)


## 弹到头：往前撞起一片水。宽度就是终点那一头的判定。
func _arrive(battle: Battle, foe: Foe, at: Vector3) -> void:
	var stroke: Stroke = _ploughing.get(foe)
	var reach := 0.95
	for strike in foe.run.def.strikes:
		if strike.shape == StrikeDef.Shape.SWEEP and strike.open_tick <= foe.run.clock:
			reach = strike.width_at(1.0) * 0.5
	var way: Vector3 = foe.facing
	if stroke != null:
		way = stroke.from.direction_to(foe.global_position)
		stroke.node.material_override.set_shader_parameter("head", stroke.from.distance_to(foe.global_position))
	_ploughing.erase(foe)
	_slam(battle, foe, at, reach, 0.85, Vector2(way.x, way.z) * 0.85, CREST)
	for i in 14:
		_seed += 1
		var out := way.rotated(Vector3.UP, (drops.odd(_seed) - 0.5) * 2.2)
		drops.throw(at + out * reach * 0.8 + Vector3.UP * 0.1, out * (0.7 + 1.2 * drops.odd(_seed + 2)) + Vector3.UP * (1.8 + 1.8 * drops.odd(_seed + 4)), 0.050 * (0.6 + 0.8 * drops.odd(_seed + 6)), 0.7, drops.odd(_seed + 8), at.y)


## 泼出去一把芝麻。
func _pour(battle: Battle, foe: Foe, wave: int, at: Vector3) -> void:
	var strike: StrikeDef = foe.run.def.strikes[wave]
	var far: float = strike.reach + strike.shot.speed * strike.shot.life_ticks * DT
	var half := minf(strike.reach + strike.shot.speed * LIFE[FLICK] * DT, far) + 0.1
	var stroke := _take(FLICK, foe, at)
	stroke.strike = strike
	# 小青团那一把又小又淡。
	stroke.power = clampf(foe.def.radius / 0.95, 0.55, 1.0)
	stroke.node.global_transform = Transform3D(Basis.from_scale(Vector3(half, 0.5, half) * 2.0), at + Vector3.UP * HIGH)
	for pair: Array in [["start", minf(strike.reach, foe.def.radius)], ["radius", far], ["half_size", half], ["heading", atan2(foe.facing.z, foe.facing.x)], ["cell", deg_to_rad(strike.fan.cell_deg)],
			["cells", float(strike.fan.cells)], ["per_cell", float(strike.fan.per_cell)], ["gap", float(foe.gap_of(wave))], ["open", Ground.open_ways(battle, at, half)]]:
		stroke.node.material_override.set_shader_parameter(pair[0], pair[1])
	_paint(stroke)
	for cell in strike.fan.cells:
		if cell != foe.gap_of(wave):
			Pond.splash(at + foe.facing.rotated(Vector3.UP, strike.fan.middle(cell)) * (foe.def.radius + 0.5), 0.10 + 0.12 * foe.def.radius)


## 长条两头甩出来的水珠，越快越多，顺着转的方向飞。
func _flick_drops(foe: Foe, low: Callable) -> void:
	if foe.hold > 0 or foe.frozen > 0 or foe.spin < 90.0:
		return
	var side: float = foe.run.def.strikes[0].side
	var right := Vector3.UP.cross(foe.facing)
	for end: float in [1.0, -1.0]:
		_seed += 1
		if drops.odd(_seed) > 0.10 + 0.55 * foe.heat():
			continue
		var out := right * end
		var arm: float = foe.arms.x if end > 0.0 else foe.arms.y
		var at: Vector3 = low.call(foe.global_position + out * maxf(arm - 0.12, 0.1))
		var fast: float = deg_to_rad(foe.spin) * arm
		drops.throw(at + Vector3.UP * (0.15 + 0.3 * drops.odd(_seed + 1)), Vector3.UP.cross(out) * side * minf(fast * 0.09, 3.6) + Vector3.UP * (0.9 + 1.5 * drops.odd(_seed + 3)) - out * 0.3, 0.036 * (0.6 + 0.9 * drops.odd(_seed + 5)), 0.55, drops.odd(_seed + 7), at.y)
		if _seed % 3 == 0:
			Pond.splash(at, 0.20)


# --- 备用的 -------------------------------------------------------------

func _take(kind: Shader, foe: Foe, at: Vector3) -> Stroke:
	var spare: Array = _idle.get_or_add(kind, [])
	var stroke := Stroke.new()
	stroke.node = spare.pop_back() if not spare.is_empty() else _make(kind)
	stroke.kind = kind
	stroke.foe = foe
	stroke.from = at
	_seed += 1
	stroke.node.material_override.set_shader_parameter("seed", fposmod(_seed * 0.618, 1.0) * 6.0)
	stroke.node.show()
	shown.append(stroke)
	return stroke


func _make(kind: Shader) -> MeshInstance3D:
	var node: MeshInstance3D
	if kind in [BLOT, FLICK]:
		node = Ground.plane(kind)
	else:
		var paint := ShaderMaterial.new()
		paint.shader = kind
		node = Models.part(lane_mesh() if kind == FURROW else curtain_mesh(), paint)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-14, -0.1, -14), Vector3(28, 2, 28)) if kind == FURROW else AABB(Vector3(-2.5, 0, -2.5), Vector3(5, 1, 5))
	node.material_override.render_priority = UNDER
	if kind != FURROW:
		node.material_override.set_shader_parameter("open", Ground.all_open())
	if kind == SPLASH:
		node.material_override.render_priority = 0
		Pond.dress(node.material_override, &"surf")
	add_child(node)
	return node


func _put_back(stroke: Stroke) -> void:
	stroke.node.hide()
	_idle[stroke.kind].append(stroke.node)
	shown.erase(stroke)


## 预热用：每种笔触各一份。
func show_off(at: Vector3) -> void:
	for kind: Shader in LIFE:
		var stroke := _take(kind, null, at)
		stroke.node.global_transform = Transform3D(Basis.from_scale(Vector3(2, 1, 2)) if kind in [BLOT, FLICK] else Basis.IDENTITY, at + Vector3.UP * HIGH)
		for pair: Array in [["age", 0.3], ["ticks", 6.0], ["head", 2.0], ["front", 1.4], ["half_size", 1.0]]:
			stroke.node.material_override.set_shader_parameter(pair[0], pair[1])


func rest() -> void:
	for stroke: Stroke in shown.duplicate():
		_put_back(stroke)
	_ploughing.clear()
	_done.clear()


## 长条形的方格：UV.x 顺着去路，UV.y 横着。摆成什么样由着色器算。
static func lane_mesh() -> ArrayMesh:
	if _grid == null:
		_grid = _weave(48, 20)
	return _grid


## 围一圈的水帘：UV.x 绕一圈，UV.y 从根到顶。
static func curtain_mesh() -> ArrayMesh:
	if _curtain == null:
		_curtain = _weave(120, 9)
	return _curtain


static func _weave(across: int, up: int) -> ArrayMesh:
	var points := PackedVector3Array()
	var ups := PackedVector3Array()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	for i in across + 1:
		for j in up + 1:
			points.append(Vector3(float(i) / across, 0, float(j) / up))
			ups.append(Vector3.UP)
			uvs.append(Vector2(float(i) / across, float(j) / up))
			if i < across and j < up:
				var a := i * (up + 1) + j
				index.append_array([a, a + 1, a + up + 1, a + 1, a + up + 2, a + up + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = ups
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
