extends "../foe.gd"
## 小青团：在玩家够不着的地方绕着他转，从那里扑过来碾一下。keep_range 就是绕着转的里圈和外圈。
## 主人撒带缺口的扇形时，它晚半拍跟着朝人撒一小把，见定义里的 echo；主人那一招断了，它也停手。
## 它撒的那一把先在地上画出来，画出来以后不再转向。

## 被逼近时往后退，比平时慢一些，追得上。
const BACK := 0.7
## 绕着转时的快慢。
const AROUND := 0.65
## 旁边多近有另一只，就换个方向绕开，弧度。多久看一次。
const CROWDED := 1.2
const LOOK := 24
## 主人撒的时候它正好在挨打，晚这么多步以内还能补上，再晚就跳过这一把。
const LATE := 8

## 正跟着主人的哪一次出手、主人走到第几步、跟完了第几把、下一把该在第几步撒。
var _leading: AttackRun
var _beat := 0
var _done := -1
var _due := -1
var _look := 0


func step() -> void:
	if alive() and frozen == 0 and hold == 0:
		_follow()
	super()


# --- 跟着主人撒 ---------------------------------------------------------

## 主人正在撒的那一招。没有就是空的。
func _leader() -> AttackRun:
	if def.echo == null or not is_instance_valid(keeper) or keeper.run == null:
		return null
	return keeper.run if keeper.run.def.strikes[0].shape == StrikeDef.Shape.FAN else null


func _follow() -> void:
	var lead := _leader()
	if lead != null:
		if lead != _leading:
			_leading = lead
			_done = -1
			_due = -1
		_beat = lead.clock
	elif _leading == null:
		return
	elif _leading.finished():
		# 主人已经撒完收势了，最后一把还可以跟完。
		_beat += 1
	else:
		# 主人被打断了，还没撒出去的就不撒了。
		_leading = null
		if echoing() and run.clock < run.def.first_open():
			run = null
			_enter(State.ROAM)
		return
	var ahead := def.echo.first_open()
	while _done + 1 < _leading.def.strikes.size():
		var open: int = _leading.def.strikes[_done + 1].open_tick
		if _due < 0:
			if _beat <= open + def.echo_ticks - ahead:
				return
			_due = open + _behind()
		var since := _beat - (_due - ahead)
		if since < 1 or (since <= LATE and not _free()):
			return
		_done += 1
		_due = -1
		if since <= LATE:
			if state == State.ATTACK:
				_rest_up()
			_begin(def.echo)
			return


## 扑完站起来的那一段可以直接接着撒，别的时候等手上的做完。
func _free() -> bool:
	return state == State.ROAM or (state == State.ATTACK and not echoing() and run.clock > run.def.last_close())


## 比主人晚几步撒。平时就是 echo_ticks；要是这样大小两把会差不多同时打到人，就再等一等，等大的过去。
func _behind() -> int:
	var prey: Node3D = battle.nearest_fighter(global_position)
	if prey == null:
		return def.echo_ticks
	var big := _flight(_leading.def.strikes[0], keeper.global_position.distance_to(prey.global_position))
	var small := _flight(def.echo.strikes[0], global_position.distance_to(prey.global_position))
	if absf(def.echo_ticks + small - big) >= keeper.def.apart_ticks:
		return def.echo_ticks
	return ceili(big - small) + keeper.def.apart_ticks


## 一把芝麻飞到 far 米外要几步。
static func _flight(strike: StrikeDef, far: float) -> float:
	return maxf(far - strike.reach, 0.0) / strike.shot.speed * 60.0


## 正在跟着撒。
func echoing() -> bool:
	return state == State.ATTACK and run != null and run.def == def.echo


## 地上该不该画它要撒的那一把。
func pouring() -> int:
	if not echoing():
		return -1
	var left := run.def.first_open() - run.clock
	return 0 if left > 0 and left <= run.def.strikes[0].fan.warn_ticks else -1


## 小的这一把没有缺口。
func gap_of(_wave: int) -> int:
	return -1


## 主人这一招里还有没跟完的，就先不扑。
func _waiting() -> bool:
	return _leading != null and _done + 1 < _leading.def.strikes.size()


# --- 绕着人转 -----------------------------------------------------------

func _roam() -> Vector3:
	_retarget -= 1
	if _retarget <= 0 or target == null or not target.alive():
		target = battle.nearest_fighter(global_position)
		_retarget = 30
	if target == null:
		return Vector3.ZERO
	var waiting := _waiting()
	rest -= 0 if waiting else 1
	var away := target.global_position - global_position
	away.y = 0.0
	var distance := away.length()
	var toward := away / maxf(distance, 0.001)
	_face(toward, 9.0)
	if rest <= 0 and distance <= def.attack_range and not waiting and battle.may_attack(self):
		_begin(def.attacks[0])
		return Vector3.ZERO
	_look -= 1
	if _look <= 0:
		_look = LOOK
		_spread(-toward)
	var around := toward.cross(Vector3.UP) * _side
	if not battle.open_path(global_position, around, def.radius + FEELER):
		_side = -_side
		around = -around
	# 离得正好就只绕圈，越靠近里圈外圈，越多地往外退、往里走，中间没有突然的变化。
	var middle := (def.keep_range.x + def.keep_range.y) * 0.5
	var off := clampf((distance - middle) / maxf((def.keep_range.y - def.keep_range.x) * 0.5, 0.01), -1.0, 1.0)
	var want := around * AROUND * (1.0 - 0.8 * absf(off)) + toward * off * (1.0 if off > 0.0 else BACK)
	return _steer(want) * def.speed * DT


## 绕着人看，离得最近的同伴在哪一侧，就往另一侧绕，几只自然散在四面。
func _spread(from_target: Vector3) -> void:
	var nearest := CROWDED
	for other in battle.foes:
		if other == self or other.def != def or other.target != target:
			continue
		var at: Vector3 = other.global_position - target.global_position
		at.y = 0.0
		var angle := from_target.signed_angle_to(at, Vector3.UP)
		if absf(angle) < nearest:
			nearest = absf(angle)
			_side = -1.0 if angle > 0.0 else 1.0


# --- 出手 ---------------------------------------------------------------

func _begin(action: AttackRun.ActionDef) -> void:
	run = AttackRun.new(action, self)
	run.kind = &"foe"
	run.source = &"melee" if action != def.echo else &"ranged"
	_enter(State.ATTACK)


func _attack() -> Vector3:
	var small := echoing()
	# 起跳以前、画出范围以前可以转，之后方向不变。
	if run.clock < run.def.commit_tick:
		track(12.0 if small else 8.0)
	run.advance(battle)
	var strike := run.def.strikes[0]
	if small and run.clock == strike.open_tick:
		battle.fire_along(run, strike, strike.fan.ways(facing, gap_of(0)))
	var motion := run.motion()
	if run.finished():
		if small:
			# 跟着撒不算歇过，原来还差多久照旧。
			run = null
			_enter(State.ROAM)
		else:
			recover()
	return motion
