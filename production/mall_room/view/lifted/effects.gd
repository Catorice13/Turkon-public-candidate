extends "../../../whitebox_room/view/effects_view.gd"
## 会跟着地面升降的飞行物、火花和光带。规则给的位置都在平面上，画之前按所在地面抬起来。

const Ground = preload("../../rules/ground.gd")
const Numbers = preload("numbers.gd")

var ground: Ground:
	set(value):
		ground = value
		numbers.ground = value
## 预热时架子已经在抬高后的位置上，不再抬。
var _raw := false


func _init() -> void:
	super()
	remove_child(numbers)
	numbers.free()
	numbers = Numbers.new()
	add_child(numbers)


func show_off(at: Vector3) -> void:
	_raw = true
	super.show_off(at)
	_raw = false


func _burst(at: Vector3, size: float, color: Color, life: float) -> void:
	super(at if _raw or ground == null else ground.lifted(at), size, color, life)


func _ribbon(from: Vector3, to: Vector3) -> void:
	if _raw or ground == null:
		super(from, to)
	else:
		super(ground.lifted(from), ground.lifted(to))


func _show_shots() -> void:
	super()
	if ground == null:
		return
	for shot in battle.shots:
		_shots[shot.id][0].global_position += Vector3.UP * ground.height(shot.at)
