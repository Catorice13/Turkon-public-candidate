extends RefCounted
## 地上一块粘脚的东西。落地以后位置不变；丢它的人什么时候不要它了，就叫 melt()。

const GooDef = preload("data/goo_def.gd")

static var _next_id := 1

var id := 0
var def: GooDef
var owner: Node3D
## 从哪里丢出来的。
var start := Vector3.ZERO
## 铺开以后两头圆心的位置，和半边有多宽。地方不够时比定义里的窄。
var from := Vector3.ZERO
var to := Vector3.ZERO
var radius := 1.0
var age := 0
## 化了几步。负数是还没开始化。
var melting := -1


func _init(definition: GooDef) -> void:
	id = _next_id
	_next_id += 1
	def = definition
	radius = def.radius


func step() -> void:
	if melting >= 0:
		melting += 1
	else:
		age += 1


func landed() -> bool:
	return age >= def.flight_ticks


## 开始收掉。还在飞的就不会再落地。
func melt() -> void:
	melting = maxi(melting, 0)


func over() -> bool:
	return melting >= def.melt_ticks


## 现在半边有多宽。判定和画面都只读它。
func reach() -> float:
	return radius * (1.0 - smoothstep(0.0, 1.0, float(maxi(melting, 0)) / def.melt_ticks))


## 站在这里的人粘不粘脚。看脚下那一点，不看身子边缘。
func sticks(at: Vector3) -> bool:
	return landed() and Geometry3D.get_closest_point_to_segment(at, from, to).distance_to(at) <= reach()
