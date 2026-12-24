extends PanelContainer

signal seasoning_requested(weapon_id: String, slot: int)
signal drop_requested
signal close_requested

const PARTS := ["前段","中段","后段"]
const INK := Color("263e35")
const INK_SHADER := preload("res://weapon_bag_ink.gdshader")
var seasoning_button := Button.new()
var slot_buttons: Dictionary = {}
var selected := false
var room: Node3D
var cards := VBoxContainer.new()
var subtitle := Label.new()
var notice := Label.new()
var food := Label.new()
var paper_effect := ShaderMaterial.new()
var opening_sweep: Tween

func setup(owner_room: Node3D) -> void:
	room = owner_room
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size.x = 590
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("e9dfb900")
	paper.shadow_color = Color("193b325e")
	paper.shadow_size = 13
	paper.shadow_offset = Vector2(0,7)
	paper.set_corner_radius_all(9)
	paper.set_content_margin_all(0)
	add_theme_stylebox_override("panel",paper)
	style_controls()
	var surface := ColorRect.new()
	paper_effect.shader = INK_SHADER
	surface.material = paper_effect
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(surface,false,Node.INTERNAL_MODE_FRONT)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var padding := MarginContainer.new()
	padding.add_theme_constant_override("margin_left",26)
	padding.add_theme_constant_override("margin_right",26)
	padding.add_theme_constant_override("margin_top",20)
	padding.add_theme_constant_override("margin_bottom",22)
	add_child(padding)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation",12)
	padding.add_child(layout)
	var heading := Label.new()
	heading.text = "行囊"
	heading.add_theme_font_size_override("font_size",33)
	heading.add_theme_color_override("font_color",INK)
	var heading_font := SystemFont.new()
	heading_font.font_names = ["KaiTi","STKaiti","SimSun"]
	heading.add_theme_font_override("font",heading_font)
	layout.add_child(heading)
	layout.add_child(subtitle)
	layout.add_child(food)
	layout.add_child(seasoning_button)
	seasoning_button.toggle_mode = true
	seasoning_button.pressed.connect(func(): selected = seasoning_button.button_pressed)
	seasoning_button.set_drag_forwarding(drag_seasoning,Callable(),Callable())
	layout.add_child(cards)
	layout.add_child(notice)
	var controls := HBoxContainer.new()
	layout.add_child(controls)
	var drop := Button.new()
	drop.text = "丢下手持武器   Q"
	drop.pressed.connect(func(): drop_requested.emit())
	controls.add_child(drop)
	var close := Button.new()
	close.text = "合上   B"
	close.pressed.connect(func(): close_requested.emit())
	controls.add_child(close)
	hide()

func paint_box(fill: Color, edge: Color) -> StyleBoxFlat:
	var tint := StyleBoxFlat.new()
	tint.bg_color = fill
	tint.border_color = edge
	tint.set_border_width_all(1)
	tint.set_corner_radius_all(5)
	tint.content_margin_left = 12
	tint.content_margin_right = 12
	tint.content_margin_top = 6
	tint.content_margin_bottom = 6
	return tint

func style_controls() -> void:
	theme = Theme.new()
	theme.default_font_size = 16
	theme.set_color("font_color","Label",INK)
	for style_name in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
		theme.set_color(style_name,"Button",INK)
	theme.set_color("font_disabled_color","Button",Color("606c61"))
	theme.set_stylebox("normal","Button",paint_box(Color("f5eed6"),Color("a99e7d")))
	theme.set_stylebox("hover","Button",paint_box(Color("e0e9d6"),Color("788c73")))
	theme.set_stylebox("pressed","Button",paint_box(Color("e6cb90"),Color("936731")))
	theme.set_stylebox("disabled","Button",paint_box(Color("dfddcd"),Color("b8b09a")))
	var focus := paint_box(Color.TRANSPARENT,Color("627d68"))
	focus.set_border_width_all(2)
	theme.set_stylebox("focus","Button",focus)

func sweep_open() -> void:
	if opening_sweep:
		opening_sweep.kill()
	paper_effect.set_shader_parameter("sweep",0.)
	opening_sweep = create_tween()
	opening_sweep.tween_method(func(t: float): paper_effect.set_shader_parameter("sweep",t),0.,1.,.46)

func sweep_slot(weapon_id: String, slot: int) -> void:
	var button: Button = slot_buttons[weapon_id][slot]
	var sheen := ColorRect.new()
	sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paint := ShaderMaterial.new()
	paint.shader = INK_SHADER
	paint.set_shader_parameter("slot_sheen",true)
	paint.set_shader_parameter("sweep",0.)
	sheen.material = paint
	button.add_child(sheen)
	sheen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sweep := sheen.create_tween()
	sweep.tween_method(func(t: float): paint.set_shader_parameter("sweep",t),0.,1.,.52)
	sweep.tween_callback(sheen.queue_free)

func drag_seasoning(_point: Vector2) -> Variant:
	var preview := Label.new()
	preview.text = "番茄吐司酱"
	set_drag_preview(preview)
	return "sauce"

func can_drop_seasoning(_point: Vector2, data: Variant) -> bool:
	return data == "sauce"

func drop_seasoning(_point: Vector2, _data: Variant, weapon_id: String, slot: int) -> void:
	seasoning_requested.emit(weapon_id,slot)

func click_slot(weapon_id: String, slot: int) -> void:
	if selected:
		seasoning_requested.emit(weapon_id,slot)
	elif room.weapon_instances[weapon_id].slot == slot:
		seasoning_requested.emit(weapon_id,-1)
	else:
		set_notice("先选中番茄吐司酱，再点部位槽。也可以直接拖入。")

func set_notice(message: String) -> void:
	notice.text = message

func refresh() -> void:
	subtitle.text = "武器  %d / 2    Tab 换武" % room.carried_weapons.size()
	food.text = "食材   %s" % (room.PANTRY[room.food_preset] if room.food_preset else "空")
	var sauce_owner: String = room.seasoned_weapon_id()
	seasoning_button.disabled = not room.can_use_seasoning()
	seasoning_button.text = "番茄吐司酱   %s" % (
		"未拾取" if not room.inventory.has("sauce") else (
		"拖入部位槽或点击选取" if sauce_owner.is_empty() else
		("已装在%s" % room.weapon_display_name(sauce_owner) if room.carried_weapons.has(sauce_owner) else "随武器留在地上")))
	seasoning_button.set_pressed_no_signal(false)
	selected = false
	notice.text = "可装配 · 备料区" if room.in_prep_area() else "调味料已锁定 · 请在入场前装配"
	for widget in cards.get_children():
		cards.remove_child(widget)
		widget.queue_free()
	slot_buttons.clear()
	for weapon_id: String in room.carried_weapons:
		var weapon: Dictionary = room.weapon_instances[weapon_id]
		var name_line := Label.new()
		name_line.text = "%s   %s   基础攻击力 %d" % [room.weapon_display_name(weapon_id),
			"手持" if weapon_id == room.active_weapon_id else "备用",room.base_for_weapon(weapon_id)]
		name_line.add_theme_color_override("font_color",Color("906135") if weapon.slot >= 0 else INK)
		cards.add_child(name_line)
		var slots := HBoxContainer.new()
		cards.add_child(slots)
		var buttons: Array[Button] = []
		for index in 3:
			var button := Button.new()
			button.text = "%s  %s" % [PARTS[index],"番茄酱" if weapon.slot == index else "空"]
			if weapon.slot == index:
				button.add_theme_stylebox_override("normal",paint_box(Color("eed6a7"),Color("a87540")))
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.custom_minimum_size.y = 34
			button.pressed.connect(click_slot.bind(weapon_id,index))
			button.set_drag_forwarding(Callable(),can_drop_seasoning,drop_seasoning.bind(weapon_id,index))
			slots.add_child(button)
			buttons.append(button)
		slot_buttons[weapon_id] = buttons
