extends RefCounted
## 全队共用的天赋名单，同名只有一个。拿到时对每名玩家各自生效，后加入的人也补上。
## 换房、换层都在，重开一局清空。拿到和收回只走这里；收回会把它做过的全部还原。
##
## 效果分三处：加在出手上的数和状态，按来源登记在各人的 boons.gd；扣最大生命换的护盾在各人的 shields.gd；
## 其余的都合在 now 里，规则走到那一步时现问，所以血量、金币一变就跟着变。

const All = preload("content/talents/all.gd")
const TalentDef = preload("data/talent_def.gd")
const Fighter = preload("fighter.gd")
## 味的编号 → 名字，和道具用同一套数。
const TASTES := {8: "辣", 2: "甜", 1: "酸", 4: "苦", 16: "咸"}
const SEASONS: Array[StringName] = [&"chun", &"xia", &"qiu", &"dong"]

var battle: Node
## 手上的，先拿到的在前。
var held: Array[TalentDef] = []
## 手上全部天赋的数加成一份。没有天赋时全是 0，可以直接问。
var now := TalentDef.new()
## 名单每变一次加一，画面靠它知道要不要重排。
var changes := 0


func _init(world: Node) -> void:
	battle = world


# --- 问 -----------------------------------------------------------------

func has(id: StringName) -> bool:
	return held.any(func(def: TalentDef) -> bool: return def.id == id)


## 现在还能选哪些。
func pool() -> Array[TalentDef]:
	return All.ALL.filter(func(def: TalentDef) -> bool: return def.offered and def not in held)


## 每种味各持有几个，没有的写 0。
func tally() -> Dictionary:
	var out := {}
	for taste: int in TASTES:
		out[taste] = 0
	for def in held:
		out[def.taste] += 1
	return out


## 春夏秋冬齐了没有。齐了以后触发什么还没定，现在只能问。
func seasons() -> bool:
	return SEASONS.all(has)


# --- 拿到和收回 ---------------------------------------------------------

## 拿到一个。没有这个天赋，或者已经有了，就什么也不做。
func gain(id: StringName) -> bool:
	var def := All.of(id)
	if def == null or has(id):
		return false
	held.append(def)
	_add_up()
	for fighter: Fighter in battle.fighters:
		_bless(fighter, def)
	return true


## 收回一个。“开”给的金币一起收回去，身上不够就收到 0；血不补。
func lose(id: StringName) -> bool:
	if not has(id):
		return false
	var def := All.of(id)
	_forget(def)
	for fighter: Fighter in battle.fighters:
		if def.coins > 0:
			battle.take_gold(fighter, def.coins)
	return true


## 新开一局：全部收走。金币另有地方清，这里不碰。
func clear() -> void:
	for def: TalentDef in held.duplicate():
		_forget(def)


## 后加入的人补上全队已经有的。进来时是满血的，补完还是满血。
func join(fighter: Fighter) -> void:
	var whole := fighter.hp >= fighter.def.max_hp
	for def in held:
		_bless(fighter, def)
	if whole:
		fighter.hp = fighter.max_hp


func _add_up() -> void:
	now = TalentDef.new()
	for def in held:
		now.add(def)
	changes += 1


func _bless(fighter: Fighter, def: TalentDef) -> void:
	var source := _source(def)
	fighter.boons.give(source, def.gives)
	fighter.boons.give_status(source, {&"longer": def.longer, &"times": def.times, &"chance": def.chance, &"immune": def.immune, &"crit": def.lasting_crit})
	for id in def.immune:
		battle.cure(fighter, id)
	if def.guard_share > 0.0:
		var share := maxf(roundf(fighter.max_hp * def.guard_share), 1.0)
		fighter.shields.put(source, share, def.guard_mend_ticks, share)
	fighter.fit_hp()
	if def.coins > 0:
		battle.endow(fighter, def.coins)


func _forget(def: TalentDef) -> void:
	held.erase(def)
	_add_up()
	var source := _source(def)
	for fighter: Fighter in battle.fighters:
		fighter.boons.take(source)
		fighter.boons.take_status(source)
		fighter.shields.drop(source)
		fighter.fit_hp()


## 在各人的加成表和护盾里叫什么名字。
static func _source(def: TalentDef) -> StringName:
	return StringName("talent/%s" % def.id)
