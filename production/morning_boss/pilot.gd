extends "../whitebox_room/pilot.gd"
## 自动玩家在首领房里的走法：下台阶，直着进门。打法和白盒一样。

const BossStage = preload("stage.gd")


func _walk(s: Session, f: Fighter, frame: InputFrame) -> void:
	if s.rooms[0].phase != BattleRoom.Phase.IDLE:
		return
	var here := f.global_position
	var lead := s.battle.fighters[0]
	# 后面的人慢半步跟随，不叠在一起。
	if f != lead and here.distance_to(lead.global_position) < 1.1 and here.z > lead.global_position.z - 0.6:
		return
	var goal := BossStage.GATE + Vector3.FORWARD * 3.0
	if here.z > BossStage.GATE.z + 0.4 and absf(here.x - BossStage.GATE.x) > 0.7:
		goal = Vector3(BossStage.GATE.x, 0, here.z - 1.0)
	elif here.z < BossStage.GATE.z - 1.6:
		# 进了门就朝睡着的青团走，走近了才开打。
		goal = BossStage.SEAT
	frame.move = (goal - here).normalized()
