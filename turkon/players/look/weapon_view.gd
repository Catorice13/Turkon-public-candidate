extends Node3D
## 悬浮的武器。位置只由武器轨迹决定，与是哪位角色无关；
## 角色的手反过来跟随它，所以换角色不会改变挥砍范围。

const Fighter = preload("res://combat/fighter.gd")
const StrikeDef = preload("res://combat/data/strike_def.gd")
const WeaponPath = preload("res://combat/weapon_path.gd")
const AttackRun = preload("res://combat/attack_run.gd")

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

var _now := Hold.new()
var _start := Hold.new()
var _run_id := 0
var _clock := 0.0
var _kick := 0.0
var _roll := 0.0
var _placed := false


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
	var want := _rest()
	var rate := 12.0
	var run := fighter.run
	match fighter.state:
		Fighter.State.ATTACK:
			if run.id != _run_id:
				_run_id = run.id
				_start = _now
			want = _attack(run)
			rate = INF
		Fighter.State.CHARGE:
			want = _charge()
			rate = 16.0
		Fighter.State.DOWN:
			want = Hold.new(Vector3(0.55, 0.10, -0.1), Vector3(0.2, 0.02, -1.0))
			rate = 7.0
	_now = _now.mixed(want, 1.0 if rate == INF or not _placed else 1.0 - exp(-rate * delta))
	_placed = true
	var frame := Transform3D(Basis(fighter.facing.cross(Vector3.UP), Vector3.UP, -fighter.facing), fighter.global_position)
	hub = frame * _now.hub
	var direction := (frame.basis * _now.aim).normalized()
	tip = hub + direction * fighter.weapon.def.length
	var side := direction.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.05 else frame.basis.x
	_roll += delta * (9.0 if striking and run != null and run.def.gesture == "spin" else 0.0)
	model.global_transform = Transform3D(Basis(side, direction.cross(side), direction).rotated(direction, _roll), hub)


# --- 供角色读取 ---------------------------------------------------------

## 武器相对正前方的方位角，左正右负。
func bearing() -> float:
	return atan2(-_now.aim.x, -_now.aim.z) if Vector2(_now.aim.x, _now.aim.z).length() > 0.25 else 0.0


## 0 到 1：前摇蓄势逐渐增加，出手瞬间最大，收势衰减。
func effort() -> float:
	var run := fighter.run
	if run == null:
		return fighter.charge_ratio()
	if run.clock <= run.def.last_close():
		return clampf(float(run.clock) / maxi(run.def.first_open(), 1), 0.0, 1.0)
	return 1.0 - clampf(float(run.clock - run.def.last_close()) / (run.def.total_ticks - run.def.last_close()), 0.0, 1.0)


## 下砸动作的腾空曲线：打击窗口结束时落地。
func leap() -> float:
	var run := fighter.run
	if run == null:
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


func _attack(run: AttackRun) -> Hold:
	var strikes := run.def.strikes
	var clock := float(run.clock)
	var from := _start
	var previous := 0.0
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
	var length := fighter.weapon.def.length
	if strike.shape == StrikeDef.Shape.SHOT:
		var kick := _kick * _kick * (0.24 if run.def.gesture == "lob" else 0.13)
		return Hold.new(Vector3(0.14, 1.0, -(strike.reach - length) - 0.12 + kick), Vector3(0.0, 0.10 + kick, -1.0))
	var height := 0.95
	var tilt := 0.0
	match run.def.gesture:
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
