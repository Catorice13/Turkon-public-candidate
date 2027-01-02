extends SceneTree
## 潜水肉夹馍：水下打不着、追得到人、冒头的地方站得下、只在出水头几步伤人、不连着潜、冻和打断各在什么时候有效。

const Kit = preload("kit.gd")
const Pen = preload("pen.gd")
const Battle = Kit.Battle
const Foe = preload("res://combat/foe.gd")
const Footing = preload("res://combat/foes/footing.gd")
const DEF = preload("res://combat/content/roujiamo.tres")
const S := Foe.State

var kit := Kit.new(self)


func _initialize() -> void:
	await physics_frame
	var only := OS.get_cmdline_user_args()
	for part: String in ["leap", "chase", "obstacles", "rhythm", "switching", "interrupts", "bite"]:
		if only.is_empty() or part in only:
			await call("_" + part)
	kit.finish("肉夹馍专项")


func arena(players := 1, half := Vector2(9, 7)) -> Battle:
	var people := []
	for i in players:
		people.append(Kit.BAGUETTE)
	var b := kit.field(people, 2.0)
	Pen.walls(b, half)
	return b


## 一次完整的潜跃，记下各段用了几步。move 每步给出玩家怎么走。
func dive(b: Battle, foe: Foe, move := Callable()) -> Dictionary:
	var log := {"under": 0, "lurk": 0, "hits": [], "moved": 0.0, "out": 0.0, "at": Vector3.ZERO, "ticks": 0, "stands": false}
	Pen.launch(foe, &"leap")
	var still := Vector3.INF
	for i in 600:
		b.step([move.call(i) if move.is_valid() else null])
		log.ticks += 1
		log.under += 1 if foe.under else 0
		if foe.lurking:
			log.lurk += 1
			if still.is_finite():
				log.moved = maxf(log.moved, still.distance_to(foe.global_position))
			still = foe.global_position
		for e: Dictionary in Pen.noted(b, &"hit"):
			if e.dealt and e.target is Kit.Fighter:
				log.hits.append(foe.air_clock())
		if not Pen.noted(b, &"breach").is_empty():
			log.at = foe.global_position
			log.stands = Footing.stands(b, foe.global_position, foe.radius())
			log.out = b.fighters[0].global_position.distance_to(foe.global_position)
		if foe.state != S.ATTACK:
			break
	return log


func _leap() -> void:
	print("一次潜跃")
	var b := arena()
	b.fighters[0].global_position = Vector3(4, 0, 0)
	await physics_frame
	var foe: Foe = Pen.ready_foe(b, DEF, Vector3(-3, 0, 0))
	Pen.ready_foe(b, DEF, Vector3(-8, 0, 6)).rest = 9999
	var full := foe.hp
	var refused := [0, 0]
	var poke := func(_i: int) -> Variant:
		if foe.under:
			refused[0] += 1 if not Pen.slap(b, foe, b.fighters[0], 30.0, 1.0, 9.0) else 0
			refused[1] += 1
			foe.freeze()
		return null
	var got := dive(b, foe, poke)
	kit.expect(refused[1] > 30 and refused[0] == refused[1] and foe.hp == full, "水下挨的 %d 下全都不算" % refused[1])
	kit.expect(got.under >= DEF.least_ticks + DEF.lurk_ticks and got.under <= DEF.least_ticks + DEF.lurk_ticks + 90, "水下一共 %d 步" % got.under)
	kit.expect(got.out <= 0.6, "从人脚下冒出来，差 %.2f 米" % got.out)
	kit.expect(got.lurk == DEF.lurk_ticks + 1 and got.moved < 0.001, "停住 %d 步才冲出来，红圈不再动" % got.lurk)
	kit.expect(got.hits.size() == 1 and got.hits[0] <= 4, "只在出水头几步打中一次：%s" % str(got.hits))
	kit.expect(not foe.under and foe.vulnerable() and foe.solid(), "结束后回到平常")
	b.queue_free()


func _chase() -> void:
	print("追人")
	var b := arena(1, Vector2(14, 14))
	var man := b.fighters[0]
	man.global_position = Vector3(3, 0, 0)
	await physics_frame
	var foe: Foe = Pen.ready_foe(b, DEF, Vector3(-3, 0, 0))
	Pen.ready_foe(b, DEF, Vector3(-13, 0, 13)).rest = 9999
	# 绕着场子中间跑圈：不能打转，也不能一直拖着。
	var got := dive(b, foe, func(_i: int) -> Variant:
		var p := man.global_position
		return kit.frame(p.normalized().cross(Vector3.UP) + p.normalized() * (0.4 if p.length() < 4.0 else -0.4)))
	kit.expect(got.under <= DEF.swim_ticks + DEF.lurk_ticks + 30, "绕圈跑：水下 %d 步，冒头离人 %.2f 米" % [got.under, got.out])
	# 走着不跑的人会被追上。
	man.global_position = Vector3(3, 0, 0)
	man.hp = man.def.max_hp
	foe.global_position = Vector3(-3, 0, 0)
	got = dive(b, foe, func(i: int) -> Variant: return kit.frame(Vector3(0, 0, 0.45 if i % 200 < 100 else -0.45)))
	kit.expect(got.out < 1.9, "慢走：冒头离人 %.2f 米" % got.out)
	# 只剩它一只时不拖。
	b.foes[1].hp = 0.0
	b.step([])
	man.global_position = Vector3(12, 0, 12)
	foe.global_position = Vector3(-12, 0, -12)
	got = dive(b, foe)
	kit.expect(got.under <= DEF.alone_ticks + DEF.lurk_ticks + 2, "只剩它一只：水下 %d 步" % got.under)
	b.queue_free()


func _obstacles() -> void:
	print("水道、摊位和墙边")
	var b := arena(1, Vector2(12, 7))
	Pen.channel(b, Vector3(0, 0, 0), Vector2(5, 14))
	Pen.stall(b, Vector3(3.7, 0, 0), Vector2(1.4, 1.6))
	var man := b.fighters[0]
	man.global_position = Vector3(5.2, 0, 0)
	await physics_frame
	await physics_frame
	var foe: Foe = Pen.ready_foe(b, DEF, Vector3(-3.2, 0, 0))
	Pen.ready_foe(b, DEF, Vector3(-11, 0, 6)).rest = 9999
	kit.expect(not Footing.stands(b, Vector3.ZERO, 0.5) and not Footing.stands(b, Vector3(3.7, 0, 0), 0.5) and Footing.stands(b, Vector3(4, 0, 3), 0.5), "认得出哪里站不下")
	var got := dive(b, foe)
	kit.expect(got.out < 0.9 and got.stands, "从水道和摊位底下穿过去：离人 %.2f 米，站得下" % got.out)
	# 时间到的时候正好在水道中间。
	foe.global_position = Vector3(-5, 0, 0)
	man.global_position = Vector3(11, 0, 6)
	var half := DEF.duplicate()
	half.swim_ticks = 70
	foe.def = half
	got = dive(b, foe)
	kit.expect(got.stands and absf(got.at.x) > 2.9, "停在水道底下时挪到岸边：x = %.2f" % got.at.x)
	foe.def = DEF
	# 人贴着墙角。
	man.global_position = Vector3(11.7, 0, -6.7)
	foe.global_position = Vector3(8, 0, 3)
	var worst := -INF
	Pen.launch(foe, &"leap")
	for i in 400:
		b.step([])
		worst = maxf(worst, maxf(absf(foe.global_position.x) - 12.0, absf(foe.global_position.z) - 7.0))
		if foe.state != S.ATTACK:
			break
	kit.expect(worst < 0.0, "始终在栏杆里面，离边 %.2f 米" % -worst)
	b.queue_free()


func _rhythm() -> void:
	print("不连着潜")
	var b := arena(1, Vector2(11, 9))
	var man := b.fighters[0]
	man.global_position = Vector3(4, 0, 0)
	await physics_frame
	var foe: Foe = Pen.ready_foe(b, DEF, Vector3(-3, 0, 0))
	var moves: Array[String] = []
	var was: RefCounted
	var wet := 0
	var total := 0
	var dry_since := 0
	var ok := true
	for i in 60 * 60:
		man.hp = man.def.max_hp
		b.step([kit.frame(Vector3(sin(i * 0.011), 0, cos(i * 0.017)))])
		total += 1
		wet += 1 if foe.under else 0
		dry_since += 1 if foe.state == S.ROAM else 0
		if foe.run != null and foe.run != was:
			var id := str(foe.run.def.id)
			if id == "leap" and not moves.is_empty() and moves[-1] == "leap" and dry_since < DEF.dry_ticks:
				ok = false
			moves.append(id)
			dry_since = 0
		was = foe.run
	kit.expect(ok and moves.count("leap") > 3 and moves.count("bite") > 2, "一分钟：%s" % " ".join(moves))
	kit.expect(wet * 2 < total, "岸上比水下久：水下 %d%%" % (100 * wet / total))
	b.queue_free()


func _switching() -> void:
	print("目标倒下才换人")
	var b := arena(2, Vector2(12, 9))
	b.fighters[0].global_position = Vector3(5, 0, 5)
	b.fighters[1].global_position = Vector3(5, 0, -6)
	await physics_frame
	var foe: Foe = Pen.ready_foe(b, DEF, Vector3(-4, 0, 3))
	Pen.ready_foe(b, DEF, Vector3(-11, 0, 8)).rest = 9999
	foe.target = b.fighters[0]
	Pen.launch(foe, &"leap")
	while not foe.under:
		b.step([])
	for i in 20:
		b.step([])
	var first := foe.target
	b.fighters[0].state = Kit.Fighter.State.DOWN
	b.fighters[0].hp = 0.0
	for i in 60:
		b.step([])
	kit.expect(first == b.fighters[0] and foe.target == b.fighters[1], "先追一号，一号倒下改追二号")
	b.fighters[1].state = Kit.Fighter.State.DOWN
	b.fighters[1].hp = 0.0
	var left := 0
	while foe.under and left < 200:
		b.step([])
		left += 1
	kit.expect(left <= 60, "没人可追就上来，又过了 %d 步" % left)
	b.clear_foes()
	b.queue_free()


func _interrupts() -> void:
	print("打断和冰冻")
	var b := arena()
	b.fighters[0].global_position = Vector3(5, 0, 0)
	await physics_frame
	var foe: Foe = Pen.ready_foe(b, DEF, Vector3(-3, 0, 0))
	Pen.launch(foe, &"leap")
	for i in 15:
		b.step([])
	Pen.slap(b, foe, b.fighters[0], 1.0, 0.2, 9.0)
	kit.expect(foe.state == S.STAGGER and not foe.under, "入水前打得断")
	foe._enter(S.ROAM)
	foe.steady = 0
	Pen.launch(foe, &"leap")
	while not foe.airborne():
		b.step([])
	Pen.slap(b, foe, b.fighters[0], 1.0, 2.0, 9.0)
	foe.freeze()
	kit.expect(foe.airborne() and foe.frozen == 0 and foe.push == Vector3.ZERO, "在空中打不断、推不动、先不冻住")
	while foe.airborne():
		b.step([])
	kit.expect(foe.frozen > 0 and foe.state == S.ROAM, "落地才冻住")
	foe.frozen = 0
	Pen.launch(foe, &"leap")
	while not foe.stranded():
		b.step([])
	Pen.slap(b, foe, b.fighters[0], 5.0, 0.2, 99.0)
	kit.expect(foe.stranded(), "扑腾的时候挨打不会提前翻身")
	b.queue_free()


func _bite() -> void:
	print("连咬")
	var b := arena()
	var man := b.fighters[0]
	man.global_position = Vector3(1.6, 0, 0)
	await physics_frame
	var foe: Foe = Pen.ready_foe(b, DEF, Vector3.ZERO)
	var at := foe.global_position
	Pen.launch(foe, &"bite")
	var hits := 0
	var far := 0.0
	for i in 110:
		man.safe = 0
		b.step([])
		for e: Dictionary in Pen.noted(b, &"hit"):
			hits += 1 if e.dealt else 0
		if foe.state != S.ATTACK:
			break
		far = maxf(far, at.distance_to(foe.global_position))
	kit.expect(hits == 2, "两口各算一下：%d" % hits)
	kit.expect(far > 1.0, "往前扑：%.2f 米" % far)
	b.queue_free()
