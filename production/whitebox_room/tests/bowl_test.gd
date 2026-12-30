extends SceneTree
## 青团第二阶段的骨架：转换和开场、两个身体共用一条血、轮流出手、花生屏障、三个倒地窗口怎么叠加。
## 四招各自的判定见 bowl_moves_test.gd。只推进规则，不出图。

const Kit = preload("kit.gd")
const Battle = Kit.Battle
const Fighter = Kit.Fighter
const Foe = preload("res://combat/foe.gd")
const QINGTUAN = preload("res://combat/content/qingtuan.tres")
const BOWL = preload("res://combat/content/qingtuan_bowl.tres")
const HEART = preload("res://combat/content/peanut_heart.tres")
const COLA = preload("res://combat/content/sauces/cola.tres")
const S := Foe.State

var kit := Kit.new(self)


func _initialize() -> void:
	await physics_frame
	_changes_body()
	_opens()
	_both_bodies()
	_one_kill()
	_order()
	_apart()
	_shield()
	_shield_each_player()
	_shield_and_cola()
	_shield_and_items()
	_tired()
	_cracked()
	_broken()
	_stacks_up()
	_any_order()
	_mends_smoothly()
	await _room()
	kit.finish("青团碗与花生之心专项")


# --- 共用 ---------------------------------------------------------------

func poke(b: Battle, foe: Foe, impact := 0.0, amount := 1.0, by := 0, extra := {}) -> float:
	var before := foe.hp
	var info := {"action": 0, "strike": 0, "weapon": b.fighters[by].weapon.id, "source": &"melee", "owner": b.fighters[by], "deed": null}
	info.merge(extra)
	b.deal(foe, b.fighters[by].global_position, amount, 0.0, impact, info)
	return before - foe.hp


func steps(b: Battle, count: int) -> void:
	for i in count:
		for man in b.fighters:
			man.hp = 1e6
		b.step([])


func noted(b: Battle, kind: StringName) -> Array:
	return b.events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


## 已经开打的第二阶段：[战斗, 碗, 心]。
func pair(players := 1, gap := 6.0) -> Array:
	var weapons := []
	weapons.resize(players)
	weapons.fill(Kit.BAGUETTE)
	var b := kit.field(weapons, 2.0)
	b.add_foe(BOWL, Vector3.FORWARD * gap)
	while b.foes[0].state != S.ROAM:
		steps(b, 1)
	return [b, b.foes[0], b.foes[1]]


## 一层一层把屏障打掉，隔够间隔。leave 是留几层。
func peel(b: Battle, heart: Foe, leave := 0) -> void:
	while heart.shield > leave:
		poke(b, heart)
		if heart.shield > leave:
			steps(b, HEART.shield_gap_ticks)


func until(b: Battle, foe: Foe, state: S) -> void:
	var t := 0
	while foe.state != state and t < 3000:
		steps(b, 1)
		t += 1


# --- 转换 ---------------------------------------------------------------

func _count_kills(b: Battle) -> Array:
	b.triggers.add_effect(&"none", false, func(_r: Kit.Rule, _f: RefCounted, _s: int) -> void: pass)
	return [b.triggers.hold(0, Kit.Rule.make({"id": &"boom", "on": &"kill", "effect": &"none"})),
		b.triggers.hold(0, Kit.Rule.make({"id": &"coin", "on": &"kill_reward", "effect": &"gold", "value": 5.0}))]


## 一阶段血条打空：不算倒下，演完换成碗和心，血条重新涨满，这段时间谁都打不动，场上也没有危险。
func _changes_body() -> void:
	var b := kit.field([Kit.BAGUETTE])
	var man := b.fighters[0]
	var old := b.add_foe(QINGTUAN, Vector3.FORWARD * 4.0)
	old.state = S.ROAM
	old.rest = 0
	var kills := _count_kills(b)
	while b.waves.is_empty():
		steps(b, 1)
	poke(b, old, 0.0, 1e6)
	var at := old.global_position
	var lost := 0.0
	var harmed := 0
	var danger := 0
	var left := 0
	var down := 0
	var empty := 0
	var bar := []
	var count := 0
	while count < 1000 and not (b.foes.size() == 2 and b.foes[0].state == S.ROAM):
		for foe: Foe in b.foes.duplicate():
			lost += poke(b, foe, 99.0, 1e6)
		steps(b, 1)
		count += 1
		harmed += noted(b, &"hit").filter(func(e: Dictionary) -> bool: return e.target is Fighter).size()
		danger += b.waves.size() + b.shots.size() + b.goos.size()
		left += noted(b, &"foe_left").size()
		down += noted(b, &"foe_down").size()
		empty += 1 if b.enemies_left() == 0 else 0
		if b.foes[0].def == BOWL:
			bar.append(b.foes[0].hp_shown() / BOWL.max_hp)
	var bowl: Foe = b.foes[0]
	var heart: Foe = b.foes[1]
	kit.expect(bowl.def == BOWL and heart.def == HEART and bowl.global_position.distance_to(at) < 0.01, "演完以后，碗留在原地，花生之心也上场了")
	kit.expect(absi(count - QINGTUAN.change_ticks - BOWL.opening_ticks) <= 1, "一共演 %d 步" % count)
	kit.expect(lost == 0.0 and harmed == 0 and danger == 0, "这段时间两边都打不动，场上没有任何危险")
	kit.expect(left == 1 and down == 0 and kills[0].fired == 0 and kills[1].fired == 0, "旧身体只是离场，不算倒下，也不算击杀")
	kit.expect(empty == 0, "全程没有一步是“场上没敌人”，不会误开门")
	var rising := range(1, bar.size()).all(func(i: int) -> bool: return bar[i] >= bar[i - 1])
	var full := bar.find(1.0)
	kit.expect(bar[0] < 0.01 and rising and full > 0 and bar.size() - full > 40, "新血条从空涨到满，满了以后还有 %d 步空档" % (bar.size() - full))
	kit.expect(bowl.hp == BOWL.max_hp and heart.shield == 12 and heart.global_position.distance_to(bowl.global_position) > 6.5, "开打时血是满的，屏障 12 层，心在 %.1f 米外" % heart.global_position.distance_to(bowl.global_position))
	kit.expect(man.hp == 1e6, "玩家也没被碰到")
	b.free()


## 直接从第二阶段开打，也走同一段开场。
func _opens() -> void:
	var b := kit.field([Kit.BAGUETTE])
	b.add_foe(BOWL, Vector3.FORWARD * 5.0)
	var seen := []
	for t in 400:
		steps(b, 1)
		if seen.is_empty() or seen[-1] != b.foes[0].state:
			seen.append(b.foes[0].state)
		if b.foes[0].state == S.ATTACK:
			break
	kit.expect(seen == [S.ENTER, S.OPENING, S.ROAM, S.ATTACK] and b.foes[0].run.def.id == &"bowl_sesame", "直接打第二阶段：落地、开场、歇一下，再由碗撒芝麻开头")
	b.free()


# --- 一条血，两个身体 ---------------------------------------------------

func _both_bodies() -> void:
	var p := pair()
	var b: Battle = p[0]
	var bowl: Foe = p[1]
	var heart: Foe = p[2]
	peel(b, heart)
	until(b, bowl, S.CRACKED)
	var man := b.fighters[0]
	# 把两个摆在一起，用真的一剑扫过去。
	bowl.global_position = man.global_position + Vector3(0.35, 0, -1.2)
	heart.global_position = man.global_position + Vector3(-0.35, 0, -1.2)
	heart._goal = heart.global_position
	heart._pace = Vector3.ZERO
	var before := bowl.hp
	var hits := []
	for t in 40:
		var f := kit.frame(Vector3.ZERO, Vector3.FORWARD)
		f.attack = t == 0
		b.step([f])
		hits.append_array(noted(b, &"hit").filter(func(e: Dictionary) -> bool: return e.target is Foe))
	var sum := 0.0
	for e: Dictionary in hits:
		sum += e.amount
	kit.expect(hits.size() == 2 and hits[0].target != hits[1].target and hits[0].action == hits[1].action, "同一下扫到碗和心，各算一次命中")
	kit.expect(is_equal_approx(before - bowl.hp, sum) and is_equal_approx(sum, hits[0].amount * 2.0) and bowl.hp == heart.hp, "从同一条血里扣两次：%.0f + %.0f" % [hits[0].amount, hits[1].amount])
	var poise := bowl.poise
	poke(b, bowl, 3.0)
	poke(b, heart, 3.0)
	kit.expect(is_equal_approx(poise - heart.poise, 6.0) and bowl.poise == heart.poise, "韧性也是同一条，打哪边都削")
	b.free()


## 不管最后一下打在哪边，还是一下同时打空，都只算倒下一个。
func _one_kill() -> void:
	for how: String in ["打碗", "打心", "同时打中两个"]:
		var p := pair()
		var b: Battle = p[0]
		var kills := _count_kills(b)
		peel(b, p[2])
		b.foes[0].hp = 5.0
		var small := b.add_foe(HEART.attacks[1].strikes[0].summon.foe, Vector3(3, 0, 0))
		small.keeper = p[1]
		if how != "打心":
			poke(b, p[1], 0.0, 50.0)
		if how != "打碗":
			poke(b, p[2], 0.0, 50.0)
		steps(b, 1)
		kit.expect(b.foes.is_empty() and noted(b, &"foe_down").size() == 1 and noted(b, &"foe_down")[0].foe == p[1] and noted(b, &"foe_left").size() == 2, how + "：两个身体和小青团一起退场，只记一次倒下")
		kit.expect(kills[0].fired == 1 and kills[1].fired == 1, how + "：击杀和击杀奖励各一次")
		b.free()


# --- 出招顺序 -----------------------------------------------------------

func _order() -> void:
	var p := pair()
	var b: Battle = p[0]
	var rounds := []
	var starts := []
	var halves := true
	var together := true
	var alone := 0
	var last := {}
	var tired := false
	for t in 9000:
		steps(b, 1)
		var bowl: Foe = p[1]
		var heart: Foe = p[2]
		# 小青团不清会占满名额，召唤就跳过，这里随手清掉。
		for foe: Foe in b.foes.duplicate():
			if foe.def.practice:
				foe.hp = 0.0
		if bowl.state == S.SPENT and not tired:
			together = together and heart.state == S.SPENT and bowl.run == null and heart.run == null
			rounds.append(starts)
			starts = []
		tired = bowl.state == S.SPENT
		for foe: Foe in [bowl, heart]:
			if foe.run != null and foe.run != last.get(foe):
				last[foe] = foe.run
				starts.append(foe.run.def.id)
				var other := heart if foe == bowl else bowl
				if other.run != null:
					halves = halves and other.run.clock >= other.run.def.total_ticks * BOWL.overlap - 1
		if bowl.state == S.ROAM and heart.state == S.ROAM:
			alone += 1
	kit.expect(rounds.size() >= 6 and rounds[0] == [&"bowl_sesame", &"heart_mirror", &"bowl_skip", &"heart_summon"], "第一轮照表：%s" % [rounds[0]])
	var each := rounds.all(func(r: Array) -> bool:
		return r.size() == 4 and [&"bowl_sesame", &"bowl_skip", &"heart_mirror", &"heart_summon"].all(func(id: StringName) -> bool: return r.count(id) == 1))
	kit.expect(each, "每一轮四招各打一次，共 %d 轮" % rounds.size())
	var turns := rounds.map(func(r: Array) -> bool: return String(r[0]).begins_with("bowl"))
	kit.expect(range(1, turns.size()).all(func(i: int) -> bool: return turns[i] != turns[i - 1]), "两边轮流开头")
	kit.expect(rounds.slice(1).any(func(r: Array) -> bool: return r.find(&"bowl_skip") < r.find(&"bowl_sesame")) and rounds.slice(1).any(func(r: Array) -> bool: return r.find(&"heart_summon") < r.find(&"heart_mirror")), "后面的轮次会打乱")
	kit.expect(halves, "后一个总在前一个打到一半以后才接上")
	kit.expect(together, "都打完就一起累倒")
	b.free()


## 两边真正伤人的那几下，不会挤在同一刻。
func _apart() -> void:
	var p := pair()
	var b: Battle = p[0]
	var ticks := [[], []]
	for t in 9000:
		steps(b, 1)
		for i in 2:
			var foe: Foe = p[1 + i]
			if foe.run == null:
				continue
			for strike: Resource in foe.run.def.strikes:
				if foe.run.clock == strike.danger_tick():
					ticks[i].append(t)
	var least := INF
	for one: int in ticks[0]:
		for other: int in ticks[1]:
			least = minf(least, absi(one - other))
	kit.expect(ticks[0].size() > 30 and ticks[1].size() > 10 and least >= BOWL.apart_ticks - 1, "碗和心伤人的时刻最近也隔着 %d 步（%d 下对 %d 下）" % [least, ticks[0].size(), ticks[1].size()])
	b.free()


# --- 花生屏障 -----------------------------------------------------------

func _shield() -> void:
	var p := pair()
	var b: Battle = p[0]
	var bowl: Foe = p[1]
	var heart: Foe = p[2]
	var hp := heart.hp
	var poise := heart.poise
	poke(b, heart, 20.0, 50.0)
	var e: Dictionary = noted(b, &"hit")[-1]
	kit.expect(heart.hp == hp and heart.poise == poise and heart.shield == 11 and e.dealt and e.amount == 0.0, "屏障还在：不掉血、不削韧，算打中，掉一层")
	poke(b, heart)
	kit.expect(heart.shield == 11, "同一步再打一下，不多掉")
	steps(b, HEART.shield_gap_ticks - 1)
	poke(b, heart)
	kit.expect(heart.shield == 11, "差一步到间隔，也不掉")
	steps(b, 1)
	poke(b, heart)
	kit.expect(heart.shield == 10, "隔够 %d 步，再掉一层" % HEART.shield_gap_ticks)
	steps(b, 400)
	kit.expect(heart.shield == 10, "平时不会自己长回来")
	kit.expect(poke(b, bowl, 0.0, 10.0) == 10.0, "碗没有屏障，照常掉血")
	b.free()
	for players in [2, 4]:
		var more := pair(players)
		kit.expect(more[2].shield == 12 + 6 * (players - 1), "%d 个人开打，屏障 %d 层" % [players, more[2].shield])
		more[0].free()


func _shield_each_player() -> void:
	var p := pair(2)
	var b: Battle = p[0]
	var heart: Foe = p[2]
	var full: int = heart.shield
	poke(b, heart, 0.0, 1.0, 0)
	poke(b, heart, 0.0, 1.0, 1)
	poke(b, heart, 0.0, 1.0, 0)
	poke(b, heart, 0.0, 1.0, 1)
	kit.expect(full - heart.shield == 2, "两个人同一步打中，各掉各的一层；间隔按每人分别算")
	b.free()


## 真的可乐光束：没攒层和攒满层都量一遍，每次打中都掉一层，不被间隔吃掉。
func _shield_and_cola() -> void:
	for layers: int in [0, 6]:
		var p := pair()
		var b: Battle = p[0]
		var heart: Foe = p[2]
		var man := b.fighters[0]
		b.pantry.fit(man, [COLA])
		heart.full_shield = 500
		heart.shield = 500
		heart.fallen = true
		var hits := 0
		for t in 600:
			man.global_position = Vector3(200, 0, 0)
			heart.global_position = Vector3(200, 0, -2.5)
			heart._goal = heart.global_position
			heart._pace = Vector3.ZERO
			if layers > 0:
				b._reporter.hits_of(0, man.weapon.id).landed = layers
			var f := kit.frame(Vector3.ZERO, Vector3.FORWARD)
			f.attack = t % 6 == 0
			man.hp = 1e6
			b.step([f])
			hits += noted(b, &"hit").filter(func(e: Dictionary) -> bool: return e.target == heart and e.dealt).size()
		kit.expect(hits > 25 and 500 - heart.shield == hits, "可乐攒着 %d 层时打中 %d 次，掉了 %d 层" % [layers, hits, 500 - heart.shield])
		b.free()


func _shield_and_items() -> void:
	var p := pair()
	var b: Battle = p[0]
	var heart: Foe = p[2]
	var lost := poke(b, heart, 5.0, 40.0, 0, {"by": &"some_item"})
	kit.expect(heart.shield == 12 and lost == 0.0, "道具触发的伤害也被挡下，但不掉层")
	b.free()


# --- 三个窗口 -----------------------------------------------------------

func _tired() -> void:
	var p := pair()
	var b: Battle = p[0]
	var bowl: Foe = p[1]
	var heart: Foe = p[2]
	until(b, bowl, S.SPENT)
	kit.expect(heart.state == S.SPENT and bowl.down_ticks == BOWL.spent_ticks, "累倒：两边一起，%d 步" % bowl.down_ticks)
	var home := 0
	while heart.global_position.distance_to(bowl.global_position) > 0.3 and home < 400:
		steps(b, 1)
		home += 1
	kit.expect(home < 70, "花生之心 %d 步落回碗里" % home)
	kit.expect(heart.shield == 12 and poke(b, heart, 1.0, 10.0) == 0.0 and heart.shield == 11, "歇着的时候屏障还在")
	kit.expect(poke(b, bowl, 5.0, 10.0) == 10.0 and is_equal_approx(bowl.poise, BOWL.poise - 5.0), "碗照常掉血、削韧，没有增伤")
	steps(b, BOWL.spent_ticks - home)
	kit.expect(bowl.state == S.ROAM and heart.state == S.ROAM and heart.shield == 11, "到点一起醒，屏障没碎就不会补满")
	steps(b, 30)
	kit.expect(heart.global_position.distance_to(bowl.global_position) > 4.0, "醒来马上分开，半秒后已经离开 %.1f 米" % heart.global_position.distance_to(bowl.global_position))
	b.free()


func _cracked() -> void:
	var p := pair()
	var b: Battle = p[0]
	var bowl: Foe = p[1]
	var heart: Foe = p[2]
	# 等心正在放水镜花生时打碎。
	while heart.seeds.is_empty():
		steps(b, 1)
	peel(b, heart, 1)
	steps(b, HEART.shield_gap_ticks)
	while heart.seeds.is_empty():
		steps(b, 1)
	var apart := heart.global_position
	poke(b, heart, 0.0, 30.0)
	var note: Array = noted(b, &"cracked")
	kit.expect(note.size() == 1 and note[0].ticks == HEART.crack_ticks and bowl.state == S.CRACKED and heart.state == S.CRACKED, "屏障打碎，两边一起瘫倒 %d 步" % HEART.crack_ticks)
	kit.expect(bowl.run == null and heart.run == null and heart.seeds.is_empty(), "手上的招都断了，还没爆的水镜花生一起消失")
	steps(b, 60)
	kit.expect(heart.fallen and heart.global_position.distance_to(apart) < 1.0 and heart.global_position.distance_to(bowl.global_position) > 2.0, "心掉在原地，和碗隔着 %.1f 米" % heart.global_position.distance_to(bowl.global_position))
	kit.expect(poke(b, heart, 4.0, 10.0) == 10.0 and poke(b, bowl, 0.0, 10.0) == 10.0 and is_equal_approx(heart.poise, BOWL.poise - 4.0), "这时打心能掉血、能削韧；两边都没有增伤")
	steps(b, HEART.crack_ticks - 60)
	kit.expect(bowl.state == S.ROAM and heart.state == S.ROAM and heart.shield == heart.full_shield and not heart.fallen, "瘫倒结束，屏障整个长回来，心又飘起来")
	b.free()


func _broken() -> void:
	var p := pair()
	var b: Battle = p[0]
	var bowl: Foe = p[1]
	var heart: Foe = p[2]
	peel(b, heart, 5)
	while heart.run == null:
		steps(b, 1)
	steps(b, 20)
	var at := heart.global_position
	poke(b, bowl, 99.0, 10.0)
	kit.expect(bowl.state == S.BROKEN and heart.state == S.BROKEN and bowl.broken_ticks == BOWL.break_ticks and heart.run == null, "破韧：碗趴下 %d 步，心也停手" % bowl.broken_ticks)
	steps(b, 60)
	kit.expect(not heart.fallen and heart.shield == 5 and heart.global_position.distance_to(at) < 1.0, "心悬在原处，屏障还是 5 层")
	kit.expect(is_equal_approx(poke(b, bowl, 0.0, 10.0), 15.0), "碗受伤加五成")
	poke(b, heart)
	kit.expect(heart.shield == 4 and bowl.poise > 0.0 and bowl.poise < BOWL.poise, "趁它停手能拆屏障；韧性条正在慢慢长")
	steps(b, BOWL.break_ticks - 60)
	kit.expect(bowl.state == S.ROAM and heart.state == S.ROAM and is_equal_approx(bowl.poise, BOWL.poise) and heart.shield == 4, "条长满就一起醒")
	b.free()


## 最赚的打法：一起歇着的时候打碎屏障，再打空韧性。
func _stacks_up() -> void:
	var p := pair()
	var b: Battle = p[0]
	var bowl: Foe = p[1]
	var heart: Foe = p[2]
	peel(b, heart, 1)
	until(b, bowl, S.SPENT)
	steps(b, 80)
	poke(b, heart)
	kit.expect(bowl.state == S.CRACKED and bowl.down_ticks == HEART.crack_ticks + BOWL.spent_ticks - 80, "累倒第 80 步打碎：剩下的 %d 步加进去，一共 %d 步" % [BOWL.spent_ticks - 80, bowl.down_ticks])
	steps(b, 50)
	kit.expect(heart.global_position.distance_to(bowl.global_position) < 0.3, "心留在碗里，两个还是挨在一起")
	var left: int = bowl.down_ticks - 50
	poke(b, heart, 99.0)
	kit.expect(bowl.state == S.BROKEN and bowl.broken_ticks == BOWL.break_ticks + left, "再打空韧性（打在心上也行）：又把剩下的 %d 步加进去，一共 %d 步" % [left, bowl.broken_ticks])
	kit.expect(is_equal_approx(poke(b, bowl, 0.0, 10.0), 15.0) and is_equal_approx(poke(b, heart, 0.0, 10.0), 10.0), "碗加五成，心照原样挨打")
	steps(b, bowl.broken_left)
	kit.expect(bowl.state == S.ROAM and heart.shield == heart.full_shield, "醒来时屏障长回来")
	b.free()


## 三个窗口不管谁先谁后，总共躺的时间一样，没有哪种顺序吃亏或重复算。
func _any_order() -> void:
	var totals := {}
	for order: String in ["累碎破", "累破碎", "碎破", "破碎", "累碎", "累破"]:
		var p := pair()
		var b: Battle = p[0]
		var bowl: Foe = p[1]
		var heart: Foe = p[2]
		peel(b, heart, 1)
		if order.begins_with("累"):
			until(b, bowl, S.SPENT)
		else:
			until(b, bowl, S.ROAM)
		var lying := 0
		for i in order.length():
			match order[i]:
				"碎":
					poke(b, heart)
				"破":
					poke(b, bowl, 99.0)
			steps(b, 20)
			lying += 20
		while not (bowl.state == S.ROAM or bowl.state == S.ATTACK) and lying < 3000:
			steps(b, 1)
			lying += 1
		totals[order] = lying
		kit.expect(heart.state == bowl.state or bowl.state == S.ATTACK or heart.state == S.ATTACK, "%s：两边一起醒，共躺 %d 步" % [order, lying])
		kit.expect(heart.shield == (heart.full_shield if order.contains("碎") else 1), order + "：碎过才补满屏障")
		b.free()
	kit.expect(totals["累碎破"] == totals["累破碎"] and totals["累碎破"] == BOWL.spent_ticks + HEART.crack_ticks + BOWL.break_ticks, "三个叠在一起，先碎后破和先破后碎都是 %d 步" % totals["累碎破"])
	kit.expect(totals["碎破"] == totals["破碎"] and totals["碎破"] == HEART.crack_ticks + BOWL.break_ticks, "只叠碎和破，两种顺序都是 %d 步" % totals["碎破"])


## 破韧途中打碎屏障：韧性条不跳、不倒退，只是长得慢一点，长满照样是醒来那一步。
func _mends_smoothly() -> void:
	var p := pair()
	var b: Battle = p[0]
	var bowl: Foe = p[1]
	peel(b, p[2], 1)
	poke(b, bowl, 99.0)
	steps(b, 100)
	var before := bowl.poise
	poke(b, p[2])
	var worst := 0.0
	var rising := true
	var last := before
	while bowl.state == S.BROKEN:
		steps(b, 1)
		rising = rising and bowl.poise > last - 0.0001
		worst = maxf(worst, absf(bowl.poise - last))
		last = bowl.poise
	kit.expect(rising and worst < 0.2 and is_equal_approx(last, BOWL.poise), "条从 %.1f 接着长到满，一步最多变 %.2f" % [before, worst])
	b.free()


# --- 整间房 -------------------------------------------------------------

## 两个阶段中途重开，都从头来，什么都不剩。
func _room() -> void:
	var s := Kit.Session.new()
	s.battle.rng.seed = 7
	root.add_child(s)
	Kit.Stage.new().build(s, "qingtuan")
	var man := Fighter.new()
	man.setup(0, Kit.BODY, Kit.WeaponInstance.new(Kit.BAGUETTE))
	s.battle.add_fighter(man, s.start_points[0])
	await physics_frame
	await physics_frame
	var b := s.battle
	var play := func(count: int) -> void:
		for t in count:
			man.hp = 1e6
			s.step([kit.frame()])
	for stop: String in ["转换中", "开场中", "召唤以后", "倒着的时候"]:
		man.global_position = Vector3(-3, 0, -6)
		var t := 0
		while b.foes.is_empty() or b.foes[0].state != S.ATTACK:
			play.call(1)
		var fresh: bool = b.foes.size() == 1 and b.foes[0].def == QINGTUAN and b.foes[0].hp == QINGTUAN.max_hp and b.foes[0].rounds == 1
		poke(b, b.foes[0], 0.0, 1e6)
		play.call(60)
		if stop != "转换中":
			play.call(QINGTUAN.change_ticks)
		if stop == "召唤以后":
			while b.foes.size() < 4 and t < 3000:
				play.call(1)
				t += 1
		elif stop == "倒着的时候":
			while b.foes[0].state != S.SPENT and t < 3000:
				play.call(1)
				t += 1
		var there := b.foes.size()
		s.restart()
		kit.expect(fresh and b.foes.is_empty() and b.waves.is_empty() and b.shots.is_empty() and b.goos.is_empty(), "%s重开（当时场上 %d 个），清得干净，下一次从一阶段开始" % [stop, there])
	# 从头打到倒下：中途不开门，倒下才开。
	man.global_position = Vector3(-3, 0, -6)
	while b.foes.is_empty() or b.foes[0].state != S.ATTACK:
		play.call(1)
	poke(b, b.foes[0], 0.0, 1e6)
	var early := false
	var inside := true
	for t in 1500:
		play.call(1)
		early = early or s.rooms[0].phase == s.rooms[0].Phase.CLEARED
		for foe: Foe in b.foes:
			inside = inside and s.rooms[0].contains(foe.global_position)
	kit.expect(not early and b.foes[0].def == BOWL, "转换和第二阶段打着的时候都不开门")
	kit.expect(inside, "碗、心和小青团始终在房里")
	poke(b, b.foes[0], 0.0, 1e6)
	play.call(90)
	kit.expect(s.rooms[0].phase == s.rooms[0].Phase.CLEARED and b.foes.is_empty(), "真正倒下才清场开门，小青团不挡门")
	kit.close(s)
