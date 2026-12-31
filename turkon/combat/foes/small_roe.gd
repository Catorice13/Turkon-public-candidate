extends "morsel.gd"
## 小鱼籽：转弯有限地追一个人，碰到就破，挨一下也破。人在冲刺时从他身上穿过去。

var target_at: Node3D


func send(prey: Node3D, way: Vector3) -> void:
	target_at = prey
	flight = way * boss.def.small_speed


func _fly() -> void:
	var own: Resource = boss.def
	if state_ticks >= own.small_life or not target_at.alive():
		leaving = true
		return
	var before := global_position
	var turn := flight.signed_angle_to(_heading(target_at.global_position), Vector3.UP)
	flight = flight.rotated(Vector3.UP, clampf(turn, -deg_to_rad(own.small_turn) * DT, deg_to_rad(own.small_turn) * DT))
	global_position += flight * DT
	for prey: Node3D in battle.living():
		if _met(before, prey) and battle.deal(prey, before, own.small_damage, 0.1, 0.0, boss.blow(action_id, &"string", 8)):
			leaving = true
			battle.note(&"roe_pop", {"at": global_position, "big": false})
			return


## 被打破的。
func on_down() -> void:
	battle.note(&"roe_pop", {"at": global_position, "big": false, "cut": true})
