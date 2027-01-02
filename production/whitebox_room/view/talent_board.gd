extends Control
## 试天赋用的面板：五味各一列，点一下拿到，再点一下收回。开着的时候游戏停住，见 room.gd。
## 只给试玩用，正式拿天赋走首领宝箱。这里拿和收都经过 battle.talents，和宝箱是同一个入口。

signal told(line: String)
signal closed

const Battle = preload("res://combat/battle.gd")
const Talents = preload("res://combat/talents.gd")
const TalentDef = preload("res://combat/data/talent_def.gd")
const All = preload("res://combat/content/talents/all.gd")
const Seals = preload("talent_seals.gd")
const CARD := Vector2(206, 88)
const GOLD_STEP := 40

var battle: Battle
var _cards := {}
var _heads := {}
var _status := Label.new()


## 一张小牌左边的印章。
class Stamp:
	extends Control
	var def: TalentDef
	var on := false

	func _init(talent: TalentDef) -> void:
		def = talent
		custom_minimum_size = Vector2(40, 40)
		size_flags_vertical = SIZE_SHRINK_BEGIN
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		Seals.stamp(self, Rect2(Vector2(1, 1), Vector2(38, 38)), def, on)


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	process_mode = PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_STOP
	hide()


func setup(world: Battle) -> void:
	battle = world
	theme = _theme()
	var shade := ColorRect.new()
	shade.color = Color(0.12, 0.15, 0.15, 0.45)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(middle)
	var page := PanelContainer.new()
	middle.add_child(page)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	page.add_child(rows)
	rows.add_child(_heading())
	rows.add_child(_columns())
	rows.add_child(_tools())
	_status.add_theme_font_size_override("font_size", 14)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(_status)


func toggle() -> void:
	visible = not visible
	if visible:
		refresh()
	else:
		closed.emit()


## 开着时别的键都不算数，免得在暂停里按出一串试玩功能。
func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return
	if event is InputEventKey and event.physical_keycode == KEY_P:
		return
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		toggle()
	get_viewport().set_input_as_handled()


# --- 摆出来 -------------------------------------------------------------

func _heading() -> Control:
	var row := HBoxContainer.new()
	var title := Label.new()
	title.text = "天赋"
	title.add_theme_font_override("font", Seals.font())
	title.add_theme_font_size_override("font_size", 24)
	row.add_child(title)
	var tip := Label.new()
	tip.text = "　全队共用。点一下拿到，再点一下收回。按 P 或 Esc 关掉，继续打。"
	tip.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(tip)
	row.add_child(_button("全部收回", _drop_all))
	return row


func _columns() -> Control:
	var out := HBoxContainer.new()
	out.add_theme_constant_override("separation", 8)
	for taste: int in Talents.TASTES:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 6)
		out.add_child(column)
		var head := Label.new()
		head.add_theme_color_override("font_color", Seals.TINTS[taste])
		head.add_theme_font_size_override("font_size", 16)
		_heads[taste] = head
		column.add_child(head)
		for def in All.ALL:
			if def.taste == taste and def.offered:
				column.add_child(_card(def))
	return out


func _card(def: TalentDef) -> Button:
	var card := Button.new()
	card.custom_minimum_size = CARD
	card.focus_mode = FOCUS_NONE
	card.toggle_mode = true
	var tint: Color = Seals.TINTS[def.taste]
	card.add_theme_stylebox_override("normal", _paper(Color("fffdf6"), Color(tint, 0.35), 1))
	card.add_theme_stylebox_override("hover", _paper(Color("ffffff"), Color(tint, 0.8), 2))
	card.add_theme_stylebox_override("pressed", _paper(Color("fffdf6").lerp(tint, 0.22), tint, 2))
	card.add_theme_stylebox_override("hover_pressed", _paper(Color("fffdf6").lerp(tint, 0.14), tint, 2))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 7)
	row.add_theme_constant_override("separation", 7)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_child(row)
	var stamp := Stamp.new(def)
	row.add_child(stamp)
	var hint := Label.new()
	hint.text = def.hint
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.size_flags_horizontal = SIZE_EXPAND_FILL
	hint.size_flags_vertical = SIZE_FILL
	hint.mouse_filter = MOUSE_FILTER_IGNORE
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_constant_override("line_spacing", 0)
	row.add_child(hint)
	card.pressed.connect(_flip.bind(def))
	_cards[def.id] = [card, stamp]
	return card


func _tools() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_button("加 %d 金币" % GOLD_STEP, _pay.bind(GOLD_STEP)))
	row.add_child(_button("扣 %d 金币" % GOLD_STEP, _pay.bind(-GOLD_STEP)))
	row.add_child(_button("扣到 40% 血（试伤）", _bleed.bind(0.4)))
	row.add_child(_button("扣到 10% 血（试休）", _bleed.bind(0.1)))
	row.add_child(_button("回满血", _bleed.bind(1.0)))
	return row


func _button(text: String, act: Callable) -> Button:
	var out := Button.new()
	out.text = text
	out.focus_mode = FOCUS_NONE
	out.pressed.connect(act)
	return out


static func _paper(fill: Color, edge: Color, wide: int) -> StyleBoxFlat:
	var out := StyleBoxFlat.new()
	out.bg_color = fill
	out.border_color = edge
	out.set_border_width_all(wide)
	out.set_corner_radius_all(3)
	out.set_content_margin_all(6)
	return out


static func _theme() -> Theme:
	var out := Theme.new()
	out.default_font_size = 14
	var page := _paper(Color("f4ecda"), Color("b9a888"), 2)
	page.set_content_margin_all(14)
	out.set_stylebox("panel", "PanelContainer", page)
	out.set_color("font_color", "Label", Seals.INK)
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		out.set_stylebox(state, "Button", _paper(Color("fffdf6") if state == "normal" else Color("ffffff"), Color("b9a888") if state == "normal" else Color("7f7058"), 1))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		out.set_color(state, "Button", Seals.INK)
	return out


# --- 点 -----------------------------------------------------------------

func _flip(def: TalentDef) -> void:
	var had := battle.talents.has(def.id)
	battle.between_steps((battle.talents.lose if had else battle.talents.gain).bind(def.id))
	told.emit("%s天赋 %s" % ["收回" if had else "拿到", def.label])
	refresh()


func _drop_all() -> void:
	battle.between_steps(func() -> void:
		for def: TalentDef in battle.talents.held.duplicate():
			battle.talents.lose(def.id))
	told.emit("收回全部天赋")
	refresh()


## 加的钱和捡到的一样走正式入口，所以“财”也会掷。
func _pay(amount: int) -> void:
	battle.between_steps(func() -> void:
		for fighter in battle.fighters:
			if amount > 0:
				battle.earn(fighter, amount, fighter.global_position)
			else:
				battle.take_gold(fighter, -amount))
	told.emit("%s %d 金币" % ["加" if amount > 0 else "扣", absi(amount)])
	refresh()


## 直接改血量，算刚受过伤，所以“休”要重新等。
func _bleed(part: float) -> void:
	battle.between_steps(func() -> void:
		for fighter in battle.fighters:
			if fighter.alive():
				fighter.hp = maxf(fighter.max_hp * part, 1.0)
				fighter.disturb())
	told.emit("血量改成 %d%%" % roundi(part * 100.0))
	refresh()


func refresh() -> void:
	var talents := battle.talents
	for id: StringName in _cards:
		_cards[id][0].set_pressed_no_signal(talents.has(id))
		_cards[id][1].on = talents.has(id)
		_cards[id][1].queue_redraw()
	var tally := talents.tally()
	for taste: int in _heads:
		_heads[taste].text = "%s　%s" % [Talents.TASTES[taste], "拿了 %d 个" % tally[taste] if tally[taste] > 0 else ""]
	var lines := PackedStringArray()
	for fighter in battle.fighters:
		var line := "%dP：血 %d / %d　护盾 %d　金币 %d" % [fighter.slot + 1, ceili(fighter.hp), roundi(fighter.max_hp), ceili(fighter.shield), fighter.gold]
		if talents.now.hoard_step > 0:
			line += "（添 %d 层，伤害 +%d%%）" % [fighter.hoard(), roundi(fighter.hoard() * talents.now.hoard_gain * 100.0)]
		lines.append(line)
	_status.text = "\n".join(lines)
