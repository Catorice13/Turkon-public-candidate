extends RefCounted
## 自动玩家：供无人值守测试和录制演示使用。只产生输入，不直接改状态。

const Session = preload("res://rooms/floor_session.gd")
const Fighter = preload("res://combat/fighter.gd")
const Foe = preload("res://combat/foe.gd")
const BattleRoom = preload("res://rooms/battle_room.gd")
const InputFrame = preload("res://combat/input_frame.gd")

## 开局先去打木桩，直到这一步为止。
var spar_until := 0

var _hold := 0


func drive(s: Session, f: Fighter, t: int) -> InputFrame:
	var frame := InputFrame.new()
	if not f.alive():
		return frame
	if _rescue(s, f, frame):
		return frame
	if s.current == null:
		if t >= spar_until or not _spar(s, f, frame, t):
			_walk(s, f, frame)
		return frame
	_fight(s, f, frame, t)
	return frame


func _rescue(s: Session, f: Fighter, frame: InputFrame) -> bool:
	for friend in s.battle.fighters:
		if friend == f or friend.alive():
			continue
		var away := friend.global_position - f.global_position
		if away.length() > 1.2:
			frame.move = away.normalized()
		else:
			frame.interact_held = true
		return true
	return false


func _spar(s: Session, f: Fighter, frame: InputFrame, t: int) -> bool:
	for foe in s.battle.foes:
		if foe.def.practice:
			var away := foe.global_position - f.global_position
			var want := 4.5 if f.weapon.def.attack_source == "ranged" else 1.5
			frame.aim = away.normalized()
			if away.length() > want:
				frame.move = frame.aim
			frame.attack = away.length() < want + 0.3 and t % 14 == 0
			return true
	return false


func _walk(s: Session, f: Fighter, frame: InputFrame) -> void:
	var here := f.global_position
	for room in s.rooms:
		if room.phase != BattleRoom.Phase.IDLE:
			continue
		var door := room.doors[0]
		var goal := door.at - door.inward * 1.2
		for other in s.rooms:
			if other != room and other.contains(here):
				var way := other.doors[0]
				goal = way.at - way.inward * 1.2 if absf(here.x - way.at.x) < 0.8 else way.at + way.inward * 1.5
		if absf(here.x - door.at.x) < 0.8 and absf(here.z) < 5.5:
			goal = door.at + door.inward * 3.0
		# 后面的人慢半步跟随，不叠在一起。
		var lead := s.battle.fighters[0]
		if f != lead and here.distance_to(lead.global_position) < 1.1 and here.distance_to(goal) > lead.global_position.distance_to(goal) - 1.0:
			return
		frame.move = (goal - here).normalized()
		return


func _fight(s: Session, f: Fighter, frame: InputFrame, t: int) -> void:
	var best: Foe
	for foe in s.battle.foes:
		if foe.def.practice:
			continue
		if best == null or foe.global_position.distance_to(f.global_position) < best.global_position.distance_to(f.global_position):
			best = foe
	if best == null:
		return
	var away := best.global_position - f.global_position
	var distance := away.length()
	var ranged := f.weapon.def.attack_source == "ranged"
	frame.aim = away.normalized()
	var want := 5.0 if ranged else 1.5
	var step := frame.aim * signf(distance - want)
	if absf(distance - want) <= 0.4:
		step = frame.aim.cross(Vector3.UP) * (1.0 if ((t + f.slot * 60) / 120) % 2 == 0 else -1.0)
	if not s.battle.open_path(f.global_position, step, 1.0):
		step = step.rotated(Vector3.UP, 1.2)
	frame.move = step
	var near := distance < (8.0 if ranged else 2.4)
	# 每隔几秒来一次满蓄力，其余时间打连招。
	var beat := (t + f.slot * 97) % 260
	if beat == 0 and near:
		_hold = 52
	if _hold > 0:
		_hold -= 1
		frame.attack = _hold == 51
		frame.attack_held = _hold > 0
	else:
		frame.attack = near and t % 14 == 0
	frame.skill = near and beat == 130
	if best.state == Foe.State.ATTACK and best.def.role == "brawler" and distance < 2.6 and best.run.clock > 22:
		frame.move = -frame.aim
		frame.dodge = t % 6 == 0
