extends SceneTree
## 泗寿司：补位和清场、一次一只出手、三种窗口怎么叠加、护盾怎么算、每招怎么拆、能不能靠连冲白躲。
## 只推进规则，不出图。逐招的四种打法对账见 sushi_probe.gd。

const Kit = preload("sushi_kit.gd")
const Battle = Kit.Battle
const Sushi = Kit.Sushi
const S := Sushi.State

var kit := Kit.new(self)


func _initialize() -> void:
	await physics_frame
	var only := OS.get_cmdline_user_args()
	for part: String in ["whole", "crowd", "fill", "together", "last", "warm", "windows", "guard", "mango", "encore", "roe", "chase", "shades", "eel", "surge", "avocado", "duel", "ride", "juice", "room"]:
		if only.is_empty() or part in only:
			print("· " + part)
			await call("_" + part)
	kit.finish("泗寿司")


# --- 搭台子 -------------------------------------------------------------

## 场上只有一只，已经暖完场，不会自己出手。血和韧性都打不完。
func _solo(id: StringName, weapons: Array = [Kit.BAGUETTE], seed_value := 3) -> Battle:
	var battle := kit.duel(kit.party([id], true), weapons, seed_value)
	var foe := _first(battle)
	foe.def = foe.def.duplicate()
	foe.def.max_hp = 1e5
	foe.hp = 1e5
	foe.def.poise = 1e5
	foe.poise = 1e5
	while foe.state != S.ROAM:
		battle.step([])
	battle.encounter.pause = 1000000
	return battle


func _first(battle: Battle) -> Sushi:
	return battle.encounter.stage[0]


func _place(battle: Battle, foe_at: Vector3, me_at: Vector3) -> void:
	_first(battle).global_position = foe_at
	_first(battle).facing = foe_at.direction_to(me_at)
	battle.fighters[0].global_position = me_at


func _start(battle: Battle, index: int) -> Sushi:
	var foe := _first(battle)
	foe._begin(foe.def.ultimate if index == 2 else foe.def.attacks[index])
	return foe


func _piece(battle: Battle, id: StringName) -> Node3D:
	for one in battle.foes:
		if one.def.id == id and one.alive() and not one.gone():
			return one
	return null


func _smack(battle: Battle, target: Node3D, amount := 5.0, by := &"") -> bool:
	var me := battle.fighters[0]
	return battle.deal(target, me.global_position, amount, 0.0, 0.0, {"action": 900000 + battle.ticks, "strike": 0, "weapon": me.weapon.id, "source": &"melee", "owner": me, "by": by})


func _saw(battle: Battle, kind: StringName) -> bool:
	return battle.events.any(func(e: Dictionary) -> bool: return e.kind == kind)


func _heal(battle: Battle) -> void:
	for f in battle.fighters:
		f.hp = f.def.max_hp


# --- 整场 ---------------------------------------------------------------

## 一个会拆招的人（或两个）从开战打到清场。
func _whole() -> void:
	for crew: int in [1, 2]:
		for seed_value: int in [11, 12, 13]:
			_fight(crew, seed_value)


func _fight(crew: int, seed_value: int) -> void:
	kit.clear_tally()
	var battle := kit.duel(kit.party(), [Kit.BAGUETTE, Kit.BAGUETTE].slice(0, crew), seed_value)
	var party: RefCounted = battle.encounter
	var most := 0
	var pits := 0
	var empty := 0
	var wide := 0
	var ults := {}
	var early := 0
	var hidden := 0
	var skipped := false
	var ticks := 0
	while battle.encounter != null and ticks < 60 * 60 * 12:
		var frames := []
		for i in battle.fighters.size():
			frames.append(kit.reader(battle, battle.fighters[i]))
		# 最后一只正倒着、或和倒数第二只同一步被打死，就来不及进狂暴。
		skipped = party.stage.size() != 1 or not party.waiting.is_empty() or party.stage[0].lying()
		battle.step(frames)
		kit.fence(battle)
		kit.count(battle)
		_heal(battle)
		ticks += 1
		if battle.encounter == null:
			break
		var acting: Array = party.stage.filter(func(one: Sushi) -> bool: return one.state == S.ATTACK)
		# 最后一下已经放出去、只剩收招的不算。
		most = maxi(most, acting.filter(func(one: Sushi) -> bool: return not one.free_hands()).size())
		pits = maxi(pits, party.pits_out())
		empty += 1 if battle.enemies_left() == 0 else 0
		for one: Sushi in party.stage:
			if one.state == S.OPENING and one.run != null:
				hidden += 1
		for one: Sushi in acting:
			if one.run.def == one.def.ultimate:
				ults[one.def.id] = true
				early += 0 if party.felled.size() == 3 else 1
			if one.run.clock == 1 and party.roe_out() and one.run.def.id in party.def.wide:
				wide += 1
	var who := "%d 人种子 %d" % [crew, seed_value]
	kit.expect(battle.encounter == null and party.felled.size() == 4, "%s：四只都倒下，用了 %d 秒" % [who, ticks / 60])
	kit.expect(kit.tally.get(&"foe_down", 0) == 1 and kit.tally.get(&"sushi_down", 0) == 4, "%s：只算一次首领击杀" % who)
	kit.expect(most == 1, "%s：同一刻最多一只出手（最多见到 %d）" % [who, most])
	kit.expect(pits <= 2, "%s：同屏最多两颗滚地果核（见到 %d）" % [who, pits])
	kit.expect(empty == 0, "%s：没打完以前从没有清场" % who)
	kit.expect(hidden == 0 and early == 0, "%s：罩着时不出手，绝技只留给最后一只" % who)
	kit.expect(wide == 0, "%s：大鱼籽在追人时没有放大范围的招" % who)
	var raged: int = kit.tally.get(&"enraged", 0)
	kit.expect(raged == 1 or raged == 0 and skipped, "%s：只进一次狂暴（%d 次%s），绝技 %s" % [who, raged, "，倒着就被打死了" if raged == 0 else "", ults.keys()])
	print("    挨打 %s，掉料 %d，转晕 %d，破韧 %d，转盘 %d" % [kit.landed, kit.tally.get(&"topping_off", 0), kit.tally.get(&"spent", 0), kit.tally.get(&"broken", 0), kit.tally.get(&"ride", 0)])
	battle.step([])
	kit.expect(battle.foes.is_empty() and battle.surges.is_empty(), "%s：打完以后飞着的东西都收干净" % who)
	battle.queue_free()


func _crowd() -> void:
	for crew: int in [1, 2, 3, 4]:
		var weapons := []
		weapons.resize(crew)
		weapons.fill(Kit.BAGUETTE)
		var battle := kit.duel(kit.party(), weapons, crew)
		kit.expect(battle.encounter.stage.size() == [2, 3, 4, 4][crew - 1], "%d 人开局场上 %d 只" % [crew, battle.encounter.stage.size()])
		battle.queue_free()
	var seen := {}
	for seed_value in 30:
		var battle := kit.duel(kit.party(), [Kit.BAGUETTE], seed_value)
		for one: Sushi in battle.encounter.stage:
			seen[one.def.id] = true
		battle.queue_free()
	kit.expect(seen.size() == 4, "先上哪两只是随机的")
	var set_order := kit.duel(kit.party([&"roe_sushi", &"eel_sushi", &"mango_sushi"]), [Kit.BAGUETTE])
	kit.expect(set_order.encounter.stage.map(func(one: Sushi) -> StringName: return one.def.id) == [&"roe_sushi", &"eel_sushi"], "可以指定出场顺序")
	set_order.queue_free()


## 倒下一只补一只，补位罩两秒半；中间不会当成清场。
func _fill() -> void:
	var battle := kit.duel(kit.party(), [Kit.BAGUETTE])
	for i in 200:
		battle.step([])
	var party: RefCounted = battle.encounter
	kit.expect(battle.enemies_left() == 4, "还剩四只，候补算在内")
	var old: Array = party.stage.duplicate()
	old[0].hp = 0.0
	battle.step([])
	kit.expect(battle.enemies_left() == 3 and not _saw(battle, &"foe_down"), "倒下一只：不算首领击杀")
	battle.step([])
	kit.expect(party.stage.size() == 2, "下一步就补上来")
	var fresh: Sushi = party.stage[1]
	var covered := 0
	var hurt := 0
	while fresh.state != S.ROAM and covered < 400:
		battle.step([])
		covered += 1 if fresh.covered() else 0
		hurt += 1 if _smack(battle, fresh) and fresh.state != S.ROAM else 0
	kit.expect(covered in [149, 150] and hurt == 0, "补位罩着 %d 步，打不动" % covered)
	battle.queue_free()


## 两只同一步倒下。
func _together() -> void:
	var battle := kit.duel(kit.party(), [Kit.BAGUETTE])
	for i in 200:
		battle.step([])
	for one: Sushi in battle.encounter.stage.duplicate():
		one.hp = 0.0
	battle.step([])
	kit.expect(battle.enemies_left() == 2 and not _saw(battle, &"foe_down"), "同一步倒两只，候补还在")
	battle.step([])
	kit.expect(battle.encounter.stage.size() == 2, "两只一起补上来")
	for i in 260:
		battle.step([])
	for one: Sushi in battle.encounter.stage.duplicate():
		one.hp = 0.0
	battle.step([])
	var downs := battle.events.filter(func(e: Dictionary) -> bool: return e.kind == &"foe_down").size()
	kit.expect(downs == 1 and battle.encounter == null and battle.enemies_left() == 0, "最后两只同一步倒下：直接赢，只算一次击杀")
	battle.queue_free()


## 狂暴只看整场。最后一只正倒着，就等它站起来。
func _last() -> void:
	var battle := kit.duel(kit.party(), [Kit.BAGUETTE])
	for i in 200:
		battle.step([])
	var party: RefCounted = battle.encounter
	party.waiting.resize(1)
	party.total = 3
	party.stage[0].hp = 0.0
	for i in 3:
		battle.step([])
	kit.expect(not party.stage.any(func(one: Sushi) -> bool: return one.enraged), "候补还没上完，不算最后一只")
	for i in 300:
		battle.step([])
	var keep: Sushi = party.stage[1]
	keep.dizzy()
	var left := keep._down_left()
	party.stage[0].hp = 0.0
	battle.step([])
	battle.step([])
	kit.expect(party.stage == [keep] and not keep.enraged, "最后一只正倒着：先不进狂暴")
	for i in left - 4:
		battle.step([])
	kit.expect(keep.state == S.SPENT, "玩家打出来的窗口照样给满")
	for i in 6:
		battle.step([])
	kit.expect(keep.enraged and keep.covered() and not _smack(battle, keep), "站起来以后罩住，进狂暴")
	var covered := 0
	while keep.covered():
		battle.step([])
		covered += 1
	kit.expect(covered >= 84 and covered <= 90, "狂暴演出约一秒半（还剩 %d 步）" % covered)
	battle.queue_free()
	# 正在补位暖场时变成最后一只：并在一起演，不重来一遍。
	battle = kit.duel(kit.party([&"eel_sushi"], true, true), [Kit.BAGUETTE])
	var one := _first(battle)
	kit.expect(one.enraged, "只上一只时直接从狂暴开始")
	var ticks := 0
	while one.state != S.ATTACK and ticks < 400:
		battle.step([])
		ticks += 1
	kit.expect(one.run != null and one.run.def == one.def.ultimate and ticks < 170, "可以直接进绝技（第 %d 步）" % ticks)
	battle.queue_free()


func _warm() -> void:
	var battle := kit.duel(kit.party(), [Kit.BAGUETTE])
	var one := _first(battle)
	var covered := 0
	var hits := 0
	while one.state == S.ENTER or one.covered():
		battle.step([])
		covered += 1 if one.covered() else 0
		hits += 1 if _smack(battle, one) and one.covered() else 0
	kit.expect(covered in [89, 90] and hits == 0, "开战罩一秒半（%d 步），打不动" % covered)
	battle.queue_free()


# --- 窗口和护盾 ---------------------------------------------------------

func _windows() -> void:
	# 破韧里再掉料、掉料里再破韧，总共倒的时间一样。
	var spans := []
	for order: Array in [["break", "crack"], ["crack", "break"]]:
		var battle := _solo(&"roe_sushi")
		var foe := _first(battle)
		var ticks := 0
		for what: String in order:
			if what == "break":
				foe._break()
			else:
				foe.crack(&"test")
			battle.step([])
			ticks += 1
		kit.expect(foe.state == S.BROKEN and foe.bare, "%s：显示成破韧，头上是光的" % "、".join(order))
		while foe.state != S.ROAM and ticks < 2000:
			battle.step([])
			ticks += 1
		spans.append(ticks)
		kit.expect(not foe.bare, "站起来以后料长回来")
		battle.queue_free()
	kit.expect(absi(spans[0] - spans[1]) <= 2 and spans[0] >= 440, "先后不影响总时长（%s 步）" % [spans])
	var battle := _solo(&"roe_sushi")
	var foe := _first(battle)
	foe.dizzy()
	for i in 60:
		battle.step([])
	foe.crack(&"test")
	kit.expect(foe.state == S.CRACKED and foe.down_ticks == foe.def.bare_ticks + foe.def.spent_ticks - 60, "转晕里再掉料，剩多久加多久")
	battle.queue_free()


func _guard() -> void:
	var battle := kit.duel(kit.party([&"mango_sushi", &"roe_sushi"]), [Kit.BAGUETTE])
	for i in 200:
		battle.step([])
	battle.encounter.pause = 1000000
	battle.encounter.turn = null
	var mango: Sushi = battle.encounter.stage[0]
	var roe: Sushi = battle.encounter.stage[1]
	for one: Sushi in [mango, roe]:
		one.let_go()
		one._enter(S.ROAM)
	var take := func(one: Sushi) -> float:
		var before := one.hp
		_smack(battle, one, 20.0)
		return (before - one.hp) / 20.0
	kit.expect(is_equal_approx(take.call(roe), 0.65) and is_equal_approx(take.call(mango), 0.65), "有护盾：两只都只受 65%")
	roe._break()
	kit.expect(is_equal_approx(take.call(roe), 1.15), "破韧加护盾：1 + 50% − 35% = 115%")
	var poise := mango.poise
	battle.deal(mango, Vector3.ZERO, 0.0, 0.0, 4.0, {"action": 1, "strike": 0, "weapon": battle.fighters[0].weapon.id, "source": &"melee", "owner": battle.fighters[0]})
	kit.expect(is_equal_approx(poise - mango.poise, 4.0), "减伤不影响削韧")
	mango.crack(&"test")
	kit.expect(is_equal_approx(take.call(roe), 1.5) and is_equal_approx(take.call(mango), 1.0), "芒果掉料：全场护盾一起消失")
	while mango.lying():
		battle.step([])
	battle.encounter.pause = 1000000
	kit.expect(is_equal_approx(take.call(mango), 0.65), "它站起来，护盾回来")
	mango.hp = 0.0
	battle.step([])
	kit.expect(battle.encounter.guard() == 0.0, "击败芒果，护盾解除")
	battle.queue_free()


# --- 芒果 ---------------------------------------------------------------

func _mango() -> void:
	var battle := _solo(&"mango_sushi")
	_place(battle, Vector3.ZERO, Vector3(0, 0, -5))
	var foe := _start(battle, 0)
	var hits := 0
	var reach_out := false
	for i in 150:
		battle.step([])
		hits += battle.events.filter(func(e: Dictionary) -> bool: return e.kind == &"hit" and e.target == battle.fighters[0] and e.dealt).size()
		for one in battle.foes:
			if one.def.id == &"mango_slice" and not one.returning:
				reach_out = reach_out or not one.untouchable()
	kit.expect(hits == 2, "飞片去回各打一次（%d 次）" % hits)
	kit.expect(not reach_out, "飞出去的时候打不到")
	battle.queue_free()
	# 去程站在旁边躲开，回程认准人这时候站的地方收拢：不动就挨，掉头以后走开就没事。
	for walk: bool in [false, true]:
		battle = _solo(&"mango_sushi")
		_place(battle, Vector3.ZERO, Vector3(4, 0, -4.4))
		foe = battle.encounter.stage[0]
		foe.target = null
		foe._begin(foe.def.attacks[0])
		foe.target = null
		var out := 0
		var back := 0
		for i in 160:
			# 转身瞄人以前先挪开，让三片都从旁边过去。
			var turning: bool = battle.foes.any(func(one: Node3D) -> bool: return one.def.id == &"mango_slice" and one.returning)
			if foe.state == S.ATTACK and foe.run.clock < 42:
				foe.facing = Vector3(0, 0, -1)
			battle.step([kit.frame(Vector3(1, 0, 0) if walk and turning else Vector3.ZERO)])
			for e in battle.events:
				if e.kind == &"hit" and e.target == battle.fighters[0] and e.dealt:
					back += 1 if turning else 0
					out += 0 if turning else 1
		kit.expect(out == 0 and back == (0 if walk else 1), "飞片去程落空，回程收拢：%s，挨 %d 下" % ["走开" if walk else "站着等", back])
		battle.queue_free()
	battle = _solo(&"mango_sushi")
	_place(battle, Vector3.ZERO, Vector3(0, 0, -8.5))
	foe = _start(battle, 0)
	for i in 105:
		battle.step([])
	var down := 0
	for one in battle.foes.duplicate():
		if one.def.id == &"mango_slice" and _smack(battle, one, 1.0):
			down += 1
			if down == 1:
				kit.expect(foe.state != S.CRACKED and not foe.bare, "打落一片还不够")
			if down == 2:
				break
	kit.expect(foe.state == S.CRACKED and foe.bare and not foe.guarding(), "回来的路上打落两片：掉料，护盾没了")
	battle.queue_free()
	# 护驾：跳到挨打的同伴和打他的人中间。
	battle = kit.duel(kit.party([&"mango_sushi", &"roe_sushi"]), [Kit.BAGUETTE])
	for i in 130:
		battle.step([])
	battle.encounter.pause = 1000000
	battle.encounter.turn = null
	var mango: Sushi = battle.encounter.stage[0]
	var roe: Sushi = battle.encounter.stage[1]
	for one: Sushi in [mango, roe]:
		one.let_go()
		one._enter(S.ROAM)
	mango.global_position = Vector3(6, 0, 4)
	roe.global_position = Vector3(-3, 0, 0)
	battle.fighters[0].global_position = Vector3(-3, 0, -1.6)
	_smack(battle, roe, 1.0)
	mango._begin(mango.def.attacks[1])
	for i in 66:
		battle.step([])
	kit.expect(mango.global_position.distance_to(roe.global_position) < 3.0 and mango.global_position.z < roe.global_position.z, "护驾：落在挨打的同伴前面")
	kit.expect(battle.fighters[0].global_position.distance_to(Vector3(-3, 0, -1.6)) > 0.8, "把人推开")
	battle.queue_free()


## 安可：贴着走没事，站在圈里圈外不动都会挨，绕着场边跑、连按冲刺也会挨。
func _encore() -> void:
	var battle := _solo(&"mango_sushi")
	_place(battle, Vector3.ZERO, Vector3(0, 0, -1.2))
	var foe := _start(battle, 2)
	kit.expect(not foe.guarding(), "绝技期间自己没有护盾")
	var hits := 0
	var me := battle.fighters[0]
	while foe.state == S.ATTACK:
		var way := kit.toward(me.global_position, foe.global_position)
		battle.step([kit.frame(way if me.global_position.distance_to(foe.global_position) > 1.3 else Vector3.ZERO, way)])
		hits += battle.events.filter(func(e: Dictionary) -> bool: return e.kind == &"hit" and e.target == me and e.dealt).size()
		_heal(battle)
	kit.expect(hits <= 1, "跟着它贴着走：挨 %d 下" % hits)
	kit.expect(foe.state == S.SPENT, "放完自己转晕")
	battle.queue_free()
	_many(&"mango_sushi", 2, "安可", 3)


## 连按冲刺的人每次都该挨到，平均不少于 least 下；会看的人平均不超过一下。
func _many(id: StringName, index: int, title: String, least: int) -> void:
	for style: String in ["dasher", "reader"]:
		var total := 0
		for seed_value in range(1, 5):
			var battle := _solo(id, [Kit.BAGUETTE], seed_value)
			var foe := _start(battle, index)
			kit.clear_tally()
			for i in 1300:
				battle.step([kit.call(style, battle, battle.fighters[0])])
				kit.fence(battle)
				kit.count(battle)
				_heal(battle)
				if foe.state != S.ATTACK and battle.foes.size() == 1 and battle.surges.is_empty() and battle.shots.is_empty() and battle.waves.is_empty():
					break
			for move in kit.landed:
				total += kit.landed[move]
			battle.queue_free()
		if style == "dasher":
			kit.expect(total >= least * 4, "%s：只会连按冲刺，四次里一共挨 %d 下" % [title, total])
		else:
			kit.expect(total <= 5, "%s：看懂了的人，四次里一共挨 %d 下" % [title, total])


# --- 鱼籽 ---------------------------------------------------------------

func _roe() -> void:
	var battle := _solo(&"roe_sushi")
	_place(battle, Vector3.ZERO, Vector3(0, 0, -5))
	var foe := _start(battle, 0)
	var seen := {}
	for i in 90:
		battle.step([])
		for one in battle.foes:
			if one.def.id == &"small_roe":
				seen[one] = true
	kit.expect(seen.size() == 5, "小鱼籽一串 %d 颗" % seen.size())
	battle.queue_free()
	battle = _solo(&"roe_sushi")
	_place(battle, Vector3.ZERO, Vector3(0, 0, -5))
	foe = _start(battle, 1)
	for i in 60:
		battle.step([])
	var big := _piece(battle, &"big_roe_piece")
	kit.expect(big != null and big.on_head() and big.hp == 15.0, "大鱼籽先在头上搓，15 血")
	kit.expect(battle.encounter.roe_out() and not battle.encounter.allows(foe.def.attacks[1]), "同时最多一颗")
	_smack(battle, big, 10.0)
	kit.expect(foe.state == S.ATTACK, "没打够 15 不破")
	_smack(battle, big, 10.0)
	battle.step([])
	kit.expect(foe.state == S.CRACKED and foe.bare, "还在头上时打爆：掉料")
	kit.expect(not battle.events.any(func(e: Dictionary) -> bool: return e.kind == &"foe_down"), "打爆的东西不算击杀")
	battle.queue_free()
	# 扔出来以后打爆：只对附近的寿司一点点伤，不掉料。
	battle = _solo(&"roe_sushi")
	_place(battle, Vector3.ZERO, Vector3(0, 0, -9))
	foe = _start(battle, 1)
	for i in 104:
		battle.step([])
	big = _piece(battle, &"big_roe_piece")
	var before := foe.hp
	_smack(battle, big, 15.0)
	battle.step([])
	kit.expect(is_equal_approx(before - foe.hp, foe.def.burst_damage) and not foe.bare, "飞出来以后打爆：附近的寿司掉 %.0f 血" % (before - foe.hp))
	battle.queue_free()


## 大鱼籽躲不掉：站着、一直跑、连按冲刺、每次都掐准时机冲刺，最后都会挨。打它才有用。
func _chase() -> void:
	for how: String in ["站着", "一直跑", "连按冲刺", "每次都掐准冲刺"]:
		var worst := 0
		var caught := 0
		var slips := 0
		for seed_value in range(1, 6):
			var battle := _solo(&"roe_sushi", [Kit.BAGUETTE], seed_value)
			_place(battle, Vector3.ZERO, Vector3(0, 0, -6))
			_start(battle, 1)
			var me := battle.fighters[0]
			var ticks := 0
			for i in 900:
				var big := _piece(battle, &"big_roe_piece")
				var f := kit.frame()
				if how != "站着" and big != null:
					var lap := Vector3(-me.global_position.z, 0, me.global_position.x).normalized()
					f = kit.frame(lap)
					if how == "连按冲刺":
						f.dodge = true
					elif how == "每次都掐准冲刺" and not big.on_head():
						var gap: float = big.global_position.distance_to(me.global_position) - 0.78
						f.dodge = gap < big.speed() / 60.0 * 4.0 or (big.phase == big.Phase.BACK and big._left <= 4)
				battle.step([f])
				kit.fence(battle)
				if big != null and not big.on_head():
					ticks += 1
				if battle.events.any(func(e: Dictionary) -> bool: return e.kind == &"hit" and e.target == me and e.dealt):
					caught += 1
					break
				if big != null:
					slips = maxi(slips, big.missed)
			worst = maxi(worst, ticks)
			battle.queue_free()
		kit.expect(caught == 5 and worst < 600, "大鱼籽 · %s：五次都被追上，最多撑 %.1f 秒、躲过 %d 回" % [how, worst / 60.0, slips])
	# 已经飞快了，迎着它掐准时机一次次穿过去：每错过一次回来得更快，最后落在冲刺冷却里。
	for hurry: int in [200, 260, 320]:
		var most := 0
		var caught := 0
		for seed_value in range(1, 6):
			var battle := _solo(&"roe_sushi", [Kit.BAGUETTE], seed_value)
			_place(battle, Vector3(0, 0, 6), Vector3(0, 0, -6))
			_start(battle, 1)
			var me := battle.fighters[0]
			var slips := 0
			for i in 700:
				var big := _piece(battle, &"big_roe_piece")
				var f := kit.frame()
				if big != null and not big.on_head():
					big.age = maxi(big.age, hurry)
					var way := kit.toward(me.global_position, big.global_position)
					# 再过三步就碰到，正好起冲。
					var near: float = big.global_position.distance_to(me.global_position) - 0.78
					f = kit.frame(way)
					f.dodge = big.phase != big.Phase.PAST and near < maxf(big.last_motion.length(), 0.05) * 3.0 + 0.25
					slips = big.missed
				battle.step([f])
				if battle.events.any(func(e: Dictionary) -> bool: return e.kind == &"hit" and e.target == me and e.dealt):
					caught += 1
					break
			most = maxi(most, slips)
			battle.queue_free()
		kit.expect(caught == 5 and most >= 1 and most <= 3, "大鱼籽飞快时（第 %d 步起）次次掐准穿过去：最多躲 %d 回" % [hurry, most])
	# 越拖越快：飞出七秒以后，三米外刚挥法棍就已经被打中。
	var battle := _solo(&"roe_sushi")
	_place(battle, Vector3(0, 0, 8), Vector3(0, 0, -6))
	_start(battle, 1)
	while _piece(battle, &"big_roe_piece") == null or _piece(battle, &"big_roe_piece").on_head():
		battle.step([])
	var big := _piece(battle, &"big_roe_piece")
	var me := battle.fighters[0]
	big.age = 420
	big.global_position = me.global_position + Vector3(0, 0, 3.0)
	big.flight = Vector3(0, 0, -1)
	var f := kit.frame(Vector3.ZERO, Vector3(0, 0, 1))
	f.attack = true
	battle.step([f])
	var hit_first := false
	for i in 20:
		if _saw(battle, &"roe_burst"):
			break
		if battle.events.any(func(e: Dictionary) -> bool: return e.kind == &"hit" and e.target == me and e.dealt):
			hit_first = true
			break
		battle.step([kit.frame(Vector3.ZERO, Vector3(0, 0, 1))])
	kit.expect(hit_first, "拖到最快以后，三米外才挥法棍来不及")
	battle.queue_free()


func _shades() -> void:
	var battle := _solo(&"roe_sushi")
	_place(battle, Vector3(0, 0, 3), Vector3.ZERO)
	var foe := _start(battle, 2)
	for i in 45:
		battle.step([])
	var fakes := battle.foes.filter(func(one: Node3D) -> bool: return one.def.id == &"roe_shade")
	kit.expect(fakes.size() == 2 and absf(foe.global_position.distance_to(battle.fighters[0].global_position) - 4.5) < 0.6, "三个围住人")
	kit.expect(not _smack(battle, fakes[0], 5.0, &"garlic") and fakes[0].alive(), "道具扫到的不算打错")
	_smack(battle, foe, 5.0, &"garlic")
	kit.expect(foe.state == S.ATTACK, "道具扫到真身也不破招")
	_smack(battle, fakes[0])
	battle.step([])
	kit.expect(foe.wrong == 1 and foe.grudge == battle.fighters[0], "第一次打错：真身盯上他")
	var stars := 0
	for i in 16:
		battle.step([])
		stars = maxi(stars, battle.shots.size())
	kit.expect(stars >= foe.def.rage_count, "马上朝他放一次大范围手里剑（%d 枚）" % stars)
	_smack(battle, fakes[1])
	battle.step([])
	kit.expect(foe.state == S.ROAM and is_equal_approx(foe.tempo, 1.5) and _piece(battle, &"roe_shade") == null, "第二次打错：不累趴，出手变成 1.5 倍")
	battle.encounter.pause = 0
	battle.step([])
	battle.step([])
	kit.expect(foe.run != null and is_equal_approx(foe.run.rate, 1.5), "接着就快着手出招")
	foe.dizzy()
	kit.expect(is_equal_approx(foe.tempo, 1.0), "到下一次倒下为止")
	battle.queue_free()
	battle = _solo(&"roe_sushi")
	_place(battle, Vector3(0, 0, 3), Vector3.ZERO)
	foe = _start(battle, 2)
	for i in 45:
		battle.step([])
	fakes = battle.foes.filter(func(one: Node3D) -> bool: return one.def.id == &"roe_shade")
	# 同一步先扫到假的、再扫到真的：算打中真身。
	_smack(battle, fakes[0])
	_smack(battle, foe)
	battle.step([])
	kit.expect(foe.state == S.CRACKED and foe.wrong == 0 and _piece(battle, &"roe_shade") == null, "打中真身：当场破招掉料，分身散掉")
	battle.queue_free()


# --- 鳗鱼 ---------------------------------------------------------------

func _eel() -> void:
	var battle := _solo(&"eel_sushi")
	_place(battle, Vector3(-4, 0, 0), Vector3(2, 0, 0))
	var foe := _start(battle, 0)
	var runs := 0
	var fastest := 0.0
	var was := false
	for i in 330:
		battle.step([])
		_heal(battle)
		if foe.rushing() and not was:
			runs += 1
		was = foe.rushing()
		fastest = maxf(fastest, foe.speed_now)
		if foe.state == S.ROAM:
			break
	kit.expect(runs == 2 and not foe.bare, "冲锋连着两次，场子中间不翻板")
	_eel_again()
	kit.expect(fastest > 12.0, "冲起来最快每秒 %.0f 米，平时每秒 %.1f 米" % [fastest, foe.def.speed])
	battle.queue_free()
	battle = _solo(&"eel_sushi")
	_place(battle, Vector3(5, 0, 0), Vector3(10.5, 0, 0))
	foe = _start(battle, 0)
	var ticks := 0
	while foe.state == S.ATTACK and ticks < 200:
		battle.step([kit.frame(Vector3(0, 0, 1) if foe.run.clock > 34 else Vector3.ZERO)])
		ticks += 1
	kit.expect(foe.state == S.CRACKED, "引到场边：刹不住，翻板掉料")
	battle.queue_free()
	# 同一条道，踩过果汁就会多滑到场边。
	for juicy: bool in [false, true]:
		battle = _solo(&"eel_sushi")
		_place(battle, Vector3(0, 0, 0), Vector3(6, 0, 0))
		battle.encounter.stage[0].def.charges = 1
		foe = _start(battle, 0)
		if juicy:
			battle.spill(preload("res://combat/content/sushi/avocado.tres").juice, Vector3(3, 0, 0))
		ticks = 0
		while foe.state == S.ATTACK and ticks < 200:
			battle.step([])
			_heal(battle)
			ticks += 1
		kit.expect(foe.bare == juicy, "踩过果汁：多滑一截，翻板" if juicy else "没踩果汁：停在场里")
		battle.queue_free()


## 第二次冲锋：头一次用冲刺躲开以后，站着不动、顺着原方向接着跑都会挨；看见预警横着走开就没事，冲刺看准了也躲得掉。
func _eel_again() -> void:
	for style: String in ["站着", "顺着跑", "横着走开", "看准再冲"]:
		var hits := 0
		var soonest := 999
		var latest := 0
		var gap := 0
		for far: float in [3.0, 4.5, 6.5]:
			for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD]:
				var battle := _solo(&"eel_sushi")
				_place(battle, Vector3(0, 0, -far * 0.5 - 1.0), Vector3(0, 0, far * 0.5 - 1.0))
				var foe := _start(battle, 0)
				var me := battle.fighters[0]
				var dashed := -1
				var stopped := -1
				for i in 220:
					var f := kit.frame()
					var again: bool = foe.acting(&"charge_again")
					var near: bool = foe.rushing() and foe.global_position.distance_to(me.global_position) < 2.6
					var out: Vector3 = foe.facing.cross(Vector3.UP)
					out *= 1.0 if (me.global_position - foe.global_position).dot(out) >= 0.0 else -1.0
					if dashed < 0 and near:
						f = kit.frame(side)
						f.dodge = true
						dashed = i
					elif dashed >= 0 and i > dashed + 13 and foe.state == S.ATTACK:
						if style == "顺着跑":
							f = kit.frame(side)
						elif style == "横着走开" and again and foe.run.clock > 8:
							f = kit.frame(out)
						elif style == "看准再冲" and again and near:
							f = kit.frame(out)
							f.dodge = true
					var was: bool = foe.rushing()
					battle.step([f])
					if dashed >= 0 and was and not foe.rushing() and stopped < 0:
						stopped = i
					if again and foe.rushing() and not was:
						gap = maxi(gap, i - stopped)
					for e in battle.events:
						if e.kind == &"hit" and e.target == me and e.dealt and again:
							hits += 1
							soonest = mini(soonest, i - dashed)
							latest = maxi(latest, i - dashed)
				battle.queue_free()
		if style in ["站着", "顺着跑"]:
			kit.expect(hits >= 8, "第二次冲锋，%s：九次挨 %d 次，在起冲后第 %d～%d 步，两次冲锋隔 %d 步" % [style, hits, soonest, latest, gap])
		else:
			kit.expect(hits == 0, "第二次冲锋，%s：九次挨 %d 次" % [style, hits])


## 三连怒涛：两层隔多久碰到人、一次冲刺过不去、跟着缺口走没事。
func _surge() -> void:
	for how: String in ["站着", "迎着冲", "顺着冲", "横着冲"]:
		var passed := 0
		var tries := 0
		# 起冲的时刻一步一步试过去，任何时机都不该穿过两层。
		for lead in range(0, 44, 2):
			var battle := _solo(&"eel_sushi")
			var foe := _first(battle)
			_place(battle, Vector3(8, 0, 8), Vector3(-1, 0, 0))
			foe.target = battle.fighters[0]
			foe._plan(Vector3.BACK)
			for surge in foe.planned:
				battle.surges.append(surge)
			foe.planned.clear()
			var first: RefCounted = battle.surges[0]
			var me := battle.fighters[0]
			var hit := false
			for i in 300:
				var f := kit.frame()
				var gap: float = me.global_position.dot(first.way) - first.front
				if how != "站着" and gap < 0.58 + 0.12 * lead:
					var way: Vector3 = {"迎着冲": -first.way, "顺着冲": first.way, "横着冲": -first.side * signf(first.gap - me.global_position.dot(first.side))}[how]
					# 冲刺加上接着跑，一有就再按。
					f = kit.frame(way)
					f.dodge = true
				battle.step([f])
				kit.fence(battle)
				hit = hit or battle.events.any(func(e: Dictionary) -> bool: return e.kind == &"hit" and e.target == me and e.dealt)
			tries += 1
			passed += 0 if hit else 1
			battle.queue_free()
			if how == "站着":
				break
		kit.expect(passed == 0, "怒涛 · %s：%d 种起冲时机，躲掉 %d 种" % [how, tries, passed])
	_many(&"eel_sushi", 2, "怒涛", 3)
	var battle := _solo(&"eel_sushi")
	var foe := _start(battle, 2)
	var ways := {}
	var crest := false
	var dive := false
	while foe.state == S.ATTACK:
		battle.step([])
		_heal(battle)
		for e in battle.events:
			if e.kind == &"surge":
				ways[e.surges[0].way] = e.surges.size()
		crest = crest or foe.cresting()
		dive = dive or (foe.run != null and foe.run.def == foe.def.dive)
	kit.expect(ways.size() == 3 and ways.values() == [2, 2, 2], "三次，每次两层，方向都不同")
	kit.expect(crest and dive and foe.state == S.SPENT, "最后站上浪尖，扑下来，然后转晕")
	battle.queue_free()


# --- 牛油果 -------------------------------------------------------------

func _avocado() -> void:
	var battle := _solo(&"avocado_sushi")
	_place(battle, Vector3.ZERO, Vector3(0, 0, -6))
	var foe := _start(battle, 0)
	for i in 160:
		battle.step([])
	kit.expect(battle.pools.size() == 3, "三颗炸弹留下 %d 滩果汁" % battle.pools.size())
	battle.queue_free()
	battle = _solo(&"avocado_sushi")
	_place(battle, Vector3.ZERO, Vector3(0, 0, -7))
	foe = _start(battle, 1)
	for i in 50:
		battle.step([])
	var pit := _piece(battle, &"bowl_pit")
	kit.expect(not _smack(battle, pit), "刚离手的一小段打不到，贴着乱打不白送")
	for i in 10:
		battle.step([])
	battle.fighters[0].facing = Vector3(0, 0, 1)
	kit.expect(_smack(battle, pit) and pit.returned, "果核打得回去")
	var full: float = foe.hp
	var bounced := 0
	for i in 60:
		battle.step([])
		bounced += battle.events.filter(func(e: Dictionary) -> bool: return e.kind == &"pit_bounce" and pit.returned).size()
		if foe.bare:
			break
	kit.expect(foe.state == S.CRACKED and foe.bare, "撞到它：掉料")
	kit.expect(absf(full - foe.hp - 42.0) < 0.5 and absf(foe.def.pit_back_damage - 42.0) < 0.01, "炮弹打掉它约十分之一的血（%.0f）" % (full - foe.hp))
	battle.queue_free()
	# 打偏了不再反弹，碰到场边就碎。
	battle = _solo(&"avocado_sushi")
	_place(battle, Vector3.ZERO, Vector3(0, 0, -7))
	foe = _start(battle, 1)
	for i in 62:
		battle.step([])
	pit = _piece(battle, &"bowl_pit")
	battle.fighters[0].facing = Vector3(1, 0, -0.4).normalized()
	_smack(battle, pit)
	var after := 0
	for i in 80:
		battle.step([])
		after += 1 if is_instance_valid(pit) and not pit.is_queued_for_deletion() and pit.returned and pit.bounces > 0 else 0
	kit.expect(after == 0 and not foe.bare, "打偏的炮弹不反弹，碰到场边就碎")
	battle.queue_free()
	# 撞到别的寿司：一样疼，也过芒果的护盾，但不掉料。
	battle = kit.duel(kit.party([&"avocado_sushi", &"mango_sushi"]), [Kit.BAGUETTE])
	for i in 130:
		battle.step([])
	battle.encounter.pause = 1000000
	var other: Sushi = battle.encounter.stage[1]
	var owner: Sushi = battle.encounter.stage[0]
	for one: Sushi in [owner, other]:
		one.let_go()
		one._enter(S.ROAM)
	for one in battle.foes.duplicate():
		if not one is Sushi:
			one.leaving = true
	battle.step([])
	owner.global_position = Vector3(-8, 0, 0)
	other.global_position = Vector3(6, 0, 0)
	battle.fighters[0].global_position = Vector3(-3, 0, 0)
	battle.fighters[0].facing = Vector3(1, 0, 0)
	pit = battle.encounter.serve(owner.def.pit, Vector3(-1.5, 0, 0), owner)
	pit.send(Vector3(0, 0, 1))
	pit.state_ticks = 30
	_smack(battle, pit)
	full = other.hp
	for i in 60:
		battle.step([])
	kit.expect(absf(full - other.hp - owner.def.pit_back_damage * (1.0 - battle.encounter.def.guard)) < 0.5 and not other.bare and not owner.bare, "撞到别的寿司：掉 %.0f 血，过护盾，不掉料" % (full - other.hp))
	battle.queue_free()
	battle = _solo(&"avocado_sushi")
	_place(battle, Vector3.ZERO, Vector3(0, 0, -7))
	foe = _start(battle, 1)
	battle.fighters[0].global_position = Vector3(2, 0, -3)
	bounced = 0
	var hurts := []
	var paces := []
	for i in 1400:
		_heal(battle)
		battle.step([])
		var one := _piece(battle, &"bowl_pit")
		if one != null:
			paces.append(one.flight.length())
		for e in battle.events:
			bounced += 1 if e.kind == &"pit_bounce" else 0
			if e.kind == &"hit" and e.dealt and e.target == battle.fighters[0]:
				hurts.append(e.amount)
	kit.expect(bounced == 16 and _piece(battle, &"bowl_pit") == null, "两颗果核各弹八次后散掉（一共 %d 次）" % bounced)
	kit.expect(paces.max() > paces[0] * 1.6 and absf(paces.max() - foe.def.pit_top) < 0.1, "越弹越快：每秒 %.1f 到 %.1f 米" % [paces[0], paces.max()])
	kit.expect(hurts.size() > 2 and hurts.max() > hurts.min() and hurts.max() <= foe.def.pit_damage * 1.6 + 0.01, "越弹越疼：%s" % [hurts.map(func(h: float) -> float: return snappedf(h, 0.1))])
	battle.queue_free()


func _duel() -> void:
	var battle := _solo(&"avocado_sushi", [Kit.BAGUETTE, Kit.BAGUETTE])
	var foe := _start(battle, 2)
	var speeds := []
	var preys := {}
	for i in 900:
		battle.step([])
		_heal(battle)
		if foe.state != S.ATTACK:
			break
		var pit := _piece(battle, &"duel_pit")
		if pit == null or pit.homeward:
			continue
		preys[pit.prey] = true
		if pit.global_position.distance_to(pit.prey.global_position) < 2.0 and not pit.untouchable():
			battle.fighters[0].facing = Vector3.FORWARD
			speeds.append(pit.speed())
			_smack(battle, pit)
	# 两个人轮着接，站得远近不同，各比各的。
	kit.expect(speeds.size() == 4 and speeds[0] < speeds[2] and speeds[1] < speeds[3], "对同一个人，下一个来回更快 %s" % [speeds])
	kit.expect(preys.size() == 2, "两个人时换着追")
	kit.expect(foe.state == S.CRACKED and foe.hp <= 1e5 - foe.def.duel_self_damage, "接不住：被自己的果核砸翻")
	battle.queue_free()
	battle = _solo(&"avocado_sushi")
	foe = _start(battle, 2)
	speeds = []
	for i in 900:
		battle.step([])
		_heal(battle)
		var pit := _piece(battle, &"duel_pit")
		if pit != null and not pit.homeward and pit.global_position.distance_to(pit.prey.global_position) < 2.0 and not pit.untouchable():
			battle.fighters[0].facing = Vector3.FORWARD
			speeds.append(pit.speed())
			_smack(battle, pit)
	kit.expect(speeds.size() == 4 and speeds[0] < speeds[1] and speeds[1] < speeds[2] and speeds[2] < speeds[3], "一个人时四个来回越来越快 %s" % [speeds])
	battle.queue_free()
	battle = _solo(&"avocado_sushi")
	foe = _start(battle, 2)
	var thrown := 0
	while foe.state == S.ATTACK:
		battle.step([])
		_heal(battle)
		thrown += battle.events.filter(func(e: Dictionary) -> bool: return e.kind == &"cast").size()
	kit.expect(thrown == 3 and foe.state == S.SPENT and not foe.bare, "一直不打：最多掏三颗，然后转晕")
	battle.queue_free()
	_many(&"avocado_sushi", 2, "对攻", 1)


# --- 转盘、果汁、进房 ---------------------------------------------------

func _ride() -> void:
	# 单人两只、双人三只，每样都要见到。
	var kinds := {}
	for row: Array in [[[&"eel_sushi", &"avocado_sushi", &"mango_sushi"], 2], [[&"roe_sushi", &"mango_sushi"], 1]]:
		var battle := kit.duel(kit.party(Array(row[0], TYPE_STRING_NAME, &"", null)), [Kit.BAGUETTE, Kit.BAGUETTE].slice(0, row[1]))
		var party: RefCounted = battle.encounter
		var who := "%d 只" % row[0].size()
		var casts: Array[int] = []
		var together := 0
		var on_belt := true
		var dizzy := 0
		var got_in := 0
		var blocked := 0
		var fast := 0.0
		var full := {}
		var worn := false
		for i in 60 * 70:
			battle.step([kit.frame(), kit.frame()].slice(0, row[1]))
			_heal(battle)
			if party.part == party.Part.RIDE:
				together = maxi(together, party.stage.filter(func(one: Sushi) -> bool: return one.state == S.ATTACK).size())
				for one: Sushi in party.stage:
					if not full.has(one):
						full[one] = [one.hp, one.poise]
					if one.riding and party.ride_hop(one) >= 1.0:
						on_belt = on_belt and one.global_position.distance_to(party.belt_at(party.belt_near(one.global_position))) < 0.3
						fast = maxf(fast, one.last_motion.length() * 60.0)
					# 武器和道具都来一下，再试着直接拆它的招。
					got_in += int(_smack(battle, one, 30.0)) + int(_smack(battle, one, 30.0, &"test"))
					blocked += 1
					one.crack(&"slices")
					worn = worn or one.hp != full[one][0] or one.poise != full[one][1] or one.lying()
			for e in battle.events:
				if e.kind == &"cast" and party.part == party.Part.RIDE and String(e.move).begins_with("ride_"):
					casts.append(battle.ticks)
					kinds[e.move] = true
				if e.kind == &"spent":
					dizzy += 1
			if dizzy > 0:
				break
		var spaced := true
		for i in range(1, casts.size()):
			spaced = spaced and casts[i] - casts[i - 1] >= 80
		kit.expect(casts.size() == 4 and together == 1 and spaced, "转台 %s：一只接一只，一共出手 %d 次" % [who, casts.size()])
		kit.expect(got_in == 0 and blocked > 200 and not worn, "转台 %s：从跳上去到停下来打不动、削不动韧、拆不掉料（试了 %d 次）" % [who, blocked])
		kit.expect(on_belt and fast > 7.0, "转台 %s：都坐在传送带上，每秒走 %.1f 米" % [who, fast])
		kit.expect(dizzy == row[0].size() and party.stage.all(func(one: Sushi) -> bool: return one.state == S.SPENT and one.vulnerable()), "转台 %s：停下来以后全部转晕，又打得动了" % who)
		for i in 40:
			battle.step([])
		kit.expect(party.stage.all(func(one: Sushi) -> bool: return party.inside(one.global_position, 2.0).distance_to(one.global_position) < 0.4), "从带上摔进场里")
		battle.queue_free()
	kit.expect(kinds.size() == 4, "四只各放各的招：%s" % [kinds.keys()])
	_ride_ways()


## 转台上每一招：站着不动会挨，只靠走也躲得开。
func _ride_ways() -> void:
	for id: StringName in [&"mango_sushi", &"roe_sushi", &"eel_sushi", &"avocado_sushi"]:
		for style: String in ["still", "reader"]:
			kit.clear_tally()
			for seed_value in range(1, 4):
				var other: StringName = &"roe_sushi" if id != &"roe_sushi" else &"eel_sushi"
				var battle := kit.duel(kit.party([id, other]), [Kit.BAGUETTE], seed_value)
				var party: RefCounted = battle.encounter
				while party.stage.any(func(one: Sushi) -> bool: return one.state != S.ROAM):
					battle.step([])
				party._board()
				while party.part == party.Part.RIDE:
					# 只看这一只，另一只轮到时跳过去。
					if party.turn == null and party._thrower % 2 == 1:
						party._thrower += 1
					battle.step([kit.call(style, battle, battle.fighters[0])])
					kit.fence(battle)
					kit.count(battle)
					_heal(battle)
				battle.queue_free()
			var hits := 0
			for many: int in kit.landed.values():
				hits += many
			if style == "still":
				kit.expect(hits >= 12, "转台 %s：站着不动，十二次出手挨 %d 下" % [id, hits])
			else:
				kit.expect(hits <= 2, "转台 %s：看着走，十二次出手挨 %d 下" % [id, hits])


func _juice() -> void:
	var beats := []
	for wet: bool in [false, true]:
		var battle := kit.field([Kit.BAGUETTE])
		if wet:
			battle.spill(preload("res://combat/content/sushi/avocado.tres").juice, Vector3.ZERO)
		var me := battle.fighters[0]
		var f := kit.frame(Vector3.ZERO, Vector3.FORWARD)
		f.attack = true
		battle.step([f])
		var ticks := 1
		while me.state == me.State.ATTACK and ticks < 200:
			battle.step([kit.frame(Vector3.ZERO, Vector3.FORWARD)])
			ticks += 1
		beats.append(ticks)
		if wet:
			while not battle.pools.is_empty():
				battle.step([])
				ticks += 1
			kit.expect(absi(ticks - 480) <= 3, "果汁留 %.1f 秒" % (ticks / 60.0))
		battle.queue_free()
	kit.expect(absf(float(beats[0]) / beats[1] - 0.7) < 0.06, "站在果汁上出手慢三成（%d 步变 %d 步）" % beats)


## 在真的房间里：补位期间门一直锁着，四只都倒下才开。
func _room() -> void:
	var session := kit.open([Kit.BAGUETTE])
	await physics_frame
	var room: Node3D = session.rooms[0]
	var waves: Array[Array] = [[kit.party()]]
	room.waves = waves
	var battle: Battle = session.battle
	battle.fighters[0].global_position = Vector3(room.global_position.x, 0, room.global_position.z)
	var middle := Vector2.ZERO
	for p in room.floor_shape:
		middle += p / room.floor_shape.size()
	battle.fighters[0].global_position = Vector3(middle.x, 0, middle.y)
	room.open_fight(battle)
	var opened_early := false
	var downs := 0
	var out := 0
	for i in 5000:
		battle.step([])
		room.step(battle)
		_heal(battle)
		for e in battle.events:
			downs += 1 if e.kind == &"foe_down" else 0
		if battle.encounter != null:
			opened_early = opened_early or not room.locked()
			for one: Sushi in battle.encounter.stage:
				if not room.contains(one.global_position):
					out += 1
				if one.state == S.ATTACK and i % 170 == 0:
					one.hp = 0.0
		if not room.locked():
			break
	kit.expect(not opened_early and downs == 1, "补位期间门不开")
	kit.expect(not room.locked(), "四只都倒下以后开门")
	kit.expect(out == 0, "没有一只跑到场外")
	kit.close(session)
