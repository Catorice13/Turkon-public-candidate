extends RefCounted
## 花生之心的占位表演：一颗菱形的水晶，壳半透明，里面装着慢慢往下淌的花生酱。它飘着慢慢转，身边绕着一圈花生酱结晶的小片，身上剩几层屏障就有几片。
## 从青团里迸出来飞远；累倒时跳回碗里；两边的屏障都碎了就掉在地上歪着、暗下去，长回来时重新亮起；破韧时低头悬着。
## 只读规则，不改规则。

const Foe = preload("res://combat/foe.gd")
const StrikeDef = preload("res://combat/data/strike_def.gd")
const ActionDef = preload("res://combat/data/action_def.gd")
const FoeDef = preload("res://combat/data/foe_def.gd")
const Models = preload("../models.gd")
const Flow = preload("pose_flow.gd")
const Crystal = preload("crystal.gd")
const Shards = preload("shards.gd")
const GLASS = preload("glass.gdshader")
const BUTTER = preload("butter.gdshader")
const WaterMirror = preload("water_mirror.gd")
const Openings = preload("openings.gd")

const DT := 1.0 / 60.0
## 中心离地多高、高矮、前后倾、左右歪、自己转了多少、整个有多大、有多亮。
enum { UP, TALL, TILT, SWAY, SPIN, SIZE, LIT, CHANNELS }
## 平时飘多高；躺在地上时中心多高；待在碗里时中心多高，下面的尖正好插进芝麻堆，碗改大小时跟着改。
const FLOAT := 1.15
const FLOOR := 0.40
const NEST := 1.23
## 躺在地上歪多少。
const LYING := 1.12
## 一圈小片离中心多远，待在碗里时收拢到多远、比中心高多少。
const ORBIT := 0.70
const TUCKED := Vector2(0.58, 0.16)
## 一片多宽多高。矮一些，只围着腰，上下两头和里面的花生酱都露着。
const PLATE := Vector2(0.44, 0.54)
## 里面的花生酱占壳的几成大；亮着、暗着时每秒往下淌多少；壳歪了以后酱多快找到低处。
const FILLED := 0.88
const FLOWING := Vector2(0.17, 0.05)
const SETTLE_RATE := 3.5
## 平时每秒自转多少弧度。
const IDLE_SPIN := 0.55
## 和碗一下子一起挨打时往上弹多快，落得多急。
const HOP := Vector2(4.6, 24.0)
## 飘起来身子最多斜多少，跟上的快慢。
const LEAN := 0.35
const LEAN_RATE := 7.0

var body := Node3D.new()
var ring := Shards.new()
var flow := Flow.new(_still())
var shown: PackedFloat32Array:
	get:
		return flow.shown
var mirror := WaterMirror.new()
var openings := Openings.new()
var shade: MeshInstance3D

## 外面的壳，里面的酱。
var _glass: ShaderMaterial
var _butter: ShaderMaterial
var _flow := 0.0
## 酱以为哪边是上，按壳自己的朝向算。比真正的上慢半拍，壳一歪酱就晃过去。
var _up := Vector3.UP
var _source: Array = []
## 掉下来、跳回碗里各过了几步，没有就是 -1。
var _fallen := -1
var _nested := -1
## 自转攒到了多少。待在碗里、躺在地上时不转。
var _turn := 0.0
var _turning := 1.0
## 那一圈收拢了几成。
var _tuck := 0.0
## 挨打弹起来多高、还有多快。只是画面，判定不动。
var _hop := 0.0
var _hop_speed := 0.0
## 往哪边飘就往哪边斜，慢慢跟上，不一下子歪过去。
var _lean := Vector2.ZERO
var _curves := {}


static func _still() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(CHANNELS)
	out[UP] = FLOAT
	out[TALL] = 1.0
	out[SIZE] = 1.0
	out[LIT] = 1.0
	return out


func build() -> Node3D:
	ring.fit = PLATE
	_glass = ShaderMaterial.new()
	_glass.shader = GLASS
	var gem := Models.part(Crystal.mesh(), _glass)
	gem.name = "Crystal"
	gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(gem)
	_butter = ShaderMaterial.new()
	_butter.shader = BUTTER
	var inside := Models.part(Crystal.mesh(), _butter)
	inside.name = "Butter"
	inside.scale = Vector3.ONE * FILLED
	inside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 半透明的壳投不出影子，另放一个只投影的。
	var cast := Models.part(Crystal.mesh(), Models.paint(Color.WHITE))
	cast.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for node: MeshInstance3D in [inside, cast]:
		node.set_meta(&"skip_edge", true)
		node.set_meta(&"skip_overlay", true)
		body.add_child(node)
	return body


## 不跟着身子变形的几样：一圈小片、脚下的影子、水镜花生和召唤的水纹。
func ground() -> Array[Node3D]:
	var disc := CylinderMesh.new()
	disc.top_radius = 0.5
	disc.bottom_radius = 0.5
	disc.height = 0.004
	disc.radial_segments = 32
	var dim := Models.paint(Color(0.10, 0.16, 0.17, 0.26))
	dim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dim.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade = Models.part(disc, dim, Vector3.UP * 0.02)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return [ring, shade, mirror, openings]


func show_off() -> void:
	ring.show_off()
	mirror.show_off()
	openings.show_off()


# --- 姿势 ---------------------------------------------------------------

func pose(foe: Foe, clock: float, _gait: float) -> void:
	_fallen = _fallen + 1 if foe.fallen else -1
	_nested = _nested + 1 if foe.nested else -1
	var source := [foe.state, foe.run.id if foe.run != null else 0, foe.fallen, foe.nested]
	var way := foe.last_motion / DT * 0.07
	_lean = _lean.lerp(Vector2(way.dot(foe.facing), way.dot(foe.facing.cross(Vector3.UP))).limit_length(LEAN), 1.0 - exp(-LEAN_RATE * DT))
	var want := _wanted(foe, clock)
	if _source.is_empty():
		flow.snap(want)
	var changed := not _source.is_empty() and source != _source
	_source = source
	if changed:
		# 转了整圈和没转是一个样子，不往回倒着转。
		flow.shown[SPIN] = want[SPIN] + wrapf(flow.shown[SPIN] - want[SPIN], -PI, PI)
	_take_hits(foe)
	flow.step(want, changed, {UP: 0.2, TALL: 0.3, SIZE: 0.05, LIT: 0.0})
	_hop = maxf(_hop + _hop_speed * DT, 0.0)
	_hop_speed = _hop_speed - HOP.y * DT if _hop > 0.0 else 0.0
	var resting: bool = foe.fallen or foe.nested
	_turning = move_toward(_turning, 0.0 if resting else 1.0, DT * 1.5)
	_turn += IDLE_SPIN * _turning * DT
	_tuck = move_toward(_tuck, 1.0 if foe.nested and foe.state != Foe.State.ENTER else 0.0, DT * 1.8)
	var tall := shown[TALL] + flow.jelly
	var wide := 1.0 / sqrt(tall)
	var facing := foe.facing
	body.visible = foe.state != Foe.State.ENTER
	body.transform = Transform3D(
		Basis(-facing.cross(Vector3.UP), Vector3.UP, facing) * Basis(Vector3.UP, shown[SPIN] + _turn) * Basis(Vector3.RIGHT, shown[TILT]) * Basis(Vector3.BACK, shown[SWAY]) * Basis.from_scale(Vector3(wide, tall, wide) * shown[SIZE]),
		Vector3.UP * (shown[UP] + _hop))
	_pour(clampf(shown[LIT], 0.0, 1.2))
	shade.visible = body.visible and not foe.nested
	shade.scale = Vector3.ONE * lerpf(1.0, 0.72, clampf((shown[UP] - FLOOR) / FLOAT, 0.0, 1.0))
	var tucked := smoothstep(0.0, 1.0, _tuck)
	var middle := foe.global_position + Vector3.UP * (shown[UP] + _hop)
	ring.present(foe, middle + Vector3.UP * TUCKED.y * tucked, lerpf(ORBIT, TUCKED.x, tucked))
	mirror.present(foe.seeds)
	openings.present(foe.spots, middle)


## 酱一直往低处淌，暗下去时淌得慢；壳歪倒、弹起时，它晚一点才晃过去。
func _pour(lit: float) -> void:
	_flow += lerpf(FLOWING.y, FLOWING.x, minf(lit, 1.0)) * DT
	var now := body.basis.orthonormalized().inverse() * Vector3.UP
	_up = (_up.lerp(now, 1.0 - exp(-SETTLE_RATE * DT)) + Vector3(0.001, 0, 0)).normalized()
	_glass.set_shader_parameter("lit", lit)
	_butter.set_shader_parameter("lit", lit)
	_butter.set_shader_parameter("flow", _flow)
	_butter.set_shader_parameter("up", _up)


## 真掉血才大晃一下；被屏障挡下来只轻轻一震。和碗一起挨了一下，就从碗里弹起来再落回去。
func _take_hits(foe: Foe) -> void:
	if foe.flash == 6:
		flow.kick(-0.9)
	for e: Dictionary in foe.battle.events:
		if e.kind == &"hit" and e.target == foe and e.dealt and e.has("shield"):
			flow.kick(-0.3)
		elif e.kind == &"both_hit" and (e.first == foe or e.second == foe):
			_hop_speed = HOP.x * (1.0 if foe.nested else 0.6)
			_hop = maxf(_hop, 0.001)


func _wanted(foe: Foe, clock: float) -> PackedFloat32Array:
	var out := _still()
	var t := foe.state_ticks
	out[UP] = _height()
	match foe.state:
		Foe.State.ENTER:
			out[UP] = 0.7
			out[SIZE] = 0.45
		Foe.State.OPENING:
			# 从裂口里蹿起来，一边转一边飞远，落到平时的高度晃两下，一圈小片这才挨个冒出来。
			out[UP] = Flow.along([[0, 0.7], [18, 2.6], [32, 2.45], [62, 1.0], [74, 1.24], [86, FLOAT]], t)
			out[SIZE] = Flow.along([[0, 0.45], [13, 1.14], [21, 0.95], [29, 1.0]], t)
			out[TALL] = Flow.along([[0, 1.0], [9, 1.28], [22, 0.92], [34, 1.03], [44, 1.0]], t)
			out[SPIN] = Flow.along([[0, -2.0 * TAU], [70, 0.0]], t)
			out[LIT] = Flow.along([[0, 0.5], [74, 0.7], [92, 1.15], [104, 1.0]], t)
		Foe.State.ATTACK:
			var at := foe.run.clock
			var curves := _curves_of(foe.run.def)
			for channel: int in curves:
				var add: float = Flow.along(curves[channel], at)
				out[channel] = out[channel] + add if channel == UP else add
		Foe.State.BROKEN:
			if _fallen < 0 and _nested < 0:
				t = foe.broken_ticks - foe.broken_left
				var last := foe.broken_ticks
				var hang := Flow.along([[0, 0.0], [14, 1.15], [24, 0.92], [34, 1.0], [last - 30, 1.0], [last - 10, -0.1], [last, 0.0]], t)
				out[UP] -= 0.22 * hang
				out[TILT] = 0.42 * hang
				out[SWAY] = 0.10 * hang * sin(t * 0.06)
	if _fallen >= 0:
		# 掉下来歪倒，磕一下，暗下去；快醒时先撑起一点。
		var left := 100
		if foe.state == Foe.State.CRACKED:
			left = foe.down_ticks - foe.state_ticks
		elif foe.state == Foe.State.BROKEN:
			left = foe.broken_left
		out[SWAY] = Flow.along([[0, 0.0], [14, 0.34], [28, LYING * 1.05], [36, LYING * 0.97], [44, LYING]], _fallen) - 0.55 * smoothstep(34.0, 0.0, left)
		out[TILT] = 0.10 * smoothstep(0.0, 30.0, _fallen)
		out[LIT] = 0.10 + 0.05 * sin(clock * 1.7) + 0.45 * smoothstep(34.0, 0.0, left)
	elif _nested >= 0 and foe.state != Foe.State.ENTER:
		# 尖插在芝麻里，微微歪着。
		out[SWAY] += 0.12 * smoothstep(30.0, 70.0, _nested)
		out[LIT] = 1.0 if foe.state == Foe.State.SPENT else 0.35
	elif _nested < 0 and foe.state in [Foe.State.ROAM, Foe.State.ATTACK]:
		out[UP] += 0.05 * sin(clock * 2.3)
		out[TILT] += _lean.x
		out[SWAY] += _lean.y
	return out


## 平时飘着；屏障碎了掉到地上弹两下；累倒时先往上一跳，再落进碗里弹一下。
func _height() -> float:
	if _nested >= 0:
		return NEST + Flow.along([[0, FLOAT - NEST], [22, 1.25], [50, -0.08], [58, 0.13], [66, -0.02], [73, 0.0]], _nested)
	if _fallen >= 0:
		return FLOOR + Flow.along([[0, FLOAT - FLOOR], [14, 0.0], [21, 0.30], [28, 0.0], [33, 0.08], [38, 0.0]], _fallen)
	return FLOAT


## 每条曲线都是“比平时多出来多少”。
func _curves_of(def: ActionDef) -> Dictionary:
	if not _curves.has(def):
		var up := [[0, 0.0]]
		var tall := [[0, 1.0]]
		var tilt := [[0, 0.0]]
		var spin := [[0, 0.0]]
		for strike in def.strikes:
			var at := strike.open_tick
			if strike.shape == StrikeDef.Shape.SEED:
				# 每放一颗：往上一提，点一下头。
				up += [[at - 16, 0.0], [at - 6, 0.22], [at + 3, -0.24], [at + 12, 0.06], [at + 22, 0.0]]
				tilt += [[at - 16, 0.0], [at - 6, -0.24], [at + 3, 0.42], [at + 13, -0.06], [at + 22, 0.0]]
				tall += [[at - 16, 1.0], [at - 6, 1.14], [at + 3, 0.84], [at + 11, 1.06], [at + 20, 1.0]]
			else:
				# 召唤：转一圈，把碎末撒出去。
				var from: int = at - strike.summon.warn_ticks
				up += [[from - 6, 0.0], [from + 4, 0.35], [at, 0.30], [at + 14, -0.05], [at + 24, 0.0]]
				spin += [[from - 8, 0.0], [at, TAU]]
				tall += [[from - 6, 0.88], [from + 4, 1.14], [at, 1.0]]
		_curves[def] = {UP: up, TALL: tall, TILT: tilt, SPIN: spin}
	return _curves[def]
