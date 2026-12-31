extends "morsel.gd"
## 鱼籽的假身：头上没有鱼籽，挨一下就散。道具顺带扫到的不算，不然不用认也能清掉。


func _fly() -> void:
	if boss.target != null:
		facing = _heading(boss.target.global_position)


func _struck(_amount: float, _away: Vector3, info: Dictionary) -> bool:
	if not by_hand(info):
		return false
	hp = 0.0
	battle.note(&"smoke", {"foe": self, "at": global_position})
	boss.fooled(info.owner)
	return true
