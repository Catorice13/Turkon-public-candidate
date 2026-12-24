extends CanvasLayer

const TITLE_SCENE := "res://market/title.tscn"
const BATTLE_SCENE := "res://market/battle.tscn"

@export var title_screen := false
var cover: Control
var primary_button: Button


func _ready() -> void:
	layer = 8
	process_mode = Node.PROCESS_MODE_ALWAYS
	cover = Control.new()
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.visible = title_screen
	if title_screen:
		var landscape := TextureRect.new()
		landscape.texture = load("res://market/scenery/market_title.jpg")
		landscape.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		landscape.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		landscape.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cover.add_child(landscape)
		landscape.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var wash := ColorRect.new()
	wash.color = Color("#1c302c66")
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_child(wash)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	cover.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT if title_screen else Control.PRESET_CENTER)
	card.offset_left = 72. if title_screen else -145.
	card.offset_right = 382. if title_screen else 145.
	card.offset_top = -126.
	card.offset_bottom = 126.
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("#ece8d9f7")
	paper.border_color = Color("#718981")
	paper.set_border_width_all(1)
	paper.content_margin_left = 28.
	paper.content_margin_right = 28.
	paper.content_margin_top = 24.
	paper.content_margin_bottom = 24.
	card.add_theme_stylebox_override("panel", paper)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	card.add_child(stack)
	var heading := Label.new()
	heading.text = "港雾早市" if title_screen else "暂停"
	heading.add_theme_color_override("font_color", Color("#273f38"))
	heading.add_theme_font_size_override("font_size", 36 if title_screen else 26)
	stack.add_child(heading)
	if title_screen:
		var subtitle := Label.new()
		subtitle.text = "Turkon · 移动手感试玩"
		subtitle.add_theme_color_override("font_color", Color("#516b62"))
		stack.add_child(subtitle)
		primary_button = add_button(stack, "进入早市", open_scene.bind(BATTLE_SCENE))
		add_button(stack, "退出", get_tree().quit)
		primary_button.grab_focus()
	else:
		primary_button = add_button(stack, "继续试玩", set_paused.bind(false))
		add_button(stack, "重新开始", open_scene.bind(BATTLE_SCENE))
		add_button(stack, "返回标题", open_scene.bind(TITLE_SCENE))


func add_button(parent: Control, text: String, activate: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 40.
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(activate)
	parent.add_child(button)
	return button


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel") or event.is_echo(): return
	get_viewport().set_input_as_handled()
	if title_screen:
		get_tree().quit()
	else:
		set_paused(not get_tree().paused)


func set_paused(on: bool) -> void:
	get_tree().paused = on
	cover.visible = on
	if on:
		var room := get_parent()
		room.mouse_edges.clear()
		room.dash_attack_edges.clear()
		room.dodge_buffer_ticks = 0
		room.pending_attack = false
		room.pending_release = false
		room.pending_dodge = false
		room.queued_axis = Vector3.ZERO
		room.clear_input()
		primary_button.grab_focus()
	else:
		primary_button.release_focus()


func open_scene(path: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
