extends SceneTree
## 韧性、冲击波和青团一阶段的三招。只推进规则和姿势，不出图。

const Kit = preload("kit.gd")
const Battle = Kit.Battle
const FoeDef = Kit.FoeDef
const Foe = preload("res://combat/foe.gd")
const WaveDef = preload("res://combat/data/wave_def.gd")
const Fighter = Kit.Fighter
const FoeView = preload("../view/foe_view.gd")
const Effects = preload("../view/effects_view.gd")
const Models = preload("../view/models.gd")
const QINGTUAN = preload("res://combat/content/qingtuan.tres")
const STEP := 1.0 / 60.0
const S := Foe.State

var kit := Kit.new(self)


func _initialize() -> void:
	await physics_frame
	_steady()
	_break()
	_break_shrinks()
	_break_outlives_freeze()
	_spent_then_broken()
	_ring_is_thin()
	_ring_hits_once()
	_ring_and_dodge()
	_order()
	_hop_locks()
	_first_hop_is_walkable()
	_takes_turns()
	_boss_keeps_time()
	_sling_follows_the_thread()
	_sling_folds()
	_roll_sweeps()
	_roll_center_is_easier()
	_roll_and_dodge()
	_gives_in()
	_wave_paint()
	_dough_is_whole()
	_pose_flows()
	_pose_meets_rules()
	_line_and_bar_meet_rules()
	_stays_down()
	await _walls()
	await _restart()
	await _whole_room()
	Models.forget()
	kit.finish("青团专项")


# --- 共用 ---------------------------------------------------------------

## 由玩家打它一下，只算伤害和削韧。
func poke(b: Battle, foe: Foe, impact: float, amount := 1.0, by := 0) -> float:
	var before := foe.hp
	b.deal(foe, b.fighters[by].global_position, amount, 0.0, impact, {
		"action": 0, "strike": 0, "weapon": b.fighters[by].weapon.id, "source": &"melee", "owner": b.fighters[by], "deed": null})
	return before - foe.hp


func steps(b: Battle, count: int, frames := []) -> void:
	for i in count:
		b.step(frames)


func noted(b: Battle, kind: StringName) -> Array:
	return b.events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func roaming(b: Battle, def: FoeDef, at: Vector3) -> Foe:
	var foe := b.add_foe(def, at)
	foe.state = S.ROAM
	foe.rest = 0
	return foe


## 站着不动、没有招的靶子，只用来看韧性。
func dummy(rank: FoeDef.Rank) -> FoeDef:
	var def := FoeDef.new()
	def.rank = rank
	def.max_hp = 1e6
	def.poise = 10.0
	def.rooted = true
	def.look = &"bun"
	return def


func boss(gap: float, players := 1, spread := 30.0) -> Battle:
	var weapons := []
	weapons.resize(players)
	weapons.fill(Kit.BAGUETTE)
	var b := kit.field(weapons, spread)
	for fighter in b.fighters:
		fighter.hp = 1e6
	roaming(b, QINGTUAN, Vector3.FORWARD * gap)
	return b


## 只会这几招的青团。
func only(b: Battle, attacks: Array, opener: Resource = null) -> Foe:
	var foe: Foe = b.foes[0]
	foe.def = QINGTUAN.duplicate()
	var list: Array[Resource] = []
	list.assign(attacks)
	foe.def.attacks = Array(list, TYPE_OBJECT, &"Resource", preload("res://combat/data/action_def.gd"))
	foe.def.opener = opener
	return foe


func named(id: StringName) -> Resource:
	return ([QINGTUAN.opener] + QINGTUAN.attacks).filter(func(a: Resource) -> bool: return a.id == id)[0]


## 人就站在这里，不受击退和推挤影响，保护时间也关掉。
func pin(man: Fighter, at: Vector3) -> void:
	man.global_position = at
	man.push = Vector3.ZERO
	man.safe = 0


# --- 普通敌人的打断耐受 -------------------------------------------------

func _steady() -> void:
	var b := kit.field([Kit.BAGUETTE, Kit.BAGUETTE], 1.0)
	b.fighters[0].hp = 1e6
	b.fighters[1].hp = 1e6
	var def: FoeDef = Kit.BUN.duplicate()
	def.max_hp = 1e6
	var foe := roaming(b, def, Vector3.FORWARD * 1.5)
	b.step([])
	poke(b, foe, 99.0)
	kit.expect(foe.state == S.STAGGER and foe.run == null, "普通敌人韧性打空就被打断")
	kit.expect(foe.rest >= def.rest_ticks.x and foe.rest <= def.rest_ticks.y, "被打断后要照常歇完再出手：%d 步" % foe.rest)
	while foe.state == S.STAGGER:
		poke(b, foe, 99.0)
		b.step([])
	kit.expect(foe.poise == def.poise and foe.steady == def.steady_for(), "硬直结束时韧性是满的，从这时起开始稳住 %d 步" % foe.steady)
	kit.expect(def.steady_for() == def.rest_ticks.y + def.attacks[0].total_ticks, "没单独填时长时，由最长休息加最长一招算出")
	var worn := false
	var broke := false
	var struck := 0
	while foe.steady > 0:
		poke(b, foe, 99.0, 1.0, b.ticks % 2)
		b.step([])
		worn = worn or foe.poise < def.poise
		broke = broke or foe.state == S.STAGGER
		struck += noted(b, &"hit").filter(func(e: Dictionary) -> bool: return e.target is Fighter).size()
	kit.expect(not worn and not broke, "稳住时两名玩家轮流重击都不削韧、不打断")
	kit.expect(struck > 0, "稳住时它完整打出了一次手")
	poke(b, foe, 99.0, 1.0, 1)
	kit.expect(foe.state == S.STAGGER, "稳住结束后又能打断")
	def.steady_ticks = 0
	while foe.state == S.STAGGER:
		b.step([])
	poke(b, foe, 99.0)
	kit.expect(foe.state == S.STAGGER, "单独填 0 就没有耐受")
	b.free()


# --- 破韧 ---------------------------------------------------------------

func _break() -> void:
	for rank: FoeDef.Rank in [FoeDef.Rank.ELITE, FoeDef.Rank.BOSS]:
		var b := kit.field([Kit.BAGUETTE])
		var def := dummy(rank)
		var foe := roaming(b, def, Vector3.FORWARD * 3.0)
		var who := "精英" if rank == FoeDef.Rank.ELITE else "首领"
		poke(b, foe, 9.0)
		steps(b, 200)
		kit.expect(is_equal_approx(foe.poise, 1.0) and foe.state == S.ROAM, who + "没打空不会被打断，歇着也不自动回满")
		var last := poke(b, foe, 5.0, 10.0)
		kit.expect(foe.state == S.BROKEN and is_equal_approx(last, 10.0), who + "打空才破韧，打出破韧的那一下不加伤")
		kit.expect(noted(b, &"broken").size() == 1 and foe.poise == 0.0, who + "破韧发出一次通知，韧性条从空开始")
		var info := {"action": 0, "strike": 0, "weapon": b.fighters[0].weapon.id, "source": &"melee", "owner": b.fighters[0], "deed": null}
		b.deal(foe, Vector3.ZERO, 10.0, 0.0, 5.0, info)
		kit.expect(is_equal_approx(info.amount, 15.0) and foe.poise == 0.0, who + "破韧时伤害多五成，飘字用加过的数，也不再削韧")
		var rising := true
		var before := foe.poise
		var count := 0
		while foe.state == S.BROKEN and count < 1000:
			b.step([])
			count += 1
			rising = rising and foe.poise > before
			before = foe.poise
		kit.expect(count == def.break_ticks and rising and is_equal_approx(foe.poise, def.poise), "%s破韧 %d 步，韧性条一路往回长，长满就醒" % [who, count])
		kit.expect(is_equal_approx(poke(b, foe, 0.0, 10.0), 10.0), who + "醒来后伤害恢复原样")
		b.free()


func _break_shrinks() -> void:
	var b := kit.field([Kit.BAGUETTE])
	var def := dummy(FoeDef.Rank.BOSS)
	var foe := roaming(b, def, Vector3.FORWARD * 3.0)
	var lengths := []
	for i in 6:
		poke(b, foe, 99.0)
		lengths.append(foe.broken_ticks)
		steps(b, foe.broken_ticks)
	kit.expect(lengths == [240, 192, 154, 123, 120, 120], "每次破韧都比上次短，到下限为止：%s" % [lengths])
	b.free()


func _break_outlives_freeze() -> void:
	var b := kit.field([Kit.BAGUETTE])
	var foe := roaming(b, dummy(FoeDef.Rank.ELITE), Vector3.FORWARD * 3.0)
	poke(b, foe, 99.0)
	steps(b, 30)
	foe.freeze()
	kit.expect(foe.frozen == 120 and foe.state == S.BROKEN and foe.broken_left == 210, "冻结不清掉破韧")
	steps(b, 60)
	kit.expect(foe.frozen == 60 and foe.broken_left == 150, "冻着的时候破韧照样往下走")
	steps(b, 150)
	kit.expect(foe.state == S.ROAM and foe.frozen == 0, "破韧按原来的时长结束")
	b.free()


## 累瘫时把韧性打空：剩下的倒地时间加进破韧里。
func _spent_then_broken() -> void:
	var b := boss(6.0)
	var foe: Foe = b.foes[0]
	while foe.state != S.SPENT:
		b.step([])
	steps(b, 49)
	poke(b, foe, 5.0)
	kit.expect(foe.state == S.SPENT and is_equal_approx(foe.poise, foe.def.poise - 5.0), "累瘫时照样能削韧，零碎攻击不叫醒它")
	var weak := poke(b, foe, 0.0, 10.0)
	var left := foe.def.spent_ticks - foe.state_ticks
	poke(b, foe, 99.0)
	kit.expect(foe.state == S.BROKEN and foe.broken_ticks == foe.def.break_ticks + left and left > 0, "累瘫剩下的 %d 步加进破韧，一共 %d 步" % [left, foe.broken_ticks])
	kit.expect(is_equal_approx(weak, 10.0) and is_equal_approx(poke(b, foe, 5.0, 10.0), 15.0) and foe.poise == 0.0, "累瘫本身不加伤；转成破韧后从下一下开始加五成，也不能再削韧")
	steps(b, foe.broken_ticks - 1)
	kit.expect(foe.state == S.BROKEN and foe.poise < foe.def.poise, "差一步时条还没长满")
	b.step([])
	kit.expect(foe.state != S.BROKEN and is_equal_approx(foe.poise, foe.def.poise), "条长满的那一步醒来")
	var rested := false
	for t in 40:
		b.step([])
		rested = rested or foe.state == S.SPENT
	kit.expect(not rested and foe.state == S.ATTACK and foe.rounds == 2, "那次累瘫算用掉了，醒来直接开下一轮")
	b.free()
	# 自己累瘫到点就醒，削掉的韧性不会白白回满。
	var c := boss(6.0)
	var tired: Foe = c.foes[0]
	while tired.state != S.SPENT:
		c.step([])
	poke(c, tired, 5.0)
	steps(c, tired.def.spent_ticks + 5)
	kit.expect(tired.state != S.SPENT and is_equal_approx(tired.poise, tired.def.poise - 5.0), "累瘫不清空也不回满韧性条")
	c.free()


# --- 冲击波 -------------------------------------------------------------

func ring(speed := 6.0) -> WaveDef:
	var def := WaveDef.new()
	def.start = 1.0
	def.reach = 9.0
	def.speed = speed
	def.band = 0.35
	def.damage = 10.0
	return def


func _ring_is_thin() -> void:
	var b := kit.field([Kit.BAGUETTE])
	var man := b.fighters[0]
	var wave := b.launch_wave(ring(), &"foes", Vector3.FORWARD * 5.0)
	var outer := 0.0
	var early := false
	while not wave.over:
		b.step([])
		if man.hp < 100.0 and outer == 0.0:
			outer = wave.radius
		early = early or (man.hp < 100.0 and wave.radius + wave.def.band * 0.5 + man.radius() < 5.0 - 0.001)
	kit.expect(not early and absf(outer - (5.0 - 0.175 - man.radius())) < 0.11, "环碰到人之前不伤人，碰到时半径 %.2f" % outer)
	kit.expect(man.hp == 90.0, "一圈走完只打中一次")
	kit.expect(b.waves.is_empty(), "走到头自己消失")
	# 站在环里头：从中心放出、已经走过去的环不再伤人。
	man.hp = 100.0
	man.safe = 0
	var inside := b.launch_wave(ring(), &"foes", man.global_position)
	steps(b, 60)
	kit.expect(man.hp == 100.0 and inside.radius > 6.0, "环里头一直安全")
	var far := b.launch_wave(ring(), &"foes", Vector3.FORWARD * 10.0)
	while not far.over:
		b.step([])
	kit.expect(man.hp == 100.0, "环走不到的外面也安全")
	b.free()


func _ring_hits_once() -> void:
	var b := kit.field([Kit.BAGUETTE, Kit.BAGUETTE], 2.0)
	# 保护时间关掉，才看得出是不是每圈只算一次。
	var def := ring(1.2)
	def.safe_ticks = 0
	var hits := {}
	var source := Vector3(0, 0, -4)
	var foe := roaming(b, dummy(FoeDef.Rank.BOSS), source)
	var first := b.launch_wave(def, foe.team, foe.global_position)
	foe.global_position = Vector3(20, 0, 20)
	steps(b, 20)
	var second := b.launch_wave(def, foe.team, source)
	kit.expect(b.waves.size() == 2 and first.radius > second.radius, "场上可以同时有好几圈")
	while not b.waves.is_empty():
		b.step([])
		for e in noted(b, &"hit"):
			if e.dealt:
				hits[[e.wave, e.target.slot]] = hits.get([e.wave, e.target.slot], 0) + 1
	kit.expect(first.at == source, "放出后中心不跟着首领走")
	kit.expect(hits.size() == 4 and hits.values().all(func(n: int) -> bool: return n == 1), "两圈对两个人各打一次：%s" % [hits.values()])
	b.free()


func _ring_and_dodge() -> void:
	var b := kit.field([Kit.BAGUETTE])
	var man := b.fighters[0]
	var wave := b.launch_wave(ring(), &"foes", Vector3.FORWARD * 5.0)
	var perfect := 0
	var pressed := false
	while not wave.over:
		var f := kit.frame(Vector3.FORWARD)
		if not pressed and wave.radius + 0.9 > man.global_position.distance_to(wave.at):
			f.dodge = true
			pressed = true
		b.step([f])
		perfect += noted(b, &"perfect_dodge").size()
	kit.expect(man.hp == 100.0 and perfect == 1, "迎着环闪过去不受伤，算一次完美闪避")
	b.free()


# --- 出招顺序 -----------------------------------------------------------

func _order() -> void:
	var b := boss(4.0)
	# 别的近战已经占满出手名额，也不该让它等。
	for i in 3:
		var other := roaming(b, Kit.BUN, Vector3(40 + i * 3, 0, 40))
		other.run = preload("res://combat/attack_run.gd").new(Kit.BUN.attacks[0], other)
		other.state = S.ATTACK
	var foe: Foe = b.foes[0]
	var rounds := [[]]
	var spent := 0
	var idle := 0
	var idle_worst := 0
	var waves := []
	var slams := 0
	var last: RefCounted
	for t in 9000:
		b.step([])
		if foe.run != null and foe.run != last:
			last = foe.run
			rounds[-1].append(foe.run.def.id)
			waves.append(0)
		if not waves.is_empty():
			waves[-1] += noted(b, &"wave").size()
		slams += noted(b, &"slam").size()
		for e in noted(b, &"spent"):
			if e.foe == foe:
				spent += 1
				rounds.append([])
		if foe.state in [S.SPENT, S.ENTER]:
			idle = 0
		elif foe.run == null:
			idle += 1
			idle_worst = maxi(idle_worst, idle)
		if rounds.size() > 8:
			break
	rounds.pop_back()
	var names := [&"qingtuan_triple", &"qingtuan_sling", &"qingtuan_roll"]
	var later := rounds.slice(1)
	kit.expect(rounds[0] == [&"qingtuan_hop", &"qingtuan_sling", &"qingtuan_roll"], "第一轮固定是单跳、拉丝弹射、搓条横扫")
	kit.expect(later.size() == 7 and later.all(func(r: Array) -> bool: return r.size() == 3 and names.all(func(n: StringName) -> bool: return r.has(n))) and spent == rounds.size(), "之后每轮三连跳、弹射、横扫各一次，打完累瘫一次")
	kit.expect(later.any(func(r: Array) -> bool: return r != names), "后面的轮次会打乱")
	kit.expect(idle_worst <= 1, "招与招之间不停手，也不等别的敌人让出名额：最多空 %d 步" % idle_worst)
	kit.expect(waves.count(1) == rounds.size() and waves.max() == 1 and slams == 1 + later.size() * 3, "每轮只有跳跃碾压放一圈波，三连跳砸三次")
	b.free()
	var again := boss(4.0)
	while again.waves.is_empty():
		again.step([])
	kit.expect(again.foes[0].run.def.id == &"qingtuan_hop", "第一圈波由单跳放出")
	while again.foes[0].run == null or again.foes[0].run.def.id != &"qingtuan_triple":
		again.step([])
	var hops := 0
	while again.foes[0].run != null:
		again.step([])
		hops += noted(again, &"slam").size()
		if not noted(again, &"wave").is_empty():
			break
	kit.expect(hops == 3, "三连跳第三下才带波")
	again.free()


# --- 跳跃 ---------------------------------------------------------------

func _hop_locks() -> void:
	var b := boss(5.0)
	var foe: Foe = b.foes[0]
	var followed := false
	var locked := Vector3.INF
	var drifted := false
	var shoved := false
	var landed := Vector3.INF
	while landed == Vector3.INF:
		var before: Vector3 = foe.landing
		b.step([kit.frame(Vector3.RIGHT)])
		if foe.airborne():
			if locked == Vector3.INF:
				locked = foe.landing
			drifted = drifted or foe.landing != locked
			poke(b, foe, 0.0)
			b.deal(foe, foe.global_position + Vector3.LEFT, 1.0, 3.0, 0.0, {"action": 0, "strike": 0, "weapon": b.fighters[0].weapon.id, "source": &"melee", "owner": b.fighters[0], "deed": null})
		elif foe.hopping():
			followed = followed or (before != foe.landing and foe.landing.distance_to(b.fighters[0].global_position) < 0.1)
		if not noted(b, &"slam").is_empty():
			landed = noted(b, &"slam")[0].at
	kit.expect(followed, "压扁时落点跟着人走")
	kit.expect(not drifted and locked != Vector3.INF, "离地后落点锁死")
	kit.expect(landed.distance_to(locked) < 0.02, "空中挨了重击也砸在锁定处，偏差 %.3f 米" % landed.distance_to(locked))
	var stood: Vector3 = foe.global_position
	b.fighters[0].global_position = stood + Vector3(0.3, 0, 0)
	steps(b, 5)
	kit.expect(foe.global_position.distance_to(stood) < 0.01, "人挤不动它")
	b.free()


func _first_hop_is_walkable() -> void:
	for distance: float in [2.0, 4.0, 6.5]:
		var b := boss(distance)
		var man := b.fighters[0]
		var hurt := 0
		var slammed := false
		while not slammed or b.foes[0].run.clock <= 88:
			b.step([kit.frame(Vector3.RIGHT)])
			slammed = slammed or not noted(b, &"slam").is_empty()
			hurt += noted(b, &"hit").filter(func(e: Dictionary) -> bool: return e.target == man and e.dealt).size()
		kit.expect(hurt == 0, "离 %.1f 米一直横走，走得出第一跳的落点" % distance)
		b.free()


func _takes_turns() -> void:
	var b := boss(3.0, 3, 2.0)
	var foe: Foe = b.foes[0]
	var chased := []
	var total := func() -> int: return foe._chased.values().reduce(func(a: int, n: int) -> int: return a + n, 0)
	while chased.size() < 9:
		b.step([])
		if total.call() > chased.size():
			chased.append(foe.target.slot)
	var fair := true
	for i in 3:
		var group := chased.slice(i * 3, i * 3 + 3)
		group.sort()
		fair = fair and group == [0, 1, 2]
	kit.expect(fair, "三个人轮流被追：%s" % [chased])
	b.fighters[0].hp = 0.0
	b.fighters[0].state = Fighter.State.DOWN
	b.fighters[1].hp = 0.0
	b.fighters[1].state = Fighter.State.DOWN
	var wrong := false
	var again := 0
	var known: int = total.call()
	for t in 900:
		b.step([])
		if total.call() > known:
			known = total.call()
			again += 1
			wrong = wrong or foe.target != b.fighters[2]
	kit.expect(not wrong and again > 3, "倒地的人不再被追")
	b.fighters[2].hp = 0.0
	b.fighters[2].state = Fighter.State.DOWN
	steps(b, 900)
	kit.expect(foe.state in [S.ROAM, S.SPENT], "没人可打时停在原地")
	b.free()


## 一直挨带顿帧的打，出招节奏也不变。
func _boss_keeps_time() -> void:
	var gaps := []
	for beaten: bool in [false, true]:
		var b := boss(3.0)
		var foe: Foe = b.foes[0]
		foe.def = QINGTUAN.duplicate()
		foe.def.poise = 1e9
		foe.poise = 1e9
		foe.hp = 1e9
		var times := []
		var last: RefCounted
		while times.size() < 4:
			var f := kit.frame(Vector3.ZERO, b.fighters[0].global_position.direction_to(foe.global_position))
			f.attack = beaten
			b.step([f])
			if foe.run != last:
				last = foe.run
				times.append(b.ticks)
		gaps.append([times[1] - times[0], times[2] - times[1], times[3] - times[2]])
		b.free()
	kit.expect(gaps[0] == gaps[1], "挨不挨打，三招各用多久都一样：%s" % [gaps[0]])


# --- 拉丝弹射 -----------------------------------------------------------

## 丝和地上那条画在哪里，就打在哪里：把人放在线的四周，挨没挨打都要和“离线多远”对得上。
func _sling_follows_the_thread() -> void:
	var followed := true
	var locked := true
	var wrong := []
	var tried := 0
	var most := 0
	for along: float in [-0.12, 0.0, 0.35, 0.7, 1.0, 1.1]:
		for off: float in [0.0, 0.5, 0.82, 0.86, 0.9, 0.94, 1.6]:
			var b := boss(5.0)
			var foe := only(b, [named(&"qingtuan_sling")])
			var man := b.fighters[0]
			while foe.slinging() != "draw":
				var before: Vector3 = foe.landing
				b.step([kit.frame(Vector3.RIGHT)])
				if foe.slinging() == "lob" and foe.run.segment_clock() > 1:
					followed = followed and foe.landing != before and foe.landing.distance_to(man.global_position) < foe.BEHIND + 0.2
			var lane: PackedVector3Array = foe.lane()
			var way := lane[0].direction_to(lane[1])
			var at := lane[0].lerp(lane[1], along) + way.cross(Vector3.UP) * off
			var hits := 0
			while foe.slinging() in ["draw", "thrust"]:
				pin(man, at)
				b.step([])
				locked = locked and foe.lane()[0] == lane[0] and foe.lane()[1] == lane[1]
				hits += noted(b, &"hit").filter(func(e: Dictionary) -> bool: return e.target == man and e.dealt).size()
			var distance := Geometry3D.get_closest_point_to_segment(at, lane[0], lane[1]).distance_to(at)
			tried += 1
			most = maxi(most, hits)
			if (hits > 0) != (distance <= 0.6 + man.radius()):
				wrong.append([along, off, hits])
			b.free()
	kit.expect(followed, "瞄准时粘点跟着人走，总在人身后")
	kit.expect(locked, "糯米甩出去以后，粘点不再动")
	kit.expect(wrong.is_empty(), "线附近 %d 个位置，挨没挨打都和画出来的那条一致 %s" % [tried, wrong])
	kit.expect(most == 1, "弹一次最多打中一次")


func _sling_folds() -> void:
	# 看见丝绷起来就往线的侧面走，不用闪避。
	for distance: float in [2.0, 4.0, 7.0]:
		var b := boss(distance)
		var foe := only(b, [named(&"qingtuan_sling")])
		var man := b.fighters[0]
		var ends := []
		var hurt := 0
		while foe.state != S.SPENT:
			var away := Vector3.ZERO
			if foe.slinging() in ["draw", "thrust"]:
				var lane: PackedVector3Array = foe.lane()
				var side := lane[0].direction_to(lane[1]).cross(Vector3.UP)
				away = side * (1.0 if side.dot(man.global_position - lane[0]) >= 0.0 else -1.0)
			b.step([kit.frame(away)])
			hurt += noted(b, &"hit").filter(func(e: Dictionary) -> bool: return e.target == man and e.dealt).size()
			for e in noted(b, &"splat"):
				ends.append(e.at)
		kit.expect(ends.size() == 3 and hurt == 0, "离 %.1f 米，丝绷起来再往线的侧面走，三次都躲得开" % distance)
		b.free()
	var c := boss(5.0)
	var foe := only(c, [named(&"qingtuan_sling")])
	var spots: Array[Vector3] = [foe.global_position]
	var hit := 0
	while foe.state != S.SPENT:
		pin(c.fighters[0], Vector3.ZERO)
		c.step([])
		hit += noted(c, &"hit").size()
		for e in noted(c, &"splat"):
			spots.append(e.at)
	kit.expect(hit == 3, "站着不动，三次都会挨打")
	var still := _turns(spots)
	kit.expect(still.size() == 2 and still.all(func(a: float) -> bool: return absf(a) < 168.0), "站着不动也不在同一条线上来回：%s 度" % [still.map(func(a: float) -> int: return roundi(a))])
	c.free()
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT]:
		var d := boss(5.0)
		var walker := only(d, [named(&"qingtuan_sling")])
		var path: Array[Vector3] = [walker.global_position]
		while walker.state != S.SPENT:
			d.step([kit.frame(side)])
			for e in noted(d, &"splat"):
				path.append(e.at)
		var turns := _turns(path)
		kit.expect(turns.size() == 2 and turns.all(func(a: float) -> bool: return absf(a) < 165.0) and signf(turns[0]) != signf(turns[1]), "追着横走的人弹，折成之字：%s 度" % [turns.map(func(a: float) -> int: return roundi(a))])
		d.free()


## 每次落定后转了多少度再弹出去。
func _turns(spots: Array[Vector3]) -> Array:
	var out := []
	for i in range(1, spots.size() - 1):
		out.append(rad_to_deg((spots[i] - spots[i - 1]).signed_angle_to(spots[i + 1] - spots[i], Vector3.UP)))
	return out


# --- 搓条横扫 -----------------------------------------------------------

## 四周各站一个人，远近不同。谁挨打都得是长条正好扫到他，每个方向每人最多一次。
func _roll_sweeps() -> void:
	var b := boss(5.0, 4)
	var foe := only(b, [named(&"qingtuan_roll")])
	var center := foe.global_position
	var spots := []
	for i in 4:
		spots.append(center + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 4 + 0.2) * (2.2 if i % 2 else 3.2))
	var when := [{}, {}]
	var twice := false
	var honest := true
	var worst := 0
	var turned := [0.0, 0.0]
	while foe.state != S.SPENT:
		for i in 4:
			pin(b.fighters[i], spots[i])
		var was := foe.facing
		b.step([])
		if foe.run == null:
			continue
		var turn := 0 if foe.run.clock <= foe.run.def.strikes[0].close_tick else 1
		turned[turn] += was.signed_angle_to(foe.facing, Vector3.UP) if foe.run.clock >= foe.run.def.strikes[0].open_tick else 0.0
		var now := noted(b, &"hit").filter(func(e: Dictionary) -> bool: return e.target is Fighter and e.dealt)
		worst = maxi(worst, now.size())
		for e in now:
			twice = twice or when[turn].has(e.target.slot)
			when[turn][e.target.slot] = foe.run.clock
			var bar: PackedVector3Array = foe.bar()
			honest = honest and Geometry3D.get_closest_point_to_segment(spots[e.target.slot], bar[0], bar[1]).distance_to(spots[e.target.slot]) <= 0.36 + e.target.radius() + 0.001
	kit.expect(when[0].size() == 4 and when[1].size() == 4 and not twice, "正着反着各转一圈，每个方向每人正好挨一次")
	kit.expect(honest, "挨打的那一刻，长条确实压在他身上")
	kit.expect(worst <= 2, "一步里最多扫到两头各一个人，不是整圈一起")
	kit.expect(range(2).all(func(i: int) -> bool: return absi(when[0].get(i, 0) - when[0].get(i + 2, 99)) <= 1), "两头都算：正对面的两个人同时挨打")
	var order: Array = when[0].values()
	kit.expect(order.max() - order.min() > 25, "先后差了 %d 步" % (order.max() - order.min()))
	kit.expect(absf(rad_to_deg(turned[0]) - 360.0) < 1.0 and absf(rad_to_deg(turned[1]) + 360.0) < 1.0, "先转一圈，再反着转回来：%d、%d 度" % [roundi(rad_to_deg(turned[0])), roundi(rad_to_deg(turned[1]))])
	b.free()


## 跟着长条转：贴着中心走得赢它，站在外圈走不赢。停顿时原地等，它往回转了再跟上。
func _roll_center_is_easier() -> void:
	var hurt := []
	for radius: float in [1.15, 3.0]:
		var b := boss(4.0)
		var foe := only(b, [named(&"qingtuan_roll")])
		var man := b.fighters[0]
		var hits := 0
		pin(man, foe.global_position + Vector3.BACK * radius)
		while foe.state != S.SPENT:
			var out := man.global_position - foe.global_position
			var clock: int = foe.run.clock if foe.run != null else 0
			var strikes: Array = foe.run.def.strikes if foe.run != null else []
			var side := 0.0
			if foe.run != null and clock >= strikes[0].open_tick:
				side = 1.0 if clock <= strikes[0].close_tick else (-1.0 if clock >= strikes[1].open_tick else 0.0)
			# 沿着圆走，离远了就往里收。
			var way := Vector3.UP.cross(out.normalized()) * side + out.normalized() * (radius - out.length()) * 4.0
			b.step([kit.frame(way.normalized() if side != 0.0 else Vector3.ZERO)])
			hits += noted(b, &"hit").filter(func(e: Dictionary) -> bool: return e.target == man and e.dealt).size()
		hurt.append(hits)
		b.free()
	kit.expect(hurt[0] == 0 and hurt[1] > 0, "跟着它转：贴着中心挨 %d 下，站外圈挨 %d 下" % hurt)


func _roll_and_dodge() -> void:
	var b := boss(4.0)
	var foe := only(b, [named(&"qingtuan_roll")])
	var man := b.fighters[0]
	var spot := foe.global_position + Vector3.BACK * 2.4
	pin(man, spot)
	var hurt := 0
	var perfect := 0
	var pressed := false
	while foe.state != S.SPENT and (foe.run == null or foe.run.clock <= foe.run.def.strikes[0].close_tick):
		var f := kit.frame()
		if foe.run != null and foe.run.clock >= foe.run.def.strikes[0].open_tick and not pressed:
			var bar: PackedVector3Array = foe.bar()
			var near := Geometry3D.get_closest_point_to_segment(man.global_position, bar[0], bar[1])
			if near.distance_to(man.global_position) < 1.1:
				# 迎着扫过来的那一头闪过去。
				f = kit.frame(man.global_position.direction_to(near))
				f.dodge = true
				pressed = true
		b.step([f])
		if pressed and hurt == 0 and perfect == 0:
			hurt += noted(b, &"hit").filter(func(e: Dictionary) -> bool: return e.target == man and e.dealt).size()
		perfect += noted(b, &"perfect_dodge").size()
	kit.expect(pressed and hurt == 0 and perfect == 1, "迎面闪过长条不受伤，算一次完美闪避")
	b.free()


## 血条打空后的收尾可以被接管，以后阶段转换从这里接。
func _gives_in() -> void:
	var b := boss(4.0)
	var foe: Foe = b.foes[0]
	while b.waves.is_empty():
		b.step([])
	poke(b, foe, 0.0, 1e6)
	b.step([])
	kit.expect(b.foes.is_empty() and noted(b, &"foe_down").size() == 1 and b.waves.is_empty(), "生命打空就倒下，还在路上的波一起清掉")
	b.free()
	var c := boss(4.0)
	var stubborn := preload("qingtuan_phase_stub.gd").new()
	stubborn.setup(QINGTUAN, c.rng)
	stubborn.battle = c
	c.foes.append(stubborn)
	c.add_child(stubborn)
	stubborn.state = S.ROAM
	poke(c, stubborn, 0.0, 1e6)
	c.step([])
	kit.expect(c.foes.has(stubborn) and stubborn.alive() and noted(c, &"foe_down").is_empty(), "gives_in 返回 false 就能换血条留在场上")
	c.free()


# --- 完整场地 -----------------------------------------------------------

func _walls() -> void:
	var s := kit.open([Kit.BAGUETTE])
	await physics_frame
	await physics_frame
	var b := s.battle
	var man := b.fighters[0]
	man.hp = 1e6
	var room := s.rooms[0]
	var stuck := 0
	var tried := 0
	var foe := roaming(b, QINGTUAN, Vector3(0, 0, -14))
	# 目标贴着墙角、贴着摊台、站在摊台另一边。
	for at: Vector3 in [Vector3(-11.6, 0, -23), Vector3(11.6, 0, -4), Vector3(-6, 0, -12.6), Vector3(5.5, 0, -8.6), Vector3(3, 0, -19), Vector3(0, 0, -3.8)]:
		for from: Vector3 in [Vector3(0, 0, -14), Vector3(-9, 0, -19), Vector3(9, 0, -14)]:
			foe.global_position = from
			foe.run = foe.AttackRun.new(QINGTUAN.attacks[0], foe)
			var spot: Vector3 = foe.spot_for(at)
			tried += 1
			if not room.contains(spot) or not room.spot_is_clear(spot, QINGTUAN.radius - 0.05):
				stuck += 1
	kit.expect(stuck == 0, "%d 种站位的落点都在房里，不压墙也不压摊台" % tried)
	stuck = 0
	tried = 0
	var short := 0
	for at: Vector3 in [Vector3(-11.6, 0, -23), Vector3(11.6, 0, -4), Vector3(-6, 0, -12.6), Vector3(5.5, 0, -8.6), Vector3(0, 0, -3.8)]:
		for from: Vector3 in [Vector3(0, 0, -14), Vector3(-9, 0, -19), Vector3(9, 0, -14)]:
			foe.global_position = from
			foe.run = foe.AttackRun.new(named(&"qingtuan_sling"), foe)
			var anchor: Vector3 = foe.anchor_for(at)
			tried += 1
			short += 1 if anchor.distance_to(from) < minf(from.distance_to(at) + 2.0, 10.0) - 0.5 else 0
			if not room.contains(anchor) or not room.spot_is_clear(anchor, QINGTUAN.radius - 0.05):
				stuck += 1
	kit.expect(stuck == 0 and short > 0, "%d 种站位的粘点都在房里，不粘进墙或摊台，%d 条被挡短了" % [tried, short])
	# 贴着西墙横扫：长条碰到墙就短一截。
	foe.global_position = Vector3(-10.0, 0, -14)
	foe.state = S.ATTACK
	foe.run = foe.AttackRun.new(named(&"qingtuan_roll"), foe)
	foe.target = man
	man.global_position = Vector3(-4, 0, -14)
	var outside := false
	var least := 9.0
	var longest := 0.0
	while foe.state == S.ATTACK and foe.run.clock <= foe.run.def.strikes[1].close_tick:
		b.step([])
		if foe.run.clock >= 45:
			for end: Vector3 in foe.bar():
				outside = outside or not room.contains(end)
			least = minf(least, minf(foe.arms.x, foe.arms.y))
			longest = maxf(longest, maxf(foe.arms.x, foe.arms.y))
	kit.expect(not outside and least < 2.6 and is_equal_approx(longest, 3.4), "贴墙横扫时伸到墙为止：最短 %.1f 米，最长 %.1f 米" % [least, longest])
	man.hp = 1e6
	b.clear_foes()
	# 环隔着墙打不到，画面上墙后面那一段也不画。
	man.global_position = Vector3(0, 0, -5)
	man.hp = 100.0
	man.safe = 0
	var effects := Effects.new()
	b.add_child(effects)
	effects.setup(b)
	var wave := b.launch_wave(ring(), &"foes", Vector3(0, 0, 0))
	effects.present(STEP)
	var open: PackedFloat32Array = effects._waves[wave.id].open
	kit.expect(open[72] < 3.4 and open[0] > 9.0, "墙后面的环不画：朝墙 %.1f 米为止，沿走廊 %.1f 米" % [open[72], open[0]])
	while not wave.over:
		b.step([])
	kit.expect(man.hp == 100.0, "隔墙打不到")
	for i in 12:
		effects.present(STEP)
		b.step([])
	kit.expect(effects._waves.is_empty(), "环走完后画面跟着收掉")
	kit.close(s)


func _restart() -> void:
	var s := Kit.Session.new()
	s.battle.rng.seed = 7
	root.add_child(s)
	var stage := Kit.Stage.new()
	stage.build(s, "qingtuan")
	kit.expect(stage.stalls.is_empty(), "首领对练房不摆摊台")
	var fighter := Fighter.new()
	fighter.setup(0, Kit.BODY, Kit.WeaponInstance.new(Kit.BAGUETTE))
	s.battle.add_fighter(fighter, s.start_points[0])
	await physics_frame
	await physics_frame
	for attempt in 2:
		fighter.hp = 1e6
		fighter.global_position = Vector3(-3, 0, -6)
		var t := 0
		while s.battle.foes.is_empty() and t < 300:
			s.step([kit.frame()])
			t += 1
		var foe: Foe = s.battle.foes[0]
		var first := &""
		var outside := false
		while s.battle.waves.is_empty() and t < 1200:
			s.step([kit.frame()])
			t += 1
			outside = outside or not s.rooms[0].contains(foe.global_position)
			if first == &"" and foe.run != null:
				first = foe.run.def.id
		kit.expect(foe.def == QINGTUAN and first == &"qingtuan_hop" and foe.rounds == 1 and foe.breaks == 0 and not outside, "第 %d 次进房都从单跳开始" % (attempt + 1))
		poke(s.battle, foe, 99.0)
		s.restart()
		kit.expect(s.battle.waves.is_empty() and s.battle.foes.is_empty(), "重开后没有残留的波和首领")
	kit.close(s)


# --- 画面 ---------------------------------------------------------------

func watch(b: Battle) -> Array:
	var view := FoeView.new()
	b.add_child(view)
	view.setup(b.foes[0])
	var effects := Effects.new()
	b.add_child(effects)
	effects.setup(b)
	return [view, effects]


## 一步一步看它的姿势：开场、出招、累瘫、空中破韧、醒来，都不许一帧跳变。
func _pose_flows() -> void:
	# 每一步都允许的最大变化：离地、高矮、摊平、前后倾、左右晃、搓长、拖成水滴、往前挪。
	# 起跳、落地和弹出去本来就快，其余都该慢。
	var limit := [0.42, 0.42, 0.22, 0.06, 0.03, 0.16, 0.30, 0.16]
	var most := []
	var where := []
	for i in limit.size():
		most.append(0.0)
		where.append("")
	var ground := true
	# 分别在单跳、三次弹射、搓长、正转、停顿、反转、卷回和累瘫时打断。
	for cut: int in [-1, 20, 45, 60, 88, 150, 176, 200, 300, 350, 420, 510, 600, 660, 720]:
		var b := boss(4.0)
		var foe: Foe = b.foes[0]
		foe.state = S.ENTER
		foe.state_ticks = 0
		var pair := watch(b)
		var actor: RefCounted = pair[0]._actor
		var before := PackedFloat32Array()
		for t in 2100 if cut < 0 else cut + 470:
			b.step([kit.frame(Vector3.RIGHT.rotated(Vector3.UP, t * 0.01))])
			if t == cut + 70 and cut >= 0:
				poke(b, foe, 99.0)
			pair[0].present(STEP)
			pair[1].present(STEP)
			for i in limit.size():
				if not before.is_empty() and absf(actor.shown[i] - before[i]) > most[i]:
					most[i] = absf(actor.shown[i] - before[i])
					where[i] = "%s 第 %d 步" % [S.keys()[foe.state], foe.state_ticks]
			before = actor.shown.duplicate()
			ground = ground and actor.body.transform.is_finite() and actor.shown[0] >= 0.0 and actor.shown[1] > 0.25
			if foe.airborne() == false and foe.state == S.ATTACK and foe.run.clock > 0:
				ground = ground and actor.shown[0] < 0.9
		b.free()
	var smooth := true
	kit.expect(limit.size() == preload("../view/foes/qingtuan.gd").CHANNELS, "每条姿势通道都量到了")
	for i in limit.size():
		smooth = smooth and most[i] <= limit[i]
		print("    通道 %d：一步最多变 %.3f（%s）" % [i, most[i], where[i]])
	kit.expect(smooth, "从开场到破韧醒来，每一步的姿势都接得上")
	kit.expect(ground, "不陷进地里，姿势都有效")


func _pose_meets_rules() -> void:
	var b := boss(5.0)
	var foe := only(b, [named(&"qingtuan_triple")], named(&"qingtuan_hop"))
	var pair := watch(b)
	var actor: RefCounted = pair[0]._actor
	var peaks := []
	var landed := true
	var on_spot := true
	var red := true
	var ring := true
	var top := 0.0
	while peaks.size() < 4:
		b.step([kit.frame(Vector3.RIGHT)])
		pair[0].present(STEP)
		pair[1].present(STEP)
		top = maxf(top, actor.shown[0])
		if foe.airborne() and foe.run.segment_clock() == foe.run.segment_ticks():
			landed = landed and actor.shown[0] < 0.05
			var circle: Vector3 = actor.marks.spot.global_position
			on_spot = on_spot and Vector2(circle.x - foe.landing.x, circle.z - foe.landing.z).length() < 0.02 and actor.marks.spot.visible
			red = red and pair[0].edge.current == FoeView.Edge.WARNING
			peaks.append(snappedf(top, 0.01))
			top = 0.0
		for wave in b.waves:
			ring = ring and pair[1]._waves.has(wave.id) and pair[1]._waves[wave.id].radius == wave.radius
	kit.expect(landed and peaks.size() == 4, "身子落地正好赶上砸地判定")
	kit.expect(peaks.size() == 4 and peaks[3] > peaks[1] * 1.4 and peaks[3] > peaks[0], "三连跳最后一下跳得更高：%s" % [peaks])
	kit.expect(on_spot, "砸下前，落点圈正好贴在锁定的落点上")
	kit.expect(red, "砸下前身上是红边")
	kit.expect(ring, "冲击波画面和判定是同一个半径")
	b.free()


## 丝、水滴和长条：画出来的两端、粗细都等于判定用的。
func _line_and_bar_meet_rules() -> void:
	var b := boss(5.0)
	var foe := only(b, [named(&"qingtuan_sling"), named(&"qingtuan_roll")])
	foe.rounds = 0
	var pair := watch(b)
	var actor: RefCounted = pair[0]._actor
	var marks: RefCounted = actor.marks
	var paint: ShaderMaterial = marks.strip.material_override
	var worst := [0.0, 0.0, 0.0, 0.0]
	var shown := true
	var red := true
	var slim := true
	var fan := true
	var tidy := true
	while foe.state != S.SPENT:
		b.step([kit.frame(Vector3.RIGHT)])
		pair[0].present(STEP)
		if foe.run == null or foe.run.clock == 0:
			continue
		var middle: Vector3 = marks.strip.global_position
		var from: Variant = paint.get_shader_parameter("from")
		var to: Variant = paint.get_shader_parameter("to")
		var part: String = foe.slinging()
		if part == "draw" and foe.run.segment_clock() == foe.run.segment_ticks() or part == "thrust":
			var lane: PackedVector3Array = foe.lane()
			worst[0] = maxf(worst[0], maxf(_flat(middle, from).distance_to(_level(lane[0])), _flat(middle, to).distance_to(_level(lane[1]))))
			worst[1] = maxf(worst[1], absf(paint.get_shader_parameter("half_width") - 0.6))
			worst[2] = maxf(worst[2], _level(marks.blob.global_position).distance_to(_level(foe.landing)))
			shown = shown and marks.strip.visible and marks.blob.visible and paint.get_shader_parameter("progress") == 1.0
			red = red and pair[0].edge.current == FoeView.Edge.WARNING
		if part == "thrust" and foe.run.segment_clock() >= 5:
			slim = slim and actor.shown[actor.DART] > 0.98
		if foe.rolling():
			var strike: Resource = foe.run.def.strikes[0 if foe.run.clock <= foe.run.def.strikes[0].close_tick else 1]
			tidy = tidy and not marks.strand.visible and not marks.spot.visible
			if foe.run.clock >= strike.open_tick and foe.run.clock <= strike.close_tick:
				var bar: PackedVector3Array = foe.bar()
				worst[0] = maxf(worst[0], maxf(_flat(middle, from).distance_to(_level(bar[0])), _flat(middle, to).distance_to(_level(bar[1]))))
				worst[1] = maxf(worst[1], absf(paint.get_shader_parameter("half_width") - 0.36))
				# 身子自己：长条右端顶点落在哪里。
				var tip: Vector3 = actor.body.global_transform * Vector3(actor._long * actor.shown[actor.ROLL], 0, 0)
				worst[3] = maxf(worst[3], maxf(_level(tip).distance_to(_level(bar[0] + foe.global_position.direction_to(bar[0]) * 0.36)), absf(actor.shown[actor.TALL] - 1.0)))
				fan = fan and marks.fan.visible and signf(marks.fan.material_override.get_shader_parameter("turn")) == -signf(strike.side)
	kit.expect(worst[0] < 0.02 and worst[1] < 0.001 and shown, "地上那条和判定是同一段、同一个粗细，最大差 %.3f 米" % worst[0])
	kit.expect(worst[2] < 0.02 and red, "丝粘在判定的终点上，弹出去之前身上是红边")
	kit.expect(slim, "弹出去以后身子收成和判定一样粗的水滴")
	kit.expect(worst[3] < 0.05, "转的时候长条外形和判定对得上，最大差 %.3f" % worst[3])
	kit.expect(fan and tidy, "扇形指的方向和转向一致，丝和落点圈不会留到横扫里")
	b.free()


## 累瘫时被打破韧：一直瘫着接过去。快醒的时候也一样，不会先站起来再倒。
func _stays_down() -> void:
	for at: int in [60, 125]:
		var b := boss(5.0)
		var foe := only(b, [named(&"qingtuan_triple")])
		var pair := watch(b)
		var actor: RefCounted = pair[0]._actor
		while foe.state != S.SPENT or foe.state_ticks < at:
			b.step([])
			pair[0].present(STEP)
		var before: float = actor.shown[actor.SAG]
		poke(b, foe, 99.0)
		var least := 9.0
		for t in 120:
			b.step([])
			pair[0].present(STEP)
			least = minf(least, actor.shown[actor.SAG])
		kit.expect(foe.state == S.BROKEN and least > before - 0.12 and actor.shown[actor.SAG] > 0.9, "累瘫第 %d 步被打破韧，画面直接瘫着接过去：摊平 %.2f，最低 %.2f" % [at, before, least])
		b.free()


func _level(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _flat(middle: Vector3, off: Vector2) -> Vector2:
	return Vector2(middle.x, middle.z) + off


## 无画面时引擎也会检查着色器语法，写错了这里读不到参数。
func _wave_paint() -> void:
	var names: Array = Effects.WAVE.get_shader_uniform_list().map(func(u: Dictionary) -> String: return u.name)
	kit.expect(names.has("open") and ("open[%d]" % Effects.GroundSheet.RAYS) in Effects.WAVE.code, "冲击波着色器语法有效，量墙的份数两边一致")
	var marks := preload("../view/foes/qingtuan_marks.gd")
	for pair: Array in [[marks.SPAN, "half_width"], [marks.SWEEP, "lead"], [marks.STRAND, "sag"]]:
		kit.expect(pair[0].get_shader_uniform_list().any(func(u: Dictionary) -> bool: return u.name == pair[1]), pair[0].resource_path.get_file() + " 语法有效")
	kit.expect(("open[%d]" % Effects.GroundSheet.RAYS) in marks.SWEEP.code, "横扫范围量墙的份数两边一致")
	kit.expect(Effects.WARNING.get_shader_uniform_list().any(func(u: Dictionary) -> bool: return u.name == "presence"), "预警圈着色器语法有效")


func _dough_is_whole() -> void:
	var actor: RefCounted = preload("../view/foes/qingtuan.gd").new(QINGTUAN)
	var body: Node3D = actor.build()
	var mesh: ArrayMesh = actor.dough.mesh
	kit.expect(mesh.get_blend_shape_count() == actor.SHAPES.size() + actor.ENDS.size() and mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED, "形状表里登记几种，模型就带几种形变")
	var arrays := mesh.surface_get_arrays(0)
	var ball := SphereMesh.new()
	kit.expect(_outward(arrays) > 0.99 and signf(_facing(arrays)) == signf(_facing(ball.get_mesh_arrays())), "外皮朝外，正反面和引擎自带的球一致")
	var box := mesh.get_aabb()
	kit.expect(absf(box.position.y) < 0.01, "底面贴地，高 %.2f 米，宽 %.2f 米" % [box.size.y, box.size.x])
	var full := _volume(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_INDEX])
	var sag: Array = mesh.surface_get_blend_shape_arrays(0)[0]
	var low := _volume(sag[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_INDEX])
	kit.expect(low / full > 0.7 and low / full < 1.3, "瘫下来体积没有凭空变多变少：%.2f 倍" % (low / full))
	for i in range(1, actor.SHAPES.size()):
		var other: Array = mesh.surface_get_blend_shape_arrays(0)[i]
		var ratio := _volume(other[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_INDEX]) / full
		var bottom := 9.0
		for point: Vector3 in other[Mesh.ARRAY_VERTEX]:
			bottom = minf(bottom, point.y)
		kit.expect(ratio > 0.55 and ratio < 1.35 and absf(bottom) < 0.02, "%s 贴着地，体积 %.2f 倍" % [mesh.get_blend_shape_name(i), ratio])
	body.free()


func _outward(arrays: Array) -> float:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var good := 0
	for i in points.size():
		good += 1 if normals[i].dot(points[i] - Vector3.UP * 0.7) > 0.0 else 0
	return float(good) / points.size()


## 三角的绕向：正数朝一边，负数朝另一边。
func _facing(arrays: Array) -> float:
	return _volume(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_INDEX])


func _volume(points: PackedVector3Array, indices: PackedInt32Array) -> float:
	var sum := 0.0
	for t in range(0, indices.size(), 3):
		sum += points[indices[t]].dot(points[indices[t + 1]].cross(points[indices[t + 2]])) / 6.0
	return sum


# --- 整间对练房 ---------------------------------------------------------

class Duel:
	extends "../room.gd"

	func _options() -> PackedStringArray:
		return ["foe=qingtuan", "seed=3"]


## 用真正的入口走一遍：进房、挨跳压、打到破韧、重来、打倒。
func _whole_room() -> void:
	var room := Duel.new()
	root.add_child(room)
	room.set_physics_process(false)
	await physics_frame
	await physics_frame
	var s := room.session
	var man := s.battle.fighters[0]
	var drawn := [0]
	room.hud.draw.connect(func() -> void: drawn[0] += 1)
	kit.expect(room.room_view.find_children("*", "MeshInstance3D", true, false).size() > 0 and s.rooms[0].waves == [[QINGTUAN]], "foe=qingtuan 进得了青团对练房")
	for attempt in 2:
		man.hp = 1e6
		man.global_position = Vector3(-3, 0, -6)
		var seen := {}
		for t in 1500:
			room.advance()
			for foe in s.battle.foes:
				if foe.def == QINGTUAN:
					seen[foe.state] = true
					if t == 1100:
						poke(s.battle, foe, 99.0)
			if t % 50 == 0:
				await process_frame
		kit.expect(seen.has(S.ENTER) and seen.has(S.ATTACK) and seen.has(S.SPENT) and seen.has(S.BROKEN), "第 %d 遍：登场、出招、累瘫、破韧都走到" % (attempt + 1))
		kit.expect(drawn[0] > 20, "首领血条和韧性条一直在画（%d 次），没有报错" % drawn[0])
		drawn[0] = 0
		s.restart()
		room._react()
		kit.expect(s.battle.waves.is_empty() and room.foe_views.keys().all(func(foe: Variant) -> bool: return is_instance_valid(foe) and foe.def != QINGTUAN), "重来后画面和规则都清干净")
	man.global_position = Vector3(-3, 0, -6)
	man.hp = 1e6
	for t in 400:
		room.advance()
	var last: Foe = s.battle.foes.filter(func(foe: Foe) -> bool: return foe.def == QINGTUAN)[0]
	poke(s.battle, last, 0.0, 1e6)
	for t in 60:
		room.advance()
		if t % 20 == 0:
			await process_frame
	kit.expect(s.rooms[0].phase == s.rooms[0].Phase.CLEARED and s.battle.waves.is_empty(), "打倒后清场开门")
	room.free()
