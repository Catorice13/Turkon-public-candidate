extends "../foe.gd"
## 烫嘴糖三角：左右两个角鼓起气，各喷一串糖团，走一对括号似的弧线，在锁定的地方撞到一起。
## 糖团是普通的敌弹，只是每一步由它照着定好的路线送，人可以照常闪、切、拍回去。

const Footing = preload("footing.gd")
const Shot = preload("../shot.gd")
const ShotDef = preload("../data/shot_def.gd")
## 检查路线时切成几段。
const PROBES := 14


## 一侧的一串：路线、这一串里已经打中过的人、还在飞的糖团。
class Arm:
	extends RefCounted
	var way: PackedVector3Array
	var struck: Array[Node3D] = []
	var shots: Array[Shot] = []


## 锁定的合拢处。出手前 lock_ticks 步起不再动。
var meet := Vector3.INF
## 左右两条弧线现在各鼓多少，画面照着画括号。
var bulges := Vector2.ZERO
var fired := 0

var _volleys: Array[Array] = []


func charging() -> bool:
	return state == State.ATTACK and run != null and run.clock < run.def.first_open()


func locked() -> bool:
	return state == State.ATTACK and run != null and run.clock >= run.def.first_open() - def.lock_ticks


## 喷完以后瘪着。返回瘪了几成，越往后越鼓回来。
func deflated() -> float:
	if state != State.ATTACK or run == null or run.clock <= run.def.last_close():
		return 0.0
	return 1.0 - clampf(float(run.clock - run.def.last_close()) / (run.def.total_ticks - run.def.last_close()), 0.0, 1.0)


func step() -> void:
	_guide()
	super()


## 自己慢下来时，飞出去的糖浆照常走。
func idle() -> void:
	_guide()
	super()


func choose_attack(distance: float) -> AttackRun.ActionDef:
	meet = Vector3.INF
	fired = 0
	return super(distance)


func _attack() -> Vector3:
	var open := run.def.first_open()
	if run.clock < open - def.lock_ticks:
		_take_aim()
	var motion := super()
	if run == null:
		return motion
	var s := run.def.strikes[0]
	if run.clock >= open and run.clock <= s.close_tick and (run.clock - open) % s.every_ticks == 0 and fired < def.pairs:
		_squirt(s)
	return motion


# --- 路线 ---------------------------------------------------------------

func _take_aim() -> void:
	if target == null or not target.alive():
		target = battle.nearest_fighter(global_position)
	if target == null:
		if not meet.is_finite():
			meet = global_position + facing * 4.0
	else:
		meet = target.global_position
		meet.y = 0.0
	# 靠近栏杆时要探几次路，隔一步算一次就够。
	if run.clock % 2 == 0 or run.clock >= run.def.first_open() - def.lock_ticks - 1:
		bulges = Vector2(_room_for(-1.0), _room_for(1.0))


## 朝着合拢处的方向，以及它的右手边。
func _axes() -> Array[Vector3]:
	var way := meet - global_position
	way.y = 0.0
	way = way.normalized() if way.length() > 0.05 else facing
	return [way, way.cross(Vector3.UP)]


func corner_at(side: float) -> Vector3:
	var axes := _axes()
	return global_position + axes[0] * def.corner.y + axes[1] * side * def.corner.x


## 括号上走到几成的地方。两头收在身子的角和合拢处，中间往外鼓 out 米。
func along(side: float, out: float, t: float) -> Vector3:
	var axes := _axes()
	var from := corner_at(side)
	var far := from.distance_to(meet)
	var wide := axes[1] * side * out * 4.0 / 3.0
	return from.bezier_interpolate(from + axes[0] * far * 0.16 + wide, meet - axes[0] * far * 0.06 + wide, meet, t)


## 这一侧最多能鼓多少。栏杆近就鼓得少一点，糖团始终在栏杆里面。
func _room_for(side: float) -> float:
	var out := clampf(global_position.distance_to(meet) * def.bulge_share, def.bulge.x, def.bulge.y)
	while out > def.bulge_least and not _fits(side, out):
		out -= 0.25
	return maxf(out, def.bulge_least)


func _fits(side: float, out: float) -> bool:
	var was := global_position
	for i in range(1, PROBES):
		var t := float(i) / PROBES
		# 两头贴着人，只有鼓出来的那段要多留一点宽度。
		var at := along(side, out + def.rail_gap * 1.35, t)
		if not Footing.fence(battle, was, at).is_empty():
			return false
		was = at
	return true


## 从角到合拢处，按步排好的位置，快慢均匀。
func _route(side: float, out: float) -> PackedVector3Array:
	var fine := PackedVector3Array()
	var run_up := PackedFloat32Array([0.0])
	for i in 49:
		fine.append(along(side, out, i / 48.0))
		if i > 0:
			run_up.append(run_up[i - 1] + fine[i - 1].distance_to(fine[i]))
	var ticks := clampi(roundi(run_up[48] / def.flow / DT), def.flight_ticks.x, def.flight_ticks.y)
	var way := PackedVector3Array()
	var k := 0
	for i in ticks + 1:
		var gone := run_up[48] * i / ticks
		while k < 47 and run_up[k + 1] < gone:
			k += 1
		way.append(fine[k].lerp(fine[k + 1], clampf((gone - run_up[k]) / maxf(run_up[k + 1] - run_up[k], 0.0001), 0.0, 1.0)))
	return way


# --- 糖团 ---------------------------------------------------------------

func _squirt(s: AttackRun.StrikeDef) -> void:
	if fired == 0:
		# 一边长一边短时，按慢的那边算，两串才会同时到。
		var left := _route(-1.0, bulges.x)
		var right := _route(1.0, bulges.y)
		var ticks := maxi(left.size(), right.size())
		_volleys.append([_arm(_stretch(left, ticks)), _arm(_stretch(right, ticks))])
	for side: Arm in _volleys[-1]:
		var shot: Shot = battle._launch(s.shot, team, side.way[0], side.way[0].direction_to(side.way[1]), self)
		shot.flight = (_spot(side, shot, 1) - side.way[0]) / DT
		shot.struck = side.struck
		battle._sign(shot, run)
		side.shots.append(shot)
	fired += 1
	battle.note(&"fire", {"owner": self, "at": global_position, "facing": facing, "shot": s.shot})


func _arm(way: PackedVector3Array) -> Arm:
	var side := Arm.new()
	side.way = way
	return side


func _stretch(way: PackedVector3Array, count: int) -> PackedVector3Array:
	if way.size() == count:
		return way
	var out := PackedVector3Array()
	for i in count:
		var at := float(i) / (count - 1) * (way.size() - 1)
		var k := mini(int(at), way.size() - 2)
		out.append(way[k].lerp(way[k + 1], at - k))
	return out


## 每一步把还在飞的糖团送到路线上的下一个位置。到头就撞开；沾到人也算到头。
func _guide() -> void:
	for volley: Array in _volleys:
		var met: Array[Shot] = []
		for side: Arm in volley:
			for shot in side.shots:
				# 被切掉的、拍回去的不再归它管。
				if shot.over or shot.team != team:
					continue
				var k: int = shot.def.life_ticks - shot.life
				if shot.passed > 0:
					battle._finish(shot, side.struck[-1])
				elif _stuck(side, shot):
					battle._finish(shot, null)
				elif k >= side.way.size() - 1:
					met.append(shot)
				else:
					shot.flight = (_spot(side, shot, k + 1) - shot.at) / DT
			side.shots = side.shots.filter(func(shot: Shot) -> bool: return not shot.over and shot.team == team)
		if not met.is_empty():
			battle.note(&"sugar_meet", {"foe": self, "at": met[0].at, "both": met.size() > 1})
			for shot in met:
				battle._finish(shot, null)
	_volleys = _volleys.filter(func(volley: Array) -> bool:
		return volley.any(func(side: Arm) -> bool: return not side.shots.is_empty()) or volley == _volleys[-1] and fired < def.pairs and state == State.ATTACK)


## 这颗糖团第 k 步该在路线的哪里。自己反胃时，每颗各按偏开的角度把整条路转过去。
static func _spot(side: Arm, shot: Shot, k: int) -> Vector3:
	if shot.veer == 0.0:
		return side.way[k]
	return side.way[0] + (side.way[k] - side.way[0]).rotated(Vector3.UP, shot.veer)


## 同一侧前面的糖团打中过他，后面的碰到他只溅开，不再算一次。
func _stuck(side: Arm, shot: Shot) -> bool:
	for person in side.struck:
		if is_instance_valid(person) and person.alive() and shot.at.distance_to(person.global_position) <= shot.def.radius + person.radius():
			return true
	return false


## 倒下的时候，还在路上的糖团跟着散掉。
func on_down() -> void:
	for volley: Array in _volleys:
		for side: Arm in volley:
			for shot in side.shots:
				if not shot.over and shot.team == team:
					battle._finish(shot, null)
	_volleys.clear()
