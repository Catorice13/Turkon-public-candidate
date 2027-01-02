extends SceneTree
## 烫嘴糖三角：两条弧线对称、在锁定处同时碰上、靠栏杆那侧收窄且不出栏杆、摊位挡得住、水道上空能过、同一侧只打一次。

const Kit = preload("kit.gd")
const Pen = preload("pen.gd")
const Battle = Kit.Battle
const Foe = preload("res://combat/foe.gd")
const DEF = preload("res://combat/content/tangsanjiao.tres")
const S := Foe.State

var kit := Kit.new(self)


func _initialize() -> void:
	await physics_frame
	var only := OS.get_cmdline_user_args()
	for part: String in ["pincer", "rails", "cover", "hits", "down"]:
		if only.is_empty() or part in only:
			await call("_" + part)
	kit.finish("糖三角专项")


## 喷一轮，记下每一团走过的路和最后停在哪里。
func volley(b: Battle, foe: Foe, move := Callable()) -> Dictionary:
	var out := {"paths": {}, "ends": [], "meets": 0, "hits": 0, "first": -1, "last": 0}
	Pen.launch(foe, &"pincer")
	for i in 260:
		b.step([move.call(i) if move.is_valid() else null])
		for shot in b.shots:
			if not out.paths.has(shot):
				out.paths[shot] = []
			out.paths[shot].append(shot.at)
		for e: Dictionary in b.events:
			if e.kind == &"shot_end":
				out.ends.append(e.at)
				out.last = i
			elif e.kind == &"sugar_meet":
				out.meets += 1 if e.both else 0
			elif e.kind == &"hit" and e.dealt:
				out.hits += 1
			elif e.kind == &"fire" and out.first < 0:
				out.first = i
		if i > 50 and b.shots.is_empty() and foe.state != S.ATTACK:
			break
	return out


func _pincer() -> void:
	print("两面夹")
	var b := kit.field([Kit.BAGUETTE])
	var man := b.fighters[0]
	man.global_position = Vector3(6, 0, 0)
	await physics_frame
	var foe: Foe = Pen.ready_foe(b, DEF, Vector3.ZERO)
	var spot := Vector3.ZERO
	var run_off := func(i: int) -> Variant:
		return kit.frame(Vector3.LEFT) if i > 24 else null
	var got := volley(b, foe, run_off)
	spot = foe.meet
	kit.expect(got.paths.size() == 6, "左右各三团")
	kit.expect(spot.distance_to(Vector3(6, 0, 0)) < 0.01, "锁定的是出手前 %d 步的位置" % DEF.lock_ticks)
	var wide := [0.0, 0.0]
	var order: Array = got.paths.keys()
	for i in order.size():
		for at: Vector3 in got.paths[order[i]]:
			wide[i % 2] = maxf(wide[i % 2], absf(at.z))
	kit.expect(absf(wide[0] - wide[1]) < 0.02 and wide[0] > 1.6 and wide[0] < 3.3, "两边一样鼓：%.2f 和 %.2f 米" % wide)
	var even := true
	for k in range(0, 6, 2):
		for j in mini(got.paths[order[k]].size(), got.paths[order[k + 1]].size()):
			var l: Vector3 = got.paths[order[k]][j]
			var r: Vector3 = got.paths[order[k + 1]][j]
			even = even and absf(l.z + r.z) < 0.03 and absf(l.x - r.x) < 0.03
	kit.expect(even, "左右每一步都对称")
	kit.expect(got.meets == 3 and got.ends.all(func(at: Vector3) -> bool: return at.distance_to(spot) < 0.35), "三对都在锁定处撞上")
	kit.expect(got.last - got.first < 90, "从喷出到撞完 %d 步" % (got.last - got.first))
	kit.expect(b.patches.is_empty() and b.goos.is_empty(), "不留地面效果")
	b.queue_free()


func _rails() -> void:
	print("靠栏杆的一侧")
	var b := kit.field([Kit.BAGUETTE])
	Pen.walls(b, Vector2(12, 5))
	var man := b.fighters[0]
	await physics_frame
	await physics_frame
	var foe: Foe = Pen.ready_foe(b, DEF, Vector3(-3, 0, 4.0))
	for spot: Vector3 in [Vector3(4, 0, 4.0), Vector3(4, 0, 4.7), Vector3(11.5, 0, -4.5)]:
		man.global_position = spot
		man.hp = man.def.max_hp
		if spot.x > 10:
			foe.global_position = Vector3(8, 0, 2)
		var got := volley(b, foe)
		var worst := -INF
		for path: Array in got.paths.values():
			for at: Vector3 in path:
				worst = maxf(worst, maxf(absf(at.x) - 12.0, absf(at.z) - 5.0))
		kit.expect(worst < -0.15 and got.paths.size() == 6, "人在 %s：两侧鼓 %.2f / %.2f，离栏杆最近 %.2f 米" % [spot, foe.bulges.x, foe.bulges.y, -worst])
	b.queue_free()


func _cover() -> void:
	print("摊位和水道")
	var b := kit.field([Kit.BAGUETTE])
	Pen.stall(b, Vector3(3, 0, 2.4), Vector2(1.6, 1.6))
	var man := b.fighters[0]
	man.global_position = Vector3(6, 0, 0)
	await physics_frame
	await physics_frame
	var foe: Foe = Pen.ready_foe(b, DEF, Vector3.ZERO)
	var got := volley(b, foe)
	var blocked: int = got.ends.filter(func(at: Vector3) -> bool: return at.x < 3.5).size()
	kit.expect(blocked == 3, "一侧的三团被摊位挡下：%d" % blocked)
	b.queue_free()
	b = kit.field([Kit.BAGUETTE])
	Pen.channel(b, Vector3(3, 0, 0), Vector2(3, 20))
	man = b.fighters[0]
	man.global_position = Vector3(6, 0, 0)
	await physics_frame
	await physics_frame
	foe = Pen.ready_foe(b, DEF, Vector3.ZERO)
	got = volley(b, foe)
	kit.expect(got.hits == 1 and got.ends.all(func(at: Vector3) -> bool: return at.x > 5.0), "从水道上空飞过去打到对岸")
	b.queue_free()


func _hits() -> void:
	print("命中次数")
	var b := kit.field([Kit.BAGUETTE])
	var man := b.fighters[0]
	man.global_position = Vector3(5, 0, 0)
	await physics_frame
	var foe: Foe = Pen.ready_foe(b, DEF, Vector3.ZERO)
	# 锁定以后挪到一侧的弧线上，三团都从身上过。
	var bare := func(i: int) -> Variant:
		man.safe = 0
		man.hp = man.def.max_hp
		if i > 26:
			man.global_position = foe.along(1.0, foe.bulges.y, 0.5)
		return null
	var got := volley(b, foe, bare)
	kit.expect(got.hits == 1, "没有受击保护时，同一侧三团也只算一下：%d" % got.hits)
	man.hp = man.def.max_hp
	man.safe = 0
	man.global_position = Vector3(5, 0, 0)
	got = volley(b, foe)
	kit.expect(got.hits == 1, "平时站着不动只挨一下")
	b.queue_free()


func _down() -> void:
	print("倒下和打断")
	var b := kit.field([Kit.BAGUETTE])
	var man := b.fighters[0]
	man.global_position = Vector3(8, 0, 0)
	await physics_frame
	var foe: Foe = Pen.ready_foe(b, DEF, Vector3.ZERO)
	Pen.ready_foe(b, DEF, Vector3(-30, 0, 0)).rest = 9999
	Pen.launch(foe, &"pincer")
	while foe.fired < 1:
		b.step([])
	Pen.slap(b, foe, man, 1.0, 0.0, 9.0)
	for i in 10:
		b.step([])
	kit.expect(foe.state == S.STAGGER and b.shots.size() == 2, "打断后不再喷，飞出去的两团照走")
	foe.hp = 0.0
	b.step([])
	kit.expect(b.shots.filter(func(shot: RefCounted) -> bool: return not shot.over).is_empty(), "倒下时路上的糖团散掉")
	b.queue_free()
