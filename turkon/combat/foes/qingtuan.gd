extends "leaper.gd"
## 青团的三招，外形各不相同：一团、一线、一条。招式的身体动作决定走哪一套：
## slam 跳跃碾压——见 leaper.gd；
## thrust 拉丝弹射——lob 段瞄准，draw 段丝已经粘住、越绷越紧，thrust 段沿着丝弹过去；
## spin 搓条横扫——搓成长条以后越转越快，同时慢一拍地追着人走，参数在打击的 whirl 里；
##   开转那一步往他要逃的那边丢一块粘脚的地毯，参数在 whirl 的 goo 里，铺在哪里见 goo_layer.gd。
## 时刻全在招式数据里，这里只管每一步站在哪、朝哪、身子盖住哪一段。

const Goo = preload("../goo.gd")
const GooLayer = preload("goo_layer.gd")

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

## 搓成长条时，右手和左手两头各能伸多长。平时等于招式的 reach，碰到墙就短。
var arms := Vector2.ZERO
## 现在每秒转多少度，正在往哪边冲、多快。
var spin := 0.0
var rush := Vector3.ZERO

var _fold := 1.0
## 要追的人最近每一步站在哪里，最早的在前。
var _trail: Array[Vector3] = []
## 这次横扫丢出去的地毯。
var _goo: Goo


# --- 给画面和战斗世界问的 -----------------------------------------------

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
	# 转完了，或半路被打断，地毯都跟着化掉。
	if _goo != null and not (rolling() and run.clock <= run.def.last_close()):
		_goo.melt()
		_goo = null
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
	_fold = -_fold
	arms = Vector2.ZERO
	spin = 0.0
	rush = Vector3.ZERO
	_trail.clear()


func _attack() -> Vector3:
	run.advance(battle)
	var fresh := _fresh()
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
	if clock == strike.open_tick and whirl.goo != null and target != null:
		_goo = _lay(whirl.goo)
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


## 往追的那个人正要逃的方向丢一块地毯。他站着不动，或正朝这边来，就按离开首领的方向算。
func _lay(kind: Goo.GooDef) -> Goo:
	var prey := target.global_position
	var pace := pace_of(target)
	var away := Vector3(prey.x - global_position.x, 0.0, prey.z - global_position.z)
	away = away.normalized() if away.length() > 0.05 else -facing
	var way := pace.normalized() if pace.length() > 0.5 else away
	if way.dot(away) < -0.2:
		way = away
	var goo := GooLayer.plan(battle, global_position, prey, way, ahead_of(target, kind.flight_ticks), _fold, kind)
	if goo != null:
		goo.owner = self
		battle.goos.append(goo)
		battle.note(&"goo", {"goo": goo})
	return goo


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
