extends "morsel.gd"
## 滚地的果核：碰到场边压扁一下再弹走，一共弹八次，越弹越快、越弹越疼。
## 被武器打中就变成炮弹朝打的人面前飞出去，不再反弹：撞到寿司炸掉，撞到牛油果它就掉料，撞到场边碎掉。

var bounces := 0
var returned := false
## 正压在场边，还有几步弹走。
var rest_left := 0

var _hit := {}
var _who: Node3D
## 记在哪一招名下：平时滚的，还是坐在传送带上滚的。
var move := &"bowl"


func untouchable() -> bool:
	return returned or boss == null or state_ticks < boss.def.pit_arm_ticks


## from 是已经弹过几次：传送带上滚出来的那颗一上来就快。
func send(way: Vector3, from := 0) -> void:
	bounces = from
	flight = way * _pace()


## 弹到几成了。画面也用它。
func heat() -> float:
	return clampf(float(bounces) / boss.def.pit_bounces, 0.0, 1.0)


func _pace() -> float:
	return lerpf(boss.def.pit_speed, boss.def.pit_top, heat())


func _fly() -> void:
	var own: Resource = boss.def
	var before := global_position
	if rest_left > 0:
		rest_left -= 1
		return
	var way := flight.normalized()
	var go := flight.length() * DT
	var room: float = counter.edge(before, way, def.radius)
	if room <= go:
		if returned or bounces >= own.pit_bounces:
			leaving = true
			battle.note(&"pit_break", {"at": global_position})
			return
		var normal: Vector3 = counter.edge_normal(before, way, def.radius)
		# 离边让出一点，下一步才不会当成又撞了一次。
		global_position = before + way * room + normal * 0.05
		bounces += 1
		_hit.clear()
		flight = _bounce(way, normal) * _pace()
		rest_left = own.pit_rest_ticks
		battle.note(&"pit_bounce", {"at": global_position, "heat": heat()})
	else:
		global_position = before + way * go
	if returned:
		_crash_into(before)
		return
	for prey: Node3D in battle.living():
		if not _hit.has(prey) and _met(before, prey) and battle.deal(prey, before, own.pit_damage * lerpf(1.0, own.pit_grow, heat()), own.pit_knockback, 0.0, boss.blow(action_id, move)):
			_hit[prey] = true


## 照镜子那样弹开，再往最近的人那边偏一点；不会贴着场边滑。
func _bounce(way: Vector3, normal: Vector3) -> Vector3:
	var out := way.bounce(normal)
	var prey: Node3D = battle.nearest_fighter(global_position)
	if prey != null:
		var most := deg_to_rad(boss.def.pit_home_deg)
		out = out.rotated(Vector3.UP, clampf(out.signed_angle_to(_heading(prey.global_position), Vector3.UP), -most, most))
	if out.dot(normal) < 0.3:
		out = (out + normal * (0.35 - out.dot(normal))).normalized()
	return out


## 炮弹撞到场上哪只寿司都算。伤害照样过芒果的护盾和破韧增伤。
func _crash_into(before: Vector3) -> void:
	for one: Node3D in counter.stage.duplicate():
		if not one.alive() or not _met(before, one):
			continue
		leaving = true
		battle.note(&"pit_break", {"at": global_position, "target": one})
		battle.deal(one, before, boss.def.pit_back_damage, 0.0, 0.0, {"action": 0, "strike": -1, "weapon": 0, "source": &"ranged", "owner": _who, "by": DUEL_BY})
		if one == boss:
			boss.crack(&"bowl")
		return


func _struck(_amount: float, away: Vector3, info: Dictionary) -> bool:
	if not by_hand(info):
		return false
	var own: Resource = boss.def
	returned = true
	rest_left = 0
	_who = info.owner
	var way: Vector3 = _who.facing if _who.facing.length() > 0.5 else away
	var home := _heading(boss.global_position)
	if way.angle_to(home) <= deg_to_rad(own.pit_aim_deg):
		way = home
	flight = way * own.pit_back_speed
	battle.note(&"pit_back", {"foe": self, "owner": _who, "at": global_position})
	return true
