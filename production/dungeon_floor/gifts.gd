extends RefCounted
## 占位互动：灶台、宝箱、签筒用完得到什么。以后由正式的烹饪、奖励和事件代替。
## 属于规则，联机时只有主机执行。返回屏幕上的提示。

const Dungeon = preload("res://floors/dungeon_session.gd")
const Spot = preload("res://floors/floor_spot.gd")
const Fighter = preload("res://combat/fighter.gd")
const CHEST_GOLD := 20
const LUCKY_GOLD := 15
const WARM_HEAL := 0.35
const TOLL := 0.2
const TOLL_GOLD := 30


static func give(session: Dungeon, spot: Spot) -> String:
	var battle := session.battle
	match spot.kind:
		&"stove":
			for fighter in battle.living():
				fighter.heal(fighter.def.max_hp)
			return "喝碗热汤：全员回满血"
		&"chest":
			_gold(session, CHEST_GOLD)
			return "打开宝箱：每人 +%d 金" % CHEST_GOLD
		&"shrine":
			match battle.rng.randi_range(0, 2):
				0:
					_gold(session, LUCKY_GOLD)
					return "上上签：每人 +%d 金" % LUCKY_GOLD
				1:
					for fighter in battle.living():
						fighter.heal(fighter.def.max_hp * WARM_HEAL)
					return "平安签：每人回血 %d%%" % roundi(WARM_HEAL * 100)
				_:
					for fighter in battle.living():
						fighter.burn(minf(fighter.def.max_hp * TOLL, fighter.hp - 1.0))
					_gold(session, TOLL_GOLD)
					return "破财签反着来：掉些血，每人 +%d 金" % TOLL_GOLD
	return ""


static func _gold(session: Dungeon, amount: int) -> void:
	for fighter in session.battle.fighters:
		fighter.gold += amount
		session.battle.note(&"gold", {"fighter": fighter, "amount": amount, "at": fighter.global_position})
