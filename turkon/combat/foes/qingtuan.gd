extends "boss.gd"
## 青团的三招，外形各不相同：一团、一线、一条。招式的身体动作决定走哪一套：
## slam 跳跃碾压——lift 大于零的一段是一跳，它前面那段压扁蓄力；
## thrust 拉丝弹射——lob 段瞄准，draw 段丝已经粘住、越绷越紧，thrust 段沿着丝弹过去；
## spin 搓条横扫——搓成长条以后越转越快，同时慢一拍地追着人走，参数在打击的 whirl 里。
## 时刻全在招式数据里，这里只管每一步站在哪、朝哪、身子盖住哪一段。

## 贴墙留的缝。
const GAP := 0.06
## 直着跳不到时，依次试这些偏角，取离目标最近的落点。
const DETOURS: Array[float] = [0.35, -0.35, 0.7, -0.7, 1.1, -1.1]
## 空中位移在这一跳的前几成走完，剩下的时间悬在落点上方往下砸。
const GLIDE := 0.8
## 丝粘在玩家身后多远、往一边偏多少。偏一点，三次才不会在同一条线上来回；线仍然压着玩家。
## 同一招里一直往自己的同一侧偏，折出来的角才够大；下一回换另一侧。
const BEHIND := 2.5
const FOLD := 0.31
## 像弹弓一样，松手那一下最快。
const SNAP := 1.35
## 弹射预判到哪一刻：丝绷完，再加上弹过去的一半时间。
const HALFWAY := 0.5
## 长条被墙挡短以后，每步最多长回这么多。
const REGROW := 0.3

## 这一跳砸在哪里，或丝粘在哪里。蓄力时每步更新，离地或甩出去以后不变。
var landing := Vector3.ZERO
var takeoff := Vector3.ZERO
## 搓成长条时，右手和左手两头各能伸多长。平时等于招式的 reach，碰到墙就短。
var arms := Vector2.ZERO
## 现在每秒转多少度，正在往哪边冲、多快。
var spin := 0.0
var rush := Vector3.ZERO

var _segment := -1
var _fold := 1.0
## 要追的人最近每一步站在哪里，最早的在前。
var _trail: Array[Vector3] = []


# --- 给画面和战斗世界问的 -----------------------------------------------

## 正在空中。
func airborne() -> bool:
	return state == State.ATTACK and run != null and _lift(run.segment_index()) > 0.0


## 正在压扁或在空中，也就是地上该画落点。
func hopping() -> bool:
	return airborne() or (state == State.ATTACK and _crouching())


## 拉丝弹射里正走到哪一段，不在这一招时是空的。
func slinging() -> String:
	return run.segment().gesture if state == State.ATTACK and run.clock > 0 and run.def.gesture == "thrust" else ""


## 这次弹射盖住的一段：从哪里弹到哪里，和它的粗细。画面照着这个画丝和地上那条。
func lane() -> PackedVector3Array:
	return PackedVector3Array([global_position if slinging() == "lob" else takeoff, landing])


## 起点和终点各有多宽，中间按走过的路程渐变。
func lane_widths() -> Vector2:
	for strike in run.def.strikes:
		if run.clock <= strike.close_tick:
			return Vector2(strike.width_at(0.0), strike.width_at(1.0))
	return Vector2.ZERO


## 正搓成长条。
func rolling() -> bool:
	return state == State.ATTACK and run.def.gesture == "spin"


## 长条两头圆心的位置。粗细是打击的 width，所以最远碰到 arms 那么远。
func bar() -> PackedVector3Array:
	var half := run.def.strikes[0].width * 0.5
	var right := Vector3.UP.cross(facing)
	return PackedVector3Array([global_position + right * maxf(arms.x - half, 0.0), global_position - right * maxf(arms.y - half, 0.0)])


## 转得有多快，0 到 1。
func heat() -> float:
	if not rolling():
		return 0.0
	var whirl := run.def.strikes[0].whirl
	return clampf(inverse_lerp(whirl.spin_from, whirl.spin_to, spin), 0.0, 1.0)


## 从人身上越过去、弹过去、转着碾过去的时候不把人推开。
func contact_active() -> bool:
	return airborne() or slinging() == "thrust" or (rolling() and run.clock >= run.def.first_open() and run.clock <= run.def.last_close())


# --- 出招 ---------------------------------------------------------------

func step() -> void:
	var before := global_position
	super()
	if state != State.ATTACK:
		return
	for i in run.def.strikes.size():
		var strike := run.def.strikes[i]
		if strike.shape == StrikeDef.Shape.SWEEP and run.clock >= strike.open_tick and run.clock <= strike.close_tick:
			if rolling():
				var ends := bar()
				battle.sweep(run, i, ends[0], ends[1], Vector2.ONE * strike.width)
			else:
				var long := maxf(takeoff.distance_to(landing), 0.0001)
				battle.sweep(run, i, before, global_position, Vector2(strike.width_at(takeoff.distance_to(before) / long), strike.width_at(takeoff.distance_to(global_position) / long)))


func _begin(action: AttackRun.ActionDef) -> void:
	super(action)
	_segment = -1
	_fold = -_fold
	arms = Vector2.ZERO
	spin = 0.0
	rush = Vector3.ZERO
	_trail.clear()


func _attack() -> Vector3:
	run.advance(battle)
	var fresh := run.segment_index() != _segment
	_segment = run.segment_index()
	var motion := Vector3.ZERO
	match run.def.gesture:
		"thrust":
			motion = _sling(fresh)
		"spin":
			motion = _roll()
		_:
			motion = _hop(fresh)
	if run.finished():
		recover()
	return motion


# --- 跳跃碾压 -----------------------------------------------------------

func _hop(fresh: bool) -> Vector3:
	var motion := Vector3.ZERO
	if airborne():
		if fresh:
			takeoff = global_position
		var t := float(run.segment_clock()) / run.segment_ticks()
		motion = takeoff.lerp(landing, smoothstep(0.0, GLIDE, t)) - global_position
	elif _crouching():
		if fresh:
			landing = global_position
			chase_next()
		track(9.0)
		if target != null:
			landing = spot_for(ahead_of(target, run.def.lead * _ticks_of(run.segment_index() + 1)))
	for strike in run.def.strikes:
		if strike.shape == StrikeDef.Shape.RING and run.clock == strike.open_tick:
			battle.note(&"slam", {"foe": self, "at": global_position, "strike": strike})
	return motion


## 这一段压扁着，下一段就要起跳。
func _crouching() -> bool:
	return run != null and run.clock > 0 and _lift(run.segment_index()) <= 0.0 and _lift(run.segment_index() + 1) > 0.0


## 第 index 段一共几步。
func _ticks_of(index: int) -> int:
	var parts := run.def.segments
	return (parts[index + 1].from_tick if index + 1 < parts.size() else run.def.total_ticks + 1) - parts[index].from_tick


func _lift(index: int) -> float:
	return run.def.segments[index].lift if index >= 0 and index < run.def.segments.size() else 0.0


## 朝 goal 跳能落到哪里：不超过 aim_reach，整条路上身子都不碰墙和摆设，所以落点一定站得下。
func spot_for(goal: Vector3) -> Vector3:
	var from := global_position
	var way := Vector3(goal.x - from.x, 0.0, goal.z - from.z)
	var length := minf(way.length(), run.def.aim_reach)
	if length < 0.05:
		return from
	way = way.normalized()
	var best := _sweep(from, way * length)
	if best.distance_to(from) >= length - 0.01:
		return best
	for turn in DETOURS:
		var spot := _sweep(from, way.rotated(Vector3.UP, turn) * length)
		if spot.distance_to(goal) < best.distance_to(goal) - 0.05:
			best = spot
	return best


func _sweep(from: Vector3, motion: Vector3) -> Vector3:
	var hit := KinematicCollision3D.new()
	if not test_move(Transform3D(Basis.IDENTITY, from), motion, hit):
		return from + motion
	var free := maxf(Vector3(hit.get_travel().x, 0.0, hit.get_travel().z).length() - GAP, 0.0)
	return from + motion.normalized() * free


# --- 拉丝弹射 -----------------------------------------------------------

func _sling(fresh: bool) -> Vector3:
	match run.segment().gesture:
		"lob":
			if fresh:
				landing = global_position
				chase_next()
			track(14.0)
			if target != null:
				var now := run.segment_index()
				landing = anchor_for(ahead_of(target, run.def.lead * (_ticks_of(now + 1) + HALFWAY * _ticks_of(now + 2))))
		"draw":
			if fresh:
				takeoff = global_position
			_face_landing()
		"thrust":
			_face_landing()
			var t := float(run.segment_clock()) / run.segment_ticks()
			return takeoff.lerp(landing, 1.0 - pow(1.0 - t, SNAP)) - global_position
		"slam":
			if fresh:
				battle.note(&"splat", {"foe": self, "at": global_position})
	return Vector3.ZERO


func _face_landing() -> void:
	var way := landing - global_position
	if way.length() > 0.05:
		_face(way.normalized(), 14.0)


## 丝粘在哪里：越过 goal 再往后一点。身子要能一路弹到那里，中途有东西挡着就粘在挡住的地方前面。
func anchor_for(goal: Vector3) -> Vector3:
	var from := global_position
	var way := Vector3(goal.x - from.x, 0.0, goal.z - from.z)
	way = way.normalized() if way.length() > 0.05 else facing
	var line := Vector3(goal.x - from.x, 0.0, goal.z - from.z) + way.rotated(Vector3.UP, FOLD * _fold) * BEHIND
	return _sweep(from, line.limit_length(run.def.aim_reach))


# --- 搓条横扫 -----------------------------------------------------------

## 先横过来对着人搓，搓到六成就朝他滚过去。窗口打开后越转越快，追着他走；快收尾时一起刹住。
func _roll() -> Vector3:
	var strike := run.def.strikes[0]
	var whirl := strike.whirl
	var clock := run.clock
	if target == null or not target.alive() or clock == 1:
		chase_next()
		_trail.clear()
	if target != null:
		_trail.append(target.global_position)
		if _trail.size() > whirl.lag_ticks + 1:
			_trail.pop_front()
	var left := clampf(float(strike.close_tick - clock) / whirl.brake_ticks, 0.0, 1.0)
	var off := strike.open_tick * 0.6
	if clock < off:
		track(9.0)
	elif clock <= strike.close_tick:
		_chase(whirl, smoothstep(0.0, 1.0, (clock - off) / whirl.chase_ramp_ticks) * left)
	if clock >= strike.open_tick and clock <= strike.close_tick:
		var going := clock - strike.open_tick + 1
		spin = lerpf(whirl.spin_from, whirl.spin_to, pow(clampf(float(going) / whirl.ramp_ticks, 0.0, 1.0), 1.5)) * smoothstep(0.0, 1.0, left)
		facing = facing.rotated(Vector3.UP, deg_to_rad(spin) * strike.side * DT).normalized()
	elif clock > strike.close_tick:
		spin = 0.0
		rush = Vector3.ZERO
	var right := Vector3.UP.cross(facing)
	arms = Vector2(_arm(arms.x, right, strike.reach), _arm(arms.y, -right, strike.reach))
	return rush * DT


## 往他刚才站的地方滚。速度只能一点点改，所以他急转弯时会冲过头。
func _chase(whirl: AttackRun.StrikeDef.WhirlDef, power: float) -> void:
	# 上一步被墙挡住的话，冲劲也跟着没了。
	if last_motion.length() < rush.length() * DT * 0.9:
		rush = last_motion / DT
	var way := rush.normalized()
	if not _trail.is_empty():
		var toward := _trail[0] - global_position
		toward.y = 0.0
		if toward.length() > 0.3:
			way = toward.normalized()
	rush = rush.move_toward(way * whirl.chase_speed * power, whirl.chase_grip * DT)


## 软的，伸到墙就短一截，不会穿过去。
func _arm(now: float, way: Vector3, reach: float) -> float:
	return minf(battle.reach_to_wall(global_position, way, reach), reach if now == 0.0 else now + REGROW)
