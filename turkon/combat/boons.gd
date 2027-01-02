extends RefCounted
## 一名玩家的加成表：按来源登记，同类相加。跟着人走，换房、换层都在，重开一局才清掉累加的那些。
## 手上道具写在规则里的加成不用登记，每次算的时候直接去看他现在拿着什么。

const Edge = preload("edge.gd")

## 能加的东西，和 edge.gd 里的名字一一对应。
const KINDS: Array[StringName] = [&"add", &"all", &"weapon", &"item", &"shot", &"crit_chance", &"crit_damage", &"flat", &"final"]
## 没有任何加成时，暴击打出几倍。
const CRIT := 1.5

## 能影响状态的几样，写法见 give_status。
const STATUS_KINDS: Array[StringName] = [&"longer", &"times", &"chance", &"immune", &"crit"]

## 来源 → {加什么: 加多少}。天赋、角色和测试用。
var _given := {}
## 一直攒到这局结束的。写法同上。
var _grown := {}
## 来源 → 怎样影响状态。
var _status := {}


func give(source: StringName, gives: Dictionary) -> void:
	_given[source] = gives


func take(source: StringName) -> void:
	_given.erase(source)


func grow(source: StringName, kind: StringName, amount: float) -> void:
	var sum: Dictionary = _grown.get_or_add(source, {})
	sum[kind] = sum.get(kind, 0.0) + amount


func grown(source: StringName, kind: StringName) -> float:
	return _grown.get(source, {}).get(kind, 0.0)


# --- 状态 ---------------------------------------------------------------

## 给一份影响状态的加成，没给过就全是空的。能写的五样：
##   longer  {状态: 步数}  自己对敌人施加时，多维持几步
##   times   {状态: 倍数}  自己施加的，每跳再乘几倍；递减的乘在第一跳上，最后仍降到 1
##   chance  {状态: 几成}  武器直接打中时，每段、每个敌人各掷一次，掷中就挂上
##   immune  [状态, …]     自己不会挂上哪几种
##   crit    true          自己施加的持续伤害可以暴击，几率照暴击率，固定 1.5 倍
func give_status(source: StringName, gives: Dictionary) -> void:
	for kind: StringName in gives:
		assert(kind in STATUS_KINDS, "没有名为 %s 的状态加成" % kind)
	_status[source] = gives


func take_status(source: StringName) -> void:
	_status.erase(source)


func status_longer(id: StringName) -> int:
	var sum := 0
	for gives: Dictionary in _status.values():
		sum += gives.get(&"longer", {}).get(id, 0)
	return sum


func status_times(id: StringName) -> float:
	var out := 1.0
	for gives: Dictionary in _status.values():
		out *= gives.get(&"times", {}).get(id, 1.0)
	return out


## 武器打中时要掷哪几种，各几成。几份来源给同一种的，几率相加。
func status_chances() -> Dictionary:
	var sum := {}
	for gives: Dictionary in _status.values():
		var chances: Dictionary = gives.get(&"chance", {})
		for id: StringName in chances:
			sum[id] = sum.get(id, 0.0) + chances[id]
	return sum


func status_immune(id: StringName) -> bool:
	for gives: Dictionary in _status.values():
		if id in gives.get(&"immune", []):
			return true
	return false


func status_crits() -> bool:
	return _status.values().any(func(gives: Dictionary) -> bool: return gives.get(&"crit", false))


# --- 出手 ---------------------------------------------------------------

## 新开一局。
func restart() -> void:
	_grown.clear()


## 他现在出手的话，各项加成一共是多少。金币和血量都看此刻的。
func edge(fighter: Node3D) -> Edge:
	var sum := Edge.new()
	sum.base = fighter.weapon.might()
	sum.crit_damage = CRIT
	for gives: Dictionary in _given.values():
		_add(sum, gives, 1.0)
	for gives: Dictionary in _grown.values():
		_add(sum, gives, 1.0)
	for holder: RefCounted in fighter.battle.triggers.holdings(fighter.slot):
		if not holder.rule.gives.is_empty() and holder.weapon in [0, fighter.weapon.id]:
			_add(sum, holder.rule.gives, holder.rule.times_at(fighter.hp, fighter.max_hp))
	sum.all += fighter.hoard() * fighter.battle.talents.now.hoard_gain
	if fighter.desperate():
		sum.final *= 1.0 + fighter.battle.talents.now.low_final
	return sum


static func _add(sum: Edge, gives: Dictionary, times: float) -> void:
	for kind: StringName in gives:
		sum.set(kind, sum.get(kind) + gives[kind] * times)
