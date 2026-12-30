extends RefCounted
## 青团碗的占位表演。一开始还是第一阶段那颗团子，从鼓到最满的样子裂开、塌成一只碗，再装上芝麻。
## 撒芝麻往前倾着碗沿泼出去，打水漂和第一阶段一样压扁、弹起、砸下。
## 三种倒法一眼分得开：累倒是碗沿软塌塌摊开，破盾是往一边歪倒，破韧是整个往前趴下。只读规则，不改规则。

const Foe = preload("res://combat/foe.gd")
const ActionDef = preload("res://combat/data/action_def.gd")
const FoeDef = preload("res://combat/data/foe_def.gd")
const Models = preload("../models.gd")
const Marks = preload("bowl_marks.gd")
const Flow = preload("pose_flow.gd")
const Dough = preload("dough.gd")
const Hops = preload("hops.gd")

## 离地、高矮、前后倾、左右歪、开成碗、碗沿塌下来、芝麻装了几成、整个鼓大几成、裂缝有多亮。
enum { UP, TALL, TILT, SWAY, OPEN, SLUMP, FILL, SWELL, GLOW, CHANNELS }

## 还是团子时的大小，和第一阶段一样，换形态那一步才接得上。
const WAS := 0.85
## 碗口、碗底的半径和碗有多深，单位米。比第一阶段的团子小一圈。
const RIM := 0.74
const FOOT := 0.39
const DEEP := 0.58
## 芝麻装满时离地多高，碗沿塌下来以后矮到几成。
const HEAP := 0.4
const LOW := 0.66
const DARK := Color("2f2823")
const PALE := Color("f1e2bd")

var body := Node3D.new()
var dough: MeshInstance3D
var sesame: MeshInstance3D
var flow := Flow.new(_still())
var shown: PackedFloat32Array:
	get:
		return flow.shown
var marks := Marks.new()

var _source: Array = []
var _lay := false
var _hops := {}
var _curves := {}
var _paint: StandardMaterial3D


static func _still() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(CHANNELS)
	out[TALL] = 1.0
	out[OPEN] = 1.0
	out[FILL] = 1.0
	return out


func build() -> Node3D:
	dough = MeshInstance3D.new()
	dough.name = "Bowl"
	dough.mesh = Dough.mesh(_shape, [&"bowl", &"slump"] as Array[StringName])
	_paint = Dough.skin()
	dough.material_override = _paint
	body.add_child(dough)
	var heap := Models.paint(Color.WHITE, 0.55)
	heap.vertex_color_use_as_albedo = true
	sesame = Models.part(Dough.mesh(_heap, [], [], _grains), heap)
	sesame.name = "Sesame"
	sesame.set_meta(&"skip_edge", true)
	body.add_child(sesame)
	return body


func ground() -> Array[MeshInstance3D]:
	return marks.build()


func show_off() -> void:
	marks.show_off()


# --- 姿势 ---------------------------------------------------------------

func pose(foe: Foe, clock: float, _gait: float) -> void:
	var source := [foe.state, foe.run.id if foe.run != null else 0, _span(foe)]
	var want: PackedFloat32Array
	if source != _source and not _source.is_empty():
		_lay = _source[0] in [Foe.State.SPENT, Foe.State.CRACKED, Foe.State.BROKEN]
	want = _wanted(foe, clock)
	if _source.is_empty():
		flow.snap(want)
	var changed := not _source.is_empty() and source != _source
	_source = source
	if foe.flash == 6:
		flow.kick(-0.7)
	flow.step(want, changed, {UP: 0.0, TALL: 0.3, FILL: 0.0})
	var tall := shown[TALL] + flow.jelly
	var wide := 1.0 / sqrt(tall)
	var facing := foe.facing
	var open := shown[OPEN]
	# 歪倒时支在碗底的边上转，碗底不会插进地里。
	var lean := FOOT * wide * clampf(open, 0.0, 1.0) * (absf(sin(shown[TILT])) + absf(sin(shown[SWAY])))
	body.transform = Transform3D(
		Basis(-facing.cross(Vector3.UP), Vector3.UP, facing) * Basis(Vector3.RIGHT, shown[TILT]) * Basis(Vector3.BACK, shown[SWAY]) * Basis.from_scale(Vector3(wide, tall, wide) * (1.0 + shown[SWELL])),
		Vector3.UP * (shown[UP] + lean))
	_paint.emission_energy_multiplier = 3.2 * maxf(shown[GLOW], 0.0)
	dough.set_blend_shape_value(0, open * (1.0 - shown[SLUMP]))
	dough.set_blend_shape_value(1, open * shown[SLUMP])
	var fill := shown[FILL] * clampf(open, 0.0, 1.0)
	sesame.visible = fill > 0.03
	if sesame.visible:
		var high := 0.14 + (HEAP - 0.14) * fill
		var across := _inner(high)
		sesame.transform = Transform3D(Basis.from_scale(Vector3(across, 1.0, across)), Vector3.UP * high * lerpf(1.0, LOW, clampf(shown[SLUMP], 0.0, 1.0)))
	marks.present(foe, hops_of(foe.run.def) if foe.run != null else [])


## 这次要躺多久。中途加长时，姿势也要重新接一次。
static func _span(foe: Foe) -> int:
	if foe.state == Foe.State.BROKEN:
		return foe.broken_ticks
	return foe.down_ticks if foe.state in [Foe.State.SPENT, Foe.State.CRACKED] else 0


func _wanted(foe: Foe, clock: float) -> PackedFloat32Array:
	var out := _still()
	var t := foe.state_ticks
	# 花生之心正待在碗里，就只塌下去，不翻倒。
	var held: bool = foe.duo != null and foe.duo.mate.nested
	match foe.state:
		Foe.State.ENTER:
			# 直接从第二阶段开打时，也先掉下来一颗团子，再鼓起来。
			var k := clampf(t / 28.0, 0.0, 1.0)
			out[OPEN] = 0.0
			out[FILL] = 0.0
			out[UP] = 3.2 * (1.0 - k * k)
			out[TALL] = Flow.along([[0, 1.1], [27, 1.22], [30, 0.62], [36, 1.0]], t)
			out[SWELL] = Flow.along([[0, 0.0], [18, 0.0], [Foe.ENTER_TICKS, 0.5]], t)
			out[GLOW] = Flow.along([[0, 0.0], [14, 0.0], [Foe.ENTER_TICKS, 1.0]], t)
		Foe.State.OPENING:
			# 从最满的样子接着：再绷一下，顶上裂开塌进去，皮弹回来缩成碗，晃两下，芝麻冒上来。
			out[SWELL] = Flow.along([[0, 0.5], [4, 0.52], [22, -0.08], [32, 0.03], [40, 0.0]], t)
			out[GLOW] = Flow.along([[0, 1.0], [5, 1.05], [28, 0.0]], t)
			out[OPEN] = Flow.along([[0, 0.0], [4, 0.04], [17, 1.12], [25, 0.95], [33, 1.02], [40, 1.0]], t)
			out[TALL] = Flow.along([[0, 1.0], [5, 1.05], [17, 0.76], [26, 1.12], [35, 0.95], [44, 1.02], [52, 1.0]], t)
			out[FILL] = Flow.along([[0, 0.0], [42, 0.0], [78, 1.08], [90, 0.97], [100, 1.0]], t)
		Foe.State.ATTACK:
			var at := foe.run.clock
			var curves := _curves_of(foe.run.def)
			for channel: int in curves:
				out[channel] = Flow.along(curves[channel], at)
			for hop: Hops.Hop in hops_of(foe.run.def):
				if at >= hop.takeoff and at < hop.land:
					out[UP] = hop.lift * Hops.arc(float(at - hop.takeoff + 1) / (hop.land - hop.takeoff))
		Foe.State.SPENT:
			var down := _down(t, foe.down_ticks)
			out[SLUMP] = down
			out[TALL] = 1.0 + 0.04 * down * sin(t * 0.085)
		Foe.State.CRACKED:
			var down := _down(t, foe.down_ticks)
			out[SLUMP] = down * (1.0 if held else 0.45)
			out[SWAY] = down * (0.05 if held else 0.42)
			out[TALL] = 1.0 + 0.03 * down * sin(t * 0.1)
		Foe.State.BROKEN:
			t = foe.broken_ticks - foe.broken_left
			var down := _down(t, foe.broken_ticks)
			out[SLUMP] = down * (0.9 if held else 0.3)
			out[TILT] = down * (0.16 if held else 0.88)
			out[SWAY] = 0.05 * down * sin(t * 0.11)
		_:
			out[TALL] = 1.0 + 0.015 * sin(clock * 3.0)
	return out


## 倒下去冲过头再弹回来，躺着，快醒时先反着收一下。1 是完全倒下。
func _down(t: int, last: int) -> float:
	var fall := [[0, 1.0], [7, 1.08], [16, 0.97], [26, 1.0]] if _lay else [[0, 0.0], [13, 1.10], [22, 0.93], [32, 1.0]]
	return Flow.along(fall + [[last - 38, 1.0], [last - 13, -0.10], [last, 0.0]], t)


func hops_of(def: ActionDef) -> Array:
	if not _hops.has(def):
		_hops[def] = Hops.read(def)
	return _hops[def]


func _curves_of(def: ActionDef) -> Dictionary:
	if not _curves.has(def):
		if def.gesture == "slam":
			var both := Hops.curves(hops_of(def))
			_curves[def] = {TALL: both[0], TILT: both[1]}
		else:
			_curves[def] = _pour_curves(def)
	return _curves[def]


## 每一波：碗沿往后收，往前一泼，再晃回来。泼到底的那一刻正好撒出去。
func _pour_curves(def: ActionDef) -> Dictionary:
	var tall := [[0, 1.0]]
	var tilt := [[0, 0.0]]
	for strike in def.strikes:
		var at := strike.open_tick
		tilt += [[at - 22, -0.05], [at - 9, -0.30], [at + 1, 0.50], [at + 11, 0.10], [at + 18, 0.0]]
		tall += [[at - 22, 1.0], [at - 9, 0.86], [at + 1, 1.12], [at + 9, 0.94], [at + 16, 1.02], [at + 22, 1.0]]
	return {TALL: tall, TILT: tilt}


# --- 模型 ---------------------------------------------------------------

## 离地 high 的地方，碗里面有多宽。
static func _inner(high: float) -> float:
	return (RIM - 0.12) * sqrt(clampf((high - 0.14) / (DEEP - 0.14), 0.0, 1.0))


## 球面从顶到底，依次铺成碗的里壁、碗沿、外壁和碗底。
static func _shape(way: Vector3, key: StringName) -> Vector3:
	if key == &"":
		return Dough.ball(way) * WAS
	var t := acos(clampf(way.y, -1.0, 1.0)) / PI
	var across: float
	var high: float
	if t < 0.46:
		across = (RIM - 0.12) * sin(t / 0.46 * PI * 0.5)
		high = 0.14 + (DEEP - 0.14) * pow(across / (RIM - 0.12), 2.0)
	elif t < 0.56:
		var over := (t - 0.46) / 0.1 * PI
		across = RIM - 0.06 - 0.06 * cos(over)
		high = DEEP + 0.06 * sin(over)
	else:
		var down := minf((t - 0.56) / 0.33, 1.0)
		high = DEEP * (1.0 - down)
		across = FOOT + (RIM - FOOT) * sqrt(1.0 - down) if t < 0.89 else FOOT * (1.0 - (t - 0.89) / 0.11)
	if key == &"slump":
		# 越靠上塌得越多，碗沿往外翻。
		var part := clampf(high / DEEP, 0.0, 1.0)
		across *= 1.0 + 0.24 * part * part
		high *= lerpf(1.0, 0.55, part)
	var around := Vector2(way.x, way.z)
	around = around.normalized() * across if around.length() > 0.0001 else Vector2.ZERO
	return Vector3(around.x, high, around.y)


## 芝麻堆：一张中间鼓起来的薄饼，宽按 1 米写。
static func _heap(way: Vector3, _key: StringName) -> Vector3:
	return Vector3(way.x, way.y * (0.12 if way.y > 0.0 else 0.03), way.z)


static func _grains(i: int, j: int) -> Color:
	return PALE if fposmod(sin((i * 53 + (j % Dough.AROUND) * 71) * 9.137) * 27183.3, 1.0) > 0.62 else DARK
