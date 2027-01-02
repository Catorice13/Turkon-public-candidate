extends RefCounted
## 正在执行的一次 Attack Action。玩家与敌人共用。
## 动作开始后只读自己冻结的上下文，之后切换武器或瞄准都不影响它。

const ActionDef = preload("data/action_def.gd")
const StrikeDef = preload("data/strike_def.gd")
const SegmentDef = preload("data/segment_def.gd")
const Deed = preload("triggers/deed.gd")
const Tags = preload("triggers/tags.gd")
const SeasoningDef = preload("data/seasoning_def.gd")
const Edge = preload("edge.gd")

static var _next_id := 1

var id := 0
var def: ActionDef
var owner: Node3D
## 敌人的攻击没有武器实例，此处为 0。
var weapon_id := 0
var source: StringName = &"melee"
var kind: StringName = &"combo"
var power := 1.0
var clock := 0
## 攻击速度倍数，出手时定下。
var rate := 1.0
## 这一段是哪种酱换上的，没换过就是空。
var sauce: SeasoningDef
## 提交时把攒下的层数用光。
var spends := false
var committed := false
## 这次出手的连锁账本。敌人的攻击没有。
var deed: Deed
## 提交那一刻的加成快照。敌人的攻击没有。
var edge: Edge
## 这次出手打出的弹多穿几个、多撞几次墙。第一次发弹时才去领，领一次。
var gift := Vector2i.ZERO
var claimed := false
## 每个 Strike 已命中的目标，保证同一窗口里每个目标最多命中一次。
var struck: Array[Dictionary] = []

## 提交时锁定的瞄准处。用不到的招不锁。
var aimed := Vector3.INF
## 这一招现在朝哪边，由锁定处或当前这段位移决定。没有时为零，照旧用人的朝向。
var way := Vector3.ZERO
## 各段位移走过的路：[起点, 终点]。
var path: Array[PackedVector3Array] = []
## 已经穿过的敌人 → 几次。
var met := {}

var _part := 0.0
var _segment := -1
var _length := 0.0


func _init(action: ActionDef, attacker: Node3D) -> void:
	id = _next_id
	_next_id += 1
	def = action
	owner = attacker
	for i in def.strikes.size():
		struck.append({})


func open_deed() -> void:
	deed = Deed.new(Tags.of_attack(source, kind), weapon_id)


## 这个物理步里动作时钟该走几格。攻击越快，走两格的步就越多，时间线上的每一格都不会跳过。
## slow 是脚下的果汁之类临时拖慢几成，不拖是 1。
func beats(slow := 1.0) -> int:
	_part += rate * slow
	var whole := int(_part)
	_part -= whole
	return whole


## 推进一格，返回本步产生的顿帧。提交先于本步的一切取消判断成立。
func advance(battle: Node) -> int:
	_trace()
	clock += 1
	if not committed and clock >= def.commit_tick:
		committed = true
		if deed != null:
			edge = owner.boons.edge(owner)
		# 先清层数再结算打击，这一招自己打中的从头攒起。
		if spends:
			battle.spend_layers(owner)
		if def.locks_aim():
			aimed = battle.aim_spot(owner, def)
			way = _toward(aimed, battle.aim_of(owner))
		battle.note(&"commit", {"run": self})
	if segment_index() != _segment:
		_open_segment(battle)
	var hold := 0
	for i in def.strikes.size():
		var strike := def.strikes[i]
		if clock >= strike.open_tick and clock <= strike.close_tick:
			hold = maxi(hold, battle.strike(self, i))
	return hold


## 正在喷光束的话是哪一次打击。
func beam() -> StrikeDef:
	for strike in def.strikes:
		if strike.beam != null and clock >= strike.open_tick - 1 and clock <= strike.close_tick:
			return strike
	return null


# --- 分段 ---------------------------------------------------------------

## 现在是第几段。不分段的招返回 -1。画面和规则都只问这里。
func segment_index() -> int:
	var now := mini(def.segments.size() - 1, 0)
	for i in range(1, def.segments.size()):
		if clock >= def.segments[i].from_tick:
			now = i
	return now


func segment() -> SegmentDef:
	return null if def.segments.is_empty() else def.segments[segment_index()]


## 现在是什么身体动作。
func gesture() -> String:
	return def.gesture if def.segments.is_empty() else segment().gesture


## 这一段走到第几步、一共几步。刚出手还没走第一步时是 0。
func segment_clock() -> int:
	return clock if def.segments.is_empty() else maxi(clock - segment().from_tick + 1, 0)


func segment_ticks() -> int:
	var next := segment_index() + 1
	if def.segments.is_empty():
		return def.total_ticks
	return (def.segments[next].from_tick if next < def.segments.size() else def.total_ticks + 1) - segment().from_tick


## 这一段打不中。
func safe() -> bool:
	return not def.segments.is_empty() and segment().safe


## 正像闪避一样穿过别人。
func passing() -> bool:
	return safe() and segment().travel > 0.0


func _open_segment(battle: Node) -> void:
	_segment = segment_index()
	var now := segment()
	_length = now.travel
	if now.travel > 0.0:
		var from := owner.global_position
		match now.goal:
			SegmentDef.Goal.FRONT:
				way = owner.facing
			SegmentDef.Goal.AIM:
				if aimed.is_finite():
					way = _toward(aimed, owner.facing)
					_length = clampf(_flat(aimed - from).length() - now.gap, 0.0, now.travel)
			SegmentDef.Goal.FOES:
				way = battle.aim_of(owner)
				var foe: Node3D = battle.pick(owner, way, def.aim_reach, def.aim_cone_deg, met)
				if foe != null:
					met[foe] = met.get(foe, 0) + 1
					way = _toward(foe.global_position, way)
					_length = clampf(_flat(foe.global_position - from).length() + foe.radius() + now.gap, now.travel, now.travel + now.stretch)
				# 冲的方向就是出手方向，当步对准。
				owner.facing = way
		path.append(PackedVector3Array([from, from]))
	battle.note(&"segment", {"run": self, "index": _segment})


## 记下上一步走到了哪里。被房间规则带到别处时另起一条，不把中间算成走过的路。
func _trace() -> void:
	if _segment < 0 or def.segments[_segment].travel <= 0.0:
		return
	var at := owner.global_position
	if path[-1][1].distance_to(at) > 1.5:
		path.append(PackedVector3Array([at, at]))
	path[-1][1] = at


func _toward(at: Vector3, otherwise: Vector3) -> Vector3:
	var away := _flat(at - owner.global_position)
	return away.normalized() if away.length() > 0.05 else otherwise


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func finished() -> bool:
	return clock >= def.total_ticks


## 前冲在本步应走的距离，缓出曲线，总和恰为 def.lunge。
func lunge_step() -> float:
	if def.lunge == 0.0 or def.lunge_ticks <= 0:
		return 0.0
	var a := clampf(float(clock - 1 - def.lunge_from) / def.lunge_ticks, 0.0, 1.0)
	var b := clampf(float(clock - def.lunge_from) / def.lunge_ticks, 0.0, 1.0)
	return def.lunge * ((1.0 - pow(1.0 - b, 2.0)) - (1.0 - pow(1.0 - a, 2.0)))


## 招式自带的位移在本步该走多少：前冲，加上当前这一段的位移。
func motion() -> Vector3:
	var forward: Vector3 = owner.facing * lunge_step()
	if def.segments.is_empty() or segment().travel <= 0.0:
		return forward
	var now := segment()
	var a := clampf(float(clock - now.from_tick) / maxi(now.travel_ticks, 1), 0.0, 1.0)
	var b := clampf(float(clock - now.from_tick + 1) / maxi(now.travel_ticks, 1), 0.0, 1.0)
	return forward + way * _length * (pow(1.0 - a, now.ease_out) - pow(1.0 - b, now.ease_out))


func move_factor() -> float:
	if clock < def.first_open():
		return def.move_windup
	return def.move_active if clock <= def.last_close() else def.move_recover
