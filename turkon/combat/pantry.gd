extends RefCounted
## 全队的调味料：谁的哪把武器装了哪几种。换酱只经过这里，一次做完三件事：
## 查规矩、拼招式、登记附带效果。

const Fighter = preload("fighter.gd")
const WeaponInstance = preload("weapon_instance.gd")
const SeasoningDef = preload("data/seasoning_def.gd")

## 同一种酱全队只能装一份。要不要放开还没定，先做成开关。
var unique := true
var battle: Node


func _init(world: Node) -> void:
	battle = world


## 这一组酱能不能装在他手上的武器上，能装返回空串。
func problem(fighter: Fighter, sauces: Array) -> String:
	var weapon := fighter.weapon
	if sauces.size() > weapon.base.slots():
		return "%s只有 %d 个槽" % [weapon.base.label, weapon.base.slots()]
	for i in sauces.size():
		var sauce: SeasoningDef = sauces[i]
		if sauce == null:
			continue
		var cell := sauce.cell_for(weapon.base.id)
		if cell == null:
			return "%s还没有配%s的做法" % [sauce.label, weapon.base.label]
		if cell.form != null and (cell.form.attack_source != weapon.base.attack_source or cell.form.recipe.combo.size() <= weapon.base.slots()):
			return "%s换出来的形态和%s对不上" % [sauce.label, weapon.base.label]
		if unique:
			if sauces.find(sauce) != i:
				return "%s只有一份" % sauce.label
			var friend := owner_of(sauce)
			if friend != null and friend != fighter:
				return "%s已经装在 %dP 的武器上" % [sauce.label, friend.slot + 1]
	return ""


## 谁的武器上装着这种酱。
func owner_of(sauce: SeasoningDef) -> Fighter:
	for fighter: Fighter in battle.fighters:
		if sauce in fighter.weapon.sauces:
			return fighter
	return null


## 按槽位换上一组酱，null 是空槽。不合规矩就什么也不动，返回原因。
func fit(fighter: Fighter, sauces: Array) -> String:
	var wrong := problem(fighter, sauces)
	if wrong != "":
		return wrong
	var weapon := fighter.weapon
	battle.triggers.strip(fighter.slot, weapon.id)
	weapon.season(sauces)
	for cell in weapon.cells():
		for rule in cell.rules:
			battle.triggers.hold(fighter.slot, rule, weapon.id)
	battle.note(&"seasoned", {"fighter": fighter})
	return ""


## 换一把武器。旧武器上的附带效果一并收走，返回旧武器。
func arm(fighter: Fighter, weapon: WeaponInstance) -> WeaponInstance:
	var old := fighter.weapon
	battle.triggers.strip(fighter.slot, old.id)
	fighter.weapon = weapon
	return old
