extends RefCounted
## 正在执行的一次 Attack Action。玩家与敌人共用。
## 动作开始后只读自己冻结的上下文，之后切换武器或瞄准都不影响它。

const ActionDef = preload("data/action_def.gd")
const StrikeDef = preload("data/strike_def.gd")
const Deed = preload("triggers/deed.gd")
const Tags = preload("triggers/tags.gd")
const SeasoningDef = preload("data/seasoning_def.gd")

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
## 每个 Strike 已命中的目标，保证同一窗口里每个目标最多命中一次。
var struck: Array[Dictionary] = []

var _part := 0.0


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
func beats() -> int:
	_part += rate
	var whole := int(_part)
	_part -= whole
	return whole


## 推进一格，返回本步产生的顿帧。提交先于本步的一切取消判断成立。
func advance(battle: Node) -> int:
	clock += 1
	if not committed and clock >= def.commit_tick:
		committed = true
		# 先清层数再结算打击，这一招自己打中的从头攒起。
		if spends:
			battle.spend_layers(owner)
		battle.note(&"commit", {"run": self})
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


func finished() -> bool:
	return clock >= def.total_ticks


## 前冲在本步应走的距离，缓出曲线，总和恰为 def.lunge。
func lunge_step() -> float:
	if def.lunge == 0.0 or def.lunge_ticks <= 0:
		return 0.0
	var a := clampf(float(clock - 1 - def.lunge_from) / def.lunge_ticks, 0.0, 1.0)
	var b := clampf(float(clock - def.lunge_from) / def.lunge_ticks, 0.0, 1.0)
	return def.lunge * ((1.0 - pow(1.0 - b, 2.0)) - (1.0 - pow(1.0 - a, 2.0)))


func move_factor() -> float:
	if clock < def.first_open():
		return def.move_windup
	return def.move_active if clock <= def.last_close() else def.move_recover
