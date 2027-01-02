extends RefCounted
## 一名玩家的加成表：按来源登记，同类相加。跟着人走，换房、换层都在，重开一局才清掉累加的那些。
## 手上道具写在规则里的加成不用登记，每次算的时候直接去看他现在拿着什么。

const Edge = preload("edge.gd")

## 能加的东西，和 edge.gd 里的名字一一对应。
const KINDS: Array[StringName] = [&"add", &"all", &"weapon", &"item", &"shot", &"crit_chance", &"crit_damage", &"flat", &"final"]
## 没有任何加成时，暴击打出几倍。
const CRIT := 1.5

## 来源 → {加什么: 加多少}。天赋、角色和测试用。
var _given := {}
## 一直攒到这局结束的。写法同上。
var _grown := {}


func give(source: StringName, gives: Dictionary) -> void:
	_given[source] = gives


func take(source: StringName) -> void:
	_given.erase(source)


func grow(source: StringName, kind: StringName, amount: float) -> void:
	var sum: Dictionary = _grown.get_or_add(source, {})
	sum[kind] = sum.get(kind, 0.0) + amount


func grown(source: StringName, kind: StringName) -> float:
	return _grown.get(source, {}).get(kind, 0.0)


## 新开一局。
func restart() -> void:
	_grown.clear()


## 他现在出手的话，各项加成一共是多少。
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
			_add(sum, holder.rule.gives, holder.rule.times_at(fighter.hp, fighter.def.max_hp))
	return sum


static func _add(sum: Edge, gives: Dictionary, times: float) -> void:
	for kind: StringName in gives:
		sum.set(kind, sum.get(kind) + gives[kind] * times)
