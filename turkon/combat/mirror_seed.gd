extends RefCounted
## 一颗已经放出去的水镜花生。跟着谁、停在哪、什么时候爆只由它自己算，画面照着读。

const SeedDef = preload("data/seed_def.gd")

static var _next_id := 1

var id := 0
var def: SeedDef
var victim: Node3D
var at := Vector3.ZERO
var age := 0
var action_id := 0
var strike := 0


func _init(definition: SeedDef, fighter: Node3D) -> void:
	id = _next_id
	_next_id += 1
	def = definition
	victim = fighter
	at = fighter.global_position


## 走一步，返回这一步是不是该爆了。他倒下以后就停在原地。
func step() -> bool:
	age += 1
	if not stopped() and victim.alive():
		at = victim.global_position
	return over()


func stopped() -> bool:
	return age >= def.follow_ticks


func over() -> bool:
	return age >= def.burst_tick()


## 倒影有多清楚，也是红圈合拢了几成。1 是停住。
func ripe() -> float:
	return clampf(float(age) / def.follow_ticks, 0.0, 1.0)
