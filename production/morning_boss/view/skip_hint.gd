extends Control
## 苏醒演出右下角的一行小字。平时不出现，有人按攻击才亮出来，底下一条细线走满就跳过。

const Arena = preload("../arena.gd")
const WORDS := "按住攻击 跳过"
const INK := Color("22343a")

var _shown := 0.0
var _full := 0.0


func _init() -> void:
	name = "SkipHint"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func present(arena: Arena, delta: float) -> void:
	if arena.pressed > 0.0:
		_shown = 1.4
		_full = arena.pressed
	else:
		_shown = _shown - delta if arena.holding() and arena.clock < arena.marks().x - arena.CROUCH else minf(_shown, 0.15) - delta
		_full = move_toward(_full, 0.0, delta * 4.0)
	visible = _shown > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	var see := clampf(_shown / 0.3, 0.0, 1.0)
	var font := ThemeDB.fallback_font
	var at := size - Vector2(168, 34)
	draw_string_outline(font, at, WORDS, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color(1, 1, 1, 0.7 * see))
	draw_string(font, at, WORDS, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(INK, see))
	draw_rect(Rect2(at + Vector2(0, 9), Vector2(120, 3)), Color(INK, 0.18 * see))
	draw_rect(Rect2(at + Vector2(0, 9), Vector2(120 * _full, 3)), Color(INK, 0.85 * see))
