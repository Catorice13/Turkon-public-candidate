extends RefCounted
## 地上一滩果汁。

const PoolDef = preload("data/pool_def.gd")

static var _next_id := 1

var id := 0
var def: PoolDef
var at := Vector3.ZERO
var age := 0


func _init(definition: PoolDef, where: Vector3) -> void:
	id = _next_id
	_next_id += 1
	def = definition
	at = where


func over() -> bool:
	return age >= def.last_ticks


## 看脚下那一点，不看身子边缘。
func covers(point: Vector3) -> bool:
	return Vector2(point.x - at.x, point.z - at.z).length() <= def.radius
