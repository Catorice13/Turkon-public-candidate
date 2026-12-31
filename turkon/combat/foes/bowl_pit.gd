extends "morsel.gd"
## 滚地的果核：碰到场边反弹。被武器打中就朝打的人面前飞回去，撞到牛油果它就掉料。

var bounces := 0
var returned := false

var _hit := {}
var _who: Node3D


func untouchable() -> bool:
	return returned or boss == null or state_ticks < boss.def.pit_arm_ticks


func send(way: Vector3) -> void:
	flight = way * boss.def.pit_speed


func _fly() -> void:
	var own: Resource = boss.def
	var before := global_position
	var way := flight.normalized()
	var go := flight.length() * DT
	var room: float = counter.edge(before, way, def.radius)
	if room <= go:
		if returned or bounces >= own.pit_bounces:
			leaving = true
			battle.note(&"pit_break", {"at": global_position})
			return
		bounces += 1
		_hit.clear()
		var normal: Vector3 = counter.edge_normal(before, way, def.radius)
		flight = flight.bounce(normal)
		global_position = before + way * room
		battle.note(&"pit_bounce", {"at": global_position})
	else:
		global_position = before + way * go
	if returned:
		for one: Node3D in counter.stage.duplicate():
			if not one.alive() or not _met(before, one):
				continue
			leaving = true
			battle.note(&"pit_break", {"at": global_position})
			battle.deal(one, before, own.pit_damage, 0.0, 0.0, {"action": 0, "strike": -1, "weapon": 0, "source": &"ranged", "owner": _who, "by": DUEL_BY})
			if one == boss:
				boss.crack(&"bowl")
			return
		return
	for prey: Node3D in battle.living():
		if not _hit.has(prey) and _met(before, prey) and battle.deal(prey, before, own.pit_damage, own.pit_knockback, 0.0, boss.blow(action_id, &"bowl")):
			_hit[prey] = true


func _struck(_amount: float, away: Vector3, info: Dictionary) -> bool:
	if not by_hand(info):
		return false
	var own: Resource = boss.def
	returned = true
	_who = info.owner
	var way: Vector3 = _who.facing if _who.facing.length() > 0.5 else away
	var home := _heading(boss.global_position)
	if way.angle_to(home) <= deg_to_rad(own.pit_aim_deg):
		way = home
	flight = way * own.pit_back_speed
	battle.note(&"pit_back", {"foe": self, "owner": _who, "at": global_position})
	return true
