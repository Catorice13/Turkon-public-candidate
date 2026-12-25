extends CanvasLayer
## 占位过场：热气从下面漫上来盖住画面，蒸笼一层层叠起来，叠满就揭开。接口见 res://crossing/crossing.gd。

const CLOSE_SECONDS := 0.4
const OPEN_SECONDS := 0.6
const TIERS := 6
const PAPER := Color("e6ebe8")
const INK := Color("22343a")

var title := ""
var words := "下一屉还在蒸…"
## 盖住了多少，1 为完全盖住。
var cover := 0.0
var progress := 0.0

var _closing := false
var _clock := 0.0
## 每一层蒸笼落下来的进度。
var _tiers := PackedFloat32Array()
var _sheet := Control.new()


func _init() -> void:
	layer = 50
	_tiers.resize(TIERS)
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_paint)
	add_child(_sheet)
	hide()


## 刚启动时还没有场景可看，直接从盖住的状态开始。
func shut() -> void:
	cover = 1.0
	_closing = true
	show()


func close() -> void:
	_closing = true
	progress = 0.0
	_tiers.fill(0.0)
	show()


func closed() -> bool:
	return cover >= 1.0


func open() -> void:
	_closing = false


func opened() -> bool:
	return not visible


## 准备过程中会发现新的工作，进度只往前走。
func show_progress(ratio: float) -> void:
	progress = maxf(progress, ratio) if ratio > 0.0 else 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	# 准备时偶尔有一帧特别长，动画照样一步步走，不跳过去。
	delta = minf(delta, 0.1)
	_clock += delta
	cover = move_toward(cover, 1.0 if _closing else 0.0, delta / (CLOSE_SECONDS if _closing else OPEN_SECONDS))
	for i in TIERS:
		if progress >= (i + 1.0) / TIERS - 0.001:
			_tiers[i] = move_toward(_tiers[i], 1.0, delta / 0.25)
	if cover <= 0.0 and not _closing:
		hide()
	_sheet.queue_redraw()


func _paint() -> void:
	var size := _sheet.size
	# 盖上时热气从下往上漫，揭开时继续往上散。
	var wave := 26.0
	var edge := (size.y + wave * 2.0) * cover
	var points := PackedVector2Array()
	for i in 25:
		var x := size.x * i / 24.0
		var ripple := sin(x * 0.018 + _clock * 2.3) * wave * 0.6 + sin(x * 0.041 - _clock * 1.7) * wave * 0.4
		points.append(Vector2(x, size.y - edge + wave + ripple if _closing else edge - wave + ripple))
	if _closing:
		points.append_array([Vector2(size.x, size.y + wave * 3.0), Vector2(0, size.y + wave * 3.0)])
	else:
		points.append_array([Vector2(size.x, -wave * 3.0), Vector2(0, -wave * 3.0)])
	if cover >= 1.0:
		_sheet.draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	elif cover > 0.0:
		_sheet.draw_colored_polygon(points, PAPER)
	var seen := clampf((cover - 0.75) * 4.0, 0.0, 1.0)
	if seen <= 0.0:
		return
	var unit := size.y / 270.0
	var foot := Vector2(size.x * 0.5, size.y * 0.66)
	_steam(foot, unit, seen)
	_ellipse(foot + Vector2(0, 9 * unit), Vector2(62, 7) * unit, Color(INK, 0.12 * seen))
	for i in TIERS:
		var t := _tiers[i]
		if t <= 0.0:
			continue
		var drop := (1.0 - ease(t, 0.4)) * -46.0
		_tier(foot + Vector2(sin(i * 2.1) * 2.0, -i * 11.0 + drop) * unit, unit, i, seen * t)
	var font := ThemeDB.fallback_font
	_sheet.draw_string(font, Vector2(0, foot.y + 40 * unit), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, roundi(17 * unit), Color(INK, seen))
	_sheet.draw_string(font, Vector2(0, foot.y + 56 * unit), words, HORIZONTAL_ALIGNMENT_CENTER, size.x, roundi(9 * unit), Color(INK, 0.6 * seen))


func _tier(at: Vector2, unit: float, i: int, alpha: float) -> void:
	var wood := Color("d3b27c") if i % 2 == 0 else Color("c39f68")
	var half := Vector2(46, 6) * unit
	_ellipse(at + Vector2(0, 5 * unit), half, Color(wood.darkened(0.18), alpha))
	_sheet.draw_rect(Rect2(at.x - half.x, at.y - 5 * unit, half.x * 2.0, 10 * unit), Color(wood, alpha))
	_ellipse(at - Vector2(0, 5 * unit), half, Color(wood.lightened(0.22), alpha))
	_ellipse(at - Vector2(0, 5 * unit), half * 0.86, Color(wood.darkened(0.10), alpha))


func _steam(foot: Vector2, unit: float, alpha: float) -> void:
	for i in 9:
		var t := fmod(_clock * 0.28 + i / 9.0, 1.0)
		var at := foot + Vector2(sin(i * 2.4 + _clock * 0.7) * (22.0 + 26.0 * t), -40.0 - 120.0 * t) * unit
		_sheet.draw_circle(at, (8.0 + 20.0 * t) * unit, Color(1, 1, 1, 0.55 * sin(t * PI) * alpha))


func _ellipse(at: Vector2, half: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 28:
		points.append(at + Vector2(cos(TAU * i / 28.0), sin(TAU * i / 28.0)) * half)
	_sheet.draw_colored_polygon(points, color)
