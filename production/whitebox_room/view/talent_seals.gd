extends RefCounted
## 血条旁边那一排天赋小印章：一个天赋一个字，底色是它的味。只读规则，不改规则。
## 全队共用的排成一行；要看各人血量和金币的（添、伤、休），一个人玩时直接写在这一行上，
## 几个人玩时这三枚另外画在各人自己那一栏上面。起作用的那一刻，印章亮一下。

const Battle = preload("res://combat/battle.gd")
const Fighter = preload("res://combat/fighter.gd")
const TalentDef = preload("res://combat/data/talent_def.gd")
const PAPER := Color("fbf6ea")
const INK := Color("22343a")
## 五味各自的颜色，面板和印章共用。都压过饱和度，和早市的颜料是一路。
const TINTS := {8: Color("b04a35"), 2: Color("bd6f80"), 1: Color("7d8f3a"), 4: Color("6f5644"), 16: Color("3f7288")}
const SIDE := 20.0
const GAP := 3.0
## 最下面那一行占多高。
const ROW := 27.0
const FLASH := 0.45

static var _font: SystemFont

## 天赋编号 → 还亮多久。
var _flash := {}


static func font() -> Font:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["KaiTi", "STKaiti", "Microsoft YaHei", "Noto Serif CJK SC"])
		_font.font_weight = 700
	return _font


## 随人变的那几个。
static func personal(def: TalentDef) -> bool:
	return def.hoard_step > 0 or def.low_blood > 0.0 or def.rest_rate > 0.0


## 它对这个人现在有没有在起作用。不看人的那些拿到就一直算。
static func working(def: TalentDef, fighter: Fighter) -> bool:
	if def.hoard_step > 0:
		return fighter.hoard() > 0
	if def.low_blood > 0.0:
		return fighter.alive() and fighter.desperate()
	return fighter.recovering if def.rest_rate > 0.0 else true


func present(battle: Battle, delta: float) -> void:
	for id: StringName in _flash.keys():
		_flash[id] -= delta
		if _flash[id] <= 0.0:
			_flash.erase(id)
	if battle.talents.held.is_empty():
		return
	for e: Dictionary in battle.events:
		for def in battle.talents.held:
			if _shows(def, e):
				_flash[def.id] = FLASH


## 这件事是不是它的功劳。
static func _shows(def: TalentDef, e: Dictionary) -> bool:
	match e.kind:
		&"reflect":
			return def.returns
		&"lucky_coin":
			return def.coin_chance > 0.0
		&"gold":
			return def.coins > 0 and e.get("endowed", false)
		&"guard_hit":
			return def.guard_swallows and e.bloom or def.guard_share > 0.0 and String(e.source).ends_with("/" + def.id)
		&"guard_full":
			return def.guard_share > 0.0 and String(e.source).ends_with("/" + def.id)
		&"status_bite":
			return def.lasting_crit and e.get("crit", false)
		&"status_on":
			return def.chance.has(e.status) and not e.target is Fighter
		&"weapon_skill":
			return def.cool_cut > 0.0
		&"dodge":
			return def.dodge_cut > 0.0
	return false


## 全队那一行，at 是左下角。返回占了多高，没有天赋就是 0。
func draw_row(canvas: CanvasItem, battle: Battle, at: Vector2) -> float:
	var held := battle.talents.held
	if held.is_empty():
		return 0.0
	var alone := battle.fighters.size() == 1
	var wide := GAP
	for def in held:
		wide += SIDE + GAP + (_count_wide(def, battle.fighters[0]) if alone else 0.0)
	canvas.draw_rect(Rect2(at.x, at.y - ROW, wide, SIDE + GAP * 2.0), Color(1, 1, 1, 0.55))
	var x := at.x + GAP
	for def in held:
		var on := working(def, battle.fighters[0]) if alone else true
		_seal(canvas, Vector2(x, at.y - ROW + GAP), def, on)
		x += SIDE + GAP
		if alone:
			x += _count(canvas, Vector2(x - GAP, at.y - ROW + GAP), def, battle.fighters[0])
	return ROW


## 几个人一起玩时，各人自己那几枚。at 是左下角，返回占了多高。
func draw_own(canvas: CanvasItem, battle: Battle, fighter: Fighter, at: Vector2) -> float:
	if battle.fighters.size() < 2 or not battle.talents.held.any(personal):
		return 0.0
	var mine := battle.talents.held.filter(personal)
	var wide := GAP
	for def: TalentDef in mine:
		wide += SIDE + GAP + _count_wide(def, fighter)
	canvas.draw_rect(Rect2(at.x, at.y - SIDE - GAP * 2.0, wide, SIDE + GAP * 2.0), Color(1, 1, 1, 0.55))
	var x := at.x + GAP
	for def: TalentDef in mine:
		_seal(canvas, Vector2(x, at.y - SIDE - GAP), def, working(def, fighter))
		x += SIDE + GAP + _count(canvas, Vector2(x + SIDE, at.y - SIDE - GAP), def, fighter)
	return SIDE + GAP * 2.0 + 4.0


func _seal(canvas: CanvasItem, at: Vector2, def: TalentDef, on: bool) -> void:
	stamp(canvas, Rect2(at, Vector2.ONE * SIDE), def, on, _flash.get(def.id, 0.0) / FLASH)


## “添”后面跟着的层数。
static func _count_wide(def: TalentDef, fighter: Fighter) -> float:
	return 0.0 if def.hoard_step <= 0 else 26.0


static func _count(canvas: CanvasItem, at: Vector2, def: TalentDef, fighter: Fighter) -> float:
	if def.hoard_step > 0:
		canvas.draw_string(ThemeDB.fallback_font, at + Vector2(3, 15), "×%d" % fighter.hoard(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
	return _count_wide(def, fighter)


## 一枚印章。on 是实心的，没在起作用时只剩描边；glow 是刚亮起来，从 1 到 0。
static func stamp(canvas: CanvasItem, box: Rect2, def: TalentDef, on: bool, glow := 0.0) -> void:
	var tint: Color = TINTS[def.taste]
	box = box.grow(2.5 * glow)
	if glow > 0.0:
		canvas.draw_rect(box.grow(3.0 * glow), Color(tint.lightened(0.45), 0.65 * glow))
	# 印泥盖得不匀：底下一层略大略淡，面上一层往右下偏一点点。
	if on:
		canvas.draw_rect(box, Color(tint, 0.55))
		canvas.draw_rect(Rect2(box.position + Vector2(1.0, 1.0), box.size - Vector2(1.5, 1.5)), tint.lightened(0.35 * glow))
	else:
		canvas.draw_rect(box, Color(PAPER, 0.8))
		canvas.draw_rect(box.grow(-0.75), Color(tint, 0.6), false, 1.5)
	var high := roundi(box.size.y * 0.78)
	var face := font()
	var base := box.position.y + (box.size.y + face.get_ascent(high) - face.get_descent(high)) * 0.5
	canvas.draw_string(face, Vector2(box.position.x, base), def.label, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, high, PAPER if on else Color(tint, 0.75))
