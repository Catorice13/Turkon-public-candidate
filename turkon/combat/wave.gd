extends RefCounted
## 一圈已经放出去的冲击波。中心从此固定，与放出者之后去哪无关。

const ShockwaveDef = preload("data/shockwave_def.gd")
const Firing = preload("triggers/firing.gd")

static var _next_id := 1

var id := 0
var def: ShockwaveDef
var team: StringName
var at := Vector3.ZERO
## 环中线离中心多远。判定和画面都只读它。
var radius := 0.0
var owner: Node3D
var action_id := 0
var source: StringName = &"melee"
var weapon_id := 0
## 由哪次触发放出来。敌人的没有。
var cause: Firing
var damage := 0.0
## 还要等几步才开始走。等着的时候打不到人，也不画。
var wait := 0
## 只有半边时朝哪边。
var way := Vector3.FORWARD
## 已经从谁身上过去了。打中、闪过都算，每人只算一次。
var passed := {}
var over := false


func _init(definition: ShockwaveDef) -> void:
	id = _next_id
	_next_id += 1
	def = definition
	radius = def.start
	damage = def.damage


## 往外走一步，返回走之前的半径。
func grow() -> float:
	var before := radius
	radius += def.speed / 60.0
	over = radius >= def.reach
	return before


## 从 before 走到现在的这一步里，环有没有扫过一个站在 point、半径 body 的人。
func sweeps(before: float, point: Vector3, body: float) -> bool:
	var away := point - at
	away.y = 0.0
	var distance := away.length()
	if def.arc_deg < 360.0 and distance > body and absf(way.signed_angle_to(away, Vector3.UP)) > deg_to_rad(def.arc_deg) * 0.5:
		return false
	return distance + body >= before - def.band * 0.5 and distance - body <= radius + def.band * 0.5
