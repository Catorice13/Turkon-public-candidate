extends "../whitebox_room/pilot.gd"
## 自动玩家在这间房里的走法：沿走道往西，路过鱼缸，从正门进店，走到台桌里侧。打法和白盒一样。

const BossStage = preload("stage.gd")


func _walk(s: Session, f: Fighter, frame: InputFrame) -> void:
	if s.rooms[0].phase != BattleRoom.Phase.IDLE:
		return
	var here := f.global_position
	var lead := s.battle.fighters[0]
	var door: Vector3 = s.rooms[0].doors[0].at
	# 后面的人慢半步跟随，不叠在一起。
	if f != lead and here.distance_to(lead.global_position) < 1.1 and here.distance_to(door + Vector3.FORWARD * 6.0) > lead.global_position.distance_to(door + Vector3.FORWARD * 6.0) - 0.6:
		return
	var goal := door + Vector3.FORWARD * 5.0
	if here.z > door.z + 0.6 and absf(here.x - door.x) > 0.9:
		goal = Vector3(door.x, 0, 0.4)
	frame.move = (goal - here).normalized()
