extends "../../../whitebox_room/view/numbers_view.gd"
## 会跟着地面升降的数字。

const Ground = preload("../../rules/ground.gd")

var ground: Ground
var _raw := false


func _put(at: Vector3, text: String, look: Look) -> int:
	return super(at if _raw or ground == null else ground.lifted(at), text, look)


func show_off(at: Vector3) -> void:
	_raw = true
	super.show_off(at)
	_raw = false
