extends SceneTree
## 调味料：分槽、强度、收尾段、附带效果、可乐攒层与光束、麻酱推人、沙茶喷背、换形态。
## 规则见 docs/decisions/2026-12-25-第一批构筑和敌人.md。新加的格子会自动进入“每一格”那一节。
const Kit = preload("kit.gd")
const Sauces = preload("res://combat/content/sauces/all.gd")
const Pantry = preload("res://combat/pantry.gd")
const SeasoningDef = preload("res://combat/data/seasoning_def.gd")
const SeasoningCell = preload("res://combat/data/seasoning_cell.gd")
const TOMATO = preload("res://combat/content/sauces/tomato.tres")
const SESAME = preload("res://combat/content/sauces/sesame.tres")
const COLA = preload("res://combat/content/sauces/cola.tres")
const SHACHA = preload("res://combat/content/sauces/shacha.tres")
const PELLET = preload("../items/pellet.tres")
const WEAPONS := [Kit.BAGUETTE, Kit.CORN]
const Battle = Kit.Battle
const Tags = Kit.Tags
const UP := Vector3.FORWARD
var kit: Kit


func _initialize() -> void:
	kit = Kit.new(self)
	await physics_frame
	await physics_frame
	_slots()
	_cells()
	_perks()
	_finisher()
	_cola()
	_sesame()
	_shacha()
	_tomato()
	_team()
	_form()
	_block()
	_chain()
	_quick_dodge()
	await _beam_and_walls()
	kit.finish("调味料")


# --- 搭建 ---------------------------------------------------------------

func field(weapons: Array, sauces: Array = []) -> Battle:
	var b := kit.field(weapons)
	if not sauces.is_empty():
		var wrong := b.pantry.fit(b.fighters[0], sauces)
		if wrong != "":
			push_error(wrong)
	return b


func done(b: Battle) -> void:
	root.remove_child(b)
	b.free()


## 出一次招并走完。step 是第几段，-1 是满蓄力，-2 是技能。返回期间的事件。
func swing(b: Battle, step: int, extra := 0) -> Array[Dictionary]:
	var me := b.fighters[0]
	var log: Array[Dictionary] = []
	me.weapon.skill_wait = 0
	# 突进和后坐力会让人越打越偏，每次都从原地开始。
	me.relocate(Vector3.ZERO, 0)
	if step >= 0:
		me.weapon.combo_index = step
	var wait := 200
	var over := -1
	for t in 400:
		var f := kit.frame(Vector3.ZERO, UP)
		f.attack = step >= -1 and t == 0
		f.attack_held = step == -1 and t < 70
		f.skill = step == -2 and t == 0
		b.step([f])
		log.append_array(b.events)
		if step >= 0:
			# 连招保留时间不影响这里直接指定的段数。
			me.weapon.idle_ticks = 0
		if t > (75 if step == -1 else 2) and me.state == Kit.Fighter.State.FREE and b.shots.is_empty() and over < 0:
			over = t
		if over >= 0 and t >= over + extra:
			break
		wait -= 1
	return log


func of(log: Array[Dictionary], kind: StringName) -> Array[Dictionary]:
	return log.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func ids(b: Battle) -> Array:
	return b.fighters[0].weapon.recipe().combo.map(func(a: Resource) -> StringName: return a.id)


func perk(b: Battle, sauce: SeasoningDef, slot := 0) -> int:
	var weapon := b.fighters[slot].weapon
	return b.triggers.held(slot, sauce.cell_for(weapon.base.id).rules[0].id, weapon.id).fired


# --- 分槽 ---------------------------------------------------------------

func _slots() -> void:
	print("分槽")
	kit.expect(ids_of(Kit.CORN) == [&"corn_burst", &"corn_burst", &"corn_pair", &"corn_fan"], "玉米补成四段，扇射在第四段收尾 %s" % [ids_of(Kit.CORN)])
	for weapon: Resource in WEAPONS:
		kit.expect(weapon.slot_power == [1.0, 1.25, 1.6] and weapon.recipe.combo.size() == 4, "%s：四段连招，前三段各开一槽，强度 1、1.25、1.6" % weapon.label)
		var plain := ids_of(weapon)
		var good := true
		for sauce: SeasoningDef in Sauces.ALL:
			for slot in 3:
				var list := [null, null, null]
				list[slot] = sauce
				var b := field([weapon], list)
				var want := plain.duplicate()
				want[slot] = sauce.cell_for(weapon.id).action.id
				good = good and ids(b) == want and b.fighters[0].weapon.recipe().charge == weapon.recipe.charge and b.fighters[0].weapon.recipe().skill == weapon.recipe.skill
				b.pantry.fit(b.fighters[0], [])
				good = good and ids(b) == plain and b.triggers.holdings(0).is_empty()
				done(b)
		kit.expect(good, "%s：每种酱装进哪个槽就只换哪一段，第四段、蓄力和技能不变，拆下后完全复原" % weapon.label)
	var b := field([Kit.BAGUETTE], [TOMATO, SESAME, SHACHA])
	var first := ids(b)
	b.pantry.fit(b.fighters[0], [SHACHA, TOMATO, SESAME])
	kit.expect(first == [&"tomato_splash", &"sesame_arrow_thrust", &"shacha_lift", &"baguette_heavy"] and ids(b) == [&"shacha_lift", &"tomato_splash", &"sesame_arrow_thrust", &"baguette_heavy"], "三槽同时装，换顺序就换招式顺序")
	done(b)
	# 同一招放在三个槽里，打同一个靶子的伤害应是 1 : 1.25 : 1.6。
	var hits := []
	for slot in 3:
		var list := [null, null, null]
		list[slot] = TOMATO
		b = field([Kit.BAGUETTE], list)
		kit.target(b, UP * 1.4)
		hits.append(of(swing(b, slot), &"hit").filter(func(e: Dictionary) -> bool: return e.by == &"")[0].amount)
		done(b)
	kit.expect(is_equal_approx(hits[1], hits[0] * 1.25) and is_equal_approx(hits[2], hits[0] * 1.6), "泼墨横扫装在三个槽里的伤害 %s" % [hits])


func ids_of(weapon: Resource) -> Array:
	return weapon.recipe.combo.map(func(a: Resource) -> StringName: return a.id)


## 以后每加一格都会自动走这里。
func _cells() -> void:
	print("每一格")
	var count := 0
	for sauce: SeasoningDef in Sauces.ALL:
		for cell: SeasoningCell in sauce.cells:
			count += 1
			var weapon: Resource
			for some: Resource in WEAPONS:
				if some.id == cell.weapon:
					weapon = some
			var wrong := []
			if weapon == null:
				wrong.append("找不到武器 %s" % cell.weapon)
				continue
			if cell.action_hint == "" or cell.perk_hint == "":
				wrong.append("缺说明")
			if cell.rules.is_empty() and cell.stack_max == 0:
				wrong.append("没有附带效果")
			var moves := [cell.action]
			if cell.full_action != null:
				moves.append(cell.full_action)
			for action: Resource in moves:
				if action.commit_tick < weapon.recipe.hold_tick:
					wrong.append("%s 提交太早，按住不会转成蓄力" % action.label)
				if action.cancel_tick - action.commit_tick > Kit.BODY.dodge_buffer_ticks:
					wrong.append("%s 提交后太久不能闪避" % action.label)
				if action.first_open() < action.commit_tick or action.chain_tick > action.total_ticks or action.last_close() > action.total_ticks:
					wrong.append("%s 时间线顺序不对" % action.label)
			var b := field([weapon], [sauce])
			for rule in cell.rules:
				if b.triggers.problem(rule) != "":
					wrong.append(b.triggers.problem(rule))
			kit.target(b, UP * 1.5)
			var damage := 0.0
			for e in of(swing(b, 0), &"hit"):
				damage += e.amount if e.by == &"" else 0.0
			done(b)
			var plain := 0.0
			b = field([weapon])
			kit.target(b, UP * 1.5)
			for e in of(swing(b, 0), &"hit"):
				plain += e.amount
			done(b)
			if damage <= plain:
				wrong.append("换上以后伤害 %.0f 没有超过原来的 %.0f" % [damage, plain])
			kit.expect(wrong.is_empty(), "%s × %s：%s，贴身打一个靶子 %.0f（原来 %.0f）%s" % [sauce.label, weapon.label, cell.action.label, damage, plain, wrong if not wrong.is_empty() else ""])
	kit.expect(count >= 8, "一共 %d 格" % count)


# --- 附带效果 -----------------------------------------------------------

func _perks() -> void:
	print("附带效果")
	for sauce: SeasoningDef in [TOMATO, SESAME, SHACHA]:
		for weapon: Resource in WEAPONS:
			var cell := sauce.cell_for(weapon.id)
			var chance: float = cell.rules[0].chance
			var b := field([weapon], [sauce])
			for i in 3:
				kit.target(b, Vector3(i - 1.0, 0, -1.5))
			var swings := 0
			for round in 60:
				for step: int in [1, 2, -1, -2]:
					swing(b, step)
					swings += 1
			var got := perk(b, sauce)
			# 四个标准差以内。按颗数掷骰的话会远远超出。
			var spread := 4.0 * sqrt(swings * chance * (1.0 - chance))
			kit.expect(absf(got - swings * chance) < spread, "%s × %s：连招、蓄力、技能共 %d 次攻击，触发 %d 次，按每次攻击 %.0f%% 应约 %.0f 次" % [sauce.label, weapon.label, swings, got, chance * 100, swings * chance])
			done(b)
	# 只听这一把武器：2P 和换下来的武器都不会引出 1P 的酱。
	var b := kit.field([Kit.BAGUETTE, Kit.BAGUETTE], 3.0)
	b.pantry.fit(b.fighters[0], [TOMATO])
	kit.target(b, UP * 1.4)
	kit.target(b, Vector3(3, 0, -1.4))
	for t in 1200:
		var f := kit.frame(Vector3.ZERO, UP)
		var g := kit.frame(Vector3.ZERO, UP)
		g.attack = t % 12 == 0
		b.step([f, g])
	var by_friend := perk(b, TOMATO)
	var old := b.pantry.arm(b.fighters[0], Kit.WeaponInstance.new(Kit.CORN))
	kit.expect(by_friend == 0 and b.triggers.holdings(0).is_empty() and old.def == Kit.BAGUETTE, "队友连打 20 秒不触发我的酱；换下武器，酱的附带效果跟着收走")
	done(b)


func _finisher() -> void:
	print("收尾段")
	for weapon: Resource in WEAPONS:
		var b := field([weapon], [TOMATO, SESAME, SHACHA])
		kit.target(b, UP * 1.5)
		for i in 20:
			swing(b, 3)
		var got := [perk(b, TOMATO), perk(b, SESAME), perk(b, SHACHA)]
		kit.expect(got == [20, 20, 20], "%s：第四段打 20 次，三种酱的附带效果每次都触发 %s" % [weapon.label, got])
		done(b)
		b = field([weapon], [TOMATO, SESAME, SHACHA])
		kit.target(b, UP * 1.5)
		for i in 20:
			swing(b, -1)
		got = [perk(b, TOMATO), perk(b, SESAME), perk(b, SHACHA)]
		kit.expect(got.all(func(n: int) -> bool: return n < 17), "%s：蓄力打 20 次，仍按平时的概率 %s" % [weapon.label, got])
		done(b)


# --- 可乐 ---------------------------------------------------------------

func _cola() -> void:
	print("可乐")
	for weapon: Resource in WEAPONS:
		var cell := COLA.cell_for(weapon.id)
		var b := field([weapon], [null, COLA])
		var me := b.fighters[0]
		kit.target(b, UP * 1.5)
		var layers := []
		for i in 6:
			swing(b, 0)
			layers.append(b.layers(me))
		kit.expect(layers == [1, 2, 3, 4, 5, 6], "%s：打中一次出手攒一层，不按颗数 %s" % [weapon.label, layers])
		kit.expect(is_equal_approx(me.weapon.rate(6, false), 1.42) and is_equal_approx(me.weapon.rate(9, false), 1.42), "满 6 层攻击加快 42%，再多不涨")
		var log := swing(b, 1)
		var run: RefCounted = of(log, &"commit")[0].run
		var ticks_hit := of(log, &"hit").filter(func(e: Dictionary) -> bool: return e.by == &"").size()
		var beam: Resource = cell.full_action.strikes[0]
		var beats: int = (beam.close_tick - beam.open_tick) / beam.beam.every_ticks + 1
		kit.expect(run.def == cell.full_action and ticks_hit == beats and is_equal_approx(run.power, 1.25), "攒满后可乐那一段变成光束，结算 %d 次伤害，强度照第二槽 1.25" % ticks_hit)
		kit.expect(b.layers(me) == 1, "光束把层数用光，从它自己打中的这一次重新攒")
		run = of(swing(b, 1), &"commit")[0].run
		kit.expect(run.def == cell.action, "没攒满时还是普通的%s" % cell.action.label)
		run = of(swing(b, 3), &"commit")[0].run
		kit.expect(is_equal_approx(run.rate, 1.42) and run.def == weapon.recipe.combo[3], "第四段按满层的速度打，招式不变")
		me.hurt(1.0, Vector3.LEFT, 0.0, 0.0, {})
		b.deal(me, me.global_position + Vector3.LEFT, 1.0, 0.0, 0.0, {"action": 0, "strike": 0, "weapon": 0, "source": &"melee", "owner": null})
		me.safe = 0
		b.deal(me, me.global_position + Vector3.LEFT, 1.0, 0.0, 0.0, {"action": 0, "strike": 0, "weapon": 0, "source": &"melee", "owner": null})
		kit.expect(b.layers(me) == 0, "被打掉血，层数清零")
		swing(b, 0)
		for t in 200:
			b.step([kit.frame(Vector3.ZERO, UP)])
		kit.expect(b.layers(me) == 0, "3 秒没再打中，层数清零")
		swing(b, 0)
		for t in 40:
			b.step([kit.frame(Vector3.ZERO, Vector3.BACK)])
		done(b)
	# 加速不会漏掉或重复任何一次打击，动作按比例变短。
	var lengths := []
	var counts := []
	for full: bool in [false, true]:
		var b := field([Kit.BAGUETTE], [COLA])
		var me := b.fighters[0]
		kit.target(b, UP * 1.2)
		if full:
			for i in 6:
				swing(b, 1)
		me.weapon.combo_index = 2
		var hits := 0
		var steps := 0
		for t in 120:
			var f := kit.frame(Vector3.ZERO, UP)
			f.attack = t == 0
			b.step([f])
			hits += of(b.events, &"hit").size()
			if t > 0 and me.state == Kit.Fighter.State.FREE:
				steps = t
				break
		lengths.append(steps)
		counts.append(hits)
		done(b)
	kit.expect(counts == [2, 2] and lengths[1] < lengths[0] * 0.8, "满层打连刺：仍是两次命中，从 %d 步缩短到 %d 步" % lengths)
	var far := field([Kit.BAGUETTE], [COLA])
	far.fighters[0].facing = Vector3.BACK
	for i in 6:
		kit.target(far, Vector3(100 + i, 0, 0))
	far._reporter.hits_of(0, far.fighters[0].weapon.id).add(far.ticks)
	far._reporter.hits_of(0, far.fighters[0].weapon.id).landed = 6
	far.fighters[0].weapon.combo_index = 1
	var f := kit.frame(Vector3.ZERO, UP)
	f.attack = true
	var aligned := 0.0
	for t in 12:
		far.step([f if t == 0 else kit.frame(Vector3.ZERO, UP)])
		if far.fighters[0].run != null and far.fighters[0].run.committed:
			aligned = far.fighters[0].facing.dot(UP)
			break
	kit.expect(aligned > 0.999, "加速后向正后方出手也完全对准")
	done(far)


# --- 麻酱 ---------------------------------------------------------------

func _sesame() -> void:
	print("麻酱")
	var b := field([Kit.BAGUETTE], [SESAME])
	var row := [2.0, 2.9, 3.8, 4.5].map(func(z: float) -> Node3D: return kit.target(b, UP * z))
	var beside := kit.target(b, Vector3(1.15, 0, -2.9))
	var tip := kit.target(b, Vector3(-1.15, 0, -4.4))
	var hit := of(swing(b, 0), &"hit").filter(func(e: Dictionary) -> bool: return e.by == &"").map(func(e: Dictionary) -> Node3D: return e.target)
	kit.expect(row.all(func(t: Node3D) -> bool: return t in hit) and beside in hit and tip not in hit, "箭头突刺：打到 4.5 米处的人，穿过一排，两翼碰到旁边一个，尖端两侧碰不到")
	done(b)
	for weapon: Resource in WEAPONS:
		var wave: Resource = SESAME.cell_for(weapon.id).rules[0].shot
		b = field([weapon])
		var foe := b.add_foe(Kit.BUN, UP * 1.2)
		foe.state = foe.State.STAGGER
		foe.def = foe.def.duplicate()
		foe.def.stagger_ticks = 9999
		foe.hp = 1e6
		var post := kit.target(b, Vector3(wave.span * 0.4, 0, -2.0))
		var from: float = foe.global_position.z
		for shot in b.fan(b.fighters[0], wave, 0.4, 1, 0.0, UP):
			shot.weapon_id = 1
		var log: Array[Dictionary] = []
		for t in 60:
			b.step([kit.frame(Vector3.ZERO, UP)])
			log.append_array(b.events)
		var pushed: float = from - foe.global_position.z
		var times := of(log, &"hit").filter(func(e: Dictionary) -> bool: return e.target == foe).size()
		kit.expect(pushed > 0.8 and times == 1 and post.global_position.z == -2.0, "%s的浪把肉包推走 %.1f 米，只伤一次，扎根的推不动" % [weapon.label, pushed])
		done(b)
	b = field([Kit.CORN], [SESAME])
	var line := range(5).map(func(i: int) -> Node3D: return kit.target(b, UP * (1.5 + i * 1.8)))
	hit = of(swing(b, 0), &"hit").filter(func(e: Dictionary) -> bool: return e.by == &"").map(func(e: Dictionary) -> Node3D: return e.target)
	kit.expect(hit == line, "玉米长箭穿透 5 个敌人，每个只打一次")
	done(b)


# --- 沙茶酱 -------------------------------------------------------------

func _shacha() -> void:
	print("沙茶酱")
	for weapon: Resource in WEAPONS:
		var b := field([weapon], [SHACHA])
		var front := kit.target(b, UP * 1.4)
		var behind := kit.target(b, UP * 3.2)
		var log := swing(b, 0)
		var rule_id: StringName = SHACHA.cell_for(weapon.id).rules[0].id
		var own := of(log, &"hit").filter(func(e: Dictionary) -> bool: return e.by == &"")
		var again := own.filter(func(e: Dictionary) -> bool: return e.target == front).size()
		var drops := own.filter(func(e: Dictionary) -> bool: return e.target == behind).size()
		kit.expect(again == 1 and drops >= 2, "%s：打中前面的人 1 次，酱滴从他背后喷出，打中身后的人 %d 次" % [weapon.label, drops])
		var sprays := of(log, &"spray")
		kit.expect(sprays.all(func(e: Dictionary) -> bool: return e.way.dot(UP) > 0.99 and e.at.z < front.global_position.z - 0.5), "喷出的方向朝外，起点在背后")
		var ended := of(log, &"shot_end").filter(func(e: Dictionary) -> bool: return e.shot.def.id == &"shacha_drop" and e.shot.cause == null).size()
		kit.expect(ended == 6, "招式喷出 %d 滴" % ended)
		var two := of(log, &"shot_end").filter(func(e: Dictionary) -> bool: return e.shot.cause != null).size()
		kit.expect(two in [0, 2] and rule_id != &"", "附带的喷酱是 2 滴或没有")
		done(b)
	var b := field([Kit.BAGUETTE], [SHACHA])
	for x: float in [-0.7, 0.7]:
		kit.target(b, Vector3(x, 0, -1.3))
	kit.expect(of(swing(b, 0), &"shot_end").filter(func(e: Dictionary) -> bool: return e.shot.cause == null).size() == 12, "上挑打中两个人，每人背后各喷六滴")
	done(b)


# --- 番茄酱 -------------------------------------------------------------

func _tomato() -> void:
	print("番茄酱")
	var b := field([Kit.CORN], [TOMATO])
	var log := swing(b, 0)
	kit.expect(of(log, &"fire").size() == 7, "抡玉米沿弧线爆开 %d 颗" % of(log, &"fire").size())
	var ways := of(log, &"fire").map(func(e: Dictionary) -> float: return UP.signed_angle_to(e.facing, Vector3.UP))
	var steady := true
	for i in range(1, ways.size()):
		steady = steady and ways[i] > ways[i - 1]
	kit.expect(steady and of(log, &"fire")[0] != null, "随着扫过的方向一颗颗甩出去")
	done(b)
	# 第四段必定裹一发：五颗里只有一颗炸，炸到旁边没被直接打中的人。
	b = field([Kit.CORN], [TOMATO])
	kit.target(b, UP * 5.0)
	var aside := kit.target(b, Vector3(1.35, 0, -5.4))
	log = swing(b, 3)
	kit.expect(of(log, &"blast").size() == 1 and of(log, &"hit").any(func(e: Dictionary) -> bool: return e.target == aside and e.by == &"tomato_corn"), "扇射裹酱的只有一颗，落点炸开，波及旁边的人")
	done(b)
	b = field([Kit.BAGUETTE], [TOMATO])
	var far := kit.target(b, UP * 5.0)
	log = swing(b, 3)
	kit.expect(of(log, &"hit").any(func(e: Dictionary) -> bool: return e.target == far and e.by == &"tomato_baguette"), "法棍第四段甩出的剑气打到 5 米外")
	done(b)


# --- 全队唯一 -----------------------------------------------------------

func _team() -> void:
	print("全队唯一")
	var b := kit.field([Kit.BAGUETTE, Kit.CORN])
	var a := b.fighters[0]
	var c := b.fighters[1]
	var steps := [b.pantry.fit(a, [TOMATO]), b.pantry.fit(c, [TOMATO]), b.pantry.fit(a, [TOMATO, TOMATO]), b.pantry.fit(a, [null, TOMATO])]
	kit.expect(steps[0] == "" and steps[1] != "" and steps[2] != "" and steps[3] == "" and b.triggers.holdings(1).is_empty(), "同一种酱只能装一处，自己换槽可以：%s；%s" % [steps[1], steps[2]])
	b.pantry.unique = false
	steps = [b.pantry.fit(c, [TOMATO]), b.pantry.fit(a, [TOMATO, TOMATO])]
	kit.expect(steps == ["", ""] and b.triggers.holdings(0).size() == 1 and b.triggers.holdings(1).size() == 1 and ids(b).slice(0, 2) == [&"tomato_splash", &"tomato_splash"], "关掉开关后可以重复装，同一把武器上附带效果仍只算一份")
	kit.expect(b.pantry.fit(a, [TOMATO, null, null, null]) != "", "装不进第四段")
	done(b)


# --- 换形态 -------------------------------------------------------------

## 只验证接口：某一格把整把武器换掉，其他槽照样各换各的。
func _form() -> void:
	print("换形态")
	var staff: Resource = Kit.BAGUETTE.duplicate()
	staff.id = &"test_staff"
	staff.label = "测试棒"
	staff.look = &"corn"
	staff.length = 2.0
	staff.recipe = Kit.BAGUETTE.recipe.duplicate()
	var moves := []
	for i in 4:
		var move: Resource = Kit.BAGUETTE.recipe.combo[i].duplicate()
		move.id = StringName("staff%d" % i)
		moves.append(move)
	staff.recipe.combo.assign(moves)
	staff.recipe.charge = Kit.CORN.recipe.charge
	staff.recipe.skill = Kit.CORN.recipe.skill
	var ginseng := _fake(&"ginseng", staff)
	var other: Resource = staff.duplicate()
	other.id = &"other_staff"
	var second := _fake(&"second", other)
	var b := field([Kit.BAGUETTE], [ginseng, TOMATO, SHACHA])
	var weapon := b.fighters[0].weapon
	kit.expect(weapon.def == staff and weapon.def.look == &"corn" and weapon.def.length == 2.0 and weapon.recipe().charge == Kit.CORN.recipe.charge and weapon.recipe().skill == Kit.CORN.recipe.skill, "整把换掉：模型、长度、蓄力、技能都来自新形态")
	kit.expect(ids(b) == [&"staff0", &"tomato_splash", &"shacha_lift", &"staff3"], "其他槽的酱仍各换自己那一段，收尾段来自新形态 %s" % [ids(b)])
	b.pantry.fit(b.fighters[0], [TOMATO, second, ginseng])
	kit.expect(weapon.def == other and ids(b)[0] == &"tomato_splash", "两种会换形态的酱，只认最靠前的槽；换到别的槽也成立")
	kit.target(b, UP * 1.4)
	swing(b, 3)
	kit.expect(perk(b, TOMATO) == 1, "换形态后附带效果照样生效")
	b.pantry.fit(b.fighters[0], [])
	kit.expect(weapon.def == Kit.BAGUETTE and ids(b) == ids_of(Kit.BAGUETTE), "拆下后变回法棍")
	done(b)


func _fake(id: StringName, form: Resource) -> SeasoningDef:
	var cell := SeasoningCell.new()
	cell.weapon = &"baguette"
	cell.form = form
	var sauce := SeasoningDef.new()
	sauce.id = id
	sauce.label = String(id)
	sauce.cells = [cell] as Array[SeasoningCell]
	return sauce


# --- 格挡与连锁 ---------------------------------------------------------

func _block() -> void:
	print("只有近战武器能格挡")
	var small: Resource = Kit.JIAO.attacks[0].strikes[0].shot
	for weapon: Resource in WEAPONS:
		var b := field([weapon], [TOMATO])
		b.triggers.hold(0, Kit.Rule.make({"id": &"lid", "grants": "block"}))
		b._launch(small, &"foes", UP * 2.4, Vector3.BACK)
		var cut := of(swing(b, 0), &"cut").size()
		if weapon == Kit.BAGUETTE:
			kit.expect(cut == 1, "法棍带格挡道具，横扫切碎子弹")
		else:
			kit.expect(cut == 0, "玉米靠番茄酱抡出横扫，带了格挡道具也切不碎子弹")
		done(b)
	# 法棍靠酱打出的飞行物，仍算近战。
	var b := field([Kit.BAGUETTE], [COLA])
	b.triggers.add_effect(&"none", false, func(_r: Kit.Rule, _f: RefCounted, _s: int) -> void: pass)
	b.triggers.hold(0, Kit.Rule.make({"id": &"m", "on": &"hit", "need": Tags.MELEE | Tags.SHOT, "effect": &"none"}))
	b.triggers.hold(0, Kit.Rule.make({"id": &"r", "on": &"hit", "need": Tags.RANGED, "effect": &"none"}))
	kit.target(b, UP * 2.9)
	swing(b, 0)
	kit.expect(b.triggers.held(0, &"m").fired > 0 and b.triggers.held(0, &"r").fired == 0, "法棍甩出的可乐滴按近战武器算触发条件")
	done(b)


func _chain() -> void:
	print("酱守连锁规矩")
	var b := field([Kit.BAGUETTE], [TOMATO])
	kit.target(b, UP * 1.6)
	b.triggers.hold(0, Kit.Rule.make({"id": &"A", "on": &"hit", "need": Tags.SHOT, "effect": &"shots", "shot": PELLET}))
	swing(b, 3)
	kit.expect(perk(b, TOMATO) == 1 and b.triggers.held(0, &"A").fired == 1, "剑气命中引出弹射一次，弹射自己的命中不再引出自己")
	done(b)
	b = field([Kit.CORN], [TOMATO, SHACHA])
	b.triggers.hold(0, Kit.Rule.make({"id": &"gold", "on": &"hit", "effect": &"gold", "value": 1.0}))
	var post := b.add_foe(Kit.Items.DUMMY, UP * 1.6)
	post.state = post.State.ROAM
	for i in 30:
		swing(b, 3)
		if b.foes.is_empty():
			post = b.add_foe(Kit.Items.DUMMY, UP * 1.6)
			post.state = post.State.ROAM
	kit.expect(b.fighters[0].gold == 0, "酱打木桩，不给任何金币")
	done(b)


## 换上任何酱以后，连招里任何一步按闪避都不丢。
func _quick_dodge() -> void:
	print("换招以后闪避仍不吞键")
	for weapon: Resource in WEAPONS:
		for sauce: SeasoningDef in Sauces.ALL:
			var cell := sauce.cell_for(weapon.id)
			var lost := 0
			var tried := 0
			for full: bool in [false, true]:
				var action: Resource = cell.full_action if full else cell.action
				if action == null:
					continue
				for press in range(1, action.total_ticks, 2):
					var b := field([weapon], [sauce])
					var me := b.fighters[0]
					kit.target(b, UP * 1.3)
					if full:
						b._reporter.hits_of(0, me.weapon.id).add(b.ticks)
						b._reporter.hits_of(0, me.weapon.id).landed = 6
					var out := false
					for t in press + 40:
						var f := kit.frame(Vector3.RIGHT if t >= press else Vector3.ZERO, UP)
						f.attack = t == 0
						f.dodge = t == press
						b.step([f])
						out = out or not of(b.events, &"dodge").is_empty()
					tried += 1
					lost += int(not out)
					done(b)
			kit.expect(lost == 0, "%s × %s：试 %d 次，丢 %d 次" % [sauce.label, weapon.label, tried, lost])


# --- 光束与墙 -----------------------------------------------------------

func _beam_and_walls() -> void:
	print("光束和浪被墙挡住")
	var s := kit.open([Kit.BAGUETTE])
	await physics_frame
	await physics_frame
	var b := s.battle
	var me := b.fighters[0]
	b.pantry.fit(me, [COLA])
	# 摊台在 (-6, -13.5)，厚 1.1 米。人在南边，敌人在北边。
	me.relocate(Vector3(-6, 0, -11.4), 0)
	var hidden := kit.target(b, Vector3(-6, 0, -15.0))
	var open_foe := kit.target(b, Vector3(-3.2, 0, -14.0))
	b._reporter.hits_of(0, me.weapon.id).add(b.ticks)
	b._reporter.hits_of(0, me.weapon.id).landed = 6
	var reach := 0.0
	var blocked := true
	for t in 80:
		await physics_frame
		var f := kit.frame(Vector3.ZERO, UP)
		f.attack = t == 0
		b.step([f])
		for beam in b.beams:
			reach = maxf(reach, me.global_position.distance_to(beam.to))
			blocked = blocked and beam.blocked
	kit.expect(hidden.hp == hidden.def.max_hp and blocked and reach < 1.7 and reach > 1.3, "光束停在摊台前 %.2f 米，打不到后面的人" % reach)
	b._reporter.hits_of(0, me.weapon.id).add(b.ticks)
	b._reporter.hits_of(0, me.weapon.id).landed = 6
	me.weapon.combo_index = 0
	var way := me.global_position.direction_to(open_foe.global_position)
	var turned := 0.0
	for t in 80:
		await physics_frame
		var f := kit.frame(Vector3.ZERO, way if t < 20 else Vector3.RIGHT)
		f.attack = t == 0
		b.step([f])
		if t == 40:
			turned = rad_to_deg(way.angle_to(me.facing))
	kit.expect(open_foe.hp < open_foe.def.max_hp and turned > 10.0 and turned < 40.0, "绕开摊台就能打到；喷的时候可以慢慢转向，20 步转了 %.0f 度" % turned)
	# 浪到墙边就停，推着的人也不会被推进墙里。
	var bun := b.add_foe(Kit.BUN, Vector3(6, 0, -21.5))
	bun.state = bun.State.ROAM
	bun.rest = 100000
	me.relocate(Vector3(6, 0, -19.5), 0)
	b.fan(me, SESAME.cell_for(&"baguette").rules[0].shot, 0.4, 1, 0.0, UP)
	for t in 60:
		await physics_frame
		b.step([kit.frame(Vector3.ZERO, UP)])
	kit.expect(bun.global_position.z > -23.4 and b.shots.is_empty(), "浪推到墙边停下，肉包还在房里（z=%.2f）" % bun.global_position.z)
	kit.close(s)
