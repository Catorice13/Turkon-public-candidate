extends "../../room_props/prop_world.gd"
## 带扶梯的一层实体：在整层的碰撞上加扶手和中间隔板。
## 样板房没有单向门和暗门，整层地图有时照常搭。

const Ground = preload("ground.gd")
const Riser = preload("riser.gd")

var ground: Ground


func _fit_passages() -> void:
	if plan.one_way() != null:
		super._fit_passages()
	else:
		secret_open = true
	for riser in ground.risers:
		var body := _body()
		var turn := atan2(-riser.way.y, riser.way.x)
		var half: float = riser.link.width * 0.5
		for bar: Vector2 in [Vector2(0.0, Riser.DIVIDER * 2.0), Vector2(half - Riser.RAIL * 0.5, Riser.RAIL), Vector2(-half + Riser.RAIL * 0.5, Riser.RAIL)]:
			_box(body, solid(riser.place(riser.length * 0.5, bar.x)) + Vector3.UP * TALL * 0.5, Vector3(riser.length, TALL, bar.y), turn)


func restore() -> void:
	super.restore()
	if plan.one_way() == null:
		secret_open = true
