extends "../whitebox_room/pilot.gd"
## 样板房的自动玩家：穿过连廊，靠右站上扶梯，下到战斗房打完，再坐扶梯回楼上。
## 只产生输入，不直接改状态。

const Riser = preload("rules/riser.gd")
const Plan = preload("res://floors/floor_plan.gd")
const PartyFrame = preload("res://combat/party_frame.gd")

## 坐扶梯时站着不动；关掉就边坐边走。
var stand := true
## 打完以后回楼上。
var go_back := true
var lead: RefCounted

## 上次从哪一侧绕开摆设，接着往同一侧绕，免得左右来回。
var _bend := 1.0


func _walk(s: Session, f: Fighter, frame: InputFrame) -> void:
	var riser: Riser = s.world.ground.risers[0]
	var here := Vector2(f.global_position.x, f.global_position.z)
	var p := riser.local(here)
	var done: bool = s.rooms.all(func(room: BattleRoom) -> bool: return room.phase != BattleRoom.Phase.IDLE)
	var down := not done
	if done and not go_back:
		return
	var side := 1.0 if down else -1.0
	var lane := riser.lane()
	# 几个人一前一后，左右稍稍错开。
	var across := side * (lerpf(lane.x, lane.y, 0.5) + (0.22 if f.slot % 2 == 0 else -0.22))
	var gone := p.x if down else riser.length - p.x
	var goal: Vector2
	if riser.riding(here) and signf(p.y) == side:
		if stand and gone > 0.35:
			return
		goal = riser.place(riser.length + 1.0 if down else -1.0, across)
	elif done and here.x > riser.link.points[1].x - 1.0 and absf(here.y) > 0.9:
		# 先走到门的正前方，再出门。
		goal = Vector2(riser.link.points[1].x + 1.6, 0.0)
	elif gone < -1.2:
		goal = riser.place(-0.9 if down else riser.length + 0.9, across)
	elif gone < 0.5:
		goal = riser.place(1.2 if down else riser.length - 1.2, across)
	elif down:
		goal = riser.place(riser.length + 7.0 + f.slot * 0.4, 0.8 * (f.slot - 1.5) * 0.6)
	else:
		goal = riser.place(-7.0, across)
	if here.distance_to(goal) < 0.25:
		return
	var step := here.direction_to(goal)
	# 后面的人等前面的人先上，不在梯口叠成一团。
	for mate in s.battle.fighters:
		if mate.slot < f.slot and mate.alive():
			var gap := Vector2(mate.global_position.x, mate.global_position.z) - here
			if gap.length() < 0.95 and gap.dot(step) > 0.0:
				return
	frame.move = Vector3(step.x, 0, step.y)
	if done and here.x > riser.link.points[1].x + 0.5:
		frame.move = _around(s, f, frame.move)
	frame.aim = frame.move


## 前面有摆设就绕开：从正前方起向两边一点点偏，取第一个走得通、又不会被同屏限制拉住的方向。
func _around(s: Session, f: Fighter, step: Vector3) -> Vector3:
	var at := f.global_position
	var mates: Array[Vector3] = []
	for mate in s.battle.fighters:
		if mate != f:
			mates.append(mate.global_position)
	for turn: float in [0.0, 0.4, 0.8, 1.2, 1.6, 2.0]:
		for bend: float in [_bend, -_bend]:
			var way := step.rotated(Vector3.UP, turn * bend)
			var beside := way.cross(Vector3.UP) * 0.38
			if s.battle.open_path(at + beside, way, 0.9) and s.battle.open_path(at - beside, way, 0.9) and PartyFrame.leash(at, way * 0.1, mates).length() > 0.05:
				if turn > 0.0:
					_bend = bend
				return way
	return step
