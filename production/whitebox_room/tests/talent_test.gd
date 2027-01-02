extends SceneTree
## 首批天赋：每个的效果、收回后有没有复原，护盾和最大生命的账，金币，四季，多人，试玩面板。
## -- 后面写段名只跑那几段：roster life guard gold loot pace shape back blood seasons party run board rooms，不写就全跑。

const Kit = preload("kit.gd")
const Battle = Kit.Battle
const Talents = preload("res://combat/talents.gd")
const TalentDef = preload("res://combat/data/talent_def.gd")
const All = preload("res://combat/content/talents/all.gd")
const Growth = preload("res://combat/growth.gd")
const ShotDef = preload("res://combat/data/shot_def.gd")
const StrikeDef = preload("res://combat/data/strike_def.gd")
const WeaponPath = preload("res://combat/weapon_path.gd")
const Statuses = preload("res://combat/statuses.gd")
const Terrain = preload("res://combat/terrain.gd")
const Sauces = preload("res://combat/content/sauces/all.gd")
const Moves = preload("res://combat/content/moves/all.gd")
const Piles = preload("../../rewards/mint/piles.gd")
const ITEMS := "res://combat/content/items/"
const PARTS := ["roster", "life", "guard", "gold", "loot", "pace", "shape", "back", "blood", "seasons", "party", "run", "board", "rooms"]

var kit: Kit


func _initialize() -> void:
	kit = Kit.new(self)
	await physics_frame
	var asked := OS.get_cmdline_user_args()
	for part: String in PARTS:
		if (asked.is_empty() or part in asked) and has_method("_" + part):
			print(part)
			await call("_" + part)
	kit.finish("首批天赋")


func noted(b: Battle, kind: StringName) -> Array:
	return b.events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func steps(b: Battle, count: int, frame: Kit.InputFrame = null) -> Array:
	var out := []
	for i in count:
		b.step([frame] if frame != null else [])
		out.append_array(b.events)
	return out


func press(attack := false, skill := false, dodge := false) -> Kit.InputFrame:
	var f := kit.frame(Vector3.ZERO, Vector3.RIGHT)
	f.attack = attack
	f.skill = skill
	f.dodge = dodge
	return f


## 让敌人那边来一下，不管是不是刚受过伤。
func bite(f: Node3D, amount: float) -> Dictionary:
	var info := {"owner": null, "safe_ticks": 0}
	f.safe = 0
	f.battle.deal(f, f.global_position + Vector3.RIGHT, amount, 0.0, 0.0, info)
	return info


## 从 0 号玩家那边打敌人一下，返回掉了多少血。
func poke(b: Battle, foe: Node3D, raw: float, with := {}) -> float:
	var f := b.fighters[0]
	var before: float = foe.hp
	var info := {"action": 0, "strike": 0, "weapon": f.weapon.id, "source": &"melee", "owner": f, "deed": null}
	info.merge(with, true)
	b.deal(foe, f.global_position, raw, 0.0, 0.0, info)
	return before - foe.hp


# --- 名单 ---------------------------------------------------------------

func _roster() -> void:
	var b := kit.field([Kit.BAGUETTE])
	var t := b.talents
	kit.expect(All.ALL.size() == 18 and t.pool().size() == 17 and not t.pool().any(func(d: TalentDef) -> bool: return d.id == &"qing"), "一共 18 个，候选 17 个，“清”不进候选")
	var ids := {}
	var full := true
	for def in All.ALL:
		ids[def.id] = true
		full = full and def.label.length() == 1 and Talents.TASTES.has(def.taste) and def.hint.ends_with("。") and All.of(def.id) == def
	kit.expect(ids.size() == 18 and full, "名字、味和说明都齐，编号不重复")
	var count := {}
	for def in t.pool():
		count[Talents.TASTES[def.taste]] = count.get(Talents.TASTES[def.taste], 0) + 1
	kit.expect(count == {"辣": 4, "甜": 4, "酸": 3, "苦": 3, "咸": 3}, "辣 4、甜 4、酸 3、苦 3、咸 3")
	kit.expect(t.gain(&"shang") and not t.gain(&"shang") and not t.gain(&"none") and t.has(&"shang") and t.pool().size() == 16, "同名只有一个，没有的名字不算")
	kit.expect(t.tally()[8] == 1 and t.tally()[2] == 0, "能查每味持有几个")
	for id: StringName in [&"chun", &"xia", &"qiu"]:
		t.gain(id)
	kit.expect(not t.seasons(), "三季还不算集齐")
	t.gain(&"dong")
	kit.expect(t.seasons(), "春夏秋冬集齐能查到")
	t.clear()
	kit.expect(t.held.is_empty() and not t.seasons() and t.pool().size() == 17, "全部收走")

	# 一个一个拿了再收，人要和没拿过时一模一样。
	var f := b.fighters[0]
	b.step([])
	var fresh := _state(f)
	var odd := []
	for def in All.ALL:
		t.gain(def.id)
		t.lose(def.id)
		if _state(f) != fresh:
			odd.append(def.label)
	kit.expect(odd.is_empty(), "18 个各拿一次再收回，全部复原 %s" % [odd])
	for def in All.ALL:
		t.gain(def.id)
	b.step([])
	for def in All.ALL:
		t.lose(def.id)
	f.hp = f.max_hp
	kit.expect(_state(f) == fresh, "一起拿再一起收，也复原")
	b.free()


## 天赋会动到的一切，拿来前后对比。血另外管，收回护盾时本来就不补。
func _state(f: Node3D) -> Array:
	var edge = f.boons.edge(f)
	return [f.max_hp, f.shield, f.shields.layers.size(), f.gold, f.size(), f.cooldown(300), f._haste(&"combo"), f._fleet(), f.boons.status_chances(),
		f.boons.status_longer(&"burn"), f.boons.status_times(&"burn"), f.boons.status_crits(), f.resists(&"burn"), f.resists(&"freeze"), f.resists(&"poison"),
		edge.add, edge.all, edge.final, edge.crit_chance, edge.crit_damage, f.battle.spread(f, 60.0)]


# --- 最大生命 -----------------------------------------------------------

func _life() -> void:
	var b := kit.field([Kit.BAGUETTE])
	var f := b.fighters[0]
	var t := b.talents
	f.hp = 500.0
	b.step([])
	kit.expect(f.hp == 500.0, "上限没变小就不动血，哪怕血比上限高")
	f.hp = 50.0
	t.gain(&"sheng")
	kit.expect(f.max_hp == 106.0 and f.hp == 50.0, "生：上限 106，血不补")
	f.heal(999.0)
	kit.expect(f.hp == 106.0, "能回到新的上限")
	t.lose(&"sheng")
	kit.expect(f.max_hp == 100.0 and f.hp == 100.0, "收回：超出来的血压掉")
	t.gain(&"du")
	kit.expect(f.max_hp == 80.0 and f.hp == 80.0 and f.shield == 20.0, "杜：扣 20 点上限，换 20 点护盾")
	t.gain(&"sheng")
	kit.expect(f.max_hp == 86.0 and f.shield == 20.0, "之后上限再变，杜的护盾不跟着变")
	t.lose(&"sheng")
	t.lose(&"du")
	kit.expect(f.max_hp == 100.0 and f.hp == 80.0 and f.shield == 0.0, "收回杜：上限还回来，不补血")
	# 反复拿放。
	f.hp = 30.0
	t.gain(&"du")
	bite(f, 15.0)
	for i in 10:
		t.lose(&"du")
		t.gain(&"du")
	kit.expect(f.hp == 30.0 and f.shield == 5.0, "杜反复拿放十次：血还是 30，护盾还是剩的 5")
	b.triggers.hold(0, load(ITEMS + "pot_helmet.tres"))
	b.step([])
	kit.expect(f.max_hp == 60.0 and f.shield <= 25.1, "再戴锅盔护罩：上限再少 20")
	for i in 5:
		b.triggers.drop(0, &"pot_helmet")
		b.step([])
		b.triggers.hold(0, load(ITEMS + "pot_helmet.tres"))
		b.step([])
	kit.expect(f.hp == 30.0 and f.max_hp == 60.0, "护罩反复拿放：血不变")
	b.triggers.drop(0, &"pot_helmet")
	var free: Kit.Rule = load(ITEMS + "pot_helmet.tres").duplicate()
	free.shield_free = true
	b.triggers.hold(0, free)
	b.step([])
	kit.expect(f.max_hp == 80.0 and f.shields.of(&"pot_helmet") != null, "写了 shield_free 的护盾不扣上限")
	# 很低的上限也不会到 0。
	f.def = f.def.duplicate()
	f.def.max_hp = 2.0
	kit.expect(f.max_hp == 1.0, "上限最低 1")
	f.def.max_hp = 100.0
	# 复活按现在的上限算。
	t.gain(&"sheng")
	f.revive(0.5, 0)
	kit.expect(f.hp == 43.0, "复活的比例按现在的上限 86 算")
	b.free()


# --- 护盾 ---------------------------------------------------------------

func _guard() -> void:
	var b := kit.field([Kit.BAGUETTE])
	var f := b.fighters[0]
	var t := b.talents
	f.shields.put(&"a", 10.0)
	f.shields.put(&"b", 16.0)
	f.shields.put(&"c", 10.0)
	bite(f, 4.0)
	kit.expect(f.shields.of(&"b").left == 12.0 and f.shields.of(&"a").left == 10.0, "先扣剩得最多的")
	bite(f, 12.0)
	bite(f, 3.0)
	kit.expect(f.shields.of(&"a").left == 7.0 and f.shields.of(&"c").left == 10.0, "一样多时先扣先拿到的")
	bite(f, 20.0)
	kit.expect(f.shield == 0.0 and f.hp == 97.0, "没有春：打穿了接着往下扣")
	b.step([])

	t.gain(&"chun")
	f.hp = 100.0
	f.shields.drop(&"a")
	f.shields.drop(&"b")
	f.shields.drop(&"c")
	f.shields.put(&"x", 10.0)
	f.shields.put(&"y", 6.0)
	b.events.clear()
	bite(f, 4.0)
	kit.expect(f.shields.of(&"x").left == 6.0 and not noted(b, &"guard_hit")[-1].bloom, "春：没打空的那一击照常只扣护盾")
	b.events.clear()
	var info := bite(f, 90.0)
	kit.expect(f.shields.of(&"x").left == 0.0 and f.shields.of(&"y").left == 6.0 and f.hp == 100.0, "打空的那一份吃掉整整 90 点，不溢出到另一份和血")
	kit.expect(info.soaked == 90.0 and info.lost == 0.0 and noted(b, &"guard_hit")[-1].bloom and not noted(b, &"guard_hit")[-1].broken, "画面收到花开的信号，还有别的护盾时不算全破")
	info = bite(f, 90.0)
	kit.expect(f.shield == 0.0 and f.hp == 100.0 and noted(b, &"guard_hit")[-1].bloom and noted(b, &"guard_hit")[-1].broken, "多段攻击按段算：第二段再打空另一份")
	info = bite(f, 30.0)
	kit.expect(f.hp == 70.0 and info.lost == 30.0, "第三段没有护盾可破，照常扣血")
	# 持续伤害每跳也按一击算。
	f.shields.of(&"y").left = 1.0
	b.events.clear()
	f.wither(25.0)
	kit.expect(f.shield == 0.0 and f.hp == 70.0 and noted(b, &"guard_hit")[-1].bloom, "持续伤害的一跳也算一击")
	t.lose(&"chun")
	f.shields.of(&"y").left = 1.0
	f.wither(25.0)
	kit.expect(f.hp == 46.0, "收回春：又会溢出")
	b.free()

	# 杜：脱离战斗回满，打着的时候不回。
	b = kit.field([Kit.BAGUETTE])
	f = b.fighters[0]
	b.talents.gain(&"du")
	bite(f, 20.0)
	var log := steps(b, 150)
	kit.expect(is_equal_approx(f.shield, 10.0) and f.max_hp == 80.0, "杜：脱离战斗 2.5 秒回一半，用掉的护盾不还上限")
	log = steps(b, 160)
	kit.expect(f.shield == 20.0 and log.filter(func(e: Dictionary) -> bool: return e.kind == &"guard_full" and e.source == &"talent/du").size() == 1, "回满时报一次，并说明是杜的那份")
	kit.target(b, Vector3.RIGHT * 9)
	bite(f, 5.0)
	steps(b, 90)
	kit.expect(f.shield == 15.0, "场上有敌人时不回")
	b.free()


# --- 金币 ---------------------------------------------------------------

func _gold() -> void:
	var b := kit.field([Kit.BAGUETTE, Kit.CORN])
	var f := b.fighters[0]
	var t := b.talents
	t.gain(&"tian")
	var seen := []
	for gold: int in [0, 7, 8, 79, 80, 200, 999]:
		f.gold = gold
		seen.append([f.hoard(), snappedf(f.boons.edge(f).all, 0.001)])
	kit.expect(seen == [[0, 0.0], [0, 0.0], [1, 0.03], [9, 0.27], [10, 0.3], [25, 0.75], [25, 0.75]], "添：每 8 枚一层，每层 3%%，25 层封顶 %s" % [seen])
	f.gold = 80
	var foe = kit.target(b, Vector3.RIGHT * 1.5)
	var rich := poke(b, foe, 20.0)
	b.take_gold(f, 40)
	kit.expect(rich == 26.0 and poke(b, foe, 20.0) == 23.0 and f.hoard() == 5, "花掉 40 枚：层数掉到 5，伤害跟着降")
	kit.expect(b.fighters[1].hoard() == 0, "各看各的金币")
	# 出手那一刻定下来，飞着的弹不跟着变。
	t.lose(&"tian")
	kit.expect(f.boons.edge(f).all == 0.0, "收回添：加成没了")

	for one in b.fighters:
		one.gold = 10
	b.between_steps(t.gain.bind(&"kai"))
	kit.expect(b.fighters.map(func(one: Node3D) -> int: return one.gold) == [130, 130], "开：每人 120 枚")
	b.step([])
	kit.expect(noted(b, &"gold").size() == 2 and noted(b, &"gold")[0].amount == 120, "暂停时拿的，金币的画面在下一步补上")
	f.gold = 50
	t.lose(&"kai")
	kit.expect(f.gold == 0 and b.fighters[1].gold == 10, "收回开：拿回 120 枚，不够就到 0")

	# 财：每枚掷一次，不连锁。
	f.gold = 0
	t.gain(&"cai")
	b.earn(f, 4000, Vector3.ZERO)
	kit.expect(f.gold > 4650 and f.gold < 4950, "财：4000 枚掷出来多 %d 枚，约两成" % (f.gold - 4000))
	t.now.coin_chance = 1.0
	f.gold = 0
	b.events.clear()
	b.earn(f, 7, Vector3.ZERO)
	kit.expect(f.gold == 14 and noted(b, &"gold")[0].amount == 14 and noted(b, &"lucky_coin")[0].amount == 7, "必中时 7 枚正好变 14 枚，多出来的不再掷")
	t.gain(&"kai")
	kit.expect(f.gold == 134, "开给的不触发财")
	t.lose(&"kai")
	t.lose(&"cai")
	b.earn(f, 7, Vector3.ZERO)
	kit.expect(f.gold == 21, "收回财：不再多给")

	# 有钱包时，账和身上的数一致。
	var wallet := Piles.Wallet.new([5000, 0], 5)
	b.purse = wallet
	t.gain(&"cai")
	t.now.coin_chance = 1.0
	b.events.clear()
	b.earn(f, 4, Vector3.ZERO)
	kit.expect(f.gold == wallet.balance(0) and wallet.balance(0) == 17 and noted(b, &"gold")[0].amount == 12, "道具给 4 枚：多 4 枚，一起乘 150%，钱包和身上都是 17")
	t.gain(&"kai")
	kit.expect(wallet.balance(0) == 137 and f.gold == 137 and wallet.balance(1) == 125, "开给的不乘钱包加成")
	b.take_gold(f, 40)
	kit.expect(wallet.balance(0) == 97 and f.gold == 97, "扣钱也走钱包")
	t.lose(&"kai")
	kit.expect(wallet.balance(0) == 0 and f.gold == 0 and wallet.balance(1) == 5, "收回开：钱包一起扣")
	# 道具“赏金”走同一个入口。
	b.triggers.hold(0, load("res://../production/whitebox_room/items/bounty.tres"))
	b.triggers.tell(&"kill_reward", 0)
	b.triggers.settle()
	kit.expect(f.gold == wallet.balance(0) and f.gold > 0, "道具给的钱也进钱包：%d" % f.gold)
	b.free()


## 真的楼层里捡地上的币。
func _loot() -> void:
	var Floor: GDScript = load("res://../production/journey/floor.gd")
	var Loot: GDScript = Floor.Loot
	var session = Loot.Dungeon.new()
	root.add_child(session)
	var b: Battle = session.battle
	b.shared_view = false
	for slot in 2:
		var f := Kit.Fighter.new()
		f.setup(slot, Kit.BODY, Kit.WeaponInstance.new(Kit.BAGUETTE))
		b.add_fighter(f, Vector3.ZERO)
	var world = Floor.EventWorld.new()
	session.add_child(world)
	world.themes.assign([&"morning", &"mall"])
	var sheet = Floor.trip_sheet(33, false)
	Floor.Encounters.populate(sheet, world.themes)
	for job in world.jobs(sheet):
		job[1].call()
	session.enter(world)
	var wallet := Piles.Wallet.new([0, 0], 5)
	var loot = Loot.new(session, wallet)
	b.talents.gain(&"cai")
	b.talents.now.coin_chance = 1.0
	var index: int = world.battle_rooms.keys()[0]
	var at: Vector3 = world.battle_rooms[index]._arrival(b.fighters[0], [] as Array[Vector3])
	await physics_frame
	loot.scatter(index, at, 1)
	session.step([])
	loot.step()
	for i in 60:
		session.step([])
		loot.step()
	var field: Piles = loot.fields[index]
	var piece = field.pieces[0]
	piece.amount = 7
	var mine := field.drop(piece.at, 0)
	b.fighters[0].relocate(world.solid(piece.at), 90)
	session.step([])
	loot.step()
	kit.expect(not field.pieces.has(piece) and not field.pieces.has(mine), "走过去捡起来")
	kit.expect(b.fighters.map(func(f: Node3D) -> int: return f.gold) == [21, 19], "七枚的金条每个收款人各掷七次，自己的那枚只归自己掷：%s" % [b.fighters.map(func(f: Node3D) -> int: return f.gold)])
	kit.expect(b.fighters.all(func(f: Node3D) -> bool: return f.gold == wallet.balance(f.slot)), "钱包和身上一致")
	kit.expect(noted(b, &"gold").size() == 2 and noted(b, &"gold")[0].amount == 16 and noted(b, &"lucky_coin").size() == 3, "跳一次总数，多出来的另外报")
	session.queue_free()
	await process_frame


# --- 快慢 ---------------------------------------------------------------

func _pace() -> void:
	var b := kit.field([Kit.BAGUETTE])
	var f := b.fighters[0]
	var t := b.talents
	kit.expect(f.cooldown(300) == 300, "没有醒：冷却照旧")
	f.weapon.skill_wait = 200
	t.gain(&"xing")
	kit.expect(f.weapon.skill_wait == 200, "醒：正在转的不改")
	kit.expect([300, 150, 120, 80, 31, 30, 12].map(f.cooldown) == [180, 90, 60, 30, 30, 30, 12], "减四成和减 1 秒取多的，最短 0.5 秒，本来更短的不动")
	f.weapon.skill_wait = 0
	var most: int = f.weapon.recipe().skill_cooldown_ticks
	steps(b, 1, press(false, true))
	kit.expect(f.weapon.skill_span == f.cooldown(most) and f.weapon.skill_wait == f.weapon.skill_span and f.weapon.skill_ready() == 0.0, "技能出手时按新的算：%d 步变成 %d 步，界面从 0 开始涨" % [most, f.weapon.skill_span])
	steps(b, 120)
	steps(b, 1, press(false, false, true))
	kit.expect(f.dodge_cool > 30, "醒不管闪避：还要 %d 步" % f.dodge_cool)
	t.lose(&"xing")
	b.free()

	# 迅。
	var plain := _tempo(false)
	var quick := _tempo(true)
	for i in plain[0].size():
		var ratio: float = float(plain[0][i]) / quick[0][i]
		kit.expect(absf(ratio - 1.25) < 0.09, "迅：%s %d 步变成 %d 步" % [["法棍第一段", "玉米第一段", "法棍蓄力到能放"][i], plain[0][i], quick[0][i]])
	kit.expect(plain[1] == quick[1], "武器技能不加快：都是 %d 步" % plain[1])
	kit.expect(absf(quick[2] / plain[2] - 1.15) < 0.01, "走路快 15%%：40 步 %.2f 米变成 %.2f 米" % [plain[2], quick[2]])
	kit.expect(plain[3] == 40 and quick[3] == 36, "一次闪避到下一次：%d 步变成 %d 步" % [plain[3], quick[3]])


## [三种出手各几步, 技能几步, 走多远, 闪避间隔]
func _tempo(quick: bool) -> Array:
	var spans := []
	for weapon: Resource in [Kit.BAGUETTE, Kit.CORN]:
		var b := kit.field([weapon])
		if quick:
			b.talents.gain(&"xun")
		spans.append(_until_free(b, press(true)))
		b.free()
	var b := kit.field([Kit.BAGUETTE])
	if quick:
		b.talents.gain(&"xun")
	var f := b.fighters[0]
	var hold := press(true)
	hold.attack_held = true
	b.step([hold])
	hold = press()
	hold.attack_held = true
	var charged := 0
	while f.charge_ratio() < 1.0 and charged < 400:
		b.step([hold])
		charged += 1 if f.state == f.State.CHARGE else 0
	spans.append(charged)
	b.free()
	b = kit.field([Kit.BAGUETTE])
	if quick:
		b.talents.gain(&"xun")
	var skill := _until_free(b, press(false, true))
	f = b.fighters[0]
	steps(b, 40, kit.frame(Vector3.FORWARD))
	var from := f.global_position
	steps(b, 40, kit.frame(Vector3.FORWARD))
	var far := from.distance_to(f.global_position)
	steps(b, 60)
	var first := -1
	var gap := 0
	for i in 200:
		b.step([press(false, false, true)])
		if not noted(b, &"dodge").is_empty():
			if first >= 0:
				gap = i - first
				break
			first = i
	b.free()
	return [spans, skill, far, gap]


func _until_free(b: Battle, frame: Kit.InputFrame) -> int:
	b.step([frame])
	var count := 1
	while b.fighters[0].run != null and count < 600:
		b.step([])
		count += 1
	return count


# --- 形状 ---------------------------------------------------------------

func _shape() -> void:
	# 麻。
	var b := kit.field([Kit.CORN])
	var f := b.fighters[0]
	var t := b.talents
	var wide := _fan_of(b, 90.0)
	t.gain(&"ma")
	var narrow := _fan_of(b, 90.0)
	kit.expect(absf(wide - 90.0) < 0.1 and absf(narrow - 45.0) < 0.1, "麻：90° 的扇形收到 %d°" % roundi(narrow))
	kit.expect(b.spread(f, 360.0) == 360.0 and b.spread(kit.target(b, Vector3.RIGHT * 9), 90.0) == 90.0, "一圈的不收，敌人的不收")
	var edge = f.boons.edge(f)
	kit.expect(is_equal_approx(edge.crit_chance, 0.15) and is_equal_approx(edge.crit_damage, 1.8), "暴击率 15%，暴击伤害 180%")
	f.statuses.on.clear()
	b.afflict(f, &"nausea")
	kit.expect(b._stray(f) != 0.0, "反胃的偏差照旧另算")
	t.lose(&"ma")
	kit.expect(f.boons.edge(f).crit_chance == 0.0 and b.spread(f, 90.0) == 90.0, "收回麻：复原")
	b.free()

	# 长：每一招、每颗弹、每种酱、每个试招，放大的都一样多，原来的资源不动。
	var wrong := []
	var size := 1.0 + All.of(&"chang").size
	for action in _every_action():
		var before := _sizes(action)
		var big := Growth.action(action, size)
		var after := _sizes(big)
		for i in before.size():
			if not is_equal_approx(after[i], before[i] * size):
				wrong.append("%s %d" % [action.id, i])
		if _sizes(action) != before or big.origin() != action or Growth.action(action, size) != big or Growth.action(action, 1.0) != action:
			wrong.append(action.id)
		if big.total_ticks != action.total_ticks or big.strikes.size() != action.strikes.size():
			wrong.append(action.id)
	kit.expect(wrong.is_empty(), "长：%d 招的判定和弹都放大 %s 倍，原来的不动 %s" % [_every_action().size(), String.num(size), wrong])

	b = kit.field([Kit.BAGUETTE])
	f = b.fighters[0]
	t = b.talents
	f.weapon.combo_index = 2
	var reach: float = f.weapon.recipe().combo[0].strikes[0].reach
	f.weapon.combo_index = 0
	var foe = kit.target(b, Vector3.RIGHT * (reach + 0.5 + 0.35))
	steps(b, 1, press(true))
	steps(b, 60)
	var missed: bool = foe.hp == 1e6
	f.weapon.combo_index = 0
	t.gain(&"chang")
	var add: float = All.of(&"chang").gives[&"add"]
	steps(b, 1, press(true))
	steps(b, 60)
	kit.expect(missed and foe.hp < 1e6, "原来差一点够不着的，现在打得到")
	kit.expect(f.boons.edge(f).add == add, "基础数值 +%d" % roundi(add))
	kit.expect(is_equal_approx(f.size(), size), "武器模型用同一个倍数")
	t.lose(&"chang")
	kit.expect(f.size() == 1.0 and f.grown(f.weapon.recipe().skill) == f.weapon.recipe().skill, "收回长：用回原来那一份")
	b.free()

	# 玉米的弹真的变大；道具甩出来的不变。
	b = kit.field([Kit.CORN])
	f = b.fighters[0]
	b.talents.gain(&"chang")
	var pellet := ShotDef.new()
	b.triggers.hold(0, Kit.Rule.make({"id": &"toss", "on": &"attack", "effect": &"shots", "value": 1.0, "shot": pellet, "count": 1}))
	b.step([press(true)])
	var radii := {}
	for i in 30:
		b.step([])
		for shot in b.shots:
			radii[shot.def.size] = true
			if shot.def.origin() == pellet:
				kit.expect(shot.def == pellet, "道具甩出来的弹不变") if not radii.has("item") else null
				radii["item"] = true
	kit.expect(radii.has(size) and radii.has("item"), "玉米打出的弹放大了")
	b.free()


## 连发一把扇形，量出来有多宽。
func _fan_of(b: Battle, spread_deg: float) -> float:
	b.shots.clear()
	var s := StrikeDef.new()
	s.shape = StrikeDef.Shape.SHOT
	s.shot = ShotDef.new()
	s.shot_count = 5
	s.spread_deg = spread_deg
	s.reach = 0.6
	var run := Battle.AttackRun.new(Kit.CORN.recipe.combo[0], b.fighters[0])
	run.open_deed()
	run.edge = b.fighters[0].boons.edge(b.fighters[0])
	b._fire(run, s)
	var out := rad_to_deg(b.shots[0].flight.angle_to(b.shots[-1].flight))
	b.shots.clear()
	return out


func _every_action() -> Array:
	var out := []
	for weapon: Resource in [Kit.BAGUETTE, Kit.CORN]:
		out.append_array(weapon.recipe.combo)
		out.append_array([weapon.recipe.charge, weapon.recipe.skill])
	for sauce in Sauces.ALL:
		for cell in sauce.cells:
			out.append_array([cell.action, cell.full_action])
	out.append_array(Moves.ALL)
	return out.filter(func(action: Resource) -> bool: return action != null)


## 这一招里所有该跟着放大的尺寸，顺序固定。
func _sizes(action: Resource) -> Array:
	var out := []
	for s: StrikeDef in action.strikes:
		out.append_array([s.reach, s.width, s.head_width, s.head_length, s.forward_offset])
		out.append_array(_shot_sizes(s.shot))
		out.append_array(_shot_sizes(s.back_shot))
		if s.beam != null:
			out.append(s.beam.radius)
	return out


func _shot_sizes(def: ShotDef) -> Array:
	if def == null:
		return []
	return [def.radius, def.span, def.blast_radius] + _shot_sizes(def.burst_shot) + _shot_sizes(def.back_shot)


# --- 弹回去 -------------------------------------------------------------

func _back() -> void:
	var dull := []
	var tried := 0
	for action in _every_action():
		var near: bool = action.strikes.any(func(s: StrikeDef) -> bool: return s.shape != StrikeDef.Shape.SHOT)
		if not near:
			continue
		for big: bool in [false, true]:
			tried += 1
			if _returned(action, big, true) == 0:
				dull.append("%s%s" % [action.id, "（大弹）" if big else ""])
	# 番茄玉米是远程武器靠酱抡出来的，不算近战。
	kit.expect(dull.all(func(name: String) -> bool: return "corn" in name) and tried > 15, "返：试了 %d 组，近战出手都能弹回大小两种弹，弹不了的只有 %s" % [tried, dull])
	kit.expect(_returned(Kit.BAGUETTE.recipe.combo[0], false, false) == 0, "没有返也没有格挡：碰不到子弹")

	var b := kit.field([Kit.BAGUETTE])
	var f := b.fighters[0]
	b.talents.gain(&"fan")
	var foe = kit.target(b, Vector3.RIGHT * 5)
	b._launch(_slow(false, 12.0), &"foes", Vector3.RIGHT * 2.9, Vector3.LEFT, foe)
	var log := steps(b, 1, press(true))
	log.append_array(steps(b, 60))
	var back := log.filter(func(e: Dictionary) -> bool: return e.kind == &"reflect")
	var hit := log.filter(func(e: Dictionary) -> bool: return e.kind == &"hit" and e.target == foe and e.has("shot"))
	kit.expect(back.size() == 1 and f.hp == 100.0, "迎面来的弹打回去，自己没受伤")
	kit.expect(hit.size() == 1 and hit[0].owner == f and hit[0].weapon == f.weapon.id, "打回去的弹算自己的武器伤害：%.0f" % (hit[0].amount if not hit.is_empty() else 0.0))
	kit.expect(log.filter(func(e: Dictionary) -> bool: return e.kind == &"cut").is_empty(), "是弹回去，不是切碎")
	# 弹不了的照现有规则。
	for what: String in ["charge_ticks", "arc_height"]:
		var def := _slow(false, 0.01)
		def.set(what, 30 if what == "charge_ticks" else 2.0)
		b.shots.clear()
		b._launch(def, &"foes", Vector3.RIGHT * 1.6, Vector3.LEFT, foe)
		f.weapon.combo_index = 0
		steps(b, 1, press(true))
		kit.expect(steps(b, 25).filter(func(e: Dictionary) -> bool: return e.kind == &"reflect").is_empty(), "%s的弹还是弹不了" % ("原地预警" if what == "charge_ticks" else "高抛"))
	b.free()
	# 远程武器不算。
	b = kit.field([Kit.CORN])
	b.talents.gain(&"fan")
	b._launch(_slow(false, 0.01), &"foes", Vector3.RIGHT * 1.2, Vector3.LEFT, kit.target(b, Vector3.RIGHT * 9))
	steps(b, 1, press(true))
	kit.expect(steps(b, 30).filter(func(e: Dictionary) -> bool: return e.kind == &"reflect").is_empty(), "玉米弹不回去")
	b.free()


func _slow(big: bool, speed: float) -> ShotDef:
	var def := ShotDef.new()
	def.big = big
	def.speed = speed
	def.radius = 0.3 if big else 0.12
	def.life_ticks = 400
	def.damage = 8.0
	return def


## 身边摆满几乎不动的敌弹，出这一招，弹回去几颗。
func _returned(action: Resource, big: bool, gifted: bool) -> int:
	var b := kit.field([Kit.BAGUETTE if not "corn" in String(action.id) else Kit.CORN])
	var f := b.fighters[0]
	if gifted:
		b.talents.gain(&"fan")
	var foe = kit.target(b, Vector3.RIGHT * 30)
	for x in range(-5, 6):
		for z in range(-5, 6):
			var at := Vector3(x, 0, z) * 0.85
			if at.length() > 0.95:
				b._launch(_slow(big, 0.001), &"foes", at, Vector3.LEFT, foe)
	f.aim = Vector3.RIGHT
	f.facing = Vector3.RIGHT
	f.safe = 9999
	f._begin(action, &"trial")
	var count := 0
	for i in action.total_ticks + 60:
		b.step([press()])
		count += noted(b, &"reflect").size()
	b.free()
	return count


# --- 血 -----------------------------------------------------------------

func _blood() -> void:
	var b := kit.field([Kit.BAGUETTE])
	var f := b.fighters[0]
	var t := b.talents
	var foe = kit.target(b, Vector3.RIGHT * 1.5)
	t.gain(&"shang")
	var dealt := []
	for hp: float in [100.0, 50.0, 49.0, 10.0]:
		f.hp = hp
		dealt.append(poke(b, foe, 20.0))
	kit.expect(dealt == [20.0, 20.0, 27.0, 27.0], "伤：低于一半才乘 1.35，正好一半不算 %s" % [dealt])
	f.boons.give(&"test", {&"final": 0.5})
	kit.expect(poke(b, foe, 20.0) == roundf(20.0 * 1.5 * 1.35), "和别的独立系数相乘，不是相加")
	f.boons.take(&"test")
	f.hp = 45.0
	t.gain(&"du")
	kit.expect(f.max_hp == 80.0 and not f.desperate(), "上限降到 80 以后，45 点不算低于一半")
	t.lose(&"du")
	kit.expect(f.desperate(), "护盾不算血")
	t.lose(&"shang")
	kit.expect(poke(b, foe, 20.0) == 20.0, "收回伤：复原")

	t.gain(&"hen")
	kit.expect(is_equal_approx(f.boons.edge(f).crit_chance, 0.2) and f.boons.status_crits(), "恨：暴击率 20%，持续伤害能暴击")
	f.boons.give(&"test", {&"crit_damage": 3.0, &"crit_chance": 0.3})
	b.afflict(foe, &"burn", f)
	foe.statuses.on[&"burn"].left = 4000
	var seen := {}
	for e: Dictionary in steps(b, 1500):
		if e.kind == &"status_bite":
			seen[[e.amount, e.crit]] = true
	var low: float = roundf(6.0 * Statuses.of(&"burn").bite)
	kit.expect(seen.size() == 2 and seen.has([low, false]) and seen.has([roundf(6.0 * Statuses.of(&"burn").bite * 1.5), true]), "每跳各掷，固定 1.5 倍，不吃暴击伤害：%s" % [seen.keys()])
	f.boons.take(&"test")
	t.lose(&"hen")
	kit.expect(not f.boons.status_crits() and f.boons.edge(f).crit_chance == 0.0, "收回恨：复原")
	b.free()

	# 休。
	b = kit.field([Kit.BAGUETTE])
	f = b.fighters[0]
	b.talents.gain(&"xiu")
	b.triggers.hold(0, Kit.Rule.make({"id": &"when_healed", "on": &"healed", "effect": &"gold", "value": 1.0}))
	bite(f, 90.0)
	steps(b, 300)
	kit.expect(f.hp == 10.0 and not f.recovering, "休：挨打后 5 秒内不回")
	var log := steps(b, 60)
	kit.expect(f.recovering and absf(f.hp - 15.0) < 0.2, "之后每秒 5 点，平滑地回：%.2f" % f.hp)
	bite(f, 2.0)
	kit.expect(not f.recovering and noted(b, &"rest_broken").size() == 1, "挨一下就断")
	steps(b, 310)
	kit.expect(f.recovering, "再等 5 秒又开始")
	f.shields.put(&"t", 5.0)
	bite(f, 1.0)
	kit.expect(not f.recovering and f.shields.total() == 4.0, "只扣到护盾也会断")
	steps(b, 310)
	f.burn(1.0)
	b.step([])
	kit.expect(f.recovering, "自己烧血不断")
	f.wither(1.0)
	kit.expect(not f.recovering, "持续伤害会断")
	log = steps(b, 900)
	kit.expect(is_equal_approx(f.hp, 29.0) and not f.recovering, "回到三成减 1 就停：%.1f" % f.hp)
	kit.expect(f.gold == 0 and log.filter(func(e: Dictionary) -> bool: return e.kind == &"healed").is_empty(), "不触发“回血时”的道具")
	f.hp = 60.0
	steps(b, 60)
	kit.expect(f.hp == 60.0, "血比那条线高时不动")
	f.hp = 10.0
	b.talents.lose(&"xiu")
	steps(b, 60)
	kit.expect(f.hp == 10.0, "收回休：不回了")
	b.free()


# --- 四季 ---------------------------------------------------------------

func _seasons() -> void:
	var b := kit.field([Kit.CORN])
	var f := b.fighters[0]
	var t := b.talents
	var table := {
		&"dong": {"immune": [&"freeze", &"frostbite"], "longer": {&"freeze": 90, &"frostbite": 90}, "times": {&"frostbite": 1.5, &"freeze": 1.0}, "chance": {&"freeze": 0.05}},
		&"xia": {"immune": [&"burn"], "longer": {&"burn": 180}, "times": {&"burn": 1.5}, "chance": {&"burn": 0.05}},
		&"qiu": {"immune": [&"poison", &"nausea"], "longer": {&"poison": 180, &"nausea": 180}, "times": {&"poison": 1.5, &"nausea": 1.0}, "chance": {&"nausea": 0.05}},
	}
	for id: StringName in table:
		var row: Dictionary = table[id]
		var label := All.of(id).label
		for status: StringName in row.immune:
			b.afflict(f, status)
		var had: bool = row.immune.all(func(s: StringName) -> bool: return f.statuses.has(s))
		b.between_steps(t.gain.bind(id))
		kit.expect(had and f.statuses.on.is_empty(), "%s：拿到那一刻，身上已有的清掉" % label)
		b.step([])
		kit.expect(noted(b, &"status_off").size() == row.immune.size(), "画面下一步收到")
		kit.expect(row.immune.all(func(s: StringName) -> bool: return not b.afflict(f, s)), "之后挂不上")
		kit.expect(row.longer.keys().all(func(s: StringName) -> bool: return f.boons.status_longer(s) == row.longer[s])
			and row.times.keys().all(func(s: StringName) -> bool: return is_equal_approx(f.boons.status_times(s), row.times[s]))
			and f.boons.status_chances() == row.chance, "延长、倍数和 5% 几率都登记了")
		t.lose(id)
		kit.expect(f.boons.status_chances().is_empty() and b.afflict(f, row.immune[-1]), "收回%s：又会中了" % label)
		f.statuses.clear()
	# 命中真的会挂上，冻结带冻伤，反胃带中毒。
	for id: StringName in table:
		t.gain(id)
	var mob = kit.target(b, Vector3.RIGHT * 6)
	var hits := {}
	for i in 3000:
		mob.statuses.clear()
		mob.frozen = 0
		poke(b, mob, 1.0, {"source": &"ranged"})
		hits[&"freeze"] = hits.get(&"freeze", 0) + (1 if mob.frozen > 0 else 0)
		for status: StringName in mob.statuses.on:
			hits[status] = hits.get(status, 0) + 1
	kit.expect(hits.get(&"freeze", 0) > 95 and hits.get(&"burn", 0) > 95 and hits.get(&"nausea", 0) > 95 and hits.frostbite >= hits.freeze and hits.poison >= hits.nausea, "打 3000 下，三种各约 150 次：%s" % [hits])
	t.clear()

	# 浅水和火焰地。
	var wet := Node3D.new()
	b.add_child(wet)
	Terrain.lay(wet, Terrain.SHALLOWS, func(at: Vector3) -> float: return 1.0 if at.x > 50.0 else -1.0)
	Terrain.lay(wet, Terrain.FIRE, func(at: Vector3) -> float: return 1.0 if at.x < -50.0 else -1.0)
	f.global_position = Vector3(80, 0, 0)
	var dry := f._fleet()
	t.gain(&"dong")
	kit.expect(dry == 1.0 and is_equal_approx(f._fleet(), 1.2), "冬：在浅水里快两成")
	f.global_position = Vector3.ZERO
	kit.expect(f._fleet() == 1.0, "岸上不变")
	f.global_position = Vector3(-80, 0, 0)
	var burnt := b.scorched(f)
	t.gain(&"xia")
	kit.expect(burnt and not b.scorched(f), "夏：踩在火焰地上也不算被烧")
	b.free()


# --- 多人、换房、重开 ---------------------------------------------------

func _party() -> void:
	var b := kit.field([Kit.BAGUETTE, Kit.CORN])
	var one := b.fighters[0]
	var two := b.fighters[1]
	for id: StringName in [&"shang", &"tian", &"du", &"xiu", &"xing", &"sheng"]:
		b.talents.gain(id)
	one.hp = 20.0
	one.gold = 16
	kit.expect(one.desperate() and not two.desperate() and one.hoard() == 2 and two.hoard() == 0, "血量和金币各看各的")
	bite(two, 5.0)
	kit.expect(one.shield == 20.0 and two.shield == 15.0, "护盾各扣各的")
	var late := Kit.Fighter.new()
	late.setup(2, Kit.BODY, Kit.WeaponInstance.new(Kit.CORN))
	b.add_fighter(late, Vector3(60, 0, 0))
	kit.expect(late.max_hp == 85.0 and late.hp == 85.0 and late.shield == 21.0, "后加入的补上全部，杜按他进来时的上限扣，进来是满血：%d/%d，盾 %d" % [late.hp, late.max_hp, late.shield])
	b.talents.gain(&"kai")
	kit.expect(one.gold == 136 and two.gold == 120 and late.gold == 120, "开：三个人各 120")
	b.free()


func _run() -> void:
	var session := kit.open([Kit.BAGUETTE])
	var b: Battle = session.battle
	var f := b.fighters[0]
	for id: StringName in [&"du", &"chun", &"sheng", &"kai", &"chang"]:
		b.talents.gain(id)
	session.step([])
	f.relocate(session.rooms[0].global_position if session.rooms[0] is Node3D else Vector3.ZERO, 0)
	for i in 30:
		session.step([])
	kit.expect(b.talents.held.size() == 5 and f.max_hp == 86.0, "换房以后都在")
	b.triggers.hold(0, load(ITEMS + "pot_helmet.tres"))
	session.step([])
	session.restart()
	kit.expect(b.talents.held.is_empty() and f.gold == 0 and f.size() == 1.0, "重开一局全部清空")
	kit.expect(f.max_hp == 80.0 and f.hp == 80.0 and f.shield == 20.0 and f.shields.layers.size() == 1, "道具的护罩还在，按它的上限满血开局")
	b.talents.gain(&"du")
	kit.expect(f.shields.of(&"talent/du").left == 16.0, "上一局用剩的不带过来")
	kit.close(session)


# --- 试玩面板 -----------------------------------------------------------

func _board() -> void:
	var room: Node3D = load("res://../production/whitebox_room/room.tscn").instantiate()
	room.live = false
	root.add_child(room)
	room.set_physics_process(false)
	for i in 3:
		await physics_frame
	var b: Battle = room.session.battle
	var f := b.fighters[0]
	var board: Control = room.board
	var tap := func(code: Key) -> void:
		var key := InputEventKey.new()
		key.physical_keycode = code
		key.pressed = true
		root.push_input(key)
	var fresh := _state(f)
	kit.expect(not board.visible and room.hud.help.contains("P 打开天赋面板"), "平时关着，帮助里写了怎么开")
	tap.call(KEY_P)
	kit.expect(board.visible, "按 P 打开")
	var tick := b.ticks
	room._physics_process(1.0 / 60.0)
	kit.expect(b.ticks == tick, "开着的时候整间房停住")
	var foes := b.foes.size()
	tap.call(KEY_R)
	tap.call(KEY_K)
	kit.expect(b.foes.size() == foes and b.ticks == tick and board.visible, "开着时别的键不算数")
	kit.expect(board._cards.size() == 17 and not board._cards.has(&"qing"), "17 张牌，暂不进候选的“清”不摆出来")
	for def: TalentDef in All.ALL:
		if def.offered:
			board._cards[def.id][0].pressed.emit()
	kit.expect(b.talents.held.size() == 17 and board._cards.values().all(func(card: Array) -> bool: return card[0].button_pressed), "逐张点一遍，全拿到，牌都亮着")
	kit.expect(f.gold == 120, "“开”的钱当场到账")
	board._pay(40)
	kit.expect(f.gold >= 160 and f.gold % 40 == 0 or f.gold > 160, "加 40 金币走正式入口，“财”会掷")
	var before := f.gold
	board._pay(-40)
	kit.expect(f.gold == before - 40, "扣 40 金币")
	board._bleed(0.4)
	kit.expect(absf(f.hp - f.max_hp * 0.4) < 0.001 and f.desperate(), "扣到四成血，“伤”生效")
	board._drop_all()
	kit.expect(b.talents.held.is_empty() and board._cards.values().all(func(card: Array) -> bool: return not card[0].button_pressed), "全部收回，牌都暗下去")
	board._bleed(1.0)
	f.gold = 0
	tap.call(KEY_P)
	kit.expect(not board.visible, "再按 P 关掉")
	room.advance()
	f.gold = 0
	kit.expect(_state(f) == fresh, "一开一关、全拿全收，人和原来一样")
	kit.expect(not Input.is_anything_pressed() and f.run == null, "点牌不会变成出手")
	tap.call(KEY_P)
	tap.call(KEY_ESCAPE)
	kit.expect(not board.visible, "Esc 也能关")
	await _signs(room, b, f)
	room.queue_free()
	await process_frame


## 画面和声音有没有收到信号。只查状态，不出图。
func _signs(room: Node3D, b: Battle, f: Node3D) -> void:
	var fx: Node3D = room.effects.talents
	var items: Node3D = room.effects.items
	var sound: Node = room.item_sound
	sound.listening = true
	for foe in b.foes.duplicate():
		b.foes.erase(foe)
		room._drop(foe)
		foe.queue_free()
	room._dummy_wait = 1 << 30
	var said := func(key: String) -> bool: return sound.said.any(func(row: Dictionary) -> bool: return String(row.key).begins_with(key))
	# 前面试面板时已经响过一次，同一种声音要隔几步。
	for i in 6:
		room.advance()
	b.between_steps(b.talents.gain.bind(&"kai"))
	room.advance()
	kit.expect(fx._showers.has(f) and said.call("coin_rain"), "开：金币洒下来，也有声音")
	b.between_steps(b.talents.gain.bind(&"du"))
	room.advance()
	room.advance()
	kit.expect(items._glazed.has(f) and items._glazed[f].node.visible and not items._shells.values().any(func(one: RefCounted) -> bool: return one.node.visible), "杜：刚拿到时青瓷护罩拼一次，锅盔护罩不跟着亮")
	for i in 70:
		room.advance()
	kit.expect(not items._glazed[f].node.visible, "杜：拼完就看不见")
	b.between_steps(bite.bind(f, 5.0))
	room.advance()
	kit.expect(items._glazed[f].node.visible and said.call("glaze_hit"), "杜：挨打时亮被打的那一侧")
	for i in 40:
		room.advance()
	b.between_steps(bite.bind(f, f.shield))
	room.advance()
	kit.expect(items._glazed[f].broke < 0.1 and said.call("glaze_break"), "杜：打空就碎，哪怕当步就开始回")
	for i in 60:
		room.advance()
	sound.said.clear()
	b.talents.gain(&"chun")
	b.between_steps(bite.bind(f, 50.0))
	room.advance()
	kit.expect(fx._blooms.size() == 1 and said.call("spring_bloom") and not said.call("glaze_break") and items._glazed[f].broke > 1.0, "春：换成花瓣，不放普通破盾")
	for i in 90:
		room.advance()
	kit.expect(fx._blooms.is_empty() and fx._spare.size() == fx.BLOOMS, "春：花瓣散完就收")
	b.talents.gain(&"xiu")
	f.hp = f.max_hp * 0.1
	f.unhurt = b.talents.now.rest_ticks
	for i in 12:
		room.advance()
	kit.expect(f.recovering and said.call("rest_warm") and fx._warm[f].node.visible, "休：开始回血时呼出一口气，身边冒热气")
	b.between_steps(bite.bind(f, 1.0))
	for i in 40:
		room.advance()
	kit.expect(not f.recovering and not fx._warm[f].node.visible, "休：被打断，热气散掉")
	b.talents.gain(&"cai")
	b.between_steps(b.earn.bind(f, 100, f.global_position))
	room.advance()
	kit.expect(said.call("coin_extra"), "财：多的那一枚另响一声")
	var numbers: Node3D = room.effects.numbers
	var styles: Dictionary = numbers.STYLES
	kit.expect(numbers.FIERCE.keys().all(func(look: int) -> bool: return styles[numbers.FIERCE[look]][2] > styles[look][2] * 1.5), "恨：暴击的跳字比平常大一半以上")
	room.session.restart()
	kit.expect(b.talents.held.is_empty(), "重开一局，天赋清空")


## 每一间能试的房：开场预热不报错，P 打得开，17 个全拿着能正常打，重开清空。
func _rooms() -> void:
	for place: String in ["whitebox_room", "morning_boss", "morning_room", "mall_room", "sushi_shop"]:
		var room: Node3D = load("res://../production/%s/room.tscn" % place).instantiate()
		room.live = false
		root.add_child(room)
		room.set_physics_process(false)
		await physics_frame
		while "crossing" in room and room.crossing.busy:
			await physics_frame
		for i in 30:
			room.advance()
		var b: Battle = room.session.battle
		var key := InputEventKey.new()
		key.physical_keycode = KEY_P
		key.pressed = true
		room._unhandled_input(key)
		var opened: bool = room.board.visible
		for id: StringName in room.board._cards:
			room.board._cards[id][0].pressed.emit()
		room._unhandled_input(key)
		var gold: int = b.fighters[0].gold
		for i in 120:
			room.advance()
		kit.expect(opened and not room.board.visible and "P 打开天赋面板" in room.hud.help, "%s：P 开得了也关得了，提示里写着" % place)
		kit.expect(b.talents.held.size() == 17 and b.talents.seasons() and gold >= 120, "%s：17 个全拿着，推进两秒不报错" % place)
		room.session.restart()
		kit.expect(b.talents.held.is_empty() and b.fighters[0].max_hp == 100.0, "%s：重开一局清空" % place)
		room.queue_free()
		for i in 3:
			await process_frame
