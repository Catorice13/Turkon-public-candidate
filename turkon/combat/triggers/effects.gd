extends RefCounted
## 规则能用的效果。写效果的人只管做事：期间造成的命中、发出的飞行物由中枢自动记来源。
## 新效果在 _init 里登记，并说明是不是带得走的好处。

const Hub = preload("trigger_hub.gd")
const Rule = preload("trigger_rule.gd")
const Fact = preload("fact.gd")
const Tags = preload("tags.gd")
const Fighter = preload("../fighter.gd")
const Foe = preload("../foe.gd")
const ShotDef = preload("../data/shot_def.gd")
const Holder = preload("holder.gd")

var battle: Node
var _pearls := {}


func _init(world: Node, hub: Hub) -> void:
	battle = world
	hub.add_rewrite(&"lose_hp", &"transfer", _transfer)
	hub.add_rewrite(&"launch", &"pearl", _pearl)
	hub.add_effect(&"snow", false, _snow)
	hub.add_effect(&"strike", false, _strike)
	hub.add_effect(&"blast", false, _blast)
	hub.add_effect(&"shots", false, _shots)
	hub.add_effect(&"spray", false, _spray)
	hub.add_effect(&"coat", false, _coat)
	hub.add_effect(&"oil", false, _oil)
	hub.add_effect(&"wheel", false, _wheel)
	hub.add_effect(&"prime", false, _prime)
	hub.add_effect(&"waves", false, _waves)
	hub.add_effect(&"gold", true, _gold)
	hub.add_effect(&"heal", true, _heal)
	hub.add_effect(&"grow", true, _grow)


## 走廊的木桩只在没有真敌人时供试招。
func _targets() -> Array[Foe]:
	var enemies: Array[Foe] = []
	var dummies: Array[Foe] = []
	for foe: Foe in battle.foes:
		if foe.vulnerable():
			(dummies if foe.def.practice else enemies).append(foe)
	return enemies if not enemies.is_empty() else dummies


func _transfer(holder: Holder, loss: float) -> float:
	if loss <= 0.0:
		return loss
	var targets := _targets()
	if targets.is_empty():
		return loss
	var target := targets[holder.pick(targets.size())]
	var owner: Fighter = battle.fighters[holder.slot]
	var info := {"action": 0, "strike": -1, "weapon": owner.weapon.id, "source": &"food",
		"owner": owner, "transferred": true, "by": holder.rule.id}
	if not battle.deal(target, owner.global_position, loss, 0.0, 0.0, info):
		return loss
	battle.note(&"afterimage", {"fighter": owner, "at": owner.global_position, "to": target.global_position})
	return 0.0


## 按原弹定义复用副本，既不改共享资源，也不把倍率传给分裂出的下一颗。
func _pearl(holder: Holder, original: ShotDef) -> ShotDef:
	var factor := holder.rule.value
	var variants: Dictionary = _pearls.get_or_add(original, {})
	if not variants.has(factor):
		var copy: ShotDef = original.duplicate()
		copy.look = &"pearl"
		copy.radius *= factor
		copy.damage *= factor
		copy.blast_damage *= factor
		variants[factor] = copy
	return variants[factor]


func _snow(rule: Rule, fact: Fact, slot: int) -> void:
	var target: Foe
	for foe in _targets():
		if target == null or foe.hp > target.hp:
			target = foe
	if target == null:
		return
	var owner: Fighter = battle.fighters[slot]
	var shot = battle._launch(rule.shot, owner.team, fact.at, fact.at.direction_to(target.global_position), owner)
	shot.start = fact.at
	shot.landing = target.global_position
	shot.locked = target
	shot.source = &"food"
	shot.weapon_id = fact.weapon
	shot.power = fact.base_damage * rule.value


func convert(owner: Fighter, at: Vector3) -> bool:
	var trail := owner.trail
	var hub: Hub = battle.triggers
	var holder := hub.provider(owner.slot, "convert")
	if holder == null:
		return false
	if not trail.tried:
		trail.tried = true
		trail.volley = hub.intercept(holder, trail.deed, owner.weapon.id, owner.boons.edge(owner).might(), at)
	if trail.volley == null or trail.volley.holder != holder:
		return false
	# 先选还没瞄过的最近目标，全瞄过一轮再重来。
	var targets := _targets()
	if targets.all(func(foe: Foe) -> bool: return trail.aimed.has(foe)):
		trail.aimed.clear()
	var way := owner.dodge_dir
	var best: Foe
	for foe in targets:
		if not trail.aimed.has(foe) and (best == null or at.distance_squared_to(foe.global_position) < at.distance_squared_to(best.global_position)):
			best = foe
	if best != null:
		trail.aimed[best] = true
		if not at.is_equal_approx(best.global_position):
			way = at.direction_to(best.global_position)
	var previous := hub.cause
	hub.cause = trail.volley
	var ghost = battle._launch(holder.rule.shot, owner.team, at, way, owner)
	hub.cause = previous
	ghost.source = &"food"
	ghost.weapon_id = trail.volley.fact.weapon
	ghost.power = trail.volley.fact.base_damage * holder.rule.value
	battle.note(&"converted", {"at": at, "fighter": owner})
	return true


func _info(fact: Fact, owner: Fighter) -> Dictionary:
	return {"action": 0, "strike": -1, "weapon": fact.weapon, "source": &"food", "owner": owner}


## 目标可能在顺延期间已经被清掉。
func _target_of(fact: Fact) -> Node3D:
	return fact.target if is_instance_valid(fact.target) else null


## 自己的动作朝出手的方向，别的事朝它发生的地方。
func _way(fact: Fact, owner: Fighter) -> Vector3:
	if fact.way != Vector3.ZERO:
		return fact.way
	var way := fact.at - owner.global_position
	way.y = 0.0
	return way.normalized() if way.length() > 0.05 else owner.facing


## 对原目标追加一次伤害。
func _strike(rule: Rule, fact: Fact, slot: int) -> void:
	var target := _target_of(fact)
	var owner: Fighter = battle.fighters[slot]
	if target != null and target.alive():
		battle.deal(target, owner.global_position, rule.value, rule.knockback, 0.0, _info(fact, owner))


## 在事情发生的地方炸开，隔墙炸不到。
func _blast(rule: Rule, fact: Fact, slot: int) -> void:
	var owner: Fighter = battle.fighters[slot]
	battle.note(&"blast", {"at": fact.at, "radius": rule.radius, "by": rule.id, "faint": battle.crowded(owner, fact.at)})
	battle.blast(owner.team, fact.at, rule.radius, rule.value, rule.knockback, 0.0, _info(fact, owner))


## 以自己为中心转一圈，value 是主武器基础伤害的几倍。不打断正在出的招，也不切子弹。
func _wheel(rule: Rule, fact: Fact, slot: int) -> void:
	var owner: Fighter = battle.fighters[slot]
	battle.note(&"wheel", {"fighter": owner, "at": owner.global_position, "way": _way(fact, owner), "radius": rule.radius, "by": rule.id})
	battle.blast(owner.team, owner.global_position, rule.radius, fact.base_damage * rule.value, rule.knockback, 0.0, _info(fact, owner))


## 给下一次武器出手的弹攒一份加成。上一份还没用掉时不叠加，冷却也不重新走。
func _prime(rule: Rule, _fact: Fact, slot: int) -> void:
	var owner: Fighter = battle.fighters[slot]
	if owner.primed.has(rule.id):
		battle.triggers.cause.holder.hand_back()
		return
	owner.primed[rule.id] = Vector2i(rule.gift_pierce, rule.gift_bounce)
	battle.note(&"primed", {"fighter": owner, "by": rule.id})


## 从自己站的地方先后放出几道冲击波，每道对每个敌人各打一次。
func _waves(rule: Rule, fact: Fact, slot: int) -> void:
	var owner: Fighter = battle.fighters[slot]
	for i in rule.waves.size():
		var wave = battle.launch_wave(rule.waves[i], owner.team, fact.at)
		wave.wait = rule.wave_gap_ticks * i
		wave.damage = rule.value
		wave.owner = owner
		wave.weapon_id = fact.weapon
		wave.source = &"food"
		wave.cause = battle.triggers.cause


## 从玩家身边朝目标发射；自己的动作就朝出手的方向。
func _shots(rule: Rule, fact: Fact, slot: int) -> void:
	var owner: Fighter = battle.fighters[slot]
	var way := _way(fact, owner)
	for shot in battle.fan(owner, rule.shot, 0.4, rule.count, rule.spread_deg, way):
		shot.weapon_id = fact.weapon
		shot.source = &"food"


## 从目标背后朝外喷，不会再打到他自己。
func _spray(rule: Rule, fact: Fact, slot: int) -> void:
	var owner: Fighter = battle.fighters[slot]
	var way := _way(fact, owner)
	for shot in battle.spray(owner.team, _target_of(fact), fact.at, way, rule.shot, rule.count, rule.spread_deg, owner):
		shot.weapon_id = fact.weapon
		shot.source = &"food"


## 给这次出手的一枚飞行物裹上酱，落点炸开。已经飞出去的裹中间那枚，还没射出的先记着。
func _coat(_rule: Rule, fact: Fact, _slot: int) -> void:
	var coat: RefCounted = battle.triggers.cause
	var bare: Array = battle.shots.filter(func(shot: RefCounted) -> bool: return shot.deed == fact.deed and shot.cause == null and shot.coat == null and not shot.over)
	if bare.is_empty():
		fact.deed.coats.append(coat)
	else:
		bare[bare.size() / 2].coat = coat


func _oil(_rule: Rule, fact: Fact, _slot: int) -> void:
	var target := _target_of(fact)
	if target != null:
		target.marks |= Tags.OIL


func _gold(rule: Rule, fact: Fact, slot: int) -> void:
	battle.fighters[slot].gold += int(rule.value)
	battle.note(&"gold", {"fighter": battle.fighters[slot], "amount": int(rule.value), "at": fact.at})


func _heal(rule: Rule, _fact: Fact, slot: int) -> void:
	battle.fighters[slot].heal(rule.value)


## 这一项加成再长一点，一直留到这局结束。
func _grow(rule: Rule, _fact: Fact, slot: int) -> void:
	battle.fighters[slot].boons.grow(rule.id, rule.grows, rule.value)
