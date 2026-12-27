extends "res://floors/floor_blueprint.gd".Prop
## 样板图纸标记。一个摆设点沿自身 X 轴分成几件，合起来仍占原来的格子。
var count := 1
const Def = preload("res://floors/data/prop_def.gd")


func _init(parts: int) -> void:
	count = parts


static func pair(look: StringName, position: Vector2, turn_angle: float, size: Vector3) -> RefCounted:
	var prop := new(2)
	prop.def = Def.new()
	prop.def.look = look
	prop.def.size = size
	prop.at = position
	prop.turn = turn_angle
	return prop
