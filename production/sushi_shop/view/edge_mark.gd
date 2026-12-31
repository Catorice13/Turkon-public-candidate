extends Control
## 传送带绕场时，正要出手的那只万一还在画面外（玩家在最远的对角），画面边上亮一枚它的颜色的小餐罩，尖头指着它。
## 镜头本来就会拉远去照顾它（party_camera.gd 的 guests），所以这个很少出现。

const PartyCamera = preload("res://players/party_camera.gd")
const Actor = preload("../../whitebox_room/view/foes/sushi.gd")
const INSET := 46.0
## 顶上是首领的血条，标记和“看得见”的范围都从它下面算起。
const TOP := 74.0

var _at := Vector2.ZERO
var _way := Vector2.RIGHT
var _tint := Color.WHITE
var _shown := 0.0


func _init() -> void:
	name = "EdgeMark"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func present(who: Node3D, camera: PartyCamera, delta: float) -> void:
	var off := false
	if who != null:
		var spot := camera.unproject_position(who.global_position + Vector3.UP * 1.3)
		var room := Rect2(0.0, TOP, size.x, size.y - TOP).grow(-10.0)
		off = not room.has_point(spot)
		if off:
			var middle := room.get_center()
			_way = (spot - middle).normalized()
			var half := room.size * 0.5 - Vector2.ONE * (INSET - 10.0)
			_at = middle + _way * minf(half.x / maxf(absf(_way.x), 0.001), half.y / maxf(absf(_way.y), 0.001))
			_tint = Actor.COLORS.get(who.def.look, Color.WHITE)
	_shown = move_toward(_shown, 1.0 if off else 0.0, delta * 6.0)
	visible = _shown > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	var a := smoothstep(0.0, 1.0, _shown)
	var side := _way.orthogonal()
	draw_colored_polygon(PackedVector2Array([_at + _way * 34.0, _at + _way * 19.0 + side * 13.0, _at + _way * 19.0 - side * 13.0]), Color(_tint, 0.95 * a))
	draw_circle(_at, 23.0, Color(0.05, 0.06, 0.09, 0.62 * a), true, -1.0, true)
	draw_circle(_at, 23.0, Color(_tint, a), false, 3.0, true)
	# 餐罩：半圆、提钮、底边。
	var dome := PackedVector2Array()
	for i in 17:
		dome.append(_at + Vector2(0, 6) + Vector2.from_angle(PI + PI * i / 16.0) * 13.0)
	draw_colored_polygon(dome, Color(_tint.lightened(0.25), 0.9 * a))
	draw_circle(_at + Vector2(0, -9), 2.6, Color(1, 1, 1, a), true, -1.0, true)
	draw_rect(Rect2(_at + Vector2(-15, 6), Vector2(30, 3)), Color(1, 1, 1, 0.95 * a))
