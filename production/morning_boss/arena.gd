extends "res://rooms/battle_room.gd"
## 首领房的战斗房。只有一处和普通房间不同：首领从固定的位置出场，不随机挑。

var seat := Vector3.ZERO


func _foe_spot(battle: Battle, body_radius: float) -> Vector3:
	# 有人抢先站到那里了，就照普通房间的规则另挑一处。
	if battle.living().all(func(f: Fighter) -> bool: return f.global_position.distance_to(seat) > FOE_CLEARANCE * 0.6):
		return seat
	return super._foe_spot(battle, body_radius)
