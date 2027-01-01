extends RefCounted
## 咕噜茶叶蛋的占位模型。滚起来脚收进去，整颗绕横轴真的转；头顶八角和背后茶叶用来看出它在转。

const M = preload("../models.gd")
const Face = preload("face.gd")
const Foe = preload("res://combat/foe.gd")
const HIGH := 0.56

var body := Node3D.new()
var _ball := Node3D.new()
var _feet: Array[Node3D] = []
var _stars := Node3D.new()
## 晕住那一刻转到哪里。
var _spun := 0.0


func build() -> Node3D:
	_ball.position.y = HIGH
	body.add_child(_ball)
	var shell := M.part(M.ball(0.5), M.paint(Color("7a4a2c"), 0.42))
	shell.scale = Vector3(0.94, 1.12, 0.94)
	_ball.add_child(shell)
	# 露出来的蛋白。
	var white := M.part(M.ball(0.40), M.paint(Color("dcb884"), 0.35), Vector3(0, 0.02, 0.145))
	white.scale = Vector3(0.95, 1.02, 0.95)
	_ball.add_child(white)
	for i in 3:
		Face.bit(_ball, Face.hoop(0.487, 0.503), Color("3d2416"), Vector3.ZERO, Vector3(0.94, 0.94, 0.94) if i == 0 else Vector3(0.95, 1.0, 1.12), Vector3(0.25, 0.4, 0.2) if i == 0 else Vector3(PI * 0.5, 0.0, 0.5 + i * 1.05))
	Face.put(_ball, 0.02, 0.50, 0.155, 0.10)
	for i in 8:
		var turn := TAU * i / 8.0
		Face.bit(_ball, M.ball(0.1), Color("5a2f1c"), Vector3(0.10, 0.55, 0.05) + Vector3(cos(turn), 0, sin(turn)) * 0.12, Vector3(1.3, 0.42, 0.5), Vector3(0, -turn, 0))
	Face.bit(_ball, M.ball(0.2), Color("4d5b33"), Vector3(0.05, 0.16, -0.46), Vector3(0.55, 1.15, 0.16), Vector3(0.2, 0, 0.6))
	for side: float in [-1.0, 1.0]:
		var foot := Face.bit(body, M.ball(0.11), Color("ead9b6"), Vector3(side * 0.18, 0.07, 0.06), Vector3(1, 0.62, 1.15))
		_feet.append(foot)
	for i in 3:
		Face.bit(_stars, M.ball(0.065), Color("e8b53a"), Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3.0) * 0.42)
	body.add_child(_stars)
	_stars.hide()
	return body


func pose(foe: Foe, clock: float, gait: float) -> void:
	var tucked := 0.0
	var spin := 0.0
	var lean := 0.0
	_stars.hide()
	if foe.state == Foe.State.ATTACK:
		var t := clampf(float(foe.run.clock) / foe.run.def.first_open(), 0.0, 1.0)
		if foe.tumbling():
			tucked = 1.0
			spin = foe.rolled / foe.def.radius
			_spun = spin
		elif foe.dizzy():
			var after: int = foe.run.clock - foe.run.def.last_close()
			# 顺着滚的方向转回头朝上。
			spin = lerpf(fposmod(_spun, TAU) - TAU, 0.0, smoothstep(0.0, 22.0, after))
			tucked = 1.0 - smoothstep(14.0, 30.0, after)
			lean = 0.24 * sin(after * 0.13) * smoothstep(10.0, 26.0, after)
			_stars.show()
			_stars.position.y = HIGH + 0.78
			_stars.rotation.y = after * 0.11
		else:
			# 缩脚、往后坐，原地越转越快。
			tucked = smoothstep(0.0, 0.35, t)
			spin = TAU * 3.0 * t * t * t
			body.position -= foe.facing * 0.22 * smoothstep(0.0, 0.8, t)
			body.scale *= Vector3(1.0 + 0.08 * t, 1.0 - 0.1 * t, 1.0 + 0.08 * t)
	_ball.rotation = Vector3(spin, 0, lean + 0.10 * gait * (1.0 - tucked))
	_ball.position.y = HIGH - 0.05 * tucked + 0.015 * sin(clock * 3.4) * (1.0 - tucked)
	for i in _feet.size():
		_feet[i].visible = tucked < 0.9
		_feet[i].position = Vector3((i * 2 - 1) * 0.18, lerpf(0.07, 0.25, tucked) + 0.06 * maxf(0.0, gait * (i * 2 - 1)), 0.06)
