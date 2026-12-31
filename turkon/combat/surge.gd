extends RefCounted
## 一层横着推过全场的浪，留着一个缺口。判定和画面都只读这里。

const SurgeDef = preload("data/surge_def.gd")

static var _next_id := 1

var id := 0
var def: SurgeDef
var owner: Node3D
var action_id := 0
## 往哪边推，和它横着的方向。
var way := Vector3.FORWARD
var side := Vector3.RIGHT
## 沿着 way 量，浪现在到哪里、走到哪里为止。
var front := 0.0
var stop := 0.0
## 沿着 side 量，这道浪从哪到哪，缺口正中在哪。
var span := Vector2.ZERO
var gap := 0.0
## 前一层走过这么多步以后它才出来。
var delay := 0
var struck := {}


func _init(definition: SurgeDef) -> void:
	id = _next_id
	_next_id += 1
	def = definition


## 走一步，返回走之前到哪里。
func advance() -> float:
	var before := front
	if delay > 0:
		delay -= 1
	else:
		front += def.speed / 60.0
	return before


func out() -> bool:
	return delay <= 0


func over() -> bool:
	return front >= stop


## 这一步里浪有没有碰到站在 at 的人。缺口按身子的一半放宽，看着擦边的都算过。
func sweeps(before: float, at: Vector3, body: float) -> bool:
	if not out() or absf(at.dot(side) - gap) <= def.gap_width * 0.5:
		return false
	var along := at.dot(way)
	return along + body >= before - def.band * 0.5 and along - body <= front + def.band * 0.5
