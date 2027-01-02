extends SceneTree
## 旋风春卷：伤人的是皮不是圆、转得快也不漏、每圈每人最多一下、摊位挡得住、打断立刻没有判定。

const Kit = preload("kit.gd")
const Pen = preload("pen.gd")
const Battle = Kit.Battle
const Foe = preload("res://combat/foe.gd")
const DEF = preload("res://combat/content/chunjuan.tres")
const S := Foe.State

var kit := Kit.new(self)


func _initialize() -> void:
	await physics_frame
	var only := OS.get_cmdline_user_args()
	for part: String in ["whirl", "laps", "stall", "interrupt"]:
		if only.is_empty() or part in only:
			await call("_" + part)
	kit.finish("春卷专项")


## 转完一整招，返回每次打中时皮转到哪里。keep 为真时每步清掉玩家的受击保护，专看皮自己的规则。
func spin(b: Battle, foe: Foe, keep := true) -> Array[Vector2]:
	var hits: Array[Vector2] = []
	Pen.launch(foe, &"whirl")
	while foe.state == S.ATTACK:
		if keep:
			for man in b.fighters:
				man.safe = 0
				man.hp = man.def.max_hp
		b.step([])
		for e: Dictionary in Pen.noted(b, &"hit"):
			if e.dealt and e.target is Kit.Fighter:
				hits.append(Vector2(foe.turned, e.target.slot))
	return hits


func _whirl() -> void:
	print("皮的长度和命中")
	var b := kit.field([Kit.BAGUETTE])
	var man := b.fighters[0]
	man.global_position = Vector3(1.3, 0, 0)
	await physics_frame
	var foe: Foe = Pen.ready_foe(b, DEF, Vector3.ZERO)
	var sides := {}
	Pen.launch(foe, &"whirl")
	var first := 0.0
	var long := 0.0
	var start := Vector3.ZERO
	while foe.state == S.ATTACK:
		b.step([])
		if foe.whirling():
			if start == Vector3.ZERO:
				start = foe.peel_way().rotated(Vector3.UP, -foe.turned * foe.spin)
			if foe.turned < TAU:
				first = maxf(first, foe.peel)
			long = maxf(long, foe.peel)
	kit.expect(start.dot(Vector3.RIGHT) < -0.9, "从背对人的一侧开始扫")
	kit.expect(absf(first - DEF.peel_first) < 0.05 and absf(long - DEF.peel_full) < 0.02, "第一圈 %.2f 米，第二圈 %.2f 米" % [first, long])
	kit.expect(absf(foe.turned - TAU * DEF.turns) < 0.001, "正好转满 %d 圈" % DEF.turns)
	for i in 12:
		foe.choose_attack(1.0)
		sides[foe.spin] = true
	kit.expect(sides.size() == 2, "左右两个方向都会出现")
	# 不同远近、不同方位都试一遍，转得再快也不能漏。
	var missed := 0
	var near := 0
	for k in 24:
		var far := 2.5 if k % 2 == 0 else 1.2
		man.global_position = Vector3(far, 0, 0).rotated(Vector3.UP, TAU * k / 24)
		foe.global_position = Vector3.ZERO
		foe.rest = 9999
		foe.facing = Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 24)
		foe.target = null
		var hits := 0
		Pen.launch(foe, &"whirl")
		while foe.state == S.ATTACK:
			man.safe = 0
			man.hp = man.def.max_hp
			man.global_position = Vector3(far, 0, 0).rotated(Vector3.UP, TAU * k / 24)
			b.step([])
			hits += Pen.noted(b, &"hit").size()
		missed += 1 if hits == 0 else 0
		near += 1 if k % 2 == 1 and hits != 2 else 0
	kit.expect(missed == 0, "24 个方位都扫得到")
	kit.expect(near == 0, "贴近的人每圈各挨一下，共两下")
	man.global_position = Vector3(3.4, 0, 0)
	kit.expect(spin(b, foe).is_empty(), "够不着的地方不算")
	b.queue_free()


func _laps() -> void:
	print("每圈每人最多一下")
	var b := kit.field([Kit.BAGUETTE, Kit.BAGUETTE], 1.0)
	await physics_frame
	var foe: Foe = Pen.ready_foe(b, DEF, Vector3.ZERO)
	var worst := INF
	var total := 0
	for k in 10:
		for man in b.fighters:
			man.global_position = Vector3(1.2 + man.slot * 0.4, 0, 0).rotated(Vector3.UP, k * 0.63 + man.slot * 2.0)
		foe.global_position = Vector3.ZERO
		var last := {}
		for hit in spin(b, foe):
			total += 1
			if last.has(hit.y):
				worst = minf(worst, hit.x - last[hit.y])
			last[hit.y] = hit.x
	kit.expect(worst >= TAU * 0.8, "同一个人两下之间至少转过 %.2f 圈，共 %d 下" % [worst / TAU, total])
	b.queue_free()


func _stall() -> void:
	print("摊位挡得住")
	var b := kit.field([Kit.BAGUETTE])
	Pen.stall(b, Vector3(1.2, 0, 0), Vector2(0.5, 2.4))
	var man := b.fighters[0]
	man.global_position = Vector3(2.1, 0, 0)
	await physics_frame
	await physics_frame
	var foe: Foe = Pen.ready_foe(b, DEF, Vector3.ZERO)
	var hits := spin(b, foe)
	kit.expect(hits.is_empty(), "躲在摊位后面打不着")
	man.global_position = Vector3(-2.1, 0, 0)
	kit.expect(not spin(b, foe).is_empty(), "另一边照样打得着")
	b.queue_free()


func _interrupt() -> void:
	print("打断")
	var b := kit.field([Kit.BAGUETTE])
	var man := b.fighters[0]
	man.global_position = Vector3(1.3, 0, 0)
	await physics_frame
	var foe: Foe = Pen.ready_foe(b, DEF, Vector3.ZERO)
	Pen.launch(foe, &"whirl")
	while foe.turned < 1.0:
		b.step([])
	Pen.slap(b, foe, man, 1.0, 0.0, 9.0)
	kit.expect(foe.state == S.STAGGER and foe.peel == 0.0, "皮立刻缩回去")
	var hits := 0
	for i in 20:
		man.safe = 0
		b.step([])
		hits += Pen.noted(b, &"hit").size()
	kit.expect(hits == 0, "之后没有残留判定")
	foe._enter(S.ROAM)
	Pen.launch(foe, &"whirl")
	while foe.turned < 1.0:
		b.step([])
	foe.freeze()
	kit.expect(foe.frozen > 0 and foe.peel == 0.0, "冻住时皮也缩回去")
	b.queue_free()
