extends "morsel.gd"
## 大鱼籽：逼人去打它，不靠躲。
## 只追一个人，越追越快。碰到时他打不中，就往前飞一段再绕回来，每错过一次回来得更快，
## 最后落在“冲刺无敌已过、下一次没好”的空档里。不看墙，躲在什么后面都没用。

enum Phase { HEAD, CHASE, PAST, BACK }

var phase := Phase.HEAD
var prey: Node3D
## 扔出来多久了，错过几次。
var age := 0
var missed := 0

var _left := 0
var _bend := 1.0
var _last: Node3D


func on_head() -> bool:
	return phase == Phase.HEAD


## 在头上搓到几成。
func grown() -> float:
	var parts: Array = boss.run.def.segments if boss != null and boss.run != null else []
	if parts.is_empty():
		return 1.0
	return clampf(float(state_ticks) / maxi(boss.run.def.first_open() - parts[-1].from_tick, 1), 0.0, 1.0)


func send(who: Node3D, way: Vector3) -> void:
	prey = who
	phase = Phase.CHASE
	flight = way
	age = 0
	if who == null:
		leaving = true


func speed() -> float:
	var own: Resource = boss.def
	return lerpf(own.big_from, own.big_top, pow(clampf(float(age) / own.big_ramp, 0.0, 1.0), own.big_curve))


func _fly() -> void:
	if phase == Phase.HEAD:
		global_position = boss.global_position
		return
	age += 1
	if not prey.alive():
		prey = battle.nearest_fighter(global_position)
		if prey == null:
			leaving = true
			return
	var before := global_position
	var way := flight.normalized()
	var pace := speed()
	match phase:
		Phase.PAST:
			_left -= 1
			if _left <= 0:
				phase = Phase.BACK
				_left = _returns() - _straight()
				_bend = 1.0 if battle.rng.randf() < 0.5 else -1.0
		Phase.BACK:
			# 按剩下的步数算该多快，准时回到他身上；前半段往外兜一圈。
			_left = maxi(_left - 1, 1)
			var full := float(_returns() - _straight())
			var off := _heading(prey.global_position)
			way = off.rotated(Vector3.UP, _bend * 1.1 * clampf(_left / full - 0.25, 0.0, 1.0))
			pace = maxf(pace, global_position.distance_to(prey.global_position) / _left * 60.0 * (1.0 + 0.5 * clampf(_left / full - 0.25, 0.0, 1.0)))
			if _left <= 1:
				phase = Phase.CHASE
		Phase.CHASE:
			var turn := way.signed_angle_to(_heading(prey.global_position), Vector3.UP)
			# 越快转得越急，不会绕着人打圈。
			var most := (3.5 + pace * 1.4) * DT
			way = way.rotated(Vector3.UP, clampf(turn, -most, most))
	flight = way * pace
	global_position += flight * DT
	if phase == Phase.PAST or not _met(before, prey):
		return
	if battle.deal(prey, before, boss.def.big_damage, boss.def.big_knockback, 0.0, boss.blow(action_id, &"big_roe")):
		_blow_up()
		return
	missed += 1
	phase = Phase.PAST
	_left = _straight()


## 从错过到再碰到他，一共多久。
func _returns() -> int:
	var steps: Array = boss.def.big_return
	return steps[mini(missed, steps.size()) - 1]


func _straight() -> int:
	return roundi(_returns() * boss.def.big_past)


## 打中了人：旁边的人也一起炸到。
func _blow_up() -> void:
	leaving = true
	battle.note(&"roe_pop", {"at": global_position, "big": true, "radius": boss.def.big_radius})
	battle.blast(&"foes", global_position, boss.def.big_radius, boss.def.big_damage, boss.def.big_knockback, 0.0, boss.blow(action_id, &"big_roe"), prey)


func _struck(amount: float, away: Vector3, info: Dictionary) -> bool:
	_last = info.get("owner")
	return super(amount, away, info)


## 被打爆。还在头上就掉料；飞出来的炸到旁边的寿司，一点点伤。
func on_down() -> void:
	battle.note(&"roe_burst", {"at": global_position, "head": on_head(), "radius": boss.def.burst_radius, "foe": self})
	if on_head():
		boss.big_popped()
		return
	for one: Node3D in counter.stage.duplicate():
		if one.alive() and one.global_position.distance_to(global_position) <= boss.def.burst_radius + one.radius():
			battle.deal(one, global_position, boss.def.burst_damage, 0.0, 0.0, {"action": 0, "strike": -1, "weapon": 0, "source": &"ranged", "owner": _last, "by": &"roe_burst"})
