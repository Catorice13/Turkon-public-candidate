extends "morsel.gd"
## 对攻的大果核：盯着一个人飞，打中它就飞回去，牛油果再顶回来，每个来回更快。
## 没接住就在他身上爆开，再往外荡一圈，冲刺躲过爆炸的人无敌刚过正好碰上。

var prey: Node3D
## 玩家打回去过几次。
var returns := 0
var homeward := false

var _since := 0
## 这一程的速度，出手那一刻定下。
var _pace := 0.0
var _who: Node3D


func untouchable() -> bool:
	return homeward or boss == null or _since < boss.def.duel_arm_ticks


func send(who: Node3D) -> void:
	prey = who
	homeward = false
	_since = 0
	_set_pace(who)


func speed() -> float:
	return _pace


## 离得近就飞慢些，每一程都留够最短的时间，不然贴近了来不及收招再挥。
func _set_pace(goal: Node3D) -> void:
	var steps: Array = boss.def.duel_speeds
	var least: Array = boss.def.duel_least_ticks
	_pace = steps[mini(returns, steps.size() - 1)]
	var far := maxf(global_position.distance_to(goal.global_position) - 1.0, 0.0)
	_pace = clampf(far * 60.0 / least[mini(returns, least.size() - 1)], minf(boss.def.duel_slowest, _pace), _pace)


func _fly() -> void:
	_since += 1
	if not homeward and not prey.alive():
		prey = battle.nearest_fighter(global_position)
		if prey == null:
			leaving = true
			return
	var goal := boss if homeward else prey
	var before := global_position
	flight = _heading(goal.global_position) * speed()
	global_position += flight * DT
	if not _met(before, goal):
		return
	if not homeward:
		_blow_up()
		return
	var next: Node3D = boss.parry(returns)
	if next != null:
		send(next)
		return
	leaving = true
	battle.note(&"pit_break", {"at": global_position})
	boss.bowled_over(_who)


func _blow_up() -> void:
	var own: Resource = boss.def
	leaving = true
	battle.note(&"pit_burst", {"at": global_position, "radius": own.duel_radius})
	battle.blast(&"foes", global_position, own.duel_radius, own.duel_damage, 0.7, 0.0, boss.blow(action_id, &"duel"))
	var wave: RefCounted = battle.launch_wave(own.duel_ripple, &"foes", global_position)
	wave.owner = boss
	wave.action_id = action_id


func _struck(_amount: float, _away: Vector3, info: Dictionary) -> bool:
	if not by_hand(info):
		return false
	_who = info.owner
	returns += 1
	homeward = true
	_set_pace(boss)
	battle.note(&"pit_back", {"foe": self, "owner": _who, "at": global_position, "returns": returns})
	return true
