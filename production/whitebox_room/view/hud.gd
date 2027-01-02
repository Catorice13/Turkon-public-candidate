extends Control
## 白盒界面：血量、蓄力、技能冷却、救援进度与按键提示。

const Fighter = preload("res://combat/fighter.gd")
const Session = preload("res://rooms/floor_session.gd")
const Dots = preload("status_dots.gd")
const PoiseBar = preload("poise_bar.gd")
const FoeDef = preload("res://combat/data/foe_def.gd")
## 泗寿司各自的颜色和头上的料一致。
const Sushi = preload("foes/sushi.gd")
const Seals = preload("talent_seals.gd")
const COLORS := [Color("3f9c86"), Color("8a6cc0"), Color("d08a3a"), Color("c4566a")]
const HELP := "WASD 移动 · 鼠标瞄准 · 左键连招，按住蓄力 · 右键技能 · 空格闪避 · F 按住救援\n手柄按 Start 加入：左摇杆移动，右摇杆瞄准，RT/RB 攻击，LT/LB 技能，A 闪避，X 救援\nF2 方向键 2P 加入（小键盘 1 攻击、2 技能、3 闪避、0 救援）· C 换角色 · R 重来 · F1 隐藏提示\n1/2 换武器 · 3/4/5 换头、中、尾三个槽的酱（按住 Shift 给 2P）· 0 全部拆下 · U 同一种酱能不能重复装 · H 摆出能推动的练习靶\nT 给 1P 一套测试道具 · G 开关格挡（没有格挡道具时，近战碰不到子弹）· 走廊里的木桩可以随便打，不给奖励\nY 早市六件全拿或收回，单件：F5 尖牙夹 · F6 三角冠 · F7 春卷 · F8 茶叶蛋 · F9 护罩 · F10 双生花\nJ 1P 血量 60% → 30% → 满 · L 1P 挨一下 12 · K 1P 当场倒下（Shift+K 全员）\nF3 显示帧率 · F4 觉得不对劲时按一下，会记进日志"

var session: Session
var camera: Camera3D
var title := "白盒战斗房 · 早市底板"
var help := HELP
var help_shown := true
var show_trial_keys := true
var note := ""
## 1P 那一栏上面写的：试状态时武器命中附带哪一种。空着就不显示。
var ail := ""
## 右上角的帧率，空着就不显示。
var speed := ""
## 整个界面有多清楚。演出时淡到 0，亮回来时首领的血条跟着涨满。
var clear := 1.0
var _note_left := 0.0
var _clock := 0.0
const SLOT_NAMES := ["头", "中", "尾"]
const SHORT := {&"layers": "受伤前 10% 转移伤害", &"snow": "闪避 10% 冻结 · 250%",
	&"chocolate": "完闪转弹 · 150% · 6 秒", &"pearl": "逐弹 13% 替换 · 150%",
	&"spring_roll": "近战命中 20% 甩一圈", &"tea_egg": "闪避后，下次弹穿透反弹 +1", &"pot_helmet": "护盾 20 · 脱战恢复"}
## 锅盔色，和护罩、挡下的数字是同一种。
const CRUST := Color("d9a14c")
## [玩家, 规则] → 最近一次触发后还亮多久。
var _lit := {}
## 天赋的那一排小印章。
var seals := Seals.new()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func say(text: String) -> void:
	note = text
	_note_left = 2.4


func present(delta: float) -> void:
	_clock += delta
	_note_left -= delta
	for key: Array in _lit.keys():
		_lit[key] -= delta
		if _lit[key] <= 0.0:
			_lit.erase(key)
	for e in session.battle.events:
		if e.kind == &"trigger":
			_lit[[e.slot, e.by]] = 0.3
	seals.present(session.battle, delta)
	modulate.a = smoothstep(0.0, 1.0, clear)
	queue_redraw()


func _text(at: Vector2, text: String, size_px: int, color: Color, width := -1.0, center := false, right := false) -> void:
	var font := ThemeDB.fallback_font
	var align := HORIZONTAL_ALIGNMENT_CENTER if center else (HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT)
	draw_string_outline(font, at, text, align, width, size_px, 5, Color(1, 1, 1, 0.75))
	draw_string(font, at, text, align, width, size_px, color)


func _draw() -> void:
	if session == null or camera == null:
		return
	var ink := Color("22343a")
	# 天赋全队共用，只在最下面排一行，血条那几栏往上让。
	var lift := seals.draw_row(self, session.battle, Vector2(14.0, size.y))
	for fighter in session.battle.fighters:
		var tint: Color = COLORS[fighter.slot]
		var x := 24.0 + 236.0 * fighter.slot
		var y := size.y - 62.0 - lift
		draw_rect(Rect2(x - 10, y - 26, 222, 74), Color(1, 1, 1, 0.55))
		_text(Vector2(x, y - 6), "%dP  %s" % [fighter.slot + 1, fighter.weapon.def.label], 16, ink)
		draw_rect(Rect2(x, y + 4, 200, 12), Color(0, 0, 0, 0.18))
		draw_rect(Rect2(x, y + 4, 200 * fighter.hp / fighter.max_hp, 12), tint)
		_shield(fighter, x, y)
		var recipe := fighter.weapon.recipe()
		var ready := fighter.weapon.skill_ready()
		draw_rect(Rect2(x, y + 22, 200, 5), Color(0, 0, 0, 0.18))
		draw_rect(Rect2(x, y + 22, 200 * ready, 5), Color("e0a13c") if ready >= 1.0 else Color("b9a680"))
		for i in recipe.combo.size():
			var dot := Vector2(x + 6 + i * 16, y + 38)
			var sauce := fighter.weapon.step_sauce(i)
			if sauce != null:
				Dots.draw(self, dot, 7.0, sauce.color)
			Dots.draw(self, dot, 4.5, tint if i == fighter.weapon.combo_index else (Color(1, 1, 1, 0.55) if sauce != null else Color(0, 0, 0, 0.2)))
		_text(Vector2(x + 96, y + 43), "金币 %d" % fighter.gold, 14, Color("a8700f"), 104, false)
		var row := 0.0
		if ail != "" and fighter.slot == 0:
			row = 24.0
			draw_rect(Rect2(x - 10, y - 50, 222, 22), Color(1, 1, 1, 0.55))
			_text(Vector2(x, y - 34), ail, 14, Color("7a4a86"))
		row += seals.draw_own(self, session.battle, fighter, Vector2(x - 10.0, y - 28.0 - row))
		_items(fighter, Vector2(x, y - 40 - row - _sauces(fighter, Vector2(x, y - 34 - row))))
		_over_head(fighter, tint)
	var chiefs := session.battle.foes.filter(func(foe: Node3D) -> bool: return foe.def.rank == FoeDef.Rank.BOSS and foe.vitals.leads(foe))
	if session.battle.encounter != null:
		_party(session.battle.encounter)
	else:
		for i in chiefs.size():
			_chief(chiefs[i], i)
	for foe in session.battle.foes:
		var second: float = foe.second_bar() if foe.has_method("second_bar") else -1.0
		if foe.def.rank != FoeDef.Rank.BOSS and foe.solid() and (foe.hp < foe.def.max_hp or foe.state == foe.State.BROKEN or (second >= 0.0 and second < 1.0)) and foe.state != foe.State.ENTER:
			var at := camera.unproject_position(foe.global_position + Vector3.UP * 1.25 * maxf(foe.def.radius * 2.0, 1.0))
			draw_rect(Rect2(at.x - 26, at.y, 52, 5), Color(0, 0, 0, 0.35))
			draw_rect(Rect2(at.x - 26, at.y, 52 * foe.hp / foe.def.max_hp, 5), Color("cf4a35"))
			if second >= 0.0:
				# 锅盔的饼盾，自己一条血。
				draw_rect(Rect2(at.x - 26, at.y - 6, 52, 4), Color(0, 0, 0, 0.35))
				draw_rect(Rect2(at.x - 26, at.y - 6, 52 * second, 4), Color("d9a14c"))
			if foe.tough():
				PoiseBar.draw(self, Rect2(at.x - 26, at.y + 7, 52, 2.5), foe, _clock)
	# 打首领时上方让给血条。
	if help_shown and chiefs.is_empty():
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


## 护盾压在血条上沿，和血条同一个比例尺；空掉的部分留一道浅底。
func _shield(fighter: Fighter, x: float, y: float) -> void:
	var most := fighter.shields.most()
	if most <= 0.0:
		return
	var now := fighter.shield
	var wide := minf(200.0 * most / fighter.max_hp, 200.0)
	draw_rect(Rect2(x - 1, y, wide + 2, 7), Color("4a2e12", 0.55))
	draw_rect(Rect2(x, y + 1, wide, 5), Color(1, 1, 1, 0.35))
	draw_rect(Rect2(x, y + 1, wide * now / most, 5), CRUST)
	_text(Vector2(x + 96, y - 6), "盾 %d/%d" % [ceili(now), roundi(most)], 13, Color("8a5a1c"), 104, false, true)


## 首领：名字、血条，下面一条很细的韧性条。几个首领就往下排几组；几个身体共用一条血的只画一组。
func _chief(foe: Node3D, row: int) -> void:
	var wide := clampf(size.x * 0.46, 320.0, 680.0)
	var x := (size.x - wide) * 0.5
	var y := 46.0 + 58.0 * row
	var ink := Color("22343a")
	draw_rect(Rect2(x - 12, y - 28, wide + 24, 56), Color(1, 1, 1, 0.55))
	_text(Vector2(x, y - 8), foe.def.label, 18, ink)
	if foe.state == foe.State.BROKEN:
		_text(Vector2(x, y - 8), "破韧　伤害 ×%s" % String.num(foe.def.break_damage), 15, Color("a8700f"), wide, true)
	elif foe.state == foe.State.CHANGING:
		_text(Vector2(x, y - 8), "转换阶段", 15, Color("a8700f"), wide, true)
	elif foe.state == foe.State.CRACKED:
		_text(Vector2(x, y - 8), "破盾", 15, Color("a8700f"), wide, true)
	# 登场时血条跟着它落下来一起涨满。
	var shown: float = foe.hp_shown() / foe.def.max_hp
	if foe.state == foe.State.ENTER:
		shown *= smoothstep(0.0, 1.0, float(foe.state_ticks) / foe.ENTER_TICKS)
	shown *= smoothstep(0.2, 1.0, clear)
	draw_rect(Rect2(x, y, wide, 13), Color(0, 0, 0, 0.22))
	draw_rect(Rect2(x, y, wide * shown, 13), Color("cf4a35"))
	PoiseBar.draw(self, Rect2(x, y + 17, wide, 4), foe, _clock)


## 几只算一个首领：一人一格横排在上面，各有血条和韧性条。没上场的写着候补，下一个上来的写“下一碟”，倒下的打勾。
## 座次按名单固定，谁上谁下都不挪位置。
func _party(party: RefCounted) -> void:
	var line: Array = party.def.roster.filter(func(def: Resource) -> bool:
		return def in party.waiting or def.id in party.beaten or party.stage.any(func(one: Node3D) -> bool: return one.def == def))
	var ink := Color("22343a")
	var gap := 12.0
	var wide := minf((size.x * 0.80 - gap * (line.size() - 1)) / maxi(line.size(), 1), 330.0)
	var x := (size.x - wide * line.size() - gap * (line.size() - 1)) * 0.5
	for def: Resource in line:
		var box := Rect2(x, 14, wide, 54)
		x += wide + gap
		var on: Array = party.stage.filter(func(one: Node3D) -> bool: return one.def == def)
		draw_rect(box, Color(1, 1, 1, 0.60 if not on.is_empty() else 0.34))
		draw_rect(Rect2(box.position, Vector2(5, box.size.y)), Sushi.COLORS.get(def.look, ink) if not def.id in party.beaten else Color(ink, 0.25))
		var at := box.position + Vector2(14, 20)
		var long := wide - 26.0
		if on.is_empty():
			var out: bool = def.id in party.beaten
			_text(at, def.label, 16, Color(ink, 0.45))
			_text(at, "已击破 ✓" if out else ("下一碟" if party.waiting[0] == def else "候补"), 14, Color(ink, 0.5) if out else Color("a8700f"), long, false, true)
			draw_rect(Rect2(at.x, at.y + 8, long, 11), Color(0, 0, 0, 0.12))
			continue
		var foe: Node3D = on[0]
		_text(at, def.label, 16, ink)
		var word := _state_of(foe)
		if word[0] != "":
			_text(at, word[0], 14, word[1], long, false, true)
		var shown: float = foe.hp / def.max_hp
		if foe.state == foe.State.ENTER:
			shown *= smoothstep(0.0, 1.0, float(foe.state_ticks) / foe.ENTER_TICKS)
		draw_rect(Rect2(at.x, at.y + 8, long, 11), Color(0, 0, 0, 0.22))
		draw_rect(Rect2(at.x, at.y + 8, long * shown, 11), Color("cf4a35"))
		if party.guard() > 0.0 and not foe.covered():
			# 芒果的护盾：血条外面镶一圈芒果色。
			draw_rect(Rect2(at.x - 2, at.y + 6, long + 4, 15), Color("ffab1a"), false, 2.0)
		PoiseBar.draw(self, Rect2(at.x, at.y + 23, long, 3.5), foe, _clock)


func _state_of(foe: Node3D) -> Array:
	var gold := Color("a8700f")
	match foe.state:
		foe.State.BROKEN:
			return ["掉料 · 破韧" if foe.bare else "破韧", gold]
		foe.State.CRACKED:
			return ["掉料", gold]
		foe.State.SPENT:
			return ["转晕", gold]
		foe.State.ENTER, foe.State.OPENING:
			return ["狂暴！" if foe.enraged else "餐罩护着", Color("c4331f") if foe.enraged else Color("3f7f9c")]
	if foe.covered():
		return ["转台上 · 打不动", Color("3f7f9c")]
	if foe.enraged:
		return ["狂暴", Color("c4331f")]
	if foe.tempo > 1.0:
		return ["出手加快", Color("c4331f")]
	return ["", gold]


## 武器上装的酱，每个槽一格。返回占了多高。
## 1P 的写明这一段变成什么、附带什么，方便对照；其他人只写名字。
func _sauces(fighter: Fighter, at: Vector2) -> float:
	var weapon := fighter.weapon
	var full := fighter.slot == 0
	if not full and weapon.cells().is_empty():
		return 0.0
	var high := 0.0
	var wide := 222.0
	for sauce in weapon.sauces:
		high += 36.0 if full and sauce != null else 18.0
		if full and sauce != null:
			# 底板跟着最长的那句说明走。
			var cell := sauce.cell_for(weapon.base.id)
			for line: String in ["伤害 ×1.25　" + cell.action_hint, cell.perk_hint]:
				wide = maxf(wide, 124.0 + ThemeDB.fallback_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
	draw_rect(Rect2(at.x - 10, at.y - high, wide, high + 4), Color(1, 1, 1, 0.55))
	var ink := Color("22343a")
	var row := at.y - high + 14.0
	for i in weapon.sauces.size():
		var sauce := weapon.sauces[i]
		if sauce == null:
			var tip := "（按 %d 换酱）" % (i + 3) if full and show_trial_keys else ""
			_text(Vector2(at.x + 16, row), "%s　空%s" % [SLOT_NAMES[i], tip], 13, Color(ink, 0.6))
			row += 18.0
			continue
		var cell := sauce.cell_for(weapon.base.id)
		var fired := 0
		var glow := 0.0
		for rule in cell.rules:
			var held := session.battle.triggers.held(fighter.slot, rule.id, weapon.id)
			fired += held.fired if held != null else 0
			glow = maxf(glow, _lit.get([fighter.slot, rule.id], 0.0) / 0.3)
		Dots.draw(self, Vector2(at.x + 4, row - 5), 5.0 + 3.0 * glow, sauce.color.lerp(Color.WHITE, glow * 0.5))
		_text(Vector2(at.x + 16, row), "%s　%s" % [SLOT_NAMES[i], sauce.label], 14, ink)
		if full:
			_text(Vector2(at.x + 96, row), "伤害 ×%s　%s" % [String.num(weapon.step_power(i)), cell.action_hint], 12, Color(ink, 0.85))
			_text(Vector2(at.x + 96, row + 17), cell.perk_hint, 12, Color(ink, 0.85))
			row += 18.0
			if not cell.rules.is_empty():
				_text(Vector2(at.x + 16, row), "触发 %d 次" % fired, 12, Color("0f8378"))
		if cell.stack_max > 0:
			var layers := mini(session.battle.layers(fighter), cell.stack_max)
			for k in cell.stack_max:
				var pip := Vector2(at.x + 20 + k * 11, row - 4) if full else Vector2(at.x + 100 + k * 11, row - 5)
				Dots.draw(self, pip, 4.0, sauce.color if k < layers else Color(0, 0, 0, 0.16))
		row += 18.0
	return high + 6.0


## 持有的测试道具，从下往上排。触发时亮起，右边是累计次数。
func _items(fighter: Fighter, at: Vector2) -> void:
	# 绑在武器上的是酱的附带效果，已经写在上面那一栏。
	var held := session.battle.triggers.holdings(fighter.slot).filter(func(h: RefCounted) -> bool: return h.weapon == 0)
	if held.is_empty():
		return
	held.reverse()
	draw_rect(Rect2(at.x - 10, at.y - 20.0 * held.size() + 2, 352 if fighter.slot == 0 else 222, 20.0 * held.size() + 8), Color(1, 1, 1, 0.55))
	for i in held.size():
		var rule: Resource = held[i].rule
		var row := at - Vector2(0, 20.0 * i)
		var glow: float = _lit.get([fighter.slot, rule.id], 0.0) / 0.3
		Dots.draw(self, row + Vector2(4, -5), 4.5 + 2.0 * glow, Color(0, 0, 0, 0.2).lerp(Color("1fa396"), glow))
		_text(row + Vector2(16, 0), rule.label, 14, Color("22343a").lerp(Color("0f8378"), glow))
		if fighter.slot == 0:
			var brief := _brief(fighter, rule)
			_text(row + Vector2((118 if rule.label.length() > 6 else 104) if brief != "" else 52, 0), brief if brief != "" else rule.hint, 12, Color("22343a", 0.8))
		var times: int = held[i].changed if rule.before != &"" else held[i].fired
		if rule.revives > 0:
			# 剩几次复活。用掉了只把次数变灰，双生轮转还在。
			var rest: int = rule.revives - fighter.spent.get(rule.id, 0)
			_text(row + Vector2(300 if fighter.slot == 0 else 160, 0), "余 %d" % rest, 13, Color("0f8378") if rest > 0 else Color(0, 0, 0, 0.32))
		elif rule.on != &"" or rule.before != &"":
			_text(row + Vector2(300 if fighter.slot == 0 else 160, 0), "×%d" % times, 13, Color("0f8378"))


## 道具后面那一句，会变的数写现在是多少。没有就是空的。
static func _brief(fighter: Fighter, rule: Resource) -> String:
	if rule.grows != &"":
		return "暴击 +%d%% · 暴伤已攒 +%s%%" % [roundi(rule.gives.get(&"crit_chance", 0.0) * 100.0), String.num(fighter.boons.grown(rule.id, rule.grows) * 100.0, 1)]
	if not rule.hp_below.is_empty():
		var times: float = rule.times_at(fighter.hp, fighter.max_hp)
		return "伤害 +%d%% · 基础 +%d" % [roundi(rule.gives.get(&"all", 0.0) * times * 100.0), roundi(rule.gives.get(&"add", 0.0) * times)] if times > 0.0 else "血量低于 70% 才生效"
	if rule.revives > 0:
		return "倒下自己站起来 · 双生轮转"
	return SHORT.get(rule.id, "")


func _over_head(fighter: Fighter, tint: Color) -> void:
	var feet := camera.unproject_position(fighter.global_position)
	var head := camera.unproject_position(fighter.global_position + Vector3.UP * 2.0)
	if session.battle.fighters.size() > 1:
		_text(head + Vector2(-30, 0), "%dP" % (fighter.slot + 1), 14, tint, 60, true)
	if fighter.state == Fighter.State.CHARGE:
		var ratio := fighter.charge_ratio()
		draw_arc(feet, 30, -PI * 0.5, -PI * 0.5 + TAU, 40, Color(0, 0, 0, 0.15), 5.0, true)
		draw_arc(feet, 30, -PI * 0.5, -PI * 0.5 + TAU * ratio, 40, Color("f1a532") if ratio >= 1.0 else tint, 5.0, true)
	# 正等着自己站起来的人不画救援圈。
	if not fighter.alive() and not (session.battle.rising >= 0 and fighter.revive_rule() != null):
		var progress := 0.0
		for friend in session.battle.fighters:
			if friend.rescue_target == fighter:
				progress = float(friend.rescue_ticks) / friend.def.rescue_ticks
		draw_arc(feet, 40, -PI * 0.5, -PI * 0.5 + TAU, 48, Color(0, 0, 0, 0.25), 7.0, true)
		draw_arc(feet, 40, -PI * 0.5, -PI * 0.5 + TAU * progress, 48, Color("49b58c"), 7.0, true)
		if session.battle.rising < 0:
			_text(feet + Vector2(-110, 66), "救援中 %.1f 秒" % (5.0 * (1.0 - progress)) if progress > 0.0 else "靠近按住 F 救援", 15, Color("22343a"), 220, true)
