extends "muye.gd"
## 木叶的跑、冲刺和衔接。攻击、蓄力、倒地和站姿仍由 muye.gd 算，从出手到收手原样照用。
## 这里管三件事：
##   脚      跑步按走过的路推进，触地的脚锁在地上；冲刺只有一次蹬地；站着和出手时沿用旧的迈步规则
##   身体    每一刻从“旧姿势、跑、冲刺”里选一个来源
##   衔接    来源一换，就用 carry.gd 把势头接过去。不看是哪一招，新招不用登记
## 只读战斗状态，不改移动和判定。

const RunCycle = preload("run_cycle.gd")
const Carry = preload("carry.gd")
const CYCLE: RunCycle = preload("run_cycle.res")

## OLD 是攻击和倒地，CHARGE 是蓄力，STAND 是站着，这三样都来自旧程序。
enum From { OLD, CHARGE, STAND, RUN, DASH }
enum Tread { STEP, RUN, DASH }

## 小跑和大步跑对应的速度（米/秒）。
const JOG := 2.6
const RUN := 4.2
## 踝到前掌的距离，抬脚跟时以前掌为轴。
const BALL := 0.125
const HEEL := 0.04
## 触地时脚落在髋前面的比例。
const LAND_AHEAD := 0.42

## 身体的一份样子：位置相对脚下，方向相对 yaw。
class Body:
	extends RefCounted
	var yaw := 0.0
	## 髋、左腕、右腕、左肘朝向、右肘朝向。
	var spots: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	## 髋、胸、头。
	var turns: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY, Quaternion.IDENTITY]

	func copy() -> Body:
		var other := Body.new()
		other.yaw = yaw
		other.spots = spots.duplicate()
		other.turns = turns.duplicate()
		return other

class Sole:
	extends RefCounted
	## 踝关节现在在哪（世界坐标）、脚尖下压多少、脚朝哪。
	var ankle := Vector3.ZERO
	var pitch := 0.0
	var yaw := 0.0
	var planted := true
	## 触地时锁住的地点（站平时踝正下方的地面）。
	var lock := Vector3.ZERO
	## 已经和旧程序的那只脚重合，跟着它走。
	var follow := true
	## 自己迈步用。
	var t := 1.0
	var from := Vector3.ZERO
	var span := 0.16
	var before := Vector3.ZERO
	var gap := Carry.new()
	var tip := Carry.new()

var _cycle := 0.0
## 自己走的速度，不含攻击前冲和被击退。
var _go := Vector3.ZERO
var _push := Vector3.ZERO
var _way := Vector3.FORWARD
var _swivel := 0.0
var _backward := false
var _reverse := 0.0
var _pivot := false
## 上身的跑动幅度跟着它走，比真实速度落得慢，掉头时手臂不会收一下又甩开。
var _drive := 0.0
var _stuck := 0.0
var _tread := Tread.STEP
var _dash_age := 0.0
## 这是哪一次冲。影分身那种一段接一段的冲，每段都重新蹬一次地。
var _dash_id := 0
var _again := false
var _dash_front := 0
var _skid := 0.0
var _skid_age := 9.0
var _skid_way := Vector3.FORWARD
var _skid_lead := 0
var _soles: Array[Sole] = [Sole.new(), Sole.new()]
var _sources := [From.STAND, From.STAND, From.STAND]
var _out: Body
var _out_before: Body
var _old_before: Body
var _spot_carry: Array[Carry] = [Carry.new(), Carry.new(), Carry.new(), Carry.new(), Carry.new()]
var _turn_carry: Array[Carry] = [Carry.new(), Carry.new(), Carry.new()]
var _yaw_carry := Carry.new()
var _was := Vector3.ZERO
var _state := Fighter.State.FREE
## 上一帧算完时旧程序的两只脚在哪，用来发现有人搬过它们。
var _left: Array[Vector3] = []
var _ready_moves := false


func snap() -> void:
	super()
	_ready_moves = false


func _compose(delta: float) -> void:
	_ride()
	super(delta)
	var at := fighter.global_position
	var old := _read_old(at)
	if not _ready_moves or at.distance_to(_was) > 1.5:
		_restart(at, old)
	var moved := (at - _was) * Vector3(1, 0, 1)
	_was = at
	_sense(moved, delta)
	var tread := _choose_tread()
	_again = false
	if tread == Tread.DASH:
		var id := 0 if fighter.run == null else fighter.run.id * 16 + fighter.run.segment_index() + 1
		_again = tread == _tread and id != _dash_id
		_dash_id = id
	if tread != _tread or _again:
		_change_tread(tread, at, moved, delta)
	match _tread:
		Tread.RUN:
			_run_feet(at, moved, delta)
		Tread.DASH:
			_dash_age += delta
			_dash_feet(at, moved, delta)
		_:
			_step_soles(at, delta)
	_skid_age += delta
	if fighter.state != _state:
		# 旧程序换状态时姿势会瞬间跳过去，那不是速度，不能当成势头接过来。
		_state = fighter.state
		_old_before = old
	_assemble(at, old, _choose_sources(), delta)
	_old_before = old
	_left = [_feet[0].at, _feet[1].at]


## 站在扶梯上时，房间会直接搬动旧程序的两只脚。这里照样搬新的脚，也不把被带走的路算成自己在跑。
func _ride() -> void:
	if not _ready_moves or _left.is_empty():
		return
	var push: Vector3 = _feet[0].at - _left[0]
	if push == Vector3.ZERO or not push.is_equal_approx(_feet[1].at - _left[1]):
		return
	_was += push
	for sole in _soles:
		sole.lock += push
		sole.ankle += push
		sole.before += push
		sole.from += push


func _restart(at: Vector3, old: Body) -> void:
	_ready_moves = true
	_was = at
	_go = Vector3.ZERO
	_push = Vector3.ZERO
	_way = forward
	_swivel = 0.0
	_drive = 0.0
	_tread = Tread.STEP
	_skid_age = 9.0
	_sources = [From.STAND, From.STAND, From.STAND]
	_out = old
	_out_before = old
	_old_before = old
	for carry: Carry in _spot_carry + _turn_carry + [_yaw_carry]:
		carry.start(Vector3.ZERO, Vector3.ZERO, 0.0)
	for i in 2:
		var sole := Sole.new()
		sole.lock = _home(i, at)
		sole.ankle = sole.lock + Vector3.UP * build.ankle
		sole.before = sole.ankle
		sole.yaw = _yaw_of(forward)
		_soles[i] = sole


# --- 读状态 -------------------------------------------------------------

func _sense(moved: Vector3, delta: float) -> void:
	var raw := moved / maxf(delta, 0.001)
	var own := raw
	if fighter.state == Fighter.State.ATTACK or fighter.state == Fighter.State.CHARGE:
		# 前冲是招式带的，不算自己在跑。
		own = fighter.steer.limit_length(raw.length() + 0.3)
	var before := _go
	_go = _go.lerp(own.limit_length(RUN * 1.15), 1.0 - exp(-32.0 * delta))
	_push = _push.lerp((_go - before) / maxf(delta, 0.001), 1.0 - exp(-13.0 * delta))
	var speed_now := _go.length()
	var want := _go / speed_now if speed_now > 0.35 else _way
	var turn := _way.signed_angle_to(want, Vector3.UP)
	# 掉头不绕圈：直接换方向，踩着的那只脚变成蹬地脚，见 _run_feet。
	_pivot = _tread == Tread.RUN and absf(turn) > 1.75
	_way = want if _pivot else _way.rotated(Vector3.UP, clampf(turn, -14.0 * delta, 14.0 * delta)).normalized()
	_drive = lerpf(_drive, speed_now, 1.0 - exp(-(16.0 if speed_now > _drive else 5.0) * delta))
	_stuck = _stuck + delta if speed_now < 0.2 else 0.0
	# 髋朝跑的方向；和上身相反太多时改成倒着跑，不拧断腰。
	var lead := forward.signed_angle_to(_way, Vector3.UP)
	# 只有上身被瞄准方向定住时才会倒着跑；平时急转身，人很快就转过来了。
	var held := fighter.look > 0 or fighter.state != Fighter.State.FREE
	if absf(lead) > 2.0 and held:
		_backward = true
	elif absf(lead) < 1.35 or not held:
		_backward = false
	_reverse = move_toward(_reverse, 1.0 if _backward else 0.0, delta * 6.0)
	if _backward:
		lead = wrapf(lead + PI, -PI, PI)
	_swivel = lerpf(_swivel, clampf(lead, -1.25, 1.25) if _tread == Tread.RUN and (held or absf(lead) < 1.9) else 0.0, 1.0 - exp(-16.0 * delta))


func _choose_tread() -> Tread:
	var speed_now := _go.length()
	if rush() != Vector3.ZERO:
		return Tread.DASH
	match fighter.state:
		Fighter.State.DOWN:
			return Tread.STEP
		Fighter.State.FREE:
			# 掉头时速度会经过零，不算停；顶着墙走不动才算。
			var going := _stuck < 0.2 if _tread == Tread.RUN else speed_now > 0.3
			return Tread.RUN if fighter.input.move != Vector3.ZERO and going else Tread.STEP
	# 看招式的数据：出手时还能走得快的（玉米连射、旋风）腿照常跑；让人慢下来的整招都扎稳，和旧版一样。
	var run := fighter.run
	if run != null and fighter.def.walk * run.def.move_active < 1.4:
		return Tread.STEP
	return Tread.RUN if speed_now > (0.9 if _tread == Tread.RUN else 1.2) else Tread.STEP


## 髋的位置、上身（胸、头、手）、髋的朝向，各从哪里来。
func _choose_sources() -> Array:
	if rush() != Vector3.ZERO:
		return [From.DASH, From.DASH, From.DASH]
	match fighter.state:
		Fighter.State.FREE:
			var one := From.RUN if _tread == Tread.RUN else From.STAND
			return [one, one, one]
	var kept := From.CHARGE if fighter.state == Fighter.State.CHARGE else From.OLD
	return [kept, kept, From.RUN if _tread == Tread.RUN else kept]


## 换来源时用多久接过去（秒）。切进攻击必须在出手之前接完。
func _span(to: From) -> float:
	match to:
		From.DASH:
			return 0.095
		From.RUN:
			return 0.17
		From.STAND:
			return 0.24
	if fighter.state == Fighter.State.ATTACK:
		var open := fighter.run.def.first_open()
		if not fighter.run.def.segments.is_empty():
			# 分段的招中途也会换来源，赶在下一次打击之前接完。
			for strike in fighter.run.def.strikes:
				open = strike.open_tick
				if open > fighter.run.clock:
					break
			open = open if open > fighter.run.clock else fighter.run.clock + 9
		var left := (open - fighter.run.clock - 1.0) / fighter.run.rate
		return clampf(left / 60.0, 0.0, 0.14)
	return 0.14


# --- 三种身体 -----------------------------------------------------------

func _read_old(at: Vector3) -> Body:
	var body := Body.new()
	body.yaw = _yaw_of(forward)
	var home := Basis(Vector3.UP, body.yaw).inverse()
	body.spots[0] = home * (pose.hips.origin - at)
	body.turns[0] = (home * pose.hips.basis).get_rotation_quaternion()
	body.turns[1] = (home * pose.chest.basis).get_rotation_quaternion()
	body.turns[2] = (home * pose.head).get_rotation_quaternion()
	for i in 2:
		body.spots[1 + i] = home * (pose.wrist[i] - at)
		var along := (pose.wrist[i] - pose.shoulder[i]).normalized()
		var out := pose.elbow[i] - pose.shoulder[i]
		out -= along * out.dot(along)
		body.spots[3 + i] = home * (out.normalized() if out.length() > 0.004 else Vector3.DOWN)
	return body


## 急停：前脚刹住，身体先往后坐一点再回正。
func _stand_body(old: Body) -> Body:
	var body := old.copy()
	var bump := _skid * sin(clampf(_skid_age / 0.42, 0.0, 1.0) * PI) if _skid_age < 0.42 else 0.0
	if bump > 0.0:
		var lean := Basis(Vector3.UP, body.yaw).inverse() * -_skid_way * 0.26 * bump
		body.spots[0] += Vector3.DOWN * 0.085 * bump + lean * 0.12
		body.turns[1] = _tilted(lean) * body.turns[1]
		body.turns[0] = _tilted(lean * 0.4) * body.turns[0]
		for i in 2:
			# 手因为惯性往前荡，稍微张开保持平衡。
			body.spots[1 + i] += Vector3.DOWN * 0.05 * bump - lean * 0.75 + Vector3.RIGHT * _side(i) * 0.09 * bump
	return body


func _run_body(phase: float) -> Body:
	var big := clampf((_drive - JOG) / (RUN - JOG), 0.0, 1.0)
	var pace := smoothstep(0.3, 2.0, _drive)
	# 上身的节奏不随腾空长短变，慢下来也不会漏掉一段。
	var duty := _duty(maxf(_drive, JOG))
	var a := CYCLE.sample(0, phase, duty)
	var b := CYCLE.sample(1, phase, duty)
	var body := Body.new()
	body.yaw = _yaw_of(forward)
	var home := Basis(Vector3.UP, body.yaw).inverse()
	# 跑得越快越往前压；起步、急转时再朝加速的方向多压一点。
	var lean := home * (_way * lerpf(0.20, 0.40, big) * pace + _push.limit_length(26.0) * 0.0125)
	var twist := lerp_angle(a.chest.get_euler().y, b.chest.get_euler().y, big) * 1.15 * pace
	var sway := lerpf(a.hips.get_euler().y, b.hips.get_euler().y, big) * pace
	var roll := lerpf(a.hips.get_euler().z, b.hips.get_euler().z, big) * 0.8 * pace
	body.turns[0] = _tilted(lean * 0.45) * Quaternion(Vector3.UP, _swivel + sway) * Quaternion(Vector3.BACK, roll)
	body.turns[1] = _tilted(lean) * Quaternion(Vector3.UP, _swivel * 0.3 + twist) * Quaternion(Vector3.BACK, -roll * 0.5)
	body.turns[2] = _tilted(lean * 0.2) * Quaternion(Vector3.UP, _swivel * 0.12)
	var height := build.hip_height - lerpf(0.045, 0.080, big) * pace - 0.03
	height += lerpf(a.bob * 0.40, b.bob * 0.62, big) * pace
	body.spots[0] = Vector3.UP * height + lean * 0.10
	var chest := _chest_at(body.spots[0], body.turns[1])
	for i in 2:
		var shoulder := chest * Vector3(build.shoulder.x * _side(i), build.shoulder.y, build.shoulder.z)
		var follow := Quaternion(Vector3.UP, _swivel * 0.3)
		var upper := follow * a.arm[i * 2].slerp(b.arm[i * 2], big)
		var lower := follow * a.arm[i * 2 + 1].slerp(b.arm[i * 2 + 1], big)
		# 倒着跑和刚起步时手收小，垂得低一点。
		var calm := 1.0 - pace * lerpf(1.0, 0.45, _reverse)
		if calm > 0.0:
			upper = upper.slerp((Vector3.DOWN + Vector3.RIGHT * _side(i) * 0.22).normalized(), calm * 0.8)
			lower = lower.slerp((Vector3.DOWN + Vector3.FORWARD * 0.5).normalized(), calm * 0.8)
		var elbow := shoulder + upper * build.upper_arm
		body.spots[1 + i] = elbow + lower * build.forearm
		body.spots[3 + i] = _elbow_hint(shoulder, elbow, body.spots[1 + i])
	return body


## 冲刺的关键姿势，按进度取：前倾、髋高、髋的前倾、抬头。
const DASH_KEYS := [
	[0.00, 0.42, 0.655, 0.22, 0.05],
	[0.16, 0.86, 0.585, 0.46, 0.16],
	[0.45, 1.02, 0.585, 0.60, 0.22],
	[0.78, 0.72, 0.630, 0.40, 0.14],
	[1.00, 0.44, 0.690, 0.22, 0.08]]

func _dash_body(age: float) -> Body:
	var u := clampf(age / (rush_ticks() / 60.0), 0.0, 1.0)
	var key := _between_keys(u)
	var body := Body.new()
	body.yaw = _yaw_of(rush())
	# 前脚那一侧的髋往前送，对侧的肩和手往前探，整个人拉成一条线。
	var fore := _side(_dash_front)
	var open := sin(clampf(u / 0.9, 0.0, 1.0) * PI)
	body.turns[0] = Quaternion(Vector3.RIGHT, -key[3]) * Quaternion(Vector3.UP, fore * 0.32 * open)
	body.turns[1] = Quaternion(Vector3.RIGHT, -key[1]) * Quaternion(Vector3.UP, -fore * 0.42 * open)
	body.turns[2] = Quaternion(Vector3.RIGHT, -key[4])
	body.spots[0] = Vector3(0.0, key[2], -0.05 * open)
	var chest := _chest_at(body.spots[0], body.turns[1])
	for i in 2:
		var shoulder := chest * Vector3(build.shoulder.x * _side(i), build.shoulder.y, build.shoulder.z)
		var ahead := i != _dash_front
		var hand := Vector3(_side(i) * 0.03, -0.07, -0.385) if ahead else Vector3(_side(i) * 0.15, 0.02, 0.36)
		var tuck := Vector3(_side(i) * 0.05, -0.26, -0.17) if ahead else Vector3(_side(i) * 0.10, -0.24, 0.20)
		body.spots[1 + i] = shoulder + tuck.lerp(hand, smoothstep(0.0, 0.25, u) * (1.0 - 0.7 * smoothstep(0.7, 1.0, u)))
		body.spots[3 + i] = (Vector3.DOWN + Vector3.RIGHT * _side(i) * 0.6).normalized() if ahead else (Vector3.UP * 0.4 + Vector3.RIGHT * _side(i)).normalized()
	return body


func _between_keys(u: float) -> Array:
	for i in DASH_KEYS.size() - 1:
		if u <= DASH_KEYS[i + 1][0]:
			var t := smoothstep(DASH_KEYS[i][0], DASH_KEYS[i + 1][0], u)
			var out := []
			for k in 5:
				out.append(lerpf(DASH_KEYS[i][k], DASH_KEYS[i + 1][k], t))
			return out
	return DASH_KEYS[-1]


# --- 拼成一帧 -----------------------------------------------------------

func _source(which: From, old: Body, delta: float, ago: bool) -> Body:
	match which:
		From.RUN:
			return _run_body(_cycle - (_go.length() * delta / _lap(_go.length()) if ago else 0.0))
		From.DASH:
			return _dash_body(_dash_age - (delta if ago else 0.0))
		From.STAND:
			return _stand_body(_old_before if ago else old)
	return _old_before if ago else old


func _assemble(at: Vector3, old: Body, sources: Array, delta: float) -> void:
	var now := {}
	for which: From in sources:
		if not now.has(which):
			now[which] = _source(which, old, delta, false)
	var spot_from := [sources[0], sources[1], sources[1], sources[1], sources[1]]
	var turn_from := [sources[2], sources[1], sources[1]]
	var old_spots := [_sources[0], _sources[1], _sources[1], _sources[1], _sources[1]]
	var old_turns := [_sources[2], _sources[1], _sources[1]]
	# 掉头重新对过步子、一段冲接着下一段冲，也当成换了一次来源。
	var again := (_pivot and _tread == Tread.RUN) or _again
	var same := From.DASH if _again else From.RUN
	if sources != _sources or again:
		var ago := {}
		for which: From in sources:
			if not ago.has(which):
				ago[which] = _source(which, old, delta, true)
		var rate := 1.0 / maxf(delta, 0.001)
		for i in 5:
			if spot_from[i] != old_spots[i] or (again and spot_from[i] == same):
				var gone: Vector3 = _out.spots[i] - ago[spot_from[i]].spots[i]
				var drift: Vector3 = (_out.spots[i] - _out_before.spots[i]) - (now[spot_from[i]].spots[i] - ago[spot_from[i]].spots[i])
				# 势头带来的冲过头最多 16 厘米：过渡越短，能接住的速度越大。
				var span := _span(spot_from[i])
				_spot_carry[i].start(gone, (drift * rate).limit_length(clampf(1.52 / maxf(span, 0.01), 6.0, 18.0)), span)
		for i in 3:
			if turn_from[i] != old_turns[i] or (again and turn_from[i] == same):
				var one: Quaternion = ago[turn_from[i]].turns[i]
				var two: Quaternion = now[turn_from[i]].turns[i]
				var drift := Carry.between(_out.turns[i], _out_before.turns[i]) - Carry.between(two, one)
				_turn_carry[i].start(Carry.between(_out.turns[i], one), (drift * rate).limit_length(16.0), _span(turn_from[i]))
		if _again or (sources[1] == From.DASH) != (_sources[1] == From.DASH):
			var one: float = ago[sources[1]].yaw
			var drift := angle_difference(_out_before.yaw, _out.yaw) - angle_difference(one, now[sources[1]].yaw)
			_yaw_carry.start(Vector3(angle_difference(one, _out.yaw), 0, 0), Vector3(clampf(drift * rate, -20.0, 20.0), 0, 0), 0.10 if sources[1] == From.DASH else minf(_span(sources[1]), 0.12))
		_sources = sources
	var body := Body.new()
	body.yaw = now[sources[1]].yaw + _yaw_carry.step(delta).x
	for i in 5:
		body.spots[i] = now[spot_from[i]].spots[i] + _spot_carry[i].step(delta)
	for i in 3:
		body.turns[i] = Carry.turned(_turn_carry[i].step(delta), now[turn_from[i]].turns[i])
	_out_before = _out
	_out = body
	_write(at, body)


func _write(at: Vector3, body: Body) -> void:
	var home := Transform3D(Basis(Vector3.UP, body.yaw), at)
	pose.hips = home * Transform3D(Basis(body.turns[0]), body.spots[0])
	pose.chest = home * _chest_at(body.spots[0], body.turns[1])
	pose.head = home.basis * Basis(body.turns[2])
	var hip_forward := (-pose.hips.basis.z * Vector3(1, 0, 1)).normalized()
	var hip_right := hip_forward.cross(Vector3.UP)
	for i in 2:
		pose.shoulder[i] = pose.chest * Vector3(build.shoulder.x * _side(i), build.shoulder.y, build.shoulder.z)
		reach_to(i, home * body.spots[1 + i], home.basis * body.spots[3 + i])
		pose.hip[i] = pose.hips * Vector3(_side(i) * build.hip_half, 0.0, 0.0)
		var sole := _soles[i]
		var solved := Pose.bend(pose.hip[i], sole.ankle, build.thigh, build.shin, hip_forward + hip_right * _side(i) * 0.15)
		pose.knee[i] = solved[0]
		pose.ankle[i] = solved[1]
		pose.sole[i] = Basis(Vector3.UP, sole.yaw) * Basis(Vector3.RIGHT, -sole.pitch)


func _chest_at(hips: Vector3, turn: Quaternion) -> Transform3D:
	var basis_now := Basis(turn)
	return Transform3D(basis_now, hips + basis_now.y * (build.chest_height - build.hip_height))


static func _tilted(lean: Vector3) -> Quaternion:
	return _tilt(lean).get_rotation_quaternion()


static func _yaw_of(way: Vector3) -> float:
	return atan2(-way.x, -way.z)


static func _elbow_hint(shoulder: Vector3, elbow: Vector3, wrist: Vector3) -> Vector3:
	var along := (wrist - shoulder).normalized()
	var out := elbow - shoulder
	out -= along * out.dot(along)
	return out.normalized() if out.length() > 0.004 else Vector3.DOWN


# --- 脚 -----------------------------------------------------------------

## 每秒几步。越快步子越大，步频只略微加快。
static func _cadence(speed_now: float) -> float:
	return lerpf(lerpf(2.5, 2.95, clampf((speed_now - 0.6) / 2.0, 0.0, 1.0)), 3.35, clampf((speed_now - JOG) / (RUN - JOG), 0.0, 1.0))


## 每只脚着地占一圈的多少。两只脚加起来不到一圈，剩下的就是腾空。
static func _duty(speed_now: float) -> float:
	var flight := smoothstep(0.7, 2.2, speed_now) * lerpf(0.34, 0.44, clampf((speed_now - JOG) / (RUN - JOG), 0.0, 1.0))
	return (1.0 - flight) * 0.5


## 一圈（左右各一步）走多远。
static func _lap(speed_now: float) -> float:
	var steady := maxf(speed_now, 0.5)
	return 2.0 * steady / _cadence(steady)


## 脚掌贴地滚动时，踝相对“站平位置”的偏移（前、上）。抬脚跟绕前掌转。
static func _heel(pitch: float, ankle: float) -> Vector2:
	if pitch < 0.0:
		# 脚跟先着地：绕脚跟转。
		return Vector2(HEEL * cos(pitch) + ankle * sin(pitch) - HEEL, ankle * cos(pitch) - HEEL * sin(pitch) - ankle)
	return Vector2(BALL - BALL * cos(pitch) + ankle * sin(pitch), BALL * sin(pitch) + ankle * cos(pitch) - ankle)


## 跑步时脚此刻该在哪。返回 [踝的位置, 脚尖下压, 是否触地, 触地点]。
func _run_foot(i: int, at: Vector3, phase: float) -> Array:
	var speed_now := _go.length()
	var big := clampf((speed_now - JOG) / (RUN - JOG), 0.0, 1.0)
	var pace := smoothstep(0.3, 1.8, speed_now)
	var duty := _duty(speed_now)
	var mine := fposmod(phase + 0.5 * i, 1.0)
	var travel := duty * _lap(speed_now)
	var front := travel * LAND_AHEAD
	var side := _way.cross(Vector3.UP) * _side(i) * lerpf(build.stance_half, lerpf(0.090, 0.070, big), pace)
	if _backward:
		side = -side
	var x := 0.0
	var lift := 0.0
	var pitch := 0.0
	var down := mine < duty
	# 快落地时脚已经贴着地，碰到就算落，不再往前蹭。
	var landing := mine > 0.90
	for gait in 2:
		var share := big if gait == 1 else 1.0 - big
		if share <= 0.0:
			continue
		var foot := CYCLE.foot_at(gait, i, mine, duty)
		pitch += share * foot.z
		lift += share * foot.y * (0.92 if gait == 1 else 0.72)
		if not down:
			var off := CYCLE.reach(gait, i, false)
			var on := CYCLE.reach(gait, i, true)
			x += share * lerpf(front - travel, front, clampf((foot.x - off) / (on - off), -0.30, 1.12))
	pitch *= pace * (0.45 if _backward else 1.0)
	lift *= lerpf(0.35, 1.0, pace) * (0.55 if _backward else 1.0)
	if down:
		x = front - travel * mine / duty
		var spot := at + _way * x + side
		return [_planted_ankle(spot, pitch, _yaw_of(_way)), pitch, true, spot, true]
	return [at + _way * x + side + Vector3.UP * (build.ankle + maxf(lift, 0.0)), pitch, false, at + _way * x + side, landing]


func _planted_ankle(spot: Vector3, pitch: float, yaw: float) -> Vector3:
	var heel := _heel(pitch, build.ankle)
	return spot + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, -heel.x) + Vector3.UP * (build.ankle + heel.y)


## 起跑或冲刺落地时挑一个相位，让两只脚尽量不用挪。
func _match_cycle(at: Vector3) -> float:
	var best := 0.0
	var least := INF
	for k in 48:
		var phase := k / 48.0
		var cost := 0.0
		for i in 2:
			var want := _run_foot(i, at, phase)
			var gap: Vector3 = _soles[i].ankle - want[0]
			cost += gap.length_squared() * (3.0 if want[2] else 1.0)
			cost += 0.02 if want[2] != _soles[i].planted else 0.0
		if cost < least:
			least = cost
			best = phase
	return best


func _change_tread(to: Tread, at: Vector3, moved: Vector3, delta: float) -> void:
	var from := _tread
	_tread = to
	match to:
		Tread.RUN:
			_cycle = _match_cycle(at)
			for i in 2:
				if not _soles[i].planted:
					_lift_off(i, _run_foot(i, at, _cycle)[0] - moved, _run_foot(i, at, _cycle)[1], moved, delta, 0.15)
		Tread.DASH:
			_dash_age = 0.0
			var way := rush()
			var reach_l := (_soles[0].ankle - at).dot(way) + (0.0 if _soles[0].planted else 0.12)
			var reach_r := (_soles[1].ankle - at).dot(way) + (0.0 if _soles[1].planted else 0.12)
			_dash_front = 0 if reach_l > reach_r else 1
			for i in 2:
				if i == _dash_front or not _soles[i].planted:
					_lift_off(i, _dash_foot(i, at, 0.0)[0] - moved, _dash_foot(i, at, 0.0)[1], moved, delta, 0.09)
		Tread.STEP:
			var fast := _go.length()
			if fighter.state == Fighter.State.FREE and (from == Tread.RUN or from == Tread.DASH) and (fast > 1.0 or from == Tread.DASH):
				_skid = clampf(fast / RUN, 0.35, 1.0) if from == Tread.RUN else 0.9
				_skid_age = 0.0
				_skid_way = _way if from == Tread.RUN else fighter.dodge_dir
				_skid_lead = 0 if (_soles[0].ankle - _soles[1].ankle).dot(_skid_way) > 0.0 else 1
				if _soles[_skid_lead].planted and not _soles[1 - _skid_lead].planted:
					_skid_lead = 1 - _skid_lead
			for i in 2:
				_soles[i].follow = false
				if not _soles[i].planted:
					_stride_out(i, at, 0.11 if fighter.state != Fighter.State.FREE or i == _skid_lead else 0.17, delta)
				else:
					_soles[i].t = 1.0


## 自己迈一步：从脚现在的地方起，落到 _step_soles 给的地点。
func _stride_out(i: int, at: Vector3, span: float, delta: float) -> void:
	var sole := _soles[i]
	sole.from = Vector3(sole.ankle.x, at.y, sole.ankle.z)
	sole.t = 0.0
	sole.span = span
	_lift_off(i, sole.from + Vector3.UP * build.ankle, 0.0, Vector3.ZERO, delta, span)


## 脚离开原来的轨迹：从现在的位置和速度平滑接到新的轨迹上。
func _lift_off(i: int, want: Vector3, pitch: float, moved: Vector3, delta: float, span: float) -> void:
	var sole := _soles[i]
	sole.planted = false
	var speed_now := (sole.ankle - sole.before - moved) / maxf(delta, 0.001)
	sole.gap.start(sole.ankle - want, speed_now.limit_length(7.0), span)
	sole.tip.start(Vector3(sole.pitch - pitch, 0, 0), Vector3.ZERO, span)


## 把算好的目标写进脚。触地时脚不跟着身体转，只在差太多时才拧过来。
func _place_sole(i: int, want: Vector3, pitch: float, delta: float) -> void:
	var sole := _soles[i]
	var ankle := want + sole.gap.step(delta)
	ankle.y = maxf(ankle.y, fighter.global_position.y + build.ankle)
	sole.before = sole.ankle
	sole.ankle = ankle
	sole.pitch = pitch + sole.tip.step(delta).x
	sole.yaw = lerp_angle(sole.yaw, _toe_yaw(), 1.0 - exp(-20.0 * delta))


func _hold_sole(i: int, pitch: float, delta: float) -> void:
	var sole := _soles[i]
	sole.before = sole.ankle
	sole.pitch = lerpf(sole.pitch, pitch, 1.0 - exp(-40.0 * delta))
	var off := angle_difference(sole.yaw, _toe_yaw())
	if absf(off) > 0.6:
		sole.yaw += off - signf(off) * 0.6
	sole.ankle = _planted_ankle(sole.lock, sole.pitch, sole.yaw)


func _touch(i: int, spot: Vector3) -> void:
	var sole := _soles[i]
	sole.planted = true
	sole.lock = Vector3(spot.x, fighter.global_position.y, spot.z)
	sole.t = 1.0


func _toe_yaw() -> float:
	if _tread == Tread.DASH:
		return _yaw_of(rush())
	return _yaw_of(forward) + (_swivel if _tread == Tread.RUN else _hip_yaw)


func _run_feet(at: Vector3, moved: Vector3, delta: float) -> void:
	var speed_now := _go.length()
	_cycle = fposmod(_cycle + speed_now * delta / _lap(speed_now), 1.0)
	var swing := (1.0 - _duty(speed_now)) * _lap(speed_now) / maxf(speed_now, 0.5)
	if _pivot:
		_cycle = _match_cycle(at)
		for i in 2:
			if not _soles[i].planted:
				_lift_off(i, _run_foot(i, at, _cycle)[0] - moved, _run_foot(i, at, _cycle)[1], moved, delta, 0.15)
	for i in 2:
		var sole := _soles[i]
		var want := _run_foot(i, at, _cycle)
		if sole.planted:
			var stray: float = ((sole.lock - want[3]) * Vector3(1, 0, 1)).length()
			if want[4] and stray < 0.27:
				_hold_sole(i, want[1], delta)
				continue
			_lift_off(i, want[0] - moved, want[1], moved, delta, minf(0.16, swing * 0.55))
		_place_sole(i, want[0], want[1], delta)
		var roll := _heel(sole.pitch, build.ankle).y
		if want[4] and sole.ankle.y - at.y < build.ankle + roll + (0.05 if want[2] else 0.012):
			# 真的碰到地才锁住，锁在它此刻所在的地方。
			var heel := _heel(sole.pitch, build.ankle)
			_touch(i, sole.ankle - Basis(Vector3.UP, sole.yaw) * Vector3(0.0, 0.0, -heel.x))


## 冲刺时脚该在哪：前脚往前探再落地，后脚蹬完拖在身后。返回 [踝, 脚尖下压, 是否触地]。
func _dash_foot(i: int, at: Vector3, age: float) -> Array:
	var u := clampf(age / (rush_ticks() / 60.0), 0.0, 1.0)
	var way := rush()
	var side := way.cross(Vector3.UP) * _side(i) * 0.065
	if i == _dash_front:
		var x := lerpf(0.12, 0.40, smoothstep(0.0, 0.40, u))
		var lift := lerpf(0.13, 0.0, smoothstep(0.45, 0.80, u))
		return [at + way * x + side + Vector3.UP * (build.ankle + lift), lerpf(-0.25, 0.0, smoothstep(0.5, 0.8, u)), u > 0.76]
	var back := lerpf(-0.36, -0.52, smoothstep(0.1, 0.45, u)) + 0.16 * smoothstep(0.72, 1.0, u)
	return [at + way * back + side + Vector3.UP * (build.ankle + 0.10 + 0.13 * smoothstep(0.1, 0.8, u)), lerpf(0.85, 1.25, smoothstep(0.1, 0.5, u)), false]


func _dash_feet(at: Vector3, moved: Vector3, delta: float) -> void:
	for i in 2:
		var sole := _soles[i]
		var want := _dash_foot(i, at, _dash_age)
		if sole.planted:
			var far := ((sole.lock - at) * Vector3(1, 0, 1)).length()
			if i == _dash_front or (far < 0.62 and _dash_age < 0.075):
				_hold_sole(i, 0.0 if i == _dash_front else 0.95, delta)
				continue
			_lift_off(i, want[0] - moved, want[1], moved, delta, 0.07)
		_place_sole(i, want[0], want[1], delta)
		if want[2] and sole.ankle.y - at.y < build.ankle + 0.03:
			_touch(i, sole.ankle)


## 站着和出手时，脚向旧程序的那双脚靠拢，靠上以后完全照旧，招式原来的弓步就不会变。
## 急停的头一下例外：先按惯性往前刹住，再收回来。
func _step_soles(at: Vector3, delta: float) -> void:
	var skidding := _skid_age < 0.24 and fighter.state == Fighter.State.FREE
	for i in 2:
		var sole := _soles[i]
		var foot := _feet[i]
		var other := _soles[1 - i]
		var target := foot.at
		if skidding:
			target = _home(i, at) + _skid_way * _skid * (0.21 if i == _skid_lead else -0.10)
		elif foot.t < 1.0 or air > 0.06 or foot.lift > 0.03:
			var want := foot.at + Vector3.UP * (build.ankle + foot.lift)
			if not sole.follow:
				_lift_off(i, want, foot.pitch, Vector3.ZERO, delta, 0.10)
				sole.follow = true
			_place_sole(i, want, foot.pitch, delta)
			sole.planted = false
			sole.t = 1.0
			continue
		if sole.follow:
			if sole.gap.done() or sole.planted:
				_touch(i, target)
				_hold_sole(i, 0.0, delta)
			else:
				_place_sole(i, target + Vector3.UP * build.ankle, 0.0, delta)
		elif sole.t < 1.0:
			sole.t = minf(sole.t + delta / sole.span, 1.0)
			var spot := sole.from.lerp(target, smoothstep(0.0, 1.0, sole.t))
			_place_sole(i, spot + Vector3.UP * (build.ankle + sin(sole.t * PI) * 0.06), 0.3 * (1.0 - sole.t), delta)
			if sole.t >= 1.0:
				_touch(i, target)
				sole.follow = not skidding
		elif ((sole.lock - target) * Vector3(1, 0, 1)).length() < 0.012:
			_hold_sole(i, 0.0, delta)
			sole.follow = not skidding
		else:
			_hold_sole(i, 0.0, delta)
			if other.planted and not skidding:
				_stride_out(i, at, 0.11 if fighter.state != Fighter.State.FREE else 0.18, delta)
