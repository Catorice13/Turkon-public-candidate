extends "morsel.gd"
## 果汁炸弹：抛过去，落地滋一会儿再爆，留下一滩果汁。打不到，也挡不住。

var landing := Vector3.ZERO
var _from := Vector3.ZERO


func untouchable() -> bool:
	return true


func send(at: Vector3) -> void:
	_from = global_position
	landing = at


## 飞到几成。1 是已经落地。
func flown() -> float:
	return clampf(float(state_ticks) / boss.def.bomb_fly_ticks, 0.0, 1.0)


## 引信烧到几成。
func burnt() -> float:
	return clampf(float(state_ticks - boss.def.bomb_fly_ticks) / boss.def.bomb_fuse_ticks, 0.0, 1.0)


func _fly() -> void:
	var own: Resource = boss.def
	var t: float = flown()
	global_position = _from.lerp(landing, t)
	height = lerpf(1.5, 0.3, t) + 4.0 * t * (1.0 - t) * 2.2
	if state_ticks < own.bomb_fly_ticks + own.bomb_fuse_ticks:
		return
	leaving = true
	battle.note(&"juice_burst", {"at": global_position, "radius": own.bomb_radius})
	battle.blast(&"foes", global_position, own.bomb_radius, own.bomb_damage, own.bomb_knockback, 0.0, boss.blow(action_id, &"bombs"))
	battle.spill(own.juice, global_position)
