extends RefCounted
## 咕噜茶叶蛋。滚起来脚收进壳底，整颗绕横轴真的转，蛋是长的，所以滚的时候中心一高一低；急刹后转正，眼睛打圈，头上转三颗八角。

const Morning = preload("morning.gd")
const Foe = preload("res://combat/foe.gd")
## 竖着和横着的半径，连壳。
const TALL := 0.595
const WIDE := 0.50

var _rig: Morning
var _ball: Node3D
var _stars: Node3D
## 晕住那一刻转到哪里；上一次看到弹了几次；撞扁还剩几成。
var _spun := 0.0
var _seen := 0
var _squash := 0.0
var _clock := 0.0


func build() -> Node3D:
	_rig = Morning.new("Egg.glb")
	if _rig.body == null:
		return null
	_ball = _rig.part["Roll"]
	_stars = Morning.halo(_rig.part["Anise"], 3, 0.40, 0.42)
	_rig.body.add_child(_stars)
	_rig.dizzy(false)
	return _rig.body


func pose(foe: Foe, clock: float, gait: float) -> void:
	var body := _rig.body
	var past := clampf(clock - _clock, 0.0, 0.1)
	_clock = clock
	_squash = maxf(_squash - past * 9.0, 0.0)
	var tuck := 0.0
	var spin := 0.0
	var roll := 0.07 * gait
	var tall := 1.0
	var long := 1.0
	var high: float = _rig.rest["Roll"].y
	var dazed := false
	_stars.hide()
	if foe.state == Foe.State.ATTACK:
		var t := clampf(float(foe.run.clock) / foe.run.def.first_open(), 0.0, 1.0)
		if foe.tumbling():
			if foe.bounced != _seen:
				_squash = 1.0 if foe.bounced > _seen else 0.0
				_seen = foe.bounced
			tuck = 1.0
			spin = foe.rolled / foe.def.radius
			_spun = spin
			high = _lift(spin)
			# 快的时候顺着方向拉长一点，撞上那一下压扁。
			var fast: float = clampf(foe.pace * 60.0 / foe.def.roll_speed, 0.0, 1.0)
			long = 1.0 + 0.10 * fast - 0.34 * _squash
			tall = 1.0 - 0.05 * fast + 0.16 * _squash
			roll = 0.0
		elif foe.dizzy():
			_seen = 0
			dazed = true
			var after: int = foe.run.clock - foe.run.def.last_close()
			var left: int = foe.run.def.total_ticks - foe.run.clock
			# 顺着滚的方向转回头朝上，冲过头再摆回来，像不倒翁。
			var back := smoothstep(0.0, 20.0, after)
			spin = lerpf(fposmod(_spun, TAU) - TAU, 0.0, back) + 0.42 * sin((after - 20) * 0.24) * exp(-maxf(after - 20, 0.0) * 0.06) * back
			tuck = 1.0 - smoothstep(14.0, 30.0, after)
			var sway := smoothstep(20.0, 34.0, after) * smoothstep(0.0, 14.0, left)
			roll = 0.20 * sin(after * 0.115) * sway
			spin += 0.10 * cos(after * 0.115) * sway
			high = lerpf(_lift(spin), high, 1.0 - tuck)
			Morning.spin(_stars, after * 0.10, 1.40)
		else:
			# 先蹲一下，缩脚、往后坐，原地越转越快。
			_seen = 0
			tuck = smoothstep(0.08, 0.40, t)
			spin = TAU * 3.0 * t * t * t
			high = lerpf(high, _lift(spin), tuck)
			body.position -= foe.facing * 0.24 * smoothstep(0.0, 0.85, t)
			tall = 1.0 - 0.13 * sin(PI * minf(t * 2.2, 1.0)) - 0.04 * t
			long = 1.0 + 0.07 * t
			roll = 0.05 * sin(clock * 60.0) * t
	else:
		_seen = 0
		_squash = 0.0
		high += 0.014 * sin(clock * 3.4) + 0.035 * absf(gait)
	_rig.dizzy(dazed)
	_ball.basis = Basis.from_scale(Vector3(1.0 / sqrt(tall * long), tall, long)) * Basis.from_euler(Vector3(spin, 0.0, roll))
	_ball.position.y = high
	_rig.walk(gait, 0.07, 0.07, tuck)


## 转到这个角度时，中心离地多高。
static func _lift(angle: float) -> float:
	return sqrt(pow(TALL * cos(angle), 2.0) + pow(WIDE * sin(angle), 2.0))
