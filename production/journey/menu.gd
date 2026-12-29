extends Control
## The invitation, pause and abandon prompts share hall type and keyboard/mouse focus.
signal chosen(index: int)
signal close_requested
const Bento = preload("res://journey/departure.gd")
const Display = preload("res://journey/display.gd")
const Portrait = preload("portrait.gd")
const PAPER = preload("res://hall/art/fibre.png")
const LAND = preload("res://hall/art/ink0.jpg")
const INK := Color("233e3a")
const SEAL := Color("aa3927")
const GOLD := Color("bf9557")
const CREAM := Color("f7efd9")
const FIELDS := ["追画人", "主食", "食材", "调味料"]
var bento: Bento
var display: Display
var portrait: Portrait
var font := SystemFont.new()
var cursor := 0
var buttons: Array[String] = []
var title := ""
var box := Vector2.ZERO
var areas: Array[Rect2] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	focus_mode = FOCUS_ALL
	process_mode = PROCESS_MODE_ALWAYS
	font.font_names = PackedStringArray(["STXingkai", "KaiTi", "STKaiti", "Microsoft YaHei", "Noto Serif CJK SC"])
	hide()


func invite(pack: Bento) -> void:
	bento = pack
	portrait = Portrait.new()
	add_child(portrait)
	_preview()
	_open("启程之庭", Vector2(910, 550), ["暂别", "共同入画"])


func pause_menu(preferences: Display, leave_event := false) -> void:
	display = preferences
	var choices: Array[String] = ["继续旅程", "帧率上限", "垂直同步"]
	if leave_event:
		choices.append("返回地牢")
	choices.append("放弃本局")
	_open("小憩", Vector2(510, 480 if leave_event else 412), choices)


func confirm_abandon() -> void:
	display = null
	_open("放弃本局，返回灶间？", Vector2(510, 278), ["继续旅程", "确认放弃"])


func _open(heading: String, extent: Vector2, actions: Array[String]) -> void:
	title = heading
	box = extent
	buttons = actions
	areas.clear()
	if bento:
		for i in 4:
			areas.append(Rect2(416, 109 + i * 63, 438, 55))
		areas.append(Rect2(575, 443, 279, 62))
		areas.append(Rect2(416, 443, 141, 62))
	else:
		for i in buttons.size():
			areas.append(Rect2(65, 106 + i * 68, 380, 56))
	cursor = 0
	show()
	grab_focus()
	queue_redraw()


func dismiss() -> void:
	if portrait:
		portrait.queue_free()
		portrait = null
	bento = null
	display = null
	hide()


func _preview() -> void:
	if bento.draft.guest != &"" and bento.draft.weapon != &"":
		portrait.show_guest(bento.draft.guest, bento.pools.weapon[bento.draft.weapon])


func _change(dir: int) -> void:
	if display and cursor in [1, 2]:
		if cursor == 1:
			var limits := Display.LIMITS
			display.cap = limits[wrapi(limits.find(display.cap) + dir, 0, limits.size())]
		else:
			display.sync = not display.sync
		display.apply()
		display.save()
		queue_redraw()
	if bento and cursor < 4:
		bento.change(Bento.FIELDS[cursor], dir)
		if cursor < 2:
			_preview()
		queue_redraw()


func _accept() -> void:
	if display and cursor in [1, 2]:
		_change(1)
	elif bento and cursor < 4:
		cursor += 1
		queue_redraw()
	elif bento and cursor == 5:
		close_requested.emit()
	elif not bento or bento.valid():
		chosen.emit(cursor)


func handle(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_W, KEY_UP: cursor = wrapi(cursor - 1, 0, areas.size())
			KEY_S, KEY_DOWN: cursor = (cursor + 1) % areas.size()
			KEY_TAB: cursor = wrapi(cursor + (-1 if event.shift_pressed else 1), 0, areas.size())
			KEY_A, KEY_LEFT: _change(-1)
			KEY_D, KEY_RIGHT: _change(1)
			KEY_ESCAPE: close_requested.emit()
			KEY_F, KEY_ENTER, KEY_KP_ENTER: _accept()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		close_requested.emit()
	elif event is InputEventMouseMotion or (event is InputEventMouseButton and event.pressed):
		var p: Vector2 = (event.position - size * .5) / _zoom() + box * .5
		for i in areas.size():
			if not areas[i].has_point(p):
				continue
			cursor = i
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.double_click:
				if bento and i < 4:
					_change(-1 if p.x < 602 else 1)
				elif display and i in [1, 2]:
					_change(-1 if p.x < 348 else 1)
				else:
					_accept()
			break
	else:
		return
	queue_redraw()


func _zoom() -> float:
	return minf(size.x / 990., size.y / 632.)


func _text(label: String, at: Vector2, width: float, px: int, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	draw_string(font, at, label, align, width, px, color)


func _draw() -> void:
	if areas.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("101d20ad"))
	var zoom := _zoom()
	draw_set_transform((size - box * zoom) * .5, 0., Vector2.ONE * zoom)
	var page := Rect2(Vector2.ZERO, box)
	draw_rect(page, CREAM)
	draw_texture_rect(PAPER, page, false, Color(1, .97, .87, .16))
	draw_rect(page.grow(-9), GOLD, false, 1.4)
	if bento:
		_invitation()
	else:
		_text(title, Vector2(0, 74), box.x, 36, INK)
	for i in range(4 if bento else 0, areas.size()):
		var rect := areas[i]
		var selected := cursor == i
		var label := buttons[5 - i if bento else i]
		if display and i in [1, 2]:
			var value := ("不限" if display.cap == 0 else str(display.cap)) if i == 1 else ("开" if display.sync else "关")
			var color := SEAL if selected else INK
			if selected:
				draw_rect(rect, Color("b7683020"))
			_text(label, rect.position + Vector2(14, 37), 170, 25, color, HORIZONTAL_ALIGNMENT_LEFT)
			_text(value, rect.position + Vector2(224, 37), 118, 25, color)
			_arrows(rect.position + Vector2(283, 28), 76, color)
			continue
		if bento and i == 4 and not bento.valid():
			label = "尚未备齐"
		var dye := SEAL if (bento and i == 4) or (not bento and i == areas.size() - 1) else INK
		draw_rect(rect, dye, selected, -1. if selected else 1.4)
		_text(label, rect.position + Vector2(0, rect.size.y * .5 + 10), rect.size.x, 29, CREAM if selected else dye)


func _arrows(center: Vector2, span: int, color: Color) -> void:
	for side in [-1, 1]:
		var c := center + Vector2(side * span, 0)
		draw_polyline(PackedVector2Array([c+Vector2(-side*6,-8), c, c+Vector2(-side*6,8)]), color, 2., true)


func _invitation() -> void:
	var print_area := Rect2(42, 39, 326, 470)
	draw_texture_rect(LAND, print_area, false)
	draw_rect(print_area, Color("fff2d953"))
	draw_rect(print_area.grow(4), INK, false, 3.)
	draw_rect(print_area.grow(8), GOLD, false, 1.2)
	draw_texture_rect(portrait.get_texture(), Rect2(42, 49, 326, 448), false)
	_text(title, Vector2(417, 78), 250, 43, INK, HORIZONTAL_ALIGNMENT_LEFT)
	_text("难度 · 常规", Vector2(666, 74), 181, 22, INK, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 4:
		var rect := areas[i]
		var pos := rect.position
		var key: String = Bento.FIELDS[i]
		var id: StringName = bento.draft[key]
		var value: Variant = bento.pools[key].get(id)
		var name_text: String = "待选择" if value == null else (value if i == 0 else value.label)
		var color := SEAL if cursor == i else INK
		if cursor == i:
			draw_rect(rect, Color("b7683020"))
			draw_rect(Rect2(pos, Vector2(4, rect.size.y)), SEAL)
		draw_line(pos + Vector2(0, 56), rect.end, Color("ac965f80"), 1.)
		_text(FIELDS[i], pos + Vector2(18, 37), 106, 23, color, HORIZONTAL_ALIGNMENT_LEFT)
		_text(name_text, pos + Vector2(186, 38), 211, 27, color)
		_arrows(pos + Vector2(287, 28), 126, color)
	var line := "" if bento.draft.guest == &"" else ("凭风御器" if bento.draft.guest == &"muye" else "以丝御器")
	if cursor == 1 and bento.draft.weapon != &"":
		line = bento.pools.weapon[bento.draft.weapon].recipe.skill.label
	if cursor == 2 and bento.draft.item != &"":
		line = bento.pools.item[bento.draft.item].hint
	if cursor == 3 and bento.valid():
		line = bento.pools.sauce[bento.draft.sauce].cell_for(bento.draft.weapon).action_hint
	draw_multiline_string(font, Vector2(420, 384), line, HORIZONTAL_ALIGNMENT_LEFT, 430, 18, 3, INK)
