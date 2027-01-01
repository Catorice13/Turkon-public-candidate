extends RefCounted
## 甜咸豆花的占位模型：几片平勺舀出来的嫩豆花斜着叠，头顶一把铜勺当投石机。甜的圆而大，咸的小而高。停下来还要颤两下。

const M = preload("../models.gd")
const Face = preload("face.gd")
const Foe = preload("res://combat/foe.gd")
## 叠片：[高, 半径, 厚, 往哪边偏]。
const SWEET := [[0.20, 0.60, 0.17, 0.02], [0.36, 0.60, 0.17, -0.04], [0.52, 0.56, 0.17, 0.04], [0.67, 0.49, 0.16, -0.03], [0.80, 0.38, 0.13, 0.02]]
const SALTY := [[0.22, 0.42, 0.20, 0.02], [0.41, 0.44, 0.20, -0.03], [0.60, 0.44, 0.20, 0.03], [0.79, 0.42, 0.20, -0.02], [0.97, 0.38, 0.19, 0.03], [1.12, 0.29, 0.13, 0.0]]

var body := Node3D.new()
var _sweet := true
var _sheets: Array[Node3D] = []
var _ladle := Node3D.new()
var _hair: Array[Node3D] = []
var _sauce := Node3D.new()
## 左右、前后晃了多少，和晃的快慢。
var _sway := Vector2.ZERO
var _rush := Vector2.ZERO
var _tick := -1
var _last := Vector3.ZERO


func _init(look: StringName) -> void:
	_sweet = look == &"sweet_douhua"


func build() -> Node3D:
	var rows: Array = SWEET if _sweet else SALTY
	for i in rows.size():
		var row: Array = rows[i]
		var sheet := M.part(M.ball(1.0), M.paint(Color("f3f6f3") if i % 2 == 0 else Color("e6edec"), 0.22), Vector3(row[3], row[0], -row[3] * 0.6))
		sheet.scale = Vector3(row[1], row[2] * 0.72, row[1] * 0.95)
		sheet.rotation = Vector3(0.10 * (i % 2 * 2 - 1), 0.0, 0.12 * (1 - i % 2 * 2))
		body.add_child(sheet)
		_sheets.append(sheet)
	var rim := M.part(Face.hoop(0.52, 0.64) if _sweet else Face.hoop(0.36, 0.47), M.paint(Color("a8442f") if _sweet else Color("3b2f2a"), 0.5), Vector3.UP * 0.13)
	body.add_child(rim)
	if _sweet:
		Face.put(body, 0.50, 0.53, 0.20, 0.115)
	else:
		Face.put(body, 0.76, 0.395, 0.155, 0.10, true)
	var top: float = rows[-1][0]
	body.add_child(_sauce)
	_sauce.position.y = top
	var ink := Color("c8782c") if _sweet else Color("3f2a1e")
	Face.bit(_sauce, M.ball(0.36 if _sweet else 0.29), ink, Vector3(0, 0.02, 0), Vector3(1.05, 0.34, 1.05), Vector3.ZERO, 0.12)
	for i in 4:
		var turn := 0.6 + TAU * i / 4.0
		Face.bit(_sauce, M.ball(0.11), ink, Vector3(sin(turn), -0.35 - 0.12 * (i % 2), cos(turn)) * (0.42 if _sweet else 0.36), Vector3(0.7, 1.5, 0.5), Vector3(0, turn, 0), 0.12)
	for i in 3 if _sweet else 7:
		var turn := TAU * i / (3.0 if _sweet else 7.0)
		var at := Vector3(sin(turn), 0, cos(turn)) * 0.17 + Vector3.UP * 0.12
		if _sweet:
			Face.bit(_sauce, Face.tube(0.11, 0.11, 0.05), Color("8e2f22"), at, Vector3.ONE, Vector3(0.3 * cos(turn), 0, -0.3 * sin(turn)))
			Face.bit(_sauce, Face.tube(0.05, 0.05, 0.06), Color("e8c49a"), at, Vector3.ONE, Vector3(0.3 * cos(turn), 0, -0.3 * sin(turn)))
		else:
			Face.bit(_sauce, M.ball(0.055), Color("4f8a3c"), at, Vector3(1, 0.7, 1))
	# 虾皮，另一只倒下时全竖起来。甜的竖的是桂花。
	for i in 5:
		var turn := TAU * i / 5.0 + 0.3
		var stalk := Node3D.new()
		stalk.position = Vector3(sin(turn) * 0.13, 0.1, cos(turn) * 0.13)
		Face.bit(stalk, M.ball(0.05), Color("f0c04a") if _sweet else Color("efa98c"), Vector3.UP * 0.1, Vector3(0.6, 2.4, 0.6))
		_sauce.add_child(stalk)
		_hair.append(stalk)
	_ladle.position = Vector3(0.0, top + 0.02, -0.12)
	body.add_child(_ladle)
	var brass := Color("b9823d")
	Face.bit(_ladle, Face.tube(0.05, 0.06, 0.62), brass, Vector3.UP * 0.33, Vector3.ONE, Vector3.ZERO, 0.3)
	var scoop := M.ball(0.20)
	Face.bit(_ladle, scoop, brass, Vector3(0, 0.70, 0.05), Vector3(1, 0.5, 1), Vector3(1.1, 0, 0), 0.3)
	Face.bit(_ladle, M.ball(0.145), Color("fdfaf2"), Vector3(0, 0.74, 0.12), Vector3(1, 0.6, 1), Vector3(1.1, 0, 0), 0.25)
	return body


func pose(foe: Foe, clock: float, gait: float) -> void:
	var swing := -0.75
	var tilt := 0.0
	if foe.run != null:
		var s: Resource = foe.run.def.strikes[0]
		var at: int = foe.run.clock
		var quarrel: bool = foe.run.def.id == &"quarrel"
		# 每一下之前往后压，泼出去那一步弹到前面。窄弹道连着泼，勺子停在前面抖。
		var next: int = s.open_tick
		if quarrel and at > s.open_tick + 12 and at <= s.close_tick:
			next = s.close_tick
		var back := smoothstep(next - 30.0, next - 6.0, at)
		if at < next:
			swing = lerpf(-0.75, -1.55, back) if at < next - 4 else lerpf(-1.55, 1.15, (at - next + 4) / 4.0)
			tilt = -0.20 * back
		else:
			var after: int = at - (next if quarrel else s.close_tick)
			swing = lerpf(1.15, -0.75, smoothstep(6.0, 30.0, after))
			tilt = 0.24 * (1.0 - smoothstep(0.0, 24.0, after))
			if not quarrel and at <= s.close_tick:
				swing = 1.15 - 0.5 * absf(sin(PI * float(at - s.open_tick) / s.every_ticks))
	if tilt != 0.0:
		body.rotate_object_local(Vector3.RIGHT, tilt)
	_ladle.rotation.x = swing
	_shake(foe, tilt)
	for i in _sheets.size():
		var rows: Array = SWEET if _sweet else SALTY
		var high := float(i + 1) / rows.size()
		_sheets[i].position = Vector3(rows[i][3] + _sway.x * high, rows[i][0], -rows[i][3] * 0.6 + _sway.y * high)
	_sauce.position = Vector3(_sway.x, _sauce.position.y, _sway.y)
	_ladle.position.x = _sway.x
	_ladle.position.z = -0.12 + _sway.y
	var stand := 1.0 if foe.shocked > 0 else 0.0
	for i in _hair.size():
		var turn := TAU * i / 5.0 + 0.3
		var droop := lerpf(1.25, 0.12 * sin(clock * 30.0 + i), stand)
		_hair[i].basis = Basis(Vector3(cos(turn), 0, -sin(turn)), droop).scaled(Vector3.ONE * lerpf(0.9, 1.7, stand))
	body.position.y += 0.03 * absf(gait)


## 走、停、泼的时候上面几片慢半拍，停下来还颤两下。
func _shake(foe: Foe, tilt: float) -> void:
	if foe.battle.ticks == _tick or foe.hold > 0:
		return
	_tick = foe.battle.ticks
	var speed := foe.last_motion
	var jerk := speed - _last
	_last = speed
	var local := Vector2(jerk.dot(Vector3.UP.cross(foe.facing)), jerk.dot(foe.facing))
	_rush -= local * 0.9
	if foe.flash == 6:
		_rush.x += 0.035
	_rush.y += tilt * 0.012
	_rush = (_rush - _sway * 0.10) * 0.90
	_sway = (_sway + _rush).limit_length(0.16)
