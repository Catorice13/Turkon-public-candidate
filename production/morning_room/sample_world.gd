extends "res://floors/floor_world.gd"
## 样板房的实体。没有暗门；单向门不是走廊里的一条线，而是石埠尽头的一汪积水。

const SamplePlan = preload("sample_plan.gd")
## 积水中心离石埠尽头多远，和它的半径。
const FROM_END := 2.1
const POOL := 1.45


func _init() -> void:
	secret_open = true


func _fit_passages() -> void:
	pass


func one_way_line() -> float:
	return plan.one_way().length() - FROM_END


func pool_at() -> Vector3:
	return solid(plan.one_way().along(one_way_line())[0])


## 翻转以后站在目的地的哪里：靠近镜头的一角，整块地都在前方展开。
func landing() -> Vector3:
	return solid(Vector2(plan.rooms[plan.one_way().b].bounds.end) - Vector2(3.0, 3.0))


func restore() -> void:
	super.restore()
	secret_open = true
