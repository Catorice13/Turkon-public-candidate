extends CanvasLayer
## Graybox test controls. Does not read or modify authoritative state directly.

signal request(action: String, value: int)

const WIDTH := 336.0
const BACKGROUND := Color("161e27")
const EDGE := Color("3d4d5c")
const INK := Color("eef3f0")
const MUTED := Color("adbdc8")
const ACCENT := Color("b5e2d6")
const GOLD := Color("ecc986")

var _mode_buttons: Array[Button] = []
var _fields: Dictionary = {}
var _toggles: Dictionary = {}
var _replay: Button
var _title: Label
var _eyebrow: Label
var _group_title: Label
var _mode_grid: GridContainer
var _controls: Label


func _ready() -> void:
	layer = 5
	var root := Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()

	var sidebar := Panel.new()
	sidebar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sidebar)
	sidebar.anchor_bottom = 1.0
	sidebar.offset_right = WIDTH
	var side_style := _surface(BACKGROUND, EDGE, 0, 0)
	side_style.border_width_right = 1
	sidebar.add_theme_stylebox_override("panel", side_style)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sidebar.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 19)
	margin.add_theme_constant_override("margin_bottom", 12)

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 7)
	margin.add_child(column)
	_eyebrow = _label(column, "TURKON   /   动作实验 01", 14, ACCENT)
	_title = _label(column, "灰模 · 移动手感", 28, INK)
	_label(column, "4.2 头身分件木偶  /  32° 固定机位", 14, MUTED)
	_rule(column)

	_group_title = _label(column, "试验组  /  仅切换命中段输入移速", 14, ACCENT)
	var mode_grid := _grid(column, 2)
	_mode_grid = mode_grid
	var group := ButtonGroup.new()
	var names := ["1  轻扫 A · 保速", "2  轻扫 B · 限速", "3  重扫 A · 保速", "4  重扫 B · 限速"]
	for i in names.size():
		var button := _button(mode_grid, names[i])
		button.toggle_mode = true
		button.button_group = group
		button.pressed.connect(_emit_request.bind("mode", i))
		_mode_buttons.append(button)
	_mode_buttons[0].set_pressed_no_signal(true)

	_rule(column)
	_label(column, "实时读数", 14, ACCENT)
	_field(column, "mode_label", "当前组")
	_field(column, "phase", "动作阶段")
	_field(column, "movement", "输入 / 前冲 / 外力 / 实走", 3)
	_field(column, "feet_text", "脚锚点 / 鞋底接触", 2)
	_field(column, "alignment", "接触对齐 / 实际命中", 2)
	_field(column, "timeline", "物理步 / 缓冲 / 取消", 2)
	_field(column, "last_event", "最近语义事件", 2)

	_rule(column)
	_label(column, "观察与回放", 14, ACCENT)
	var tools := _grid(column, 3)
	_add_toggle(tools, "V  特效", "effects")
	_add_toggle(tools, "F  脚点", "feet")
	_add_toggle(tools, "H  判定", "range")
	_replay = _button(tools, "P  回放")
	_replay.pressed.connect(_emit_request.bind("replay", 0))
	_button(tools, "R  重置").pressed.connect(_emit_request.bind("reset", 0))
	_button(tools, "C  导出").pressed.connect(_emit_request.bind("csv", 0))
	_field(column, "status", "记录状态", 2)

	var flex := Control.new()
	flex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(flex)
	_rule(column)
	_label(column, "WASD 移动  ·  鼠标瞄准", 15, INK)
	_controls = _label(column, "左键 / J 出手  ·  空格闪避", 15, INK)

func set_whitebox(slice := false) -> void:
	_eyebrow.text = "TURKON   /   动作实验 02"
	_title.text = "白模 · 隔空御器"
	_group_title.text = "四套法棍  /  一种回旋投掷"
	_controls.text = "左键/J 按住蓄力，松开出手"
	var labels := ["1  原版法棍", "2  升级突刺", "3  棍花", "4  蓄力砸波", "5  回旋飞饼"]
	if slice:
		_title.text = "白模 · 战斗切片"
		_group_title.text = "法棍四段与蓄力斩"
		_controls.text = "左键/J 出手 · F6 卡肉 · F7 A/B"
		labels[0] = "1  四段连招"
		labels[2] = "3  连续点刺"
		labels[3] = "4  蓄力斩"
		labels[4] = "5  重扫"
	for i in _mode_buttons.size():
		_mode_buttons[i].text = labels[i]
	var last := _button(_mode_grid, labels[-1])
	last.toggle_mode = true
	last.button_group = _mode_buttons[0].button_group
	last.pressed.connect(_emit_request.bind("variant", 4))
	_mode_buttons.append(last)


func sync(data: Dictionary) -> void:
	if _mode_buttons.is_empty():
		return
	var mode := clampi(int(data.get("mode", 0)), 0, _mode_buttons.size() - 1)
	if _mode_buttons.size() == 5:
		for i in _mode_buttons.size():
			_mode_buttons[i].set_pressed_no_signal(i == mode)
	elif not _mode_buttons[mode].button_pressed:
		_mode_buttons[mode].set_pressed_no_signal(true)
	for key in _fields:
		var field: Label = _fields[key]
		var value := str(data.get(key, "—"))
		if value.is_empty():
			value = "—"
		if field.text != value:
			field.text = value
			field.tooltip_text = value
	for key in _toggles:
		var button: Button = _toggles[key]
		button.set_pressed_no_signal(bool(data.get(key, false)))
	_replay.text = "P  停止" if bool(data.get("replaying", false)) else "P  回放"


func _emit_request(action: String, value: int) -> void:
	request.emit(action, value)


func _add_toggle(parent: Control, title: String, action: String) -> void:
	var button := _button(parent, title)
	button.toggle_mode = true
	button.toggled.connect(func(enabled: bool) -> void: request.emit(action, int(enabled)))
	_toggles[action] = button


func _field(parent: Control, key: String, title: String, max_lines: int = 1) -> void:
	var block := VBoxContainer.new()
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.add_theme_constant_override("separation", 0)
	parent.add_child(block)
	_label(block, title, 12, MUTED)
	var value := _label(block, "—", 15, GOLD if key == "last_event" else INK)
	value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if max_lines > 1:
		value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		value.max_lines_visible = max_lines
	_fields[key] = value


func _grid(parent: Control, columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	parent.add_child(grid)
	return grid


func _rule(parent: Control) -> void:
	var separator := HSeparator.new()
	separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	separator.add_theme_constant_override("separation", 8)
	separator.add_theme_stylebox_override("separator", _surface(EDGE, EDGE, 0, 0))
	parent.add_child(separator)


func _label(parent: Control, text: String, font_size: int, ink: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	parent.add_child(label)
	return label


func _button(parent: Control, text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 33.0
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(button)
	return button


func _make_theme() -> Theme:
	var theme := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "Source Han Sans SC", "WenQuanYi Zen Hei", "PingFang SC"])
	theme.default_font = font
	theme.default_font_size = 14
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_hover_color", "Button", INK)
	theme.set_color("font_pressed_color", "Button", ACCENT)
	theme.set_stylebox("normal", "Button", _surface(Color("222e3a"), EDGE, 5, 6))
	theme.set_stylebox("hover", "Button", _surface(Color("30404e"), MUTED, 5, 6))
	theme.set_stylebox("pressed", "Button", _surface(Color("234743"), ACCENT, 5, 6))
	return theme


func _surface(fill: Color, outline: Color, radius: int, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(1 if radius > 0 else 0)
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding
	style.content_margin_right = padding
	return style
