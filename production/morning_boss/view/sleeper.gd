extends Node3D
## 开打前坐在箬叶上打盹的青团，和它醒来的整段表演。
## 同一个位置有两份：主镜头看见的闭着眼，只给镜像镜头看的那一份睁着眼；醒来那一刻两边换过来，之后倒影就是普通的倒影。
## 只是画面，规则里还没有它。演到第几步读 arena.gd，跳到最高处正好接上规则里从天而降的那一步。
## 样子、弹法和材质都用青团自己的脚本：这里只写每一刻想摆成什么姿势、想看哪里，怎么追过去、怎么晃由它自己的弹簧算。

const Foe = preload("res://combat/foe.gd")
const FoeDef = preload("res://combat/data/foe_def.gd")
const Arena = preload("../arena.gd")
const Mirror = preload("../../morning_room/view/mirror.gd")
const Qingtuan = preload("../../whitebox_room/view/foes/qingtuan.gd")
const Mood = preload("../../whitebox_room/view/foes/mood.gd")
const Flow = preload("../../whitebox_room/view/foes/pose_flow.gd")
const PartyFrame = preload("res://combat/party_frame.gd")
const DT := 1.0 / 60.0
## 出场时从多高落下来，和青团 ENTER 的姿势一致。
const HIGH := 3.2
const Play = Arena.Play

## 醒来的过程：[从锁门起第几步, 多少]。看哪里（look）以玩家为 0，往画面右边为正，单位弧度。
## 身子全程宽不小于高，不拔成鸡蛋：打哈欠是往四周鼓一圈再松下去，盯人靠眼睛睁大和停顿。
## 全的：睁一条缝、打哈欠、往左瞟、慢慢往右扫过玩家、停一下、猛地转回来盯住。短的：一睁眼就盯住。
const SCRIPT := {
	Play.FULL: {
		"shut": [[0, 1.0], [54, 1.0], [62, 0.66], [82, 0.60], [97, 0.98], [112, 0.95], [122, 0.12], [126, 0.0], [135, 0.0], [139, 0.9], [144, 0.0]],
		"wide": [[0, 0.0], [159, 0.0], [160, 1.0], [184, 1.0], [196, 0.0]],
		"squint": [[0, 0.0], [116, 0.0], [122, 0.5], [154, 0.45], [159, 0.0]],
		"look": [[0, 0.0], [116, 0.0], [123, -0.33], [138, -0.31], [153, 0.60], [158, 0.62], [160, -0.16], [164, 0.0]],
		"tall": [[0, 1.0], [46, 1.0], [57, 1.03], [68, 0.985], [82, 0.91], [103, 0.99], [111, 0.98], [124, 0.80], [134, 1.02], [143, 0.985], [158, 1.0], [163, 0.92], [169, 1.02], [177, 0.985], [185, 1.0]],
		"low": [[0, 0.0], [57, -0.08], [82, 0.30], [103, 0.04], [111, 0.06], [125, 0.70], [135, -0.12], [146, 0.0], [163, 0.30], [170, -0.08], [179, 0.06], [186, 0.0]],
		"swell": [[0, 0.0], [82, -0.03], [104, 0.22], [111, 0.21], [125, -0.02], [136, 0.0]],
		"tilt": [[0, 0.06], [82, 0.09], [103, -0.17], [111, -0.16], [125, 0.10], [137, 0.0], [160, 0.0], [170, 0.11], [180, 0.06], [188, 0.05]],
	},
	Play.BRIEF: {
		"shut": [[0, 1.0], [6, 1.0], [9, 0.0]],
		"wide": [[0, 0.0], [7, 0.0], [9, 1.0], [46, 1.0], [58, 0.0]],
		"squint": [[0, 0.0]],
		"look": [[0, 0.0]],
		"tall": [[0, 1.0], [7, 0.88], [14, 1.02], [22, 0.97], [30, 1.0]],
		"low": [[0, 0.0], [7, 0.35], [15, -0.10], [24, 0.08], [32, 0.0]],
		"swell": [[0, 0.0]],
		"tilt": [[0, 0.06], [14, -0.03], [24, 0.09], [34, 0.05]],
	},
}
## 起跳前后接在后面，两种演法共用：以离开水面那一步为 0。往下沉、使劲、蹿出去、到顶。
const LEAP := {
	"shut": [[0, 0.0]],
	"wide": [[-1, 0.0], [2, 0.8]],
	"squint": [[-14, 0.0], [-7, 0.8], [-1, 0.9], [2, 0.0]],
	"look": [[0, 0.0]],
	"tall": [[-26, 0.99], [-9, 0.66], [-3, 0.60], [2, 0.86], [7, 0.92], [14, 0.91], [22, 0.98]],
	"low": [[-26, 0.0], [-7, 0.72], [-2, 0.68], [3, -0.12], [11, -0.24], [22, -0.35]],
	"swell": [[0, 0.0]],
	"tilt": [[-26, 0.04], [-8, 0.10], [3, -0.08], [22, 0.0]],
}
## 离开水面以后底下收圆几成，以离开水面那一步为 0。到顶时收回去，接上规则里那只的样子。
const TUCK := [[0, 0.0], [4, 1.0], [15, 1.0], [22, 0.0]]
## 倒影什么时候把眼睛闭上，到什么时候两边的神情完全一样。
const TRADE := {Play.FULL: Vector2i(50, 90), Play.BRIEF: Vector2i(2, 12)}
## 身子比眼睛慢几步开始转；瞟的时候身子只跟着转几成，盯住以后整个正过来。
const LATE := 7
const FOLLOW := 0.42
## 转身的弹簧：多快、多稳。
const TURNS := Vector2(11.0, 0.5)
## 倒过去的时候，身子歪几成。
const ROCK := 0.16
## 近景里脸朝着镜头，最多往玩家那边偏这么多，两只眼睛才都看得见。跳到空中再转向玩家本人。
const ASKANCE := 0.36

## 刚离开水面，要溅一大圈水。
signal left_water(at: Vector3)

## 现在把身下的箬叶压下去几成。
var weight := 0.0

var _foe: Foe
## 青团的着色器 → 不吃雾的那一份。
var _dry := {}
## [真身, 倒影]
var _pair: Array[Drowsy] = []
var _holds: Array[Node3D] = []
var _age := 0.0
var _step := -1
var _curves := {}
## 朝着门口时的朝向；身子现在转到哪、转多快，单位弧度。
var _home := 0.0
var _yaw := 0.0
var _yaw_speed := 0.0


## 青团自己的身子，只把“现在想摆成什么样”换成这里写好的。
class Drowsy:
	extends "../../whitebox_room/view/foes/qingtuan.gd"
	## 坐着时底下压平了一块，跳起来离了水面要圆回去，不然像花盆。
	const ROUND := &"round"
	static var _rounded := {}
	var aim := {"up": 0.0, "tall": 1.0, "low": 0.0, "swell": 0.0, "tilt": 0.0, "sway": 0.0, "tuck": 0.0}

	func _init(def: FoeDef) -> void:
		super(def)
		mood = Face.new()

	func build() -> Node3D:
		var out := super()
		if not _rounded.has(dough.mesh):
			var keys: Array[StringName] = []
			for i in dough.mesh.get_blend_shape_count():
				keys.append(dough.mesh.get_blend_shape_name(i))
			_rounded[dough.mesh] = Dough.mesh(_shape, keys + ([ROUND] as Array[StringName]), ENDS)
		dough.mesh = _rounded[dough.mesh]
		return out

	func pose(foe: Foe, clock: float, gait: float) -> void:
		super(foe, clock, gait)
		dough.set_blend_shape_value(dough.find_blend_shape_by_name(ROUND), aim.tuck)

	func _shape(way: Vector3, key: StringName) -> Vector3:
		var at := super(way, key)
		if key == ROUND:
			# 压平的那一截放圆，往里收一点，圆圆的一小撮。
			var under := smoothstep(-0.1, -0.9, way.y)
			at.y = lerpf(at.y, (way.y + 0.753) * _radius, smoothstep(-0.5, -0.6, way.y))
			at.x *= 1.0 - 0.10 * under
			at.z *= 1.0 - 0.10 * under
		return at

	## 现在多宽、多高，不算前后左右的歪斜。给测试量。
	func extent() -> Vector2:
		var weights := {LAYERS[0]: flow.low, LAYERS[1]: flow.high, ROUND: aim.tuck}
		var low := Vector3.ONE * INF
		var high := -low
		for i in 25:
			for j in 24:
				var at := Dough.at(_shape, Vector3.UP.rotated(Vector3.RIGHT, PI * i / 24.0).rotated(Vector3.UP, TAU * j / 24.0), weights)
				low = low.min(at)
				high = high.max(at)
		var size := (high - low) * body.transform.basis.get_scale()
		return Vector2(minf(size.x, size.z), size.y)

	func _wanted(_foe: Foe, _clock: float) -> PackedFloat32Array:
		var out := _still()
		out[UP] = aim.up
		out[TALL] = aim.tall
		out[LOW] = aim.low
		out[SWELL] = aim.swell
		out[TILT] = aim.tilt
		out[SWAY] = aim.sway
		return out

	## 换了一段戏：把当下的姿势慢慢收过去，不跳。
	func cut() -> void:
		if not _source.is_empty():
			_source = [null]


## 青团自己的神情，同样只换“现在想变成什么样”。
class Face:
	extends "../../whitebox_room/view/foes/mood.gd"
	var aim := {"shut": 1.0, "wide": 0.0, "squint": 0.0, "turn": 0.0}

	func _wanted(_foe: Foe) -> PackedFloat32Array:
		var out := PackedFloat32Array()
		out.resize(CHANNELS)
		out[LIT] = 1.0
		out[LEFT] = aim.shut
		out[RIGHT] = aim.shut
		out[WIDE] = aim.wide
		out[SQUINT] = aim.squint
		out[TURN] = clampf(aim.turn, -ASIDE, ASIDE)
		# 眨眼写在戏里，不要它自己眨。
		_blink = int(LID) + 1
		_next = 1 << 20
		return out


func setup(def: FoeDef, battle: Node, seat: Vector3, looks_to: Vector3) -> void:
	name = "Sleeper"
	# 只借它的朝向和状态来摆姿势，不进战斗。
	_foe = def.behavior.new() if def.behavior != null else Foe.new()
	_foe.setup(def, RandomNumberGenerator.new())
	_foe.collision_layer = 0
	_foe.collision_mask = 0
	_foe.battle = battle
	_foe.state = Foe.State.ROAM
	add_child(_foe)
	_foe.position = seat
	_home = _to_lens(_angle_to(looks_to))
	_yaw = _home
	# 招式的地面提示用不上，建好收着，免得摆姿势时找不到。
	var unused := Node3D.new()
	unused.name = "UnusedMarks"
	unused.hide()
	add_child(unused)
	for layer: int in [Mirror.REAL, Mirror.TWIN]:
		var actor := Drowsy.new(def)
		var hold := Node3D.new()
		hold.name = "Asleep" if layer == Mirror.REAL else "Awake"
		hold.add_child(actor.build())
		add_child(hold)
		for mark: Node3D in actor.ground():
			unused.add_child(mark)
		hold.position = seat
		for part: GeometryInstance3D in hold.find_children("*", "GeometryInstance3D", true, false):
			part.layers = layer
			if layer == Mirror.TWIN:
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_lift_fog(part.material_override)
		_pair.append(actor)
		_holds.append(hold)
	for play: Arena.Play in SCRIPT:
		var leave: int = Arena.MARKS[play].x
		_curves[play] = {}
		for key: String in LEAP:
			_curves[play][key] = SCRIPT[play][key] + LEAP[key].map(func(point: Array) -> Array: return [point[0] + leave, point[1]])


## 倒影里的这一份不吃雾，不然隔着一层白，看不出它睁着眼。照青团当前的着色器现改一份，那边改了这里也跟着变。
func _lift_fog(paint: Material) -> void:
	if not paint is ShaderMaterial:
		return
	var from: Shader = paint.shader
	if not _dry.has(from):
		var dry := Shader.new()
		dry.code = from.code.replace("render_mode ", "render_mode fog_disabled, ")
		_dry[from] = dry
	paint.shader = _dry[from]


func _angle_to(at: Vector3) -> float:
	return Vector3.BACK.signed_angle_to(Vector3(at.x - _foe.position.x, 0.0, at.z - _foe.position.z).normalized(), Vector3.UP)


## 把朝向收到镜头正面附近。
func _to_lens(angle: float) -> float:
	var lens := Vector3.BACK.signed_angle_to(-PartyFrame.ahead(), Vector3.UP)
	return lens + clampf(wrapf(angle - lens, -PI, PI), -ASKANCE, ASKANCE)


## 这一段戏里某一样现在该是多少。
func _at(arena: Arena, key: String, step: float) -> float:
	return Flow.along(_curves[arena.play][key], step)


## prey 是离它最近的玩家，倒影里的眼睛盯着他们，醒来以后两边都盯。
func present(arena: Arena, foes: Array, prey: Vector3, delta: float) -> void:
	_age += delta
	var waking := arena.clock >= 0 and arena.wave == 0
	visible = foes.is_empty() and (waking or arena.phase == Arena.Phase.IDLE)
	weight = 0.0
	if not visible:
		_step = -1
		_yaw = _home
		_yaw_speed = 0.0
		return
	var step := arena.clock if waking else -1
	# 刚醒、跳过，都是换了一段戏。
	if step != _step and step != _step + 1 or step == 0:
		for actor in _pair:
			actor.cut()
	var marks := arena.marks()
	var breath := sin(_age * 1.5)
	var toward := _to_lens(_angle_to(prey))
	if waking:
		toward = lerp_angle(toward, _angle_to(prey), smoothstep(marks.x, marks.y - 6.0, step))
	var eyes := toward
	var body := _home
	var pose := {"up": 0.0, "tall": 1.0 + 0.030 * breath, "low": -0.14 * breath, "swell": 0.0, "tilt": 0.05 + 0.02 * breath, "sway": 0.0, "tuck": 0.0}
	var real := {"shut": 1.0, "wide": 0.0, "squint": 0.0}
	var twin := {"shut": 0.0, "wide": 0.8, "squint": 0.0}
	if waking:
		var calm := smoothstep(70.0, 40.0, float(step)) if arena.play == Arena.Play.FULL else 0.0
		for key: String in ["tall", "low", "swell", "tilt"]:
			pose[key] = _at(arena, key, step) + (pose[key] - Flow.along(_curves[arena.play][key], 0.0)) * calm
		for key: String in real:
			real[key] = _at(arena, key, step)
		eyes = toward + _at(arena, "look", step)
		var late := _at(arena, "look", step - LATE)
		var firm := smoothstep(158.0, 166.0, float(step)) if arena.play == Arena.Play.FULL else smoothstep(8.0, 16.0, float(step))
		body = lerp_angle(_home + late * FOLLOW, toward, firm)
		var t := clampf(float(step - marks.x) / (marks.y - marks.x), 0.0, 1.0)
		pose.up = HIGH * (1.0 - (1.0 - t) * (1.0 - t))
		pose.tuck = Flow.along(TUCK, step - marks.x)
		weight = clampf((1.0 - pose.tall) * 2.4, 0.0, 1.0) * float(step < marks.x)
		if step == marks.x:
			left_water.emit(_foe.position)
		var trade: Vector2i = TRADE[arena.play]
		# 涟漪荡过来，倒影先闭上眼，再睁开时已经和水面上的一样了。
		twin.shut = smoothstep(trade.x, trade.x + 7.0, step)
		twin.wide *= 1.0 - twin.shut
		var same := smoothstep(lerpf(trade.x, trade.y, 0.5), trade.y, step)
		for key: String in twin:
			twin[key] = lerpf(twin[key], real[key], same)
	_yaw_speed += (TURNS.x * TURNS.x * wrapf(body - _yaw, -PI, PI) - 2.0 * TURNS.y * TURNS.x * _yaw_speed) * DT
	_yaw += _yaw_speed * DT
	# 身子转得急，就往外歪一点。
	pose.sway = clampf(-_yaw_speed * ROCK * 0.35, -0.16, 0.16)
	_foe.facing = Vector3.BACK.rotated(Vector3.UP, _yaw)
	for i in 2:
		_pair[i].aim = pose
		var face: Dictionary = [real, twin][i]
		face.turn = wrapf(eyes - _yaw, -PI, PI)
		_pair[i].mood.aim = face
		_pair[i].pose(_foe, _age, 0.0)
	_step = step
