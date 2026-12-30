extends RefCounted
## 青团碗的占位表演。一开始还是第一阶段那颗团子，从鼓到最满的样子从顶上裂开，露出一汪黑芝麻酱。
## 它不是碗，是裂开的厚皮团子：肚子最宽，开口比肚子窄，底软软地摊在地上，开口一圈厚薄不匀，几处往外翻。
## 撒芝麻往前倾着碗沿泼出去，打水漂和第一阶段一样压扁、弹起、砸下。身上有屏障时，外面绕着一圈结晶小片，剩几层就有几片。
## 三种倒法一眼分得开：累倒是碗沿软塌塌摊开，破盾是往一边歪倒，破韧是整个往前趴下。只读规则，不改规则。

const Foe = preload("res://combat/foe.gd")
const ActionDef = preload("res://combat/data/action_def.gd")
const FoeDef = preload("res://combat/data/foe_def.gd")
const Models = preload("../models.gd")
const Marks = preload("bowl_marks.gd")
const Shards = preload("shards.gd")
const Pour = preload("pour.gd")
const Flow = preload("pose_flow.gd")
const Dough = preload("dough.gd")
const Hops = preload("hops.gd")
const Filling = preload("filling.gd")
const Eyes = preload("eyes.gd")
const Mood = preload("mood.gd")

## 离地、高矮、前后倾、左右歪、开成碗、碗沿塌下来、芝麻装了几成、整个鼓大几成、裂缝有多亮、底下坠了几成。
enum { UP, TALL, TILT, SWAY, OPEN, SLUMP, FILL, SWELL, GLOW, LOW, CHANNELS }
## 外皮网格带的几种外形。
const KEYS: Array[StringName] = [&"bowl", &"slump", &"dent_left", &"dent_right", &"low", &"high"]

## 还是团子时的大小，和第一阶段一样，换形态那一步才接得上。
const WAS := 0.85
## 下面的外形都按肚子最宽处 0.85 米写，上场时整个放大到和身体判定一样宽（见 _size），也就和第一阶段的团子一样大。
## 肚子最宽处；歪倒时支在离中心多远的地方；开口顶上离地多高。
const RIM := 0.85
const FOOT := 0.62
const DEEP := 0.95
## 剖面：从肚子里面的正中，沿内壁、开口、外皮走到底下的正中。[走到几成, 离中心多远, 离地多高]。
const SECTION := [[0.0, 0.0, 0.30], [0.14, 0.32, 0.33], [0.25, 0.52, 0.47], [0.34, 0.54, 0.66], [0.41, 0.485, 0.84], [0.46, 0.475, 0.945], [0.51, 0.535, 1.0],
	[0.56, 0.625, 0.965], [0.64, 0.75, 0.78], [0.73, 0.832, 0.50], [0.80, 0.85, 0.26], [0.86, 0.815, 0.08], [0.90, 0.75, 0.0], [1.0, 0.0, 0.0]]
## 开口往外翻的几处：[朝哪边（0 是正面）, 多宽, 翻多少]。
const CURLS := [[1.30, 0.40, 1.0], [-1.85, 0.46, 1.25], [2.75, 0.36, 0.95], [-0.92, 0.22, 0.55]]
## 撕开时留下的豁口：[朝哪边, 多宽, 多深]。
const TEARS := [[2.05, 0.15, 0.15], [-1.32, 0.12, 0.13], [-2.70, 0.17, 0.14], [0.86, 0.09, 0.07]]
## 芝麻酱装满时边上离地多高，皮塌下来以后矮到几成。
const HEAP := 0.77
const SUNK := 0.64
## 屏障的水晶片贴着外壁：离中心多远、中间离地多高。
const ORBIT := Vector2(1.0, 0.52)
## 一片多宽多高。
const PLATE := Vector2(0.62, 0.80)
## 眼睛从正前方往头顶抬多少弧度：还是团子时、裂开以后。不抬到沿口上，那样像青蛙；背对镜头时看不见就看不见。
const EYES_HIGH := Vector2(0.27, -0.64)
## 塌下去时外壁矮了，眼睛往下挪到这里，也小一点，不骑在卷边上。
const EYES_SLUMP := Vector2(-0.90, 0.84)

var body := Node3D.new()
var dough: MeshInstance3D
var filling := Filling.new()
var eyes := Eyes.new()
var mood := Mood.new()
var flow := Flow.new(_still())
var shown: PackedFloat32Array:
	get:
		return flow.shown
var marks := Marks.new()
var ring := Shards.new()

## 比写外形时的大小大几成。
var _size := 1.0
var _source: Array = []
var _lay := false
var _hops := {}
var _curves := {}
var _paint: ShaderMaterial
## 开口的软边现在多塌了几成。
var _soft := 0.0

## 多大的碗 → 网格。
static var _meshes := {}


func _init(def: FoeDef) -> void:
	_size = def.radius / RIM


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
	if not _meshes.has(_size):
		_meshes[_size] = Dough.mesh(_sized, KEYS)
	dough.mesh = _meshes[_size]
	_paint = Dough.skin()
	dough.material_override = _paint
	body.add_child(dough)
	var inside := Node3D.new()
	inside.scale = Vector3.ONE * _size
	body.add_child(inside)
	inside.add_child(filling)
	body.add_child(eyes)
	return body


func ground() -> Array[Node3D]:
	var out: Array[Node3D] = [ring]
	out.append_array(marks.build())
	return out


func show_off() -> void:
	marks.show_off()
	ring.show_off()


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
	_take_hits(foe)
	flow.step(want, changed, {UP: 0.0, TALL: 0.3, FILL: 0.0})
	var tall := shown[TALL] + flow.jelly
	var wide := 1.0 / sqrt(tall)
	flow.sag(shown[LOW])
	mood.step(foe, tall - 1.0)
	# 底下摊开、收拢都不让整团变多变少。
	var even := Dough.even(flow.low, flow.high, shown[OPEN])
	tall *= even
	wide *= even
	# 开口的软边比身子慢半拍，身子猛一沉它先翘着，身子停了它再塌一下弹回来。
	_soft = clampf(-0.55 * mood.lag, -0.10, 0.22)
	var facing := foe.facing
	var open := shown[OPEN]
	var slump := shown[SLUMP] + _soft
	# 歪倒时支在碗底的边上转，碗底不会插进地里。
	var lean := FOOT * _size * wide * clampf(open, 0.0, 1.0) * (absf(sin(shown[TILT])) + absf(sin(shown[SWAY])) + 0.8 * sin(mood.shove.length()))
	body.transform = Transform3D(
		mood.tipped() * Basis(-facing.cross(Vector3.UP), Vector3.UP, facing) * Basis(Vector3.RIGHT, shown[TILT]) * Basis(Vector3.BACK, shown[SWAY]) * Basis.from_scale(Vector3(wide, tall, wide) * (1.0 + shown[SWELL])),
		Vector3.UP * (shown[UP] + lean))
	_paint.set_shader_parameter("crack", 3.2 * maxf(shown[GLOW], 0.0))
	_paint.set_shader_parameter("torn", clampf(open, 0.0, 1.0))
	var parts := _parts(slump)
	for i in KEYS.size():
		dough.set_blend_shape_value(i, parts[KEYS[i]])
	var fill := shown[FILL] * clampf(open, 0.0, 1.0)
	filling.visible = fill > 0.03
	if filling.visible:
		# 往哪边歪，酱就往哪边堆。
		var brim := Vector3(_inner(fill) * (1.0 + 0.16 * shown[SLUMP]), lerpf(0.37, HEAP, fill) * lerpf(1.0, SUNK, clampf(shown[SLUMP], 0.0, 1.0)), 0.0)
		brim += Dough.low(brim, DEEP) * flow.low + Dough.high(brim, DEEP) * flow.high
		filling.present(mood.age, brim.y, brim.x, clampf(shown[TILT], -0.4, 0.6), body.position.y + brim.y * tall * _size)
	eyes.ride(body.position.y + WAS * tall * _size, mood.age)
	_show_eyes()
	marks.present(foe, hops_of(foe.run.def) if foe.run != null else [])
	# 水晶片贴着外壁立着，身子歪它们也跟着歪；塌下去时矮一点、散开一点。
	var sunk := clampf(slump, 0.0, 1.0)
	ring.fit = PLATE * _size * Vector2(1.0, lerpf(1.0, 0.72, sunk))
	ring.lean = -0.16 * (1.0 - sunk)
	ring.face = facing.rotated(Vector3.UP, mood.shown[Mood.TURN])
	var tip := body.transform.basis.orthonormalized() * Basis(-facing.cross(Vector3.UP), Vector3.UP, facing).inverse()
	ring.present(foe, foe.global_position + body.transform.origin + tip * Vector3.UP * ORBIT.y * _size * lerpf(1.0, 0.62, sunk) * lerpf(1.0, tall, 0.7), ORBIT.x * _size * lerpf(1.0, maxf(wide, 1.0 + 0.10 * sunk), 0.7), tip)


## 各种外形现在各占几成。
func _parts(slump: float) -> Dictionary:
	var open := shown[OPEN]
	return {&"bowl": open * (1.0 - slump), &"slump": open * slump, &"dent_left": mood.shown[Mood.DENT_LEFT], &"dent_right": mood.shown[Mood.DENT_RIGHT],
		&"low": flow.low, &"high": flow.high}


## 眼睛贴在皮上。
func _show_eyes() -> void:
	var slump := shown[SLUMP] + _soft
	var weights := _parts(slump)
	var point := func(way: Vector3) -> Vector3: return Dough.at(_sized, way, weights)
	var open := clampf(shown[OPEN], 0.0, 1.0)
	var low := clampf(slump, 0.0, 1.0) * open
	var high := lerpf(EYES_HIGH.x, EYES_HIGH.y, open)
	# 往前栽倒时眼睛往沿口挪一点，不全压在底下。
	high += 0.24 * clampf(shown[TILT], 0.0, 1.0) * open
	eyes.place(point, lerpf(high, EYES_SLUMP.x, low) + mood.shown[Mood.RISE] * lerpf(1.0, 0.55, open), mood.shown[Mood.TURN], 1.0, _size * lerpf(1.0, EYES_SLUMP.y, low) * (1.0 + 0.08 * mood.shown[Mood.WIDE]))
	eyes.wear(mood, open)


## 真掉血才大晃一下；被屏障挡下来只轻轻一震。和花生之心一起挨了一下，整只碗往下一压再弹回来。
func _take_hits(foe: Foe) -> void:
	if foe.flash == 6:
		flow.kick(-0.7)
	for e: Dictionary in foe.battle.events:
		if e.kind == &"hit" and e.target == foe and e.dealt and e.has("shield"):
			flow.kick(-0.3)
		elif e.kind == &"both_hit" and (e.first == foe or e.second == foe):
			flow.kick(-3.6)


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
			out[TALL] = Flow.along([[0, 0.98], [14, 0.93], [27, 0.80], [30, 0.56], [37, 1.03], [40, 1.0]], t)
			out[LOW] = Flow.along([[0, -0.35], [12, 0.25], [27, 0.70], [30, 1.40], [36, -0.20], [40, 0.0]], t)
			out[SWELL] = Flow.along([[0, 0.0], [18, 0.0], [Foe.ENTER_TICKS, 0.5]], t)
			out[GLOW] = Flow.along([[0, 0.0], [14, 0.0], [Foe.ENTER_TICKS, 1.0]], t)
		Foe.State.OPENING:
			# 从最满的样子接着：再绷一下，顶上裂开塌进去，皮弹回来缩成碗，晃两下，芝麻冒上来。
			out[SWELL] = Flow.along([[0, 0.5], [4, 0.52], [22, -0.08], [32, 0.03], [40, 0.0]], t)
			out[GLOW] = Flow.along([[0, 1.0], [5, 1.05], [28, 0.0]], t)
			out[OPEN] = Flow.along([[0, 0.0], [4, 0.04], [17, 1.12], [25, 0.95], [33, 1.02], [40, 1.0]], t)
			out[TALL] = Flow.along([[0, 1.0], [5, 1.05], [17, 0.76], [26, 1.05], [35, 0.95], [44, 1.02], [52, 1.0]], t)
			out[LOW] = Flow.along([[0, 0.0], [5, -0.1], [17, 0.85], [26, -0.50], [35, 0.28], [44, -0.10], [52, 0.0]], t)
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
			out[LOW] = _gather(t, foe.down_ticks)
			out[TALL] = 1.0 + 0.04 * down * sin(t * 0.085)
		Foe.State.CRACKED:
			var down := _down(t, foe.down_ticks)
			out[SLUMP] = down * (1.0 if held else 0.45)
			out[SWAY] = down * (0.05 if held else 0.42)
			out[LOW] = _gather(t, foe.down_ticks)
			out[TALL] = 1.0 + 0.03 * down * sin(t * 0.1)
		Foe.State.BROKEN:
			t = foe.broken_ticks - foe.broken_left
			var down := _down(t, foe.broken_ticks)
			out[SLUMP] = down * (0.9 if held else 0.3)
			out[TILT] = down * (0.16 if held else 0.88)
			out[SWAY] = 0.05 * down * sin(t * 0.11)
			out[LOW] = _gather(t, foe.broken_ticks)
		_:
			out[TALL] = 1.0 + 0.015 * sin(clock * 3.0)
			out[LOW] = -0.07 * sin(clock * 3.0)
	return out


## 倒下时底下先摊开；快站起来时先收拢，把身子拱起来，再坐稳。
static func _gather(t: int, last: int) -> float:
	return Flow.along([[0, 0.0], [10, 0.55], [26, 0.0], [last - 36, 0.0], [last - 26, 0.30], [last - 13, -0.65], [last - 6, 0.35], [last, 0.0]], t)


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
			_curves[def] = {TALL: both[0], TILT: both[1], LOW: both[2]}
		else:
			var both := Pour.curves(def)
			_curves[def] = {TALL: both[0], TILT: both[1], LOW: both[2]}
	return _curves[def]


# --- 模型 ---------------------------------------------------------------

## 装了几成时，里面有多宽。比内壁宽一点，边埋在厚皮里。
static func _inner(fill: float) -> float:
	return lerpf(0.44, 0.555, smoothstep(0.0, 0.8, fill))


## 剖面上走到 t 的那一点：[离中心多远, 离地多高]，前后几点连成平滑的线。
static func _along(t: float) -> Vector2:
	var i := 1
	while i < SECTION.size() - 1 and t > SECTION[i][0]:
		i += 1
	var a: Array = SECTION[i - 1]
	var b: Array = SECTION[i]
	var before: Array = SECTION[maxi(i - 2, 0)]
	var after: Array = SECTION[mini(i + 1, SECTION.size() - 1)]
	var span: float = b[0] - a[0]
	var k: float = (t - a[0]) / span
	var from := Vector2(a[1], a[2])
	var to := Vector2(b[1], b[2])
	var out := Vector2(b[1] - before[1], b[2] - before[2]) / maxf(b[0] - before[0], 0.001) * span
	var into := Vector2(after[1] - a[1], after[2] - a[2]) / maxf(after[0] - a[0], 0.001) * span
	if i == 1:
		out = Vector2(to.x - from.x, 0.0)
	if i == SECTION.size() - 1:
		into = Vector2(to.x - from.x, 0.0)
	var k2: float = k * k
	var k3: float = k2 * k
	return from * (2 * k3 - 3 * k2 + 1) + out * (k3 - 2 * k2 + k) + to * (3 * k2 - 2 * k3) + into * (k3 - k2)


## 上场时有多大就做多大。
func _sized(way: Vector3, key: StringName) -> Vector3:
	return _shape(way, key) * _size


## 球面从顶到底，依次铺成内壁、开口、外皮和底。way 的 +Z 是正面。
static func _shape(way: Vector3, key: StringName) -> Vector3:
	match key:
		&"":
			return Dough.ball(way) * WAS
		&"dent_left":
			return Dough.ball(way) * WAS + Dough.dent(way, -1.0, -0.42)
		&"dent_right":
			return Dough.ball(way) * WAS + Dough.dent(way, 1.0, -0.42)
		&"low":
			# 只挪开这么多，加在哪种外形上都一样，所以按裂开以后的样子算。
			return Dough.ball(way) * WAS + Dough.low(_shape(way, &"bowl"), DEEP)
		&"high":
			return Dough.ball(way) * WAS + Dough.high(_shape(way, &"bowl"), DEEP)
	var t := acos(clampf(way.y, -1.0, 1.0)) / PI
	var turn := atan2(way.x, way.z)
	var at := _along(t)
	# 离开口越近，下面这些不规矩越明显。
	var lip := exp(-pow((t - 0.51) / 0.085, 2.0))
	var outer := smoothstep(0.45, 0.60, t) * lip
	at.y += lip * (0.020 * sin(turn * 3.0 + 0.8) + 0.016 * sin(turn * 5.0 + 2.9))
	at.x += lip * (0.018 * sin(turn * 2.0 + 1.9) + 0.012 * sin(turn * 7.0 + 0.4))
	for curl: Array in CURLS:
		var near: float = exp(-pow(wrapf(turn - curl[0], -PI, PI) / curl[1], 2.0)) * curl[2]
		at += Vector2(0.135, -0.075) * near * outer + Vector2(0.075, 0.012) * near * (lip - outer)
	for tear: Array in TEARS:
		var near: float = exp(-pow(wrapf(turn - tear[0], -PI, PI) / tear[1], 2.0))
		at.y -= tear[2] * near * lip
	# 正面的开口压下来、鼓出去一点，像眉骨，眼睛就在它下面。
	var brow := exp(-pow(turn / 0.62, 2.0))
	at += Vector2(0.055, -0.045) * brow * outer - Vector2(0.0, 0.03) * brow * (lip - outer)
	# 底摊得不圆。
	at.x *= 1.0 + 0.018 * sin(turn * 2.0 + 0.7) * smoothstep(0.62, 0.9, t) - 0.012 * smoothstep(0.62, 0.8, t)
	if key == &"slump":
		# 越靠上塌得越多，开口往外摊。
		var part := clampf(at.y / DEEP, 0.0, 1.1)
		at.x *= 1.0 + 0.26 * part * part
		at.y *= lerpf(1.0, 0.56, part)
	return Vector3(sin(turn) * at.x, maxf(at.y, 0.0), cos(turn) * at.x)
