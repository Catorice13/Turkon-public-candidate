extends SceneTree
## 压测，只计规则一侧的耗时，无画面。单独跑，不要和别的测试同时进行。
## 参数：shots 大量弹丸；crowd 命中必触发的极端构筑；random 随机构筑；view 火花与数字；不写就全跑。
const Kit = preload("kit.gd")
const Tags = Kit.Tags
const PELLET = preload("../items/pellet.tres")
const LIMIT := 1000.0 / 60.0
const KINDS := [&"attack", &"hit", &"hit", &"hit", &"hit", &"dodge", &"perfect_dodge", &"block", &"wounded", &"stopped", &"moved", &"kill", &"skill", &"healed", &"struck", &"whiff"]
var kit: Kit


func _initialize() -> void:
	if not preload("../../pressure_host.gd").allowed(false):
		quit(2)
		return
	kit = Kit.new(self)
	await physics_frame
	await physics_frame
	var only := OS.get_cmdline_user_args()
	if only.is_empty() or "shots" in only:
		await _shots()
	if only.is_empty() or "crowd" in only:
		_crowd()
	if only.is_empty() or "random" in only:
		_random()
	if only.is_empty() or "view" in only:
		await _view()
	kit.finish("压测")


func _mean(list: Array) -> float:
	return list.reduce(func(a: float, x: float) -> float: return a + x, 0.0) / list.size()


## 在真实房间里放很多慢速弹丸，敌人也在，但都打不着。
func _shots() -> void:
	print("弹丸本身（没有任何道具，24 个敌人，有墙）")
	for count: int in [50, 200, 500, 1000]:
		var s := kit.open([Kit.BAGUETTE])
		await physics_frame
		await physics_frame
		var b := s.battle
		for i in 24:
			kit.target(b, Vector3(i % 6 * 2.0 - 5.0, 0, i / 6 * 1.4 - 21.0))
		var slow: Resource = PELLET.duplicate()
		slow.life_ticks = 600
		slow.speed = 1.0
		for i in count:
			b._launch(slow, &"crew", Vector3(i % 40 * 0.4 - 8.0, 0, i / 40 * 0.3 - 13.0), Vector3.BACK.rotated(Vector3.UP, i * 0.01)).owner = b.fighters[0]
		b.step([null])
		var u := Time.get_ticks_usec()
		for t in 60:
			b._step_shots()
		var each := (Time.get_ticks_usec() - u) / 60000.0
		print("  %4d 枚：每步 %.2f 毫秒" % [b.shots.size(), each])
		kit.close(s)
		await process_frame


## 每人若干件“命中必触发”的道具，互相引爆，敌人挤在身边。
func _crowd() -> void:
	print("极端构筑（4 人，24 个敌人挤在一起，道具全部命中必触发）")
	for each: int in [8, 16]:
		var b := kit.field([Kit.CORN, Kit.BAGUETTE, Kit.CORN, Kit.BAGUETTE], 1.2, 5)
		for f in b.fighters:
			f.global_position.x -= 1.8
			for k in each:
				b.triggers.hold(f.slot, Kit.Rule.make({"id": StringName("p%02d" % k), "on": &"hit", "value": 3.0, "radius": 1.5, "count": 3, "spread_deg": 360.0,
					"shot": PELLET, "effect": [&"blast", &"blast", &"strike", &"shots"][k % 4]}))
		for i in 24:
			kit.target(b, Vector3(i % 8 * 0.7 - 2.4, 0, -1.4 - i / 8 * 0.7), 1e9)
		var steps := []
		var hits := 0
		var waits := []
		for t in 600:
			var frames := []
			for f in b.fighters:
				var i := kit.frame(Vector3.ZERO, Vector3.FORWARD)
				i.attack = t % 7 == f.slot
				frames.append(i)
			var u := Time.get_ticks_usec()
			b.step(frames)
			steps.append((Time.get_ticks_usec() - u) / 1000.0)
			waits.append(b.triggers._line.size() + b.triggers._facts.size())
			for e in b.events:
				hits += 1 if e.kind == &"hit" else 0
		# 持续积压：后一半时间里队列从来没有清空过。
		var cleared := waits.slice(300).count(0)
		steps.sort()
		print("  每人 %2d 件：平均 %.1f / 99%% %.1f / 最慢 %.1f 毫秒；命中 %d 次/步；积压最多 %d 件；最迟晚 %d 步（%.2f 秒）；保险丝断 %d 次" % [
			each, _mean(steps), steps[593], steps[-1], hits / 600, b.triggers.backlog, b.triggers.late, b.triggers.late / 60.0, _blown(b)])
		if each == 8:
			kit.expect(steps[-1] < LIMIT, "每人 8 件：最慢一步 %.1f 毫秒，低于 16.7 毫秒" % steps[-1])
			kit.expect(cleared > 0, "每人 8 件：没有持续积压，后 5 秒里有 %d 步把队列清空" % cleared)
		b.free()


## 画面一侧：一步里很多次命中，火花、数字和弹丸外观一共要多久。
func _view() -> void:
	print("命中画面（只计脚本一侧）")
	var fx := preload("../view/effects_view.gd").new()
	root.add_child(fx)
	var b := kit.field([Kit.BAGUETTE])
	fx.setup(b)
	for i in 24:
		kit.target(b, Vector3(i % 6 * 0.8, 0, i / 6 * 0.8 - 5.0))
	await process_frame
	for count: int in [20, 100, 300]:
		var spent := []
		for round_index in 40:
			b.events.clear()
			for i in count:
				var foe := b.foes[i % 24]
				b.events.append({"kind": &"hit", "dealt": true, "by": &"" if i % 3 == 0 else &"x", "target": foe, "amount": 3.0 + i % 9, "at": foe.global_position})
			var u := Time.get_ticks_usec()
			fx.present(1.0 / 60.0)
			spent.append((Time.get_ticks_usec() - u) / 1000.0)
			await process_frame
		spent.sort()
		print("  一步 %3d 次命中：中位 %.2f / 最慢 %.2f 毫秒" % [count, spent[20], spent[-1]])
	fx.queue_free()
	b.queue_free()


func _rule(i: int, rng: RandomNumberGenerator) -> Resource:
	return Kit.Rule.make({"id": StringName("r%04d" % i), "on": KINDS[rng.randi() % KINDS.size()],
		"need": [0, Tags.WEAPON, Tags.MELEE, Tags.RANGED, Tags.SHOT, Tags.WEAPON | Tags.COMBO, Tags.FOOD][rng.randi() % 7],
		"every": [1, 1, 3, 5][rng.randi() % 4], "chance": [1.0, 1.0, 0.3, 0.1][rng.randi() % 4], "wait_ticks": [0, 0, 0, 30][rng.randi() % 4],
		"effect": [&"strike", &"blast", &"shots", &"oil", &"heal"][rng.randi() % 5], "value": 3.0, "radius": 1.5, "shot": PELLET, "count": 3, "spread_deg": 360.0})


func _random() -> void:
	print("随机构筑（4 人，24 个会动会打的敌人，20 秒）")
	for each: int in [0, 10, 40]:
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var b := kit.field([Kit.CORN, Kit.BAGUETTE, Kit.CORN, Kit.BAGUETTE], 1.5, 11)
		for f in b.fighters:
			f.global_position.x -= 2.0
			b.triggers.hold(f.slot, Kit.Rule.make({"id": &"lid", "grants": "block"}))
			for k in each:
				b.triggers.hold(f.slot, _rule(f.slot * 100 + k, rng))
		var steps := []
		var hits := 0
		var peak := 0
		for t in 1200:
			while b.foes.size() < 24:
				b.add_foe(Kit.BUN if rng.randf() < 0.6 else Kit.JIAO, Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6)))
			var frames := []
			for f in b.fighters:
				f.hp = f.def.max_hp
				var i := kit.frame(Vector3.RIGHT.rotated(Vector3.UP, t * 0.02 + f.slot) * 0.6, Vector3.FORWARD.rotated(Vector3.UP, t * 0.03 + f.slot * 1.5))
				i.attack = t % 7 == f.slot
				i.skill = t % 240 == f.slot * 50
				i.dodge = t % 200 == 100 + f.slot * 10
				frames.append(i)
			var u := Time.get_ticks_usec()
			b.step(frames)
			steps.append((Time.get_ticks_usec() - u) / 1000.0)
			peak = maxi(peak, b.shots.size())
			for e in b.events:
				hits += 1 if e.kind == &"hit" else 0
		var slowest: float = steps.max()
		var when := steps.find(slowest)
		steps.sort()
		print("  每人 %2d 条：整步 平均 %.2f / 99%% %.2f / 最慢 %.2f 毫秒（第 %d 步）；触发 %d 次/秒，命中 %d 次/秒，弹丸最多 %d 枚，最迟晚 %d 步，保险丝断 %d 次" % [
			each, _mean(steps), steps[1187], slowest, when, b.triggers.executed / 20, hits / 20, peak, b.triggers.late, _blown(b)])
		if each == 40:
			kit.expect(slowest < LIMIT, "每人 40 条：最慢一步 %.1f 毫秒，低于 16.7 毫秒" % slowest)
		b.free()


func _blown(b: Kit.Battle) -> int:
	var sum := 0
	for slot in b.fighters.size():
		for holder in b.triggers.holdings(slot):
			sum += holder.blown
	return sum
