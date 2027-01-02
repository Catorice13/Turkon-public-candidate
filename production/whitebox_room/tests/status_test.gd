extends SceneTree
## 五种状态：时长、跳伤、带出来的那一种、免疫、归属、减速、散射、浅水登记，以及留给天赋的接口。
## -- 后面写段名只跑那几段：time poison freeze immune everyone kill crew slow pair stray ground boons view sound rooms，不写就全跑。

const Kit = preload("kit.gd")
const Battle = Kit.Battle
const Statuses = preload("res://combat/statuses.gd")
const Damage = preload("res://combat/damage.gd")
const Terrain = preload("res://combat/terrain.gd")
const Pond = preload("../view/pond.gd")
const FoeDef = Kit.FoeDef
const Morsel = preload("res://combat/foes/morsel.gd")
const ITEMS := "res://combat/content/items/"
const CONTENT := "res://combat/content/"
const DOTS: Array[StringName] = [&"frostbite", &"burn", &"poison"]

var kit: Kit


func _initialize() -> void:
	kit = Kit.new(self)
	await physics_frame
	var asked := OS.get_cmdline_user_args()
	for part: String in ["time", "poison", "freeze", "immune", "everyone", "kill", "crew", "slow", "pair", "stray", "ground", "boons", "view", "sound", "rooms"]:
		if (asked.is_empty() or part in asked) and has_method("_" + part):
			print(part)
			await call("_" + part)
	kit.finish("五种状态")


func noted(b: Battle, kind: StringName) -> Array:
	return b.events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


## 空跑 count 步，返回每步跳伤的记录：[第几步, 哪种, 多少]。
func run_on(b: Battle, count: int) -> Array:
	var out := []
	for i in count:
		b.step([])
		for e: Dictionary in noted(b, &"status_bite"):
			out.append([i + 1, e.status, e.amount])
	return out


func of_kind(bites: Array, id: StringName) -> Array:
	return bites.filter(func(one: Array) -> bool: return one[1] == id)


# --- 时长和跳伤 ---------------------------------------------------------

func _time() -> void:
	for id in DOTS:
		var b := kit.field([Kit.CORN])
		var foe = kit.target(b, Vector3.RIGHT * 4)
		var def := Statuses.of(id)
		kit.expect(b.afflict(foe, id, b.fighters[0]) and foe.statuses.left(id) == def.ticks, "%s挂上，维持 %d 步" % [def.label, def.ticks])
		var calm := b.rng.state
		var bites := run_on(b, def.ticks + 60)
		kit.expect(bites.size() == def.ticks / def.every_ticks and bites[0][0] == def.every_ticks and bites[-1][0] == def.ticks, "每 %d 步跳一次，一共 %d 次，最后一次正好在结束那一步" % [def.every_ticks, bites.size()])
		if not def.fades:
			kit.expect(bites.all(func(one: Array) -> bool: return one[2] == maxf(roundf(15.0 * def.bite), 1.0)), "每跳是主武器基础伤害的 %d%%：%d" % [roundi(def.bite * 100), bites[0][2]])
		kit.expect(foe.statuses.on.is_empty() and b.rng.state == calm, "到时间就没了，不动敌人用的随机数")
		b.free()
	# 刷新：时间回满，跳伤的节拍不重来。
	var c := kit.field([Kit.CORN])
	var foe = kit.target(c, Vector3.RIGHT * 4)
	var burn := Statuses.of(&"burn")
	c.afflict(foe, &"burn", c.fighters[0])
	var hits := 0
	for i in 20:
		hits += run_on(c, 10).size()
		c.afflict(foe, &"burn", c.fighters[0])
	kit.expect(hits == 200 / burn.every_ticks and foe.statuses.left(&"burn") == burn.ticks and foe.statuses.on.size() == 1, "反复施加只刷新时间：不叠成两份，也不会一直拖着不跳")
	# 几个人施加同一种，用伤害高的那份。
	var d := kit.field([Kit.CORN, Kit.BAGUETTE])
	var mob = kit.target(d, Vector3.RIGHT * 4)
	d.afflict(mob, &"burn", d.fighters[1])
	d.afflict(mob, &"burn", d.fighters[0])
	d.afflict(mob, &"burn", d.fighters[1])
	kit.expect(mob.statuses.on[&"burn"].from == d.fighters[0] and is_equal_approx(mob.statuses.on[&"burn"].bite, 15.0 * burn.bite), "几个人施加同一种，留伤害高的那份，算他的")
	# 施加那一刻定下来，只吃全部伤害和独立系数。
	var e := kit.field([Kit.CORN])
	var man := e.fighters[0]
	var post = kit.target(e, Vector3.RIGHT * 4)
	man.boons.give(&"test", {&"all": 1.0, &"final": 0.5, &"weapon": 3.0, &"item": 3.0, &"shot": 3.0, &"flat": 50.0, &"crit_chance": 1.0, &"crit_damage": 2.0})
	e.afflict(post, &"burn", man)
	man.boons.take(&"test")
	var want := maxf(roundf(15.0 * burn.bite * 2.0 * 1.5), 1.0)
	var got := run_on(e, burn.every_ticks)
	kit.expect(got[0][2] == want, "一跳按施加那一刻的全部伤害和独立系数算：%d；武器、道具、投射物、固定附加和暴击都不吃" % want)
	c.free()
	d.free()
	e.free()


func _poison() -> void:
	var b := kit.field([Kit.CORN])
	var foe = kit.target(b, Vector3.RIGHT * 4)
	var def := Statuses.of(&"poison")
	b.fighters[0].boons.give(&"test", {&"all": 1.0})
	b.afflict(foe, &"poison", b.fighters[0])
	var first: float = foe.statuses.on[&"poison"].bite
	var bites := run_on(b, def.ticks)
	var n := bites.size()
	var exact := true
	for i in n:
		exact = exact and bites[i][2] == roundf(lerpf(first, 1.0, float(i) / (n - 1)) + 1e-6)
	kit.expect(exact and bites[0][2] == roundf(first) and bites[-1][2] == 1.0, "中毒一跳比一跳轻，等差递减，最后一跳是 1：%s" % [bites.map(func(one: Array) -> int: return int(one[2]))])
	# 重新施加：伤害回到起点，时间加上去，每跳递减多少重算。
	b.afflict(foe, &"poison", b.fighters[0])
	run_on(b, 150)
	var left: int = foe.statuses.left(&"poison")
	b.afflict(foe, &"poison", b.fighters[0])
	kit.expect(foe.statuses.left(&"poison") == left + def.ticks, "重新施加：剩下的时间加上新的时间")
	bites = run_on(b, left + def.ticks)
	kit.expect(bites[0][2] == roundf(first) and bites[-1][2] == 1.0 and bites.size() == (left + def.ticks) / def.every_ticks and bites[1][2] >= bites[2][2], "伤害回到起点，%d 跳以后重新降到 1" % bites.size())
	for i in 9:
		b.afflict(foe, &"poison", b.fighters[0])
	kit.expect(foe.statuses.left(&"poison") == roundi(def.ticks * def.most_times), "连着施加，总长封顶在 %d 步" % foe.statuses.left(&"poison"))
	b.free()


# --- 冻结、带出来的、免疫 -----------------------------------------------

func _freeze() -> void:
	var def := Statuses.of(&"freeze")
	for rank in 3:
		var b := kit.field([Kit.CORN])
		var foe = kit.target(b, Vector3.RIGHT * 4)
		foe.def.rank = rank
		var done := b.afflict(foe, &"freeze", b.fighters[0])
		var long: int = [def.ticks, def.elite_ticks, 0][rank]
		kit.expect(done == (rank < 2) and foe.frozen == long and foe.statuses.has(&"frostbite"), ["普通敌人", "精英", "首领"][rank] + "：冻结 %d 步，都带着冻伤" % long)
		b.free()
	var c := kit.field([Kit.CORN])
	var mob = kit.target(c, Vector3.RIGHT * 4)
	c.afflict(mob, &"freeze", c.fighters[0])
	var ice := 0
	while mob.frozen > 0:
		c.step([])
		ice += 1
	kit.expect(ice == def.ticks and mob.statuses.has(&"frostbite"), "冻结和冻伤各算各的时间：冻满 %d 步解冻，冻伤还在" % ice)
	c.step([])
	var left: int = mob.statuses.left(&"frostbite")
	kit.expect(not c.afflict(mob, &"freeze", c.fighters[0]) and mob.frozen == 0 and mob.statuses.left(&"frostbite") > left, "刚解冻不能再冻，冻伤照常刷新")
	run_on(c, def.guard_ticks)
	kit.expect(c.afflict(mob, &"freeze", c.fighters[0]) and mob.frozen == def.ticks, "过了 %d 步又能冻" % def.guard_ticks)
	var total := 0
	while mob.frozen > 0 and total < 2000:
		c.step([])
		total += 1
		c.afflict(mob, &"freeze", c.fighters[0])
	kit.expect(total <= roundi(def.ticks * def.most_times) + 1, "一直施加也冻不死：最多连着 %d 步" % total)
	# 反胃带中毒。
	c.afflict(mob, &"nausea", c.fighters[0])
	kit.expect(mob.statuses.has(&"nausea") and mob.statuses.has(&"poison"), "反胃一定带着中毒")
	c.free()
	# 冰冰冰：打首领只有冻伤。
	var d := kit.field([Kit.BAGUETTE])
	var chief = kit.target(d, Vector3.RIGHT * 5, 300)
	chief.def.rank = FoeDef.Rank.BOSS
	var rule: Kit.Rule = load(ITEMS + "snow.tres").duplicate()
	rule.chance = 1.0
	d.triggers.hold(0, rule)
	var frame := kit.frame(Vector3.LEFT)
	frame.dodge = true
	d.step([frame])
	run_on(d, 40)
	kit.expect(chief.hp < 300 and chief.frozen == 0 and chief.statuses.has(&"frostbite"), "冰冰冰砸中首领：只有冻伤")
	d.free()
	# 锅盔举着盾：冰留在盾上，冻伤也进不了身子。
	var e := kit.field([Kit.CORN])
	var guokui = e.add_foe(load(CONTENT + "guokui.tres"), Vector3.RIGHT * 4)
	guokui.state = guokui.State.ROAM
	guokui.facing = Vector3.LEFT
	e.deal(guokui, Vector3.ZERO, 5.0, 0.0, 0.0, {"action": 0, "strike": -1, "weapon": 0, "source": &"ranged", "owner": e.fighters[0], "deed": null, "contact": guokui.global_position + Vector3.LEFT, "afflicts": [&"freeze"]})
	kit.expect(guokui.plate_ice > 0 and guokui.frozen == 0 and guokui.statuses.on.is_empty(), "锅盔用盾挡下：只冻盾，身上没有冻伤")
	e.deal(guokui, Vector3.RIGHT * 8, 5.0, 0.0, 0.0, {"action": 0, "strike": -1, "weapon": 0, "source": &"ranged", "owner": e.fighters[0], "deed": null, "contact": guokui.global_position + Vector3.RIGHT, "afflicts": [&"freeze"]})
	kit.expect(guokui.frozen > 0 and guokui.statuses.has(&"frostbite"), "从背后打中：冻住，带冻伤")
	e.free()


func _immune() -> void:
	var b := kit.field([Kit.CORN])
	var foe = kit.target(b, Vector3.RIGHT * 4)
	foe.def.immune = [&"burn", &"nausea"] as Array[StringName]
	kit.expect(not b.afflict(foe, &"burn", b.fighters[0]) and not b.afflict(foe, &"nausea", b.fighters[0]) and foe.statuses.has(&"poison") and not foe.statuses.has(&"nausea"), "免疫名单里的挂不上；免疫反胃，中毒照样挂")
	var small = b.add_foe(load(CONTENT + "sushi/small_roe.tres") if ResourceLoader.exists(CONTENT + "sushi/small_roe.tres") else _morsel(), Vector3.RIGHT * 6)
	kit.expect(not b.afflict(small, &"burn", b.fighters[0]) and small.statuses.on.is_empty(), "寿司放出来的小东西不吃任何状态")
	# 武器上、弹上写了 afflicts 就会挂，不用写代码；敌人打玩家也一样。
	var foe2 = kit.target(b, Vector3.LEFT * 4)
	b.deal(foe2, Vector3.ZERO, 1.0, 0.0, 0.0, {"owner": b.fighters[0], "weapon": 1, "source": &"ranged", "deed": null, "afflicts": [&"burn", &"frostbite"]})
	kit.expect(foe2.statuses.on.size() == 2, "招式和弹上写哪几种，打中就挂哪几种")
	b.deal(b.fighters[0], Vector3.LEFT, 1.0, 0.0, 0.0, {"owner": foe2, "afflicts": [&"frostbite"]})
	kit.expect(b.fighters[0].statuses.has(&"frostbite") and b.fighters[0].statuses.on[&"frostbite"].bite == Statuses.of(&"frostbite").crew_bite, "敌人打中玩家，按写死的每跳伤害挂上")
	b.free()


## 敌人默认五种都吃，不吃的必须在资料里写明。新敌人放进 content 就会被查到。
func _everyone() -> void:
	var eaten := 0
	var names := []
	var wrong := []
	for path in _foes(CONTENT):
		var def: FoeDef = load(path)
		for id: StringName in [&"freeze", &"frostbite", &"burn", &"poison", &"nausea"]:
			var b := kit.field([Kit.CORN])
			var foe = b.add_foe(def, Vector3.RIGHT * 6)
			if foe is Morsel:
				b.free()
				break
			foe.state = foe.State.ROAM
			foe.hp = def.max_hp
			b.afflict(foe, id, b.fighters[0])
			var on: bool = foe.frozen > 0 if id == &"freeze" else foe.statuses.has(id)
			var should: bool = not (id in def.immune or (id == &"freeze" and def.rank == FoeDef.Rank.BOSS))
			if on != should:
				wrong.append("%s：%s" % [def.label, id])
			eaten += 1 if on else 0
			b.free()
			if def.label not in names:
				names.append(def.label)
	kit.expect(wrong.is_empty() and eaten > 0, "没写明的敌人五种都吃，首领只不吃冻结 %s。查了：%s" % [wrong, "、".join(names)])
	var b := kit.field([Kit.CORN])
	var small = b.add_foe(load(CONTENT + "xiao_qingtuan.tres"), Vector3.RIGHT * 6)
	small.state = small.State.ROAM
	for id: StringName in [&"freeze", &"burn", &"nausea"]:
		b.afflict(small, id, b.fighters[0])
	kit.expect(small.frozen > 0 and small.statuses.on.size() == 4, "小青团五种一起中也都挂得上")
	b.free()


func _foes(folder: String) -> Array[String]:
	var out: Array[String] = []
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".tres") and load(folder.path_join(file)) is FoeDef:
			out.append(folder.path_join(file))
	for inside in DirAccess.get_directories_at(folder):
		out.append_array(_foes(folder.path_join(inside)))
	return out


func _morsel() -> Resource:
	var def := FoeDef.new()
	def.behavior = preload("res://combat/foes/morsel.gd")
	return def


# --- 不算命中、击杀、屏障 -----------------------------------------------

func _kill() -> void:
	var b := kit.field([Kit.CORN, Kit.BAGUETTE])
	for kind: StringName in [&"hit", &"kill", &"kill_reward"]:
		for slot in 2:
			b.triggers.hold(slot, Kit.Rule.make({"id": StringName("%s%d" % [kind, slot]), "on": kind, "effect": &"gold", "value": 1.0}))
	var foe = kit.target(b, Vector3.RIGHT * 4, 9.0)
	foe.def.poise = 1.0
	foe.poise = 1.0
	foe.hold = 0
	b.afflict(foe, &"burn", b.fighters[1])
	var at: Vector3 = foe.global_position
	var hits := 0
	var poise := INF
	var flashed := 0
	while is_instance_valid(foe) and foe.hp > 0.0 and b.ticks < 400:
		b.step([])
		hits += noted(b, &"hit").size()
		if is_instance_valid(foe) and foe.hp > 0.0:
			poise = minf(poise, foe.poise)
			flashed = maxi(flashed, maxi(foe.flash, foe.hold))
			kit.expect(foe.global_position == at, "跳伤不推动它") if foe.global_position != at else null
	kit.expect(hits == 0 and poise == 1.0 and flashed == 0 and b.triggers.held(1, &"hit1").fired == 0, "跳伤不算命中：不触发命中类道具，不顿、不闪、不削韧")
	kit.expect(noted(b, &"foe_down").size() == 1, "最后一跳打死，当步就按死亡处理")
	kit.expect(b.triggers.held(1, &"kill1").fired == 1 and b.triggers.held(1, &"kill_reward1").fired == 1 and b.triggers.held(0, &"kill0").fired == 0 and b.fighters[1].gold == 2 and b.fighters[0].gold == 0, "击杀和奖励归施加的人")
	b.free()
	# 青团那一对的屏障：不掉层、不掉血，时间照走。
	var c := kit.field([Kit.CORN])
	var bowl = _bowl(c)
	var layers: int = bowl.duo.barrier.total()
	c.fighters[0].hp = 1e6
	bowl.hp = 500.0
	kit.expect(c.afflict(bowl, &"burn", c.fighters[0]) and bowl.duo.mate.statuses.has(&"burn"), "共用一条血的两个身体共用一份状态")
	var bites := run_on(c, 120)
	kit.expect(bites.is_empty() and bowl.hp == 500.0 and bowl.duo.barrier.total() == layers and bowl.statuses.left(&"burn") == Statuses.of(&"burn").ticks - 120, "有屏障护着：不掉层、不跳伤，时间照走")
	bowl.duo.barrier._left = {bowl: 0, bowl.duo.mate: 0}
	bites = run_on(c, 60)
	kit.expect(bites.size() == 2 and bowl.hp == 500.0 - bites[0][2] - bites[1][2], "屏障没了就照常跳，一条血每次只扣一份")
	c.free()
	# 还有下一阶段的首领，跳到头就换阶段；换阶段时打不动。
	var d := kit.field([Kit.CORN])
	var chief = d.add_foe(load(CONTENT + "qingtuan.tres"), Vector3.RIGHT * 6)
	d.fighters[0].hp = 1e6
	while not chief.vulnerable():
		d.step([])
	chief.hp = 3.0
	d.afflict(chief, &"burn", d.fighters[0])
	bites = run_on(d, 90)
	kit.expect(bites.size() == 1 and chief.state == chief.State.CHANGING and chief.hp == 1.0 and noted(d, &"foe_down").is_empty(), "首领锁在 1 滴，换阶段期间不再跳")
	d.free()


## 已经开打的青团碗和花生之心。
func _bowl(b: Battle) -> Node3D:
	var bowl = b.add_foe(load(CONTENT + "qingtuan_bowl.tres"), Vector3.RIGHT * 7)
	for i in 1200:
		b.step([])
		if bowl.state == bowl.State.ROAM or bowl.state == bowl.State.ATTACK:
			break
	return bowl


# --- 玩家身上 -----------------------------------------------------------

func _crew() -> void:
	var b := kit.field([Kit.CORN])
	var f := b.fighters[0]
	b.triggers.hold(0, Kit.Rule.make({"id": &"struck", "on": &"struck", "effect": &"heal", "value": 1.0}))
	f.shields.put(&"test", 2.0)
	b.afflict(f, &"burn")
	var bites := run_on(b, Statuses.of(&"burn").crew_ticks)
	var n := bites.size()
	kit.expect(n == 6 and f.shield == 0.0 and f.hp == 100.0 - (n - 2), "先扣护盾再扣血")
	kit.expect(f.safe == 0 and b.triggers.held(0, &"struck").fired == 0, "持续伤害不算受击：没有保护时间，不触发受击类道具")
	# 冻伤变慢、冻结不能动。
	var far := []
	for id: StringName in [&"", &"frostbite", &"freeze"]:
		var c := kit.field([Kit.CORN])
		var g := c.fighters[0]
		for i in 40:
			c.step([kit.frame(Vector3.FORWARD)])
		if id != &"":
			c.afflict(g, id)
		var from := g.global_position
		for i in 40:
			c.step([kit.frame(Vector3.FORWARD)])
		far.append(from.distance_to(g.global_position))
		if id == &"freeze":
			var frame := kit.frame(Vector3.FORWARD)
			frame.dodge = true
			frame.attack = true
			c.step([frame])
			kit.expect(g.state == g.State.FREE and g.run == null and not g.dodging(), "冻住时按闪避和攻击都没用")
			run_on(c, Statuses.of(&"freeze").crew_ticks)
			c.step([frame])
			kit.expect(g.state != g.State.FREE, "解冻以后马上能动")
		c.free()
	kit.expect(far[1] < far[0] * 0.85 and far[1] > far[0] * 0.5 and far[2] == 0.0, "走 40 步：平常 %.2f 米，冻伤 %.2f 米，冻结 0 米" % [far[0], far[1]])
	var swings := []
	for cold in 2:
		var c := kit.field([Kit.BAGUETTE])
		if cold:
			c.afflict(c.fighters[0], &"frostbite")
		var press := kit.frame()
		press.attack = true
		c.step([press])
		var count := 1
		while c.fighters[0].run != null and count < 400:
			c.step([])
			count += 1
		swings.append(count)
		c.free()
	kit.expect(absf(float(swings[1]) / swings[0] - 1.0 / Statuses.of(&"frostbite").crew_pace) < 0.12, "出手也变慢：一招 %d 步变成 %d 步" % swings)
	# 清空：倒下、自动复活、重开。
	f.shields.put(&"test", 0.0)
	f.hp = 1.0
	for id: StringName in [&"burn", &"nausea", &"freeze"]:
		b.afflict(f, id)
	run_on(b, 60)
	kit.expect(not f.alive() and f.statuses.on.is_empty(), "持续伤害能把人打倒，倒下时身上全清掉")
	f.revive(1.0, 0)
	b.afflict(f, &"burn")
	f.revive(1.0, 0)
	kit.expect(f.statuses.on.is_empty(), "站起来时清空")
	b.afflict(f, &"burn")
	b.reset()
	kit.expect(f.statuses.on.is_empty(), "重开时清空")
	b.free()
	var s := kit.open([Kit.BAGUETTE])
	s.battle.afflict(s.battle.fighters[0], &"burn")
	s.rooms[0].open_fight(s.battle)
	kit.expect(s.battle.fighters[0].statuses.on.is_empty(), "进新的一间房时清空")
	kit.close(s)
	# 等墙真的拆掉，别挡着后面几段的空场。
	await process_frame
	await process_frame


# --- 减速 ---------------------------------------------------------------

func _slow() -> void:
	# 同一只敌人、同样的种子，一边正常一边冻伤：看它从起手到打出去各用几步。
	for def: FoeDef in [Kit.BUN, Kit.JIAO, load(CONTENT + "guokui.tres"), load(CONTENT + "roujiamo.tres")]:
		var spans := []
		var clocks := []
		for cold in 2:
			var b := kit.field([Kit.CORN])
			b.fighters[0].hp = 1e6
			var foe = b.add_foe(def, Vector3.RIGHT * 3)
			while foe.state == foe.State.ENTER:
				b.step([])
			var began := -1
			for i in 2000:
				if cold:
					foe.statuses.put(_cold(), 99999)
				b.step([])
				if foe.run != null and began < 0:
					began = b.ticks
				if foe.run != null and foe.run.committed:
					spans.append(b.ticks - began)
					clocks.append(foe.run.clock)
					break
			b.free()
		if spans.size() < 2:
			kit.expect(false, "%s没出手" % def.label)
			continue
		kit.expect(clocks[0] == clocks[1] and absf(spans[0] / Statuses.of(&"frostbite").pace - spans[1]) <= 2.0, "%s冻伤：预警从 %d 步拉长到 %d 步，走完仍在第 %d 格出手" % [def.label, spans[0], spans[1], clocks[1]])
	# 首领减得少；开场、换阶段、破韧照平常走。
	var b := kit.field([Kit.CORN])
	var chief = kit.target(b, Vector3.RIGHT * 4)
	chief.def.rank = FoeDef.Rank.BOSS
	b.afflict(chief, &"frostbite", b.fighters[0])
	kit.expect(chief.clock_pace() == Statuses.of(&"frostbite").boss_pace, "首领只慢到 %d%%" % roundi(chief.clock_pace() * 100))
	var free := true
	for state: int in [chief.State.ENTER, chief.State.OPENING, chief.State.CHANGING, chief.State.BROKEN, chief.State.SPENT, chief.State.CRACKED]:
		chief.state = state
		free = free and chief.clock_pace() == 1.0
	kit.expect(free, "上场、开场、换阶段、破韧、累瘫、破盾的计时不受影响")
	chief.state = chief.State.BROKEN
	chief.broken_ticks = 100
	chief.broken_left = 100
	run_on(b, 100)
	kit.expect(chief.state == chief.State.ROAM, "破韧照样倒满 100 步")
	# 飞出去的弹不变慢。
	var shot = b._launch(Kit.JIAO.attacks[0].strikes[0].shot, &"foes", Vector3.BACK * 9, Vector3.RIGHT, chief)
	var from: Vector3 = shot.at
	run_on(b, 10)
	kit.expect(is_equal_approx(shot.at.distance_to(from), shot.def.speed * 10 / 60.0), "已经飞出去的弹不变慢")
	b.free()


func _cold() -> Statuses.Ailment:
	var one := Statuses.Ailment.new()
	one.def = Statuses.of(&"frostbite")
	return one


## 搭档的首领：把“走了第几格”当时间，冻伤和平常的出招先后、间隔完全一样。
func _pair() -> void:
	var logs := []
	for cold in 2:
		var b := kit.field([Kit.CORN], 30.0, 11)
		b.fighters[0].hp = 1e9
		var bowl = _bowl(b)
		var heart: Node3D = bowl.duo.mate
		var lines := []
		for i in 4000:
			if cold:
				bowl.statuses.put(_cold(), 99999)
			var goes: bool = Statuses.beats(b.ticks + 1, bowl.clock_pace())
			var same: bool = bowl.clock_pace() == heart.clock_pace()
			b.step([])
			if not same:
				lines.append("不同步")
			if goes:
				lines.append([_now(bowl), _now(heart)])
			if lines.size() >= 1500:
				break
		logs.append(lines)
		b.free()
	var at := 0
	while at < 1500 and logs[0][at] == logs[1][at]:
		at += 1
	kit.expect(at == 1500, "青团碗和花生之心冻伤以后，1500 格里谁在第几格做什么，和平常一模一样（对上 %d 格）" % at)
	var c := kit.field([Kit.CORN])
	c.fighters[0].hp = 1e9
	var sweet = c.add_foe(load(CONTENT + "douhua.tres"), Vector3.RIGHT * 4)
	var salty = sweet.pair.other(sweet)
	var together := 0
	var apart := 0
	for i in 1500:
		if sweet.state != sweet.State.ENTER:
			sweet.statuses.put(_cold(), 99999)
		c.step([])
		if sweet.run != null and salty.run != null and sweet.run.def.id == &"quarrel" and salty.run.def.id == &"quarrel":
			together += 1
			apart += 0 if sweet.run.clock == salty.run.clock else 1
	kit.expect(together > 20 and apart == 0, "甜咸豆花只有一只冻伤，对泼也一直同一格（%d 步）" % together)
	c.free()


func _now(foe: Node3D) -> Array:
	return [foe.state, foe.run.def.id if foe.run != null else &"", foe.run.clock if foe.run != null else 0]


# --- 反胃 ---------------------------------------------------------------

func _stray() -> void:
	var widest := []
	for crew in [1, 2]:
		var b := kit.field([Kit.CORN, Kit.CORN].slice(0, crew))
		var foe = kit.target(b, Vector3.RIGHT * 9)
		var def: Resource = Kit.JIAO.attacks[0].strikes[0].shot
		var calm := b.rng.state
		b.afflict(foe, &"nausea", b.fighters[0])
		b.afflict(b.fighters[0], &"nausea")
		var most := 0.0
		for who: Node3D in [foe, b.fighters[0]]:
			for i in 60:
				var shot = b._launch(def, who.team, Vector3.ZERO, Vector3.RIGHT, who)
				most = maxf(most, rad_to_deg(Vector3.RIGHT.angle_to(shot.flight)))
		widest.append(most)
		var limit: float = Statuses.of(&"nausea").stray_deg if crew == 1 else Statuses.of(&"nausea").stray_party_deg
		kit.expect(most > limit * 0.8 and most <= limit + 0.01 and b.rng.state == calm, "%d 人时弹最多偏 %.1f 度，不动敌人用的随机数" % [crew, most])
		var clean = b._launch(def, &"foes", Vector3.ZERO, Vector3.RIGHT, kit.target(b, Vector3.LEFT * 9))
		kit.expect(clean.flight.normalized().is_equal_approx(Vector3.RIGHT), "没反胃的照直打")
		b.free()
	kit.expect(widest[1] > widest[0], "多人时散得更开")


# --- 地面登记 -----------------------------------------------------------

func _ground() -> void:
	var b := kit.field([Kit.CORN])
	var owner := Node3D.new()
	root.add_child(owner)
	var zone := Terrain.lay(owner, Terrain.SHALLOWS, func(at: Vector3) -> float: return 3.0 - at.length())
	kit.expect(b.in_shallows(Vector3.ZERO) and not b.in_shallows(Vector3.RIGHT * 5) and not b.in_fire(Vector3.ZERO), "登记以后，水里是水、外面不是；浅水不算火")
	Terrain.lay(owner, Terrain.FIRE, func(at: Vector3) -> float: return at.x)
	kit.expect(b.in_fire(Vector3.RIGHT) and not b.in_fire(Vector3.LEFT), "火焰地块用同一套登记")
	root.remove_child(owner)
	kit.expect(not b.in_shallows(Vector3.ZERO) and Terrain.zones(Terrain.SHALLOWS).is_empty() and Terrain.zones(Terrain.FIRE).is_empty(), "场地走了，登记跟着注销")
	owner.free()
	b.free()
	# 青团房。
	var place: Node = load("res://../production/morning_boss/room.tscn").instantiate() if ResourceLoader.exists("res://../production/morning_boss/room.tscn") else null
	if place != null:
		root.add_child(place)
		for i in 30:
			await physics_frame
		await _check_water(place, "青团房", 1)
	place = load("res://../production/morning_room/room.tscn").instantiate() if ResourceLoader.exists("res://../production/morning_room/room.tscn") else null
	if place != null:
		root.add_child(place)
		for i in 60:
			await physics_frame
		await _check_water(place, "早市", 1)


## 场地登记了浅水，画面那份和规则那份是同一个范围；离开以后注销干净。
func _check_water(place: Node, name: String, count: int) -> void:
	var zones := Terrain.zones(Terrain.SHALLOWS)
	kit.expect(zones.size() == count, "%s登记了 %d 片浅水" % [name, zones.size()])
	if not zones.is_empty():
		var body: RefCounted = Pond.bodies().filter(func(one: RefCounted) -> bool: return one.covers == zones[0].covers)[0] if Pond.bodies().any(func(one: RefCounted) -> bool: return one.covers == zones[0].covers) else null
		var wet := 0
		var same := true
		for x in range(-30, 90, 1):
			for z in range(-60, 60, 1):
				var at := Vector3(x, 0, z)
				var inside := Terrain.inside(Terrain.SHALLOWS, at)
				wet += 1 if inside else 0
				same = same and body != null and inside == (body.depth_at(at) > 0.0)
		kit.expect(same and wet > 0, "%s：画面和规则用同一份范围，量到 %d 处是水" % [name, wet])
	place.queue_free()
	await process_frame
	await process_frame
	kit.expect(Terrain.zones(Terrain.SHALLOWS).is_empty(), "%s离开后注销干净" % name)


# --- 留给天赋的接口 -----------------------------------------------------

func _boons() -> void:
	var b := kit.field([Kit.CORN])
	var f := b.fighters[0]
	kit.expect(f.boons.status_chances().is_empty() and f.boons.status_longer(&"burn") == 0 and f.boons.status_times(&"burn") == 1.0 and not f.boons.status_immune(&"burn") and not f.boons.status_crits(), "没有天赋时五样都是空的")
	f.boons.give_status(&"summer", {&"longer": {&"burn": 180}, &"times": {&"burn": 1.5, &"poison": 1.5}, &"chance": {&"burn": 0.05}, &"immune": [&"burn"]})
	var foe = kit.target(b, Vector3.RIGHT * 4)
	var burn := Statuses.of(&"burn")
	b.afflict(foe, &"burn", f)
	kit.expect(foe.statuses.left(&"burn") == burn.ticks + 180 and is_equal_approx(foe.statuses.on[&"burn"].bite, 15.0 * burn.bite * 1.5), "加长 180 步、每跳 ×1.5")
	kit.expect(not b.afflict(f, &"burn") and b.afflict(f, &"frostbite"), "自己免疫燃烧，别的照样挂")
	b.afflict(foe, &"poison", f)
	var bites := of_kind(run_on(b, Statuses.of(&"poison").ticks), &"poison")
	kit.expect(bites[0][2] == roundf(15.0 * Statuses.of(&"poison").bite * 1.5) and bites[-1][2] == 1.0, "中毒的倍数乘在第一跳上，最后仍是 1")
	# 武器直接打中才掷，每段每敌各一次。
	var hits := 0
	for i in 4000:
		var mob = kit.target(b, Vector3.BACK * 30) if i == 0 else b.foes[-1]
		mob.statuses.clear()
		b.deal(mob, Vector3.ZERO, 1.0, 0.0, 0.0, {"owner": f, "weapon": f.weapon.id, "source": &"ranged", "deed": null})
		hits += 1 if mob.statuses.has(&"burn") else 0
	kit.expect(hits > 140 and hits < 260, "5%% 掷了 4000 次，中 %d 次" % hits)
	var mob = b.foes[-1]
	f.boons.give_status(&"summer", {&"chance": {&"burn": 1.0}})
	mob.statuses.clear()
	b.deal(mob, Vector3.ZERO, 1.0, 0.0, 0.0, {"owner": f, "weapon": f.weapon.id, "source": &"food", "deed": null, "by": &"snow"})
	kit.expect(mob.statuses.on.is_empty(), "道具打中的不掷")
	f.boons.take_status(&"summer")
	# 恨：可以暴击，固定 1.5 倍，每跳各掷一次。
	f.boons.give_status(&"hate", {&"crit": true})
	f.boons.give(&"hate", {&"crit_chance": 0.5, &"crit_damage": 5.0})
	mob.statuses.clear()
	b.afflict(mob, &"burn", f)
	mob.statuses.on[&"burn"].left = 6000
	var seen := {}
	for one: Array in of_kind(run_on(b, 1800), &"burn"):
		seen[one[2]] = true
	var base := roundf(15.0 * burn.bite)
	kit.expect(seen.size() == 2 and seen.has(base) and seen.has(roundf(15.0 * burn.bite * 1.5)), "能暴击以后每跳各掷一次，固定 1.5 倍，不吃暴击伤害提升：%s" % [seen.keys()])
	b.free()


# --- 画面 ---------------------------------------------------------------

## 开一间真的白盒房，场上清空，玩家不动。
func _open() -> Node3D:
	var room: Node3D = load("res://../production/whitebox_room/room.tscn").instantiate()
	room.live = false
	root.add_child(room)
	room.set_physics_process(false)
	await physics_frame
	await physics_frame
	room.pilots.assign([Stand.new()])
	for foe in room.session.battle.foes.duplicate():
		room.session.battle.foes.erase(foe)
		room._drop(foe)
		foe.queue_free()
	room._dummy_wait = 1 << 30
	room.session.battle.fighters[0].hp = 1e6
	return room


class Stand:
	extends "../pilot.gd"
	func drive(_s: Session, _f: Fighter, _t: int) -> Kit.InputFrame:
		var frame := Kit.InputFrame.new()
		frame.aim = Vector3.RIGHT
		return frame


func _press(room: Node3D, key: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	event.shift_pressed = shift
	room._unhandled_input(event)


## 一只敌人身上贴着的东西：每块模型的外层材质和基本材质。
func _skin(view: Node3D) -> Array:
	return view._meshes.map(func(mesh: MeshInstance3D) -> Array: return [mesh.material_overlay, mesh.material_override, mesh.transparency, mesh.layers])


func _view() -> void:
	var room := await _open()
	var b: Battle = room.session.battle
	var at := Vector3(-13, 0, -0.4)
	var layer: Node3D = room.effects.ailments
	var row: Array[Node3D] = []
	for name: String in ["guokui", "roujiamo", "qingtuan", "egg", "bun"]:
		var foe := b.add_foe(load(CONTENT + name + ".tres"), at + Vector3(1.8 * row.size() - 3.6, 0, 0))
		row.append(foe)
	var hold := func(count: int) -> void:
		for i in count:
			room.advance()
			for k in row.size():
				row[k].global_position = at + Vector3(1.8 * k - 3.6, 0, 0)
				if row[k].state == row[k].State.ATTACK:
					row[k].run = null
					row[k].state = row[k].State.ROAM
	hold.call(90)
	var clean := row.map(func(foe: Node3D) -> Array: return _skin(room.foe_views[foe]))
	var bare: Variant = room.actors[0].marks.any()
	kit.expect(clean.all(func(skin: Array) -> bool: return skin.all(func(one: Array) -> bool: return one[0] == null)) and not bare, "没中状态时身上什么都没贴")
	for foe in row:
		for id: StringName in [&"frostbite", &"burn", &"poison", &"nausea"]:
			b.afflict(foe, id)
	hold.call(30)
	var dressed := 0
	for foe in row:
		var view: Node3D = room.foe_views[foe]
		var marks: RefCounted = view.marks
		dressed += 1 if marks.any() and _skin(view).all(func(one: Array) -> bool: return one[0] == marks.paint or (one[0] != null and one[0].next_pass == marks.paint)) else 0
		kit.expect(marks.feet.size() >= 4 and marks.rim.size() >= 3 and marks.sides.size() >= 4, "%s：脚边 %d 处、头顶 %d 处、身上 %d 处都找到了" % [foe.def.label, marks.feet.size(), marks.rim.size(), marks.sides.size()])
	kit.expect(dressed == row.size(), "四种一起中：%d 只都贴上了" % dressed)
	kit.expect(layer._cards.visible_instance_count > 0 and layer._ice.visible_instance_count > 0, "冰晶 %d 根，画片 %d 张" % [layer._ice.visible_instance_count, layer._cards.visible_instance_count])
	for foe in row:
		foe.statuses.clear()
		foe.frozen = 0
		foe.flash = 0
	hold.call(60)
	kit.expect(row.map(func(foe: Node3D) -> Array: return _skin(room.foe_views[foe])) == clean and not layer._card_node.visible and not layer._ice_node.visible, "退完以后和没中过一模一样")
	# 屏幕只在一个人玩的时候歪。
	_press(room, KEY_B)
	var said: Array = []
	for i in 6:
		said.append(room.hud.ail)
		_press(room, KEY_B)
	kit.expect(said == ["命中附带　冻伤", "命中附带　冻结", "命中附带　燃烧", "命中附带　中毒", "命中附带　反胃", ""], "按 B 转一圈 %s" % [said])
	for i in 4:
		_press(room, KEY_B)
	_press(room, KEY_B, true)
	hold.call(40)
	var man: Node3D = b.fighters[0]
	kit.expect(man.statuses.has(&"nausea") and man.statuses.has(&"poison") and room.actors[0].marks.any(), "Shift+B 自己中了反胃，带着中毒")
	kit.expect(layer._glass.visible and layer._reel.get_shader_parameter("amount") > 0.5, "一个人玩：画面会歪")
	layer.reeling = 0.0
	hold.call(1)
	kit.expect(not layer._glass.visible, "强度设成 0 就不歪")
	layer.reeling = 1.0
	_press(room, KEY_F2)
	hold.call(4)
	kit.expect(b.fighters.size() == 2 and not layer._glass.visible and man.statuses.has(&"nausea"), "两个人玩：画面不歪")
	kit.expect(b.fighters[1].boons.status_chances().get(&"nausea", 0.0) == 1.0, "后加入的人也带着附带的状态")
	# 按 R 重开，身上和屏幕都干净。
	_press(room, KEY_R)
	for i in 3:
		room.advance()
	kit.expect(room.session.battle.fighters[0].statuses.on.is_empty() and not layer._glass.visible and layer._cards.visible_instance_count == 0, "重开以后一点不剩")
	room.queue_free()
	await process_frame
	await process_frame
	await _smooth()
	await _crowd()


## 冻伤的敌人画面上每步都在挪，地上的预警留在规则的位置。
func _smooth() -> void:
	var room := await _open()
	var b: Battle = room.session.battle
	var at := Vector3(-13, 0, -0.4)
	b.fighters[0].relocate(at, 0)
	var foe := b.add_foe(load(CONTENT + "bun.tres"), at + Vector3.LEFT * 5)
	while foe.state == foe.State.ENTER:
		room.advance()
	var steps: Array[float] = []
	var gap := 0.0
	var off := 0.0
	var lit := 0
	var was := Vector3.INF
	# 规则上隔了几步没挪：连着三步就是它自己站住了，不算。
	var walked := 9
	for i in 900:
		foe.statuses.put(_cold(), 99999)
		room.advance()
		var view: Node3D = room.foe_views[foe]
		walked = 0 if foe.last_motion.length() > 0.002 else walked + 1
		if foe.state == foe.State.ROAM and i > 30 and walked < 3:
			if was != Vector3.INF:
				steps.append(was.distance_to(view.global_position))
			was = view.global_position
			gap = maxf(gap, view.global_position.distance_to(foe.global_position))
		else:
			was = Vector3.INF
		if view._warn.visible and foe.run != null:
			lit += 1
			var left: float = foe.run.def.lunge
			for k in range(1, foe.run.clock + 1):
				left -= view._lunge_at(k)
			off = maxf(off, (view._warn.global_position - foe.global_position - foe.facing * maxf(left, 0.0)).slide(Vector3.UP).length())
			if lit > 20:
				break
	var still := steps.filter(func(one: float) -> bool: return one < 0.0005).size()
	kit.expect(steps.size() > 30 and still <= steps.size() / 20, "冻伤走路：%d 步里只有 %d 步没挪，不是一顿一顿" % [steps.size(), still])
	kit.expect(gap < 0.10, "画面离规则的位置最远 %.3f 米" % gap)
	kit.expect(lit > 0 and off < 0.06, "预警亮了 %d 步，离规则的位置最远 %.3f 米" % [lit, off])
	# 跳伤的字比普通伤害小，颜色各不相同。
	var numbers: Node = room.effects.numbers
	var sizes := {}
	for id in DOTS:
		for e in [{"kind": &"status_bite", "target": foe, "status": id, "at": foe.global_position, "amount": 3.0}]:
			var turn: int = numbers._next
			numbers.bite(e)
			sizes[id] = numbers._labels[turn % numbers._labels.size()]
	kit.expect(sizes.values().map(func(l: Label3D) -> Color: return l.modulate).reduce(func(seen: Array, c: Color) -> Array: return seen if c in seen else seen + [c], []).size() == 3, "三种跳伤三种颜色")
	room.queue_free()
	await process_frame
	await process_frame


## 一大群一起中，份数有上限，每只至少还看得见。
func _crowd() -> void:
	var room := await _open()
	var b: Battle = room.session.battle
	var layer: Node3D = room.effects.ailments
	var row: Array[Node3D] = []
	for i in 44:
		row.append(b.add_foe(Kit.BUN, Vector3(-20 + 1.0 * (i % 11), 0, -3 + 1.2 * (i / 11))))
	for i in 110:
		if i == 80:
			for foe in row:
				for id: StringName in [&"frostbite", &"burn", &"poison", &"nausea"]:
					b.afflict(foe, id)
		room.advance()
	var cards: int = layer._cards.visible_instance_count
	var ice: int = layer._ice.visible_instance_count
	var alive := row.filter(func(foe: Variant) -> bool: return is_instance_valid(foe) and foe.alive()).size()
	kit.expect(alive == 44 and cards >= alive * 3 and cards <= layer.MAX_CARDS and ice >= alive and ice <= layer.MAX_ICE, "%d 只一起中：画片 %d 张、冰晶 %d 根，没超上限，每只都有" % [alive, cards, ice])
	room.queue_free()
	await process_frame
	await process_frame


# --- 声音 ---------------------------------------------------------------

func _sound() -> void:
	var room := await _open()
	var b: Battle = room.session.battle
	var sound: Node = room.status_sound
	kit.expect(sound.ON.values().all(func(key: String) -> bool: return sound.bank.has(key) and sound.bank[key].size() >= 2), "五种挂上的声音都在")
	kit.expect(sound.BITE.values().all(func(key: String) -> bool: return sound.bank.has(key) and sound.bank[key].size() == 3), "跳伤各有三个变化")
	sound.listening = true
	var row: Array[Node3D] = []
	for i in 12:
		row.append(b.add_foe(Kit.BUN, Vector3(-18 + 1.0 * i, 0, -3)))
	for i in 90:
		room.advance()
	sound.said.clear()
	var heard := func(key: String) -> int: return sound.said.filter(func(s: Dictionary) -> bool: return s.key == key).size()
	# 步子外面挂的，事件轮不到 frame 来看，这里直接叫它看一眼。
	var catch_all := func(id: StringName) -> void:
		room._strikes.clear()
		for foe in row:
			if foe.alive():
				b.afflict(foe, id)
		sound.frame(b, room.camera)
	catch_all.call(&"burn")
	kit.expect(heard.call("burn_on") == 1, "十二只一起着火只响一声")
	for i in 31:
		room.advance()
	kit.expect(heard.call("burn_bite") == 1, "十二只一起跳伤只响一声 %s" % [heard.call("burn_bite")])
	for i in 90:
		room.advance()
	var loud: Array = sound.said.filter(func(s: Dictionary) -> bool: return s.key == "burn_bite").map(func(s: Dictionary) -> float: return s.db)
	kit.expect(loud.size() == 4 and loud[3] < loud[0], "接着响会越来越轻 %s" % [loud])
	sound.said.clear()
	catch_all.call(&"freeze")
	room.advance()
	kit.expect(heard.call("freeze_on") == 1 and heard.call("frost_on") == 0, "冻结只响冻结，不再叠一声冻伤")
	sound.said.clear()
	catch_all.call(&"nausea")
	kit.expect(heard.call("nausea_on") == 1 and heard.call("poison_on") == 0, "反胃只响肚子叫，不再叠一声中毒")
	_press(room, KEY_R)
	for i in 2:
		room.advance()
	kit.expect(sound.voices.all(func(v: RefCounted) -> bool: return v.until <= sound._tick), "重开以后一声不剩")
	room.queue_free()
	await process_frame
	await process_frame
	await _tells()


## 冻伤以后抬手的提示音放慢同样的倍数，放完仍然正好是出手。
func _tells() -> void:
	var room := await _open()
	var b: Battle = room.session.battle
	var sound: Node = room.foe_sound
	var foe := b.add_foe(load(CONTENT + "egg.tres"), b.fighters[0].global_position + Vector3.LEFT * 4)
	sound.listening = true
	var began := -1
	var ended := -1
	var due := -1
	var speed := 0.0
	for i in 1500:
		foe.statuses.put(_cold(), 99999)
		room.advance()
		var mine: Array = sound.voices.filter(func(v: RefCounted) -> bool: return v.foe == foe and v.rank == 2 and v.until > sound._tick)
		if began < 0 and not mine.is_empty():
			began = sound._tick
			speed = sound.said.back().speed
		if began >= 0 and ended < 0 and mine.is_empty():
			ended = sound._tick
		if began >= 0 and due < 0 and foe.run != null and foe.run.clock >= foe.run.def.first_open():
			due = sound._tick
		if ended >= 0 and due >= 0:
			break
	kit.expect(is_equal_approx(speed, Statuses.of(&"frostbite").pace), "提示音按 %.2f 倍放" % speed)
	kit.expect(began >= 0 and ended >= 0 and absi(ended - due) <= 3, "提示音在第 %d 步收，出手在第 %d 步" % [ended - began, due - began])
	room.queue_free()
	await process_frame
	await process_frame


# --- 别的房间 -----------------------------------------------------------

## 首领房、早市、百货、寿司店里按键都能用，挂上、跳伤、退掉都不报错。
func _rooms() -> void:
	for place: String in ["morning_boss", "morning_room", "mall_room", "sushi_shop"]:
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
		var man: Node3D = b.fighters[0]
		man.hp = 1e6
		var pale: bool = not room.actors[0].marks.any()
		var said := 0
		var caught := {}
		for k in 6:
			_press(room, KEY_B)
			said += 1 if room.hud.ail != "" else 0
			_press(room, KEY_B, true)
			for foe in b.foes.duplicate():
				for id: StringName in DOTS:
					b.afflict(foe, id, man)
			for i in 50:
				room.advance()
				caught.merge(man.statuses.on)
			await physics_frame
		kit.expect(pale and said == 5 and caught.size() == 5 and room.actors[0].marks.any(), "%s：B 转了一圈，Shift+B 给自己挂过 %d 种" % [place, caught.size()])
		kit.expect("Shift+B" in room.hud.help, "%s：提示里写了这个键" % place)
		if place.begins_with("morning"):
			kit.expect(not Terrain.zones(Terrain.SHALLOWS).is_empty(), "%s：浅水登记着" % place)
		room.queue_free()
		await process_frame
		await process_frame
		await process_frame
		kit.expect(Terrain.zones(Terrain.SHALLOWS).is_empty(), "%s：离开后浅水注销干净" % place)
