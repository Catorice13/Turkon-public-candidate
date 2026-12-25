extends Control
## 白盒界面：血量、蓄力、技能冷却、救援进度与按键提示。

const Fighter = preload("res://combat/fighter.gd")
const Session = preload("res://rooms/floor_session.gd")
const COLORS := [Color("3f9c86"), Color("8a6cc0"), Color("d08a3a"), Color("c4566a")]
const HELP := "WASD 移动 · 鼠标瞄准 · 左键连招，按住蓄力 · 右键技能 · 空格闪避 · F 按住救援\n手柄按 Start 加入：左摇杆移动，右摇杆瞄准，RT/RB 攻击，LT/LB 技能，A 闪避，X 救援\nF2 方向键 2P 加入（小键盘 1 攻击、2 技能、3 闪避、0 救援）· 1/2 换武器 · C 换角色 · R 重来 · F1 隐藏提示\nT 给 1P 一套测试道具 · G 开关格挡（没有格挡道具时，近战碰不到子弹）· 走廊里的木桩可以随便打，不给奖励\nF3 显示帧率 · F4 觉得不对劲时按一下，会记进日志"

var session: Session
var camera: Camera3D
var title := "白盒战斗房 · 早市底板"
var help := HELP
var help_shown := true
var note := ""
## 右上角的帧率，空着就不显示。
var speed := ""
var _note_left := 0.0
## [玩家, 规则] → 最近一次触发后还亮多久。
var _lit := {}


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func say(text: String) -> void:
	note = text
	_note_left = 2.4


func present(delta: float) -> void:
	_note_left -= delta
	for key: Array in _lit.keys():
		_lit[key] -= delta
		if _lit[key] <= 0.0:
			_lit.erase(key)
	for e in session.battle.events:
		if e.kind == &"trigger":
			_lit[[e.slot, e.by]] = 0.3
	queue_redraw()


func _text(at: Vector2, text: String, size_px: int, color: Color, width := -1.0, center := false) -> void:
	var font := ThemeDB.fallback_font
	var align := HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	draw_string_outline(font, at, text, align, width, size_px, 5, Color(1, 1, 1, 0.75))
	draw_string(font, at, text, align, width, size_px, color)


func _draw() -> void:
	if session == null or camera == null:
		return
	var ink := Color("22343a")
	for fighter in session.battle.fighters:
		var tint: Color = COLORS[fighter.slot]
		var x := 24.0 + 236.0 * fighter.slot
		var y := size.y - 62.0
		draw_rect(Rect2(x - 10, y - 26, 222, 74), Color(1, 1, 1, 0.55))
		_text(Vector2(x, y - 6), "%dP  %s" % [fighter.slot + 1, fighter.weapon.def.label], 16, ink)
		draw_rect(Rect2(x, y + 4, 200, 12), Color(0, 0, 0, 0.18))
		draw_rect(Rect2(x, y + 4, 200 * fighter.hp / fighter.def.max_hp, 12), tint)
		var recipe := fighter.weapon.recipe()
		var ready := 1.0 - float(fighter.weapon.skill_wait) / recipe.skill_cooldown_ticks
		draw_rect(Rect2(x, y + 22, 200, 5), Color(0, 0, 0, 0.18))
		draw_rect(Rect2(x, y + 22, 200 * ready, 5), Color("e0a13c") if ready >= 1.0 else Color("b9a680"))
		for i in recipe.combo.size():
			draw_circle(Vector2(x + 6 + i * 16, y + 38), 4.5, tint if i == fighter.weapon.combo_index else Color(0, 0, 0, 0.2))
		_text(Vector2(x + 96, y + 43), "金币 %d" % fighter.gold, 14, Color("a8700f"), 104, false)
		_items(fighter, Vector2(x, y - 40))
		_over_head(fighter, tint)
	for foe in session.battle.foes:
		if foe.hp < foe.def.max_hp and foe.state != foe.State.ENTER:
			var at := camera.unproject_position(foe.global_position + Vector3.UP * 1.25 * maxf(foe.def.radius * 2.0, 1.0))
			draw_rect(Rect2(at.x - 26, at.y, 52, 5), Color(0, 0, 0, 0.35))
			draw_rect(Rect2(at.x - 26, at.y, 52 * foe.hp / foe.def.max_hp, 5), Color("cf4a35"))
	if help_shown:
		_text(Vector2(20, 26), title, 18, ink)
		var row := 48.0
		for line in help.split("\n"):
			_text(Vector2(20, row), line, 13, ink)
			row += 19.0
	if speed != "":
		draw_rect(Rect2(size.x - 216, 8, 206, 26), Color(1, 1, 1, 0.55))
		_text(Vector2(size.x - 206, 27), speed, 15, ink)
	if _note_left > 0.0:
		_text(Vector2(0, size.y * 0.20), note, 26, Color(ink, minf(_note_left * 2.0, 1.0)), size.x, true)


## 持有的测试道具，从下往上排。触发时亮起，右边是累计次数。
func _items(fighter: Fighter, at: Vector2) -> void:
	var held := session.battle.triggers.holdings(fighter.slot)
	if held.is_empty():
		return
	held.reverse()
	draw_rect(Rect2(at.x - 10, at.y - 20.0 * held.size() + 2, 352 if fighter.slot == 0 else 222, 20.0 * held.size() + 8), Color(1, 1, 1, 0.55))
	for i in held.size():
		var rule: Resource = held[i].rule
		var row := at - Vector2(0, 20.0 * i)
		var glow: float = _lit.get([fighter.slot, rule.id], 0.0) / 0.3
		draw_circle(row + Vector2(4, -5), 4.5 + 2.0 * glow, Color(0, 0, 0, 0.2).lerp(Color("1fa396"), glow))
		_text(row + Vector2(16, 0), rule.label, 14, Color("22343a").lerp(Color("0f8378"), glow))
		if fighter.slot == 0:
			_text(row + Vector2(52, 0), rule.hint, 12, Color("22343a", 0.8))
		_text(row + Vector2(300 if fighter.slot == 0 else 160, 0), "×%d" % held[i].fired, 13, Color("0f8378"))


func _over_head(fighter: Fighter, tint: Color) -> void:
	var feet := camera.unproject_position(fighter.global_position)
	var head := camera.unproject_position(fighter.global_position + Vector3.UP * 2.0)
	if session.battle.fighters.size() > 1:
		_text(head + Vector2(-30, 0), "%dP" % (fighter.slot + 1), 14, tint, 60, true)
	if fighter.state == Fighter.State.CHARGE:
		var ratio := fighter.charge_ratio()
		draw_arc(feet, 30, -PI * 0.5, -PI * 0.5 + TAU, 40, Color(0, 0, 0, 0.15), 5.0, true)
		draw_arc(feet, 30, -PI * 0.5, -PI * 0.5 + TAU * ratio, 40, Color("f1a532") if ratio >= 1.0 else tint, 5.0, true)
	if not fighter.alive():
		var progress := 0.0
		for friend in session.battle.fighters:
			if friend.rescue_target == fighter:
				progress = float(friend.rescue_ticks) / friend.def.rescue_ticks
		draw_arc(feet, 40, -PI * 0.5, -PI * 0.5 + TAU, 48, Color(0, 0, 0, 0.25), 7.0, true)
		draw_arc(feet, 40, -PI * 0.5, -PI * 0.5 + TAU * progress, 48, Color("49b58c"), 7.0, true)
		_text(feet + Vector2(-110, 66), "救援中 %.1f 秒" % (5.0 * (1.0 - progress)) if progress > 0.0 else "靠近按住 F 救援", 15, Color("22343a"), 220, true)
