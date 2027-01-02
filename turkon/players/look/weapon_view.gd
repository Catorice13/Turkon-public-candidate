extends Node3D
## 悬浮的武器。位置只由武器轨迹决定，与是哪位角色无关；
## 角色的手反过来跟随它，所以换角色不会改变挥砍范围。

const Fighter = preload("res://combat/fighter.gd")
const StrikeDef = preload("res://combat/data/strike_def.gd")
const WeaponPath = preload("res://combat/weapon_path.gd")
const AttackRun = preload("res://combat/attack_run.gd")
const Flight = preload("flight.gd")
const Ways = preload("weapon_ways.gd")

## 局部姿势：hub 为武器根部，aim 为指向尖端的单位向量。x 右、y 上、-z 前。
class Hold:
	extends RefCounted
	var hub := Vector3.ZERO
	var aim := Vector3.UP
	func _init(h := Vector3.ZERO, a := Vector3.UP) -> void:
		hub = h
		aim = a.normalized()
	func mixed(other: Hold, t: float) -> Hold:
		var spin := aim
		if aim.dot(other.aim) > -0.98:
			spin = aim.slerp(other.aim, t)
		elif t > 0.5:
			spin = other.aim
		return Hold.new(hub.lerp(other.hub, t), spin)

var fighter: Fighter
## 模型以 +Z 指向尖端，原点在根部。
var model: Node3D
var hub := Vector3.ZERO
var tip := Vector3.ZERO
var striking := false
## 正在竖着抡，不是平着扫。这时没有左右方位可言。
var upright := false
## 竖着抡时绕着转的中心（世界坐标）。
var pivot := Vector3.ZERO

## 现在放大到几倍。出手时用这一招的倍数，和判定一样大；平时慢慢长到该有的大小。
var _size := 1.0
var _now := Hold.new()
var _start := Hold.new()
var _run_id := 0
var _clock := 0.0
var _kick := 0.0
var _roll := 0.0
var _placed := false
## 分段招式：现在是哪种走法、从哪一步开始的、换过来时武器在世界里的样子。
var _way := ""
var _way_from := 0
var _way_run := 0
var _left := Transform3D.IDENTITY
## 起手的位置留在原地，还是跟着人走。
var _stay := false
var _way_index := -1
var _turned := NAN
var _frame := Transform3D.IDENTITY


func setup(owner_fighter: Fighter, mesh: Node3D) -> void:
	fighter = owner_fighter
	model = mesh
	add_child(mesh)


func snap() -> void:
	_placed = false


func present(delta: float) -> void:
	_clock += delta
	_kick = maxf(_kick - delta * 7.0, 0.0)
	striking = false
	upright = false
	var before := _frame
	_size = fighter.run.def.size if fighter.run != null else move_toward(_size, fighter.size(), delta * 1.5)
	_frame = Transform3D(Basis(fighter.facing.cross(Vector3.UP), Vector3.UP, -fighter.facing), fighter.global_position)
	var want := _rest()
	var rate := 12.0
	var run := fighter.run
	match fighter.state:
		Fighter.State.ATTACK:
			if run.id != _run_id:
				_run_id = run.id
				_start = _now
			want = _attack(run) if run.def.segments.is_empty() else _segmented(run, before)
			rate = INF
		Fighter.State.CHARGE:
			want = _charge()
			rate = 16.0
		Fighter.State.DOWN:
			want = Hold.new(Vector3(0.55, 0.10, -0.1), Vector3(0.2, 0.02, -1.0))
			rate = 7.0
	_now = _now.mixed(want, 1.0 if rate == INF or not _placed else 1.0 - exp(-rate * delta))
	_placed = true
	hub = _frame * _now.hub
	var direction := (_frame.basis * _now.aim).normalized()
	tip = hub + direction * _length()
	var side := direction.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.05 else _frame.basis.x
	if upright:
		# 尖端越过头顶时，武器不能自己翻个面。
		side = _frame.basis.x.slide(direction).normalized()
	_roll += delta * (9.0 if striking and run != null and run.gesture() == "spin" else 0.0)
	model.global_transform = Transform3D(Basis(side, direction.cross(side), direction).rotated(direction, _roll) * _size, hub)


## 从根部到尖端多长。
func _length() -> float:
	return fighter.weapon.def.length * _size


# --- 供角色读取 ---------------------------------------------------------

## 武器相对正前方的方位角，左正右负。
func bearing() -> float:
	if upright:
		return 0.0
	return atan2(-_now.aim.x, -_now.aim.z) if Vector2(_now.aim.x, _now.aim.z).length() > 0.25 else 0.0


## 0 到 1：前摇蓄势逐渐增加，出手瞬间最大，收势衰减。
func effort() -> float:
	var run := fighter.run
	if run == null:
		return fighter.charge_ratio()
	if run.clock <= run.def.last_close():
		return clampf(float(run.clock) / maxi(run.def.first_open(), 1), 0.0, 1.0)
	return 1.0 - clampf(float(run.clock - run.def.last_close()) / (run.def.total_ticks - run.def.last_close()), 0.0, 1.0)


## 第 index 次打击蓄到了多少，1 是打中。分段的招从这一段开始算。
func drive(index: int) -> float:
	var run := fighter.run
	var from := 0 if run.def.segments.is_empty() else run.segment().from_tick - 1
	return clampf(float(run.clock - from) / maxi(run.def.strikes[index].open_tick - from, 1), 0.0, 1.0)


## 下砸动作的腾空曲线：打击窗口结束时落地。分段的招离地多高写在段里，见 flight.gd。
func leap() -> float:
	var run := fighter.run
	if run == null or not run.def.segments.is_empty():
		return 0.0
	var t := clampf(float(run.clock) / run.def.last_close(), 0.0, 1.0)
	return sin(pow(t, 0.7) * PI)


func current_strike() -> int:
	var run := fighter.run
	if run == null:
		return 0
	for i in run.def.strikes.size():
		if run.clock <= run.def.strikes[i].close_tick:
			return i
	return run.def.strikes.size() - 1


# --- 轨迹 ---------------------------------------------------------------

func _rest() -> Hold:
	var bob := sin(_clock * 2.1) * 0.035
	if fighter.weapon.def.attack_source == "ranged":
		return Hold.new(Vector3(0.46, 0.98 + bob, -0.12), Vector3(-0.12, 0.35, -1.0))
	return Hold.new(Vector3(0.50, 0.80 + bob, 0.12), Vector3(0.18, 0.95, -0.42))


func _charge() -> Hold:
	var ratio := fighter.charge_ratio()
	var tremble := Vector3(sin(_clock * 63.0), cos(_clock * 57.0), 0.0) * 0.012 * ratio
	if fighter.weapon.def.attack_source == "ranged":
		return Hold.new(Vector3(0.20, 0.95, -0.05 + 0.16 * ratio) + tremble, Vector3(0.0, 0.18, -1.0))
	return Hold.new(Vector3(0.42, 1.15 + 0.18 * ratio, 0.20) + tremble, Vector3(0.55, 0.55, 0.75))


## 分段的招：每段一种走法。相邻两段走法相同就连着走，不重新起手；横掠例外，每段各掠一次。
func _segmented(run: AttackRun, before: Transform3D) -> Hold:
	var def := run.def
	var now := run.segment()
	if now.weapon != _way or run.id != _way_run or (_way == "sweep" and run.segment_index() != _way_index):
		# 刚从地上拔起来时，先留在原地，再追上人。其余时候人突然转向，武器慢半拍跟过来。
		_left = before if _way == "plant" and run.id == _way_run else Transform3D(before.basis, Vector3.ZERO)
		_stay = _way == "plant" and run.id == _way_run
		_way = now.weapon
		_way_run = run.id
		_way_index = run.segment_index()
		_turned = NAN
		_way_from = now.from_tick if run.segment_index() > 0 else 1
		_start = _now
	var until := def.total_ticks + 1
	for segment in def.segments:
		if segment.from_tick > _way_from and (segment.weapon != _way or _way == "sweep"):
			until = segment.from_tick
			break
	var strikes := def.strikes.filter(func(s: StrikeDef) -> bool: return s.open_tick >= _way_from and s.open_tick < until)
	if _way == "strike" and not strikes.is_empty():
		return _along(run, strikes, _start, _way_from - 1.0)
	var beat := run.clock - _way_from + 1.0
	var span := float(until - _way_from)
	var open: float = strikes[0].open_tick - _way_from + 1.0 if not strikes.is_empty() else span
	var reach: float = strikes[0].reach if not strikes.is_empty() else 2.0
	var u := clampf(beat / span, 0.0, 1.0)
	var hit := clampf(beat / maxf(open, 1.0), 0.0, 1.5)
	var pose := Ways.hold(_way, u, hit, _length(), reach, 1.0 if run.segment_index() % 2 == 0 else -1.0)
	upright = _way in ["plant", "wheel", "chop"]
	pivot = fighter.global_position + Vector3.UP * (Flight.AXIS + (Flight.height(run) if Flight.aloft(run) else 0.0))
	if Flight.aloft(run) and _way != "plant":
		var up := Flight.carry(Vector3.ZERO, Vector3.RIGHT, Flight.height(run), Flight.turn(run))
		pose[0] = up * pose[0]
		pose[1] = up.basis * pose[1]
	# 起手接住上一种走法留下的位置，用掉出手前多大一截，最少 4 步。收势正好在最后一下打出来时归位。
	var catch := {"plant": 0.4, "wheel": 0.3, "chop": 0.6, "sheath": 0.95, "draw": 0.3, "sweep": 0.3, "rise": 0.5}
	var start := _start
	if _left != Transform3D.IDENTITY:
		var back := _frame.affine_inverse() * _left if _stay else Transform3D(_frame.basis.inverse() * _left.basis, Vector3.ZERO)
		start = Hold.new(back * _start.hub, back.basis * _start.aim)
	var caught := smoothstep(0.0, 1.0, minf(beat / maxf(minf(open, span) * catch.get(_way, 0.3), 4.0), 1.0))
	var out := start.mixed(Hold.new(pose[0], pose[1]), caught)
	if not upright:
		out.aim = _swing(start.aim, pose[1], caught)
	match _way:
		"wheel":
			striking = u > 0.3
		"chop":
			striking = hit > 0.4 and beat < open + 3.0
		"draw":
			striking = u < 0.32
		"sweep":
			striking = u < 0.9
		"rise":
			striking = hit > 0.35 and beat < open + 4.0
	var idle := maxi(def.last_close(), _way_from)
	if run.clock > idle and until > def.total_ticks:
		out = out.mixed(_rest(), smoothstep(0.35, 1.0, float(run.clock - idle) / maxi(def.total_ticks - idle, 1)))
	return out


## 平着抡的走法换手时按方位角转过去，起手定下往哪边转就一直往哪边转，掉头也不会半路翻面。
func _swing(from: Vector3, to: Vector3, t: float) -> Vector3:
	from = from.normalized()
	to = to.normalized()
	var yaw := atan2(-from.x, -from.z)
	var turn := wrapf(atan2(-to.x, -to.z) - yaw, -PI, PI)
	if not is_nan(_turned):
		turn += roundf((_turned - turn) / TAU) * TAU
	elif _way == "sheath" and turn < -2.4:
		# 归到左腰，从左边绕，不从身子里穿过去。
		turn += TAU
	_turned = turn
	var pitch := lerpf(asin(clampf(from.y, -1.0, 1.0)), asin(clampf(to.y, -1.0, 1.0)), t)
	return Vector3(0, sin(pitch), -cos(pitch)).rotated(Vector3.UP, yaw + turn * t)


func _attack(run: AttackRun) -> Hold:
	return _along(run, run.def.strikes, _start, 0.0)


func _along(run: AttackRun, strikes: Array[StrikeDef], from: Hold, previous: float) -> Hold:
	var clock := float(run.clock)
	for i in strikes.size():
		var strike := strikes[i]
		if clock < strike.open_tick:
			var u := clampf((clock - previous) / maxf(strike.open_tick - previous, 1.0), 0.0, 1.0)
			var wind := _path(run, strike, -0.20)
			if u < 0.65:
				return from.mixed(wind, sin(u / 0.65 * PI * 0.5))
			return wind.mixed(_path(run, strike, 0.0), (u - 0.65) / 0.35)
		if clock <= strike.close_tick:
			striking = strike.shape != StrikeDef.Shape.SHOT
			if not striking:
				_kick = 1.0
			return _path(run, strike, WeaponPath.phase(strike, clock))
		from = _path(run, strike, 1.0)
		previous = strike.close_tick
	var u := clampf((clock - previous) / maxf(run.def.total_ticks - previous, 1.0), 0.0, 1.0)
	var follow := _path(run, strikes[-1], 1.12)
	if u < 0.25:
		return from.mixed(follow, u / 0.25)
	return follow.mixed(_rest(), smoothstep(0.25, 1.0, u))


func _path(run: AttackRun, strike: StrikeDef, t: float) -> Hold:
	var length := _length()
	if strike.shape == StrikeDef.Shape.SHOT:
		var kick := _kick * _kick * (0.24 if run.gesture() == "lob" else 0.13)
		return Hold.new(Vector3(0.14, 1.0, -(strike.reach - length) - 0.12 + kick), Vector3(0.0, 0.10 + kick, -1.0))
	var height := 0.95
	var tilt := 0.0
	match run.gesture():
		"swing":
			height = lerpf(1.15, 0.72, clampf(t, 0.0, 1.0))
			tilt = lerpf(0.20, -0.12, clampf(t, 0.0, 1.0))
		"slam":
			height = lerpf(1.75, 0.45, clampf(t, 0.0, 1.0))
			tilt = lerpf(0.55, -0.12, clampf(t, 0.0, 1.0))
		"spin":
			height = 0.85
	if strike.shape == StrikeDef.Shape.LINE:
		var out := WeaponPath.extent(strike, maxf(t, 0.0)) - length
		if t < 0.0:
			out = -0.55
		return Hold.new(Vector3(0.10, height, -out), Vector3(0.0, 0.0, -1.0))
	var angle := WeaponPath.angle(strike, t)
	var flat := Vector3(0.0, 0.0, -1.0).rotated(Vector3.UP, angle)
	return Hold.new(flat * (strike.reach - length) + Vector3.UP * height, flat + Vector3.UP * tilt)
