extends Node3D
## 开打前坐在箬叶上打盹的青团。同一个位置有两份：主镜头看见的闭着眼，只给镜像镜头看的那一份睁着眼。
## 只是画面，规则里还没有它。锁门以后它醒来、压扁、一跃而起，跳到最高处正好接上规则里从天而降的那一步。
## 样子、眼睛和材质都用青团自己的脚本，那边改了这里自动跟着变。

const Foe = preload("res://combat/foe.gd")
const FoeDef = preload("res://combat/data/foe_def.gd")
const BattleRoom = preload("res://rooms/battle_room.gd")
const Mirror = preload("../../morning_room/view/mirror.gd")
const Qingtuan = preload("../../whitebox_room/view/foes/qingtuan.gd")
const Flow = preload("../../whitebox_room/view/foes/pose_flow.gd")
## 出场时从多高落下来，和青团 ENTER 的姿势一致。
const HIGH := 3.2
## 锁门以后第几步：身子多高（1 是平时）、离开水面多高。
const TALL := [[0, 1.0], [8, 1.10], [16, 0.80], [25, 0.62], [29, 1.30], [45, 1.06]]
const LEAVE := 26

## 刚离开水面，要溅一大圈水。
signal left_water(at: Vector3)

var _foe: Foe
## 青团的着色器 → 不吃雾的那一份。
var _dry := {}
## [真身, 倒影]
var _pair: Array[Qingtuan] = []
var _holds: Array[Node3D] = []
var _age := 0.0
var _woken := -1
## 眼珠原来多大：闭眼时要收小一点。
var _balls := Vector3.ONE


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
	_foe.facing = seat.direction_to(Vector3(looks_to.x, seat.y, looks_to.z))
	# 招式的地面提示用不上，建好收着，免得摆姿势时找不到。
	var unused := Node3D.new()
	unused.name = "UnusedMarks"
	unused.hide()
	add_child(unused)
	for layer: int in [Mirror.REAL, Mirror.TWIN]:
		var actor := Qingtuan.new(def)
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
		_balls = actor.eyes.pair[0].ball.scale
		_pair.append(actor)
		_holds.append(hold)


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


## prey 是离它最近的玩家，倒影里的眼睛盯着他们。
func present(arena: BattleRoom, foes: Array, prey: Vector3, delta: float) -> void:
	_age += delta
	var idle := arena.phase == BattleRoom.Phase.IDLE
	var waking := arena.phase == BattleRoom.Phase.FIGHT and foes.is_empty() and arena.wave == 0
	visible = idle or waking
	if not visible:
		_woken = -1
		return
	_woken = _woken + 1 if waking else -1
	var breath := sin(_age * 1.5)
	var up := 0.0
	var tall := 1.0 + 0.030 * breath
	if waking:
		tall = Flow.along(TALL, _woken)
		var t := clampf(float(_woken - LEAVE) / (BattleRoom.WAVE_GAP - LEAVE), 0.0, 1.0)
		up = HIGH * (1.0 - (1.0 - t) * (1.0 - t))
		if _woken == LEAVE:
			left_water.emit(_foe.position)
	for i in 2:
		_pair[i].pose(_foe, _age, 0.0)
		var wide := 1.0 / sqrt(tall)
		var facing := _foe.facing
		_pair[i].body.transform = Transform3D(Basis(-facing.cross(Vector3.UP), Vector3.UP, facing) * Basis(Vector3.RIGHT, 0.0 if waking else 0.05 + 0.02 * breath) * Basis.from_scale(Vector3(wide, tall, wide)), Vector3.UP * up)
		var open := 1.0 if i == 1 else smoothstep(3.0, 9.0, float(_woken))
		for k in 2:
			# 留一道细缝当闭眼的线；眼珠跟着收小，免得边上从眼皮里顶出来。
			_pair[i].eyes.show_lids(k, {&"shut": 0.95 * (1.0 - open), &"wide": 0.55 if i == 1 and not waking else 0.0})
			_pair[i].eyes.pair[k].ball.scale = _balls * lerpf(0.84, 1.0, open)
			# 合着的眼皮鼓成两个小包，油光正好落在上面，远看像瞪着眼：睡着时眼皮不反光。
			_pair[i].eyes.pair[k].skin.set_shader_parameter("patch_power", open)
		if i == 1 or open > 0.5:
			var way := _foe.position.direction_to(Vector3(prey.x, _foe.position.y, prey.z))
			_pair[i].eyes.look(Vector2(clampf(way.dot(-facing.cross(Vector3.UP)) * 0.8, -0.6, 0.6), 0.0))
