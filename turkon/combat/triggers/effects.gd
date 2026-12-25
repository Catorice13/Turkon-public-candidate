extends RefCounted
## 规则能用的效果。写效果的人只管做事：期间造成的命中、发出的飞行物由中枢自动记来源。
## 新效果在 _init 里登记，并说明是不是带得走的好处。

const Hub = preload("trigger_hub.gd")
const Rule = preload("trigger_rule.gd")
const Fact = preload("fact.gd")
const Tags = preload("tags.gd")
const Fighter = preload("../fighter.gd")

var battle: Node


func _init(world: Node, hub: Hub) -> void:
	battle = world
	hub.add_effect(&"strike", false, _strike)
	hub.add_effect(&"blast", false, _blast)
	hub.add_effect(&"shots", false, _shots)
	hub.add_effect(&"oil", false, _oil)
	hub.add_effect(&"gold", true, _gold)
	hub.add_effect(&"heal", true, _heal)


func _info(fact: Fact, owner: Fighter) -> Dictionary:
	return {"action": 0, "strike": -1, "weapon": fact.weapon, "source": &"food", "owner": owner}


## 目标可能在顺延期间已经被清掉。
func _target_of(fact: Fact) -> Node3D:
	return fact.target if is_instance_valid(fact.target) else null


## 对原目标追加一次伤害。
func _strike(rule: Rule, fact: Fact, slot: int) -> void:
	var target := _target_of(fact)
	var owner: Fighter = battle.fighters[slot]
	if target != null and target.alive():
		battle.deal(target, owner.global_position, rule.value, rule.knockback, 0.0, _info(fact, owner))


## 在事情发生的地方炸开，隔墙炸不到。
func _blast(rule: Rule, fact: Fact, slot: int) -> void:
	var owner: Fighter = battle.fighters[slot]
	battle.note(&"blast", {"at": fact.at, "radius": rule.radius, "by": rule.id})
	battle.blast(owner.team, fact.at, rule.radius, rule.value, rule.knockback, 0.0, _info(fact, owner))


## 从玩家身边朝目标发射；没有目标就朝面前。
func _shots(rule: Rule, fact: Fact, slot: int) -> void:
	var owner: Fighter = battle.fighters[slot]
	var way := fact.at - owner.global_position
	way.y = 0.0
	way = way.normalized() if way.length() > 0.05 else owner.facing
	for shot in battle.fan(owner, rule.shot, 0.4, rule.count, rule.spread_deg, way):
		shot.weapon_id = fact.weapon
		shot.source = &"food"


func _oil(_rule: Rule, fact: Fact, _slot: int) -> void:
	var target := _target_of(fact)
	if target != null:
		target.marks |= Tags.OIL


func _gold(rule: Rule, fact: Fact, slot: int) -> void:
	battle.fighters[slot].gold += int(rule.value)
	battle.note(&"gold", {"fighter": battle.fighters[slot], "amount": int(rule.value), "at": fact.at})


func _heal(rule: Rule, _fact: Fact, slot: int) -> void:
	battle.fighters[slot].heal(rule.value)
