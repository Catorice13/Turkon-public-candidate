extends SceneTree
## Host-only. Enumerate the director separately from the expensive scenic floor draft.
const Kit = preload("../../whitebox_room/tests/kit.gd")
const Floor = preload("../floor.gd")
const Director = Floor.Encounters
const Ground = Director.Ground
const FloorFoes = preload("catalog.gd")
const SAMPLES := 20000
var kit := Kit.new(self)
var original := {}
var bad := {}
var visited := {}


func _initialize() -> void:
	await process_frame
	for groups in Director.POOLS.values():
		for pool in groups:
			for foe in pool:
				original[foe.id] = foe.max_hp
				for mate in foe.bodies:
					original[mate.id] = mate.max_hp
	_sample()
	await _narrow_spawn()
	await _floor(33, 1)
	await _floor(78, 4)
	# Paired-floor seeds, not the isolated theme tour.
	await _floor(2, 2)
	await _floor(12, 3)
	await _floor(16, 4, true)
	await _floor(43, 1)
	await _floor(294, 4)
	kit.expect([3, 4, 5, 14].all(func(v): return visited.get([&"morning", v], 0) & Ground.NARROW),
			"独桥、曲廊、双岛和月牙汀都按窄地形减量")
	kit.expect(visited.get([&"mall", 1], 0) & Ground.NARROW and visited.get([&"mall", 2], 0) & Ground.ICE_TRACK,
			"百货拱门、常驻冰轨使用对应扣分")
	kit.expect(bad.is_empty(), "失败样本（首个种子） %s" % [bad])
	kit.finish("房间威胁")


func _sample() -> void:
	var directors := [Director.new(1), Director.new(2), Director.new(3), Director.new(4)]
	var totals := [0., 0., 0., 0.]
	var counts := [0, 0, 0, 0]
	var histogram := {}
	var waves := {}
	var standard := 0
	var plain_melee := 0
	var open_melee := 0
	var flags := [Ground.NARROW, Ground.ICE_TRACK, Ground.BLADES, Ground.SUCTION]
	for s in SAMPLES:
		var theme := &"morning" if s % 2 == 0 else &"mall"
		var solo: Director.Pack = directors[0].draw(s, theme, 0)
		histogram[solo.count] = histogram.get(solo.count, 0) + 1
		waves[solo.waves.size()] = waves.get(solo.waves.size(), 0) + 1
		if s < 500:
			var replay: Director.Pack = directors[0].draw(s, theme, 0)
			if _ids(solo) != _ids(replay):
				bad.get_or_add("不复现", s)
			var first: Director.Pack = directors[0].draw(s, theme, 0, true)
			if first.count != 5 or first.waves.size() != 2 or first.waves[0].foes.size() not in [2, 3]:
				bad.get_or_add("首战", s)
		var reduced: Director.Pack = directors[0].draw(s, theme, flags[s % flags.size()])
		if reduced.target >= solo.target or reduced.count > solo.count or reduced.quarters > solo.quarters:
			bad.get_or_add("地形未减预算", s)
		if s < 4000:
			plain_melee += _melee(solo)
			open_melee += _melee(directors[0].draw(s, theme, Ground.OPEN))
		var previous := 0
		for k in 4:
			var pack: Director.Pack = solo if k == 0 else directors[k].draw(s, theme, 0)
			if not is_equal_approx(pack.target, solo.base * pow(1.13, k)):
				bad.get_or_add("倍率", s)
			if pack.count < previous or pack.count > floori(solo.count * 1.45):
				bad.get_or_add("人数上限或倒挂", [s, k, previous, pack.count])
			previous = pack.count
			_verify(pack, theme, k, s)
			if solo.density == &"standard":
				if k == 0:
					standard += 1
				var actual := pack.quarters * .25
				if actual < 5.68 * pow(1.13, k) or actual > 6.68 * pow(1.13, k):
					bad.get_or_add("标准房取整越界", [s, k, pack.base, actual])
				totals[k] += actual
				counts[k] += pack.count
	histogram.sort()
	waves.sort()
	print("单人平地 ", SAMPLES, " 间，各只数 ", histogram, " 各波数 ", waves)
	print("近战对照（4000 间）常规=", plain_melee, " 开阔=", open_melee)
	kit.expect(open_melee > plain_melee, "开阔地增加近战出现机会")
	kit.expect(histogram.keys() == [4, 5, 6, 7, 8, 9] and histogram[5] + histogram[6] > SAMPLES * .75
			and mini(histogram[4], histogram[7]) > maxi(histogram[8], histogram[9])
			and histogram[8] + histogram[9] < SAMPLES * .035, "保留疏密例外，以五六只为主")
	kit.expect(waves.has(3) and waves[3] < SAMPLES * .15, "少量三波")
	for i in 4:
		var actual: float = totals[i] / standard
		print("标准房 %dP n=%d 平均只数=%.4f 威胁=%.4f 预期收入=%.4f" % [
			i+1, standard, float(counts[i])/standard, actual, 4.37 + .45 + .22*actual])
		kit.expect(absf(actual - 6.18 * pow(1.13, i)) < .055, "%dP 均值" % (i+1))


func _verify(pack: Director.Pack, theme: StringName, k: int, s: int) -> void:
	var count := 0
	var cost := 0
	for wave in pack.waves:
		var blockers := 0
		if wave.foes.is_empty() or wave.foes.size() > 4:
			bad.get_or_add("波次容量", s)
		for foe in wave.foes:
			count += 1
			var tier := Director.tier(foe.id)
			cost += 3 + tier
			if foe.id in [&"ice", &"soy"]:
				blockers += 1
			if foe.id not in FloorFoes.FOES[theme] or tier == 0:
				bad.get_or_add("跨主题或掉金未登记", s)
			for mate in foe.bodies:
				if not is_equal_approx(mate.max_hp, original[mate.id] * [1., 1.5, 2.1, 2.8][k]):
					bad.get_or_add("同伴血量没跟着缩放", s)
			if not is_equal_approx(foe.max_hp, original[foe.id] * [1., 1.5, 2.1, 2.8][k]):
				bad.get_or_add("血量重复缩放", s)
		if wave.foes.filter(func(foe): return foe.id == &"roujiamo").size() > 1:
			bad.get_or_add("同波两只肉夹馍", s)
		if wave.foes.filter(func(foe): return foe.id == &"sweet_douhua").size() > 1:
			bad.get_or_add("同波两对豆花", s)
		if blockers > 1:
			bad.get_or_add("同波多次封路", s)
	if count != pack.count or cost != pack.quarters:
		bad.get_or_add("预算与编队不同", s)


func _ids(pack: Director.Pack) -> Array:
	var result := []
	for wave in pack.waves:
		result.append(wave.foes.map(func(foe): return foe.id))
	return result


func _melee(pack: Director.Pack) -> int:
	var n := 0
	for wave in pack.waves:
		for foe in wave.foes:
			n += int(foe.role == "brawler")
	return n


func _narrow_spawn() -> void:
	# 1.4 m between walls: a 1 m body fits, the random search's extra margin never does.
	var world := Floor.EventWorld.new()
	root.add_child(world)
	var arena := Kit.Session.BattleRoom.new()
	world.add_child(arena)
	arena.floor_shape = PackedVector2Array([Vector2(10, 9.3), Vector2(22, 9.3), Vector2(22, 10.7), Vector2(10, 10.7)])
	var walls := world._body()
	for z: float in [9.2, 10.8]:
		world._box(walls, Vector3(16, 1, z), Vector3(14, 2, .2), 0.)
	var battle := Kit.Battle.new()
	world.add_child(battle)
	battle.rng.seed = 42
	var hero := Kit.Fighter.new()
	hero.setup(0, Kit.BODY, Kit.WeaponInstance.new(Kit.BAGUETTE))
	battle.add_fighter(hero, Vector3(11, 0, 10))
	await physics_frame
	var at := arena._foe_spot(battle, .5)
	kit.expect(arena.contains(at) and arena.spot_is_clear(at, .5) and not arena.spot_is_clear(at, .85)
			and hero.position.distance_to(at) >= arena.FOE_CLEARANCE, "随机点全失效时，窄岸仍有合法出生点")
	world.queue_free()
	await process_frame


func _floor(s: int, seats: int, down := false) -> void:
	var run := Floor.RunSession.new()
	root.add_child(run)
	run.battle.rng.seed = s
	for slot in seats:
		var fighter := Kit.Fighter.new()
		fighter.setup(slot, Kit.BODY, Kit.WeaponInstance.new(Kit.BAGUETTE))
		run.battle.add_fighter(fighter, Vector3.ZERO)
	var world := Floor.EventWorld.new()
	run.add_child(world)
	world.themes.assign([&"morning", &"mall"] if s % 2 else [&"mall", &"morning"])
	var sheet := Floor.trip_sheet(s, s % 2 == 0)
	var boss := sheet.fittings[sheet.plan.boss].encounter
	var state := run.battle.rng.state
	Director.populate(sheet, world.themes, seats)
	kit.expect(state == run.battle.rng.state and boss == sheet.fittings[sheet.plan.boss].encounter,
			"编队不写战斗随机流、首领编队")
	for job in world.jobs(sheet):
		job[1].call()
	run.enter(world)
	await physics_frame
	if down:
		var last := run.battle.fighters.back() as Kit.Fighter
		last.safe = 0
		last.hurt(last.hp, Vector3.ZERO, 0., 0., {})
		kit.expect(not last.alive(), "四席中一人倒地，仍按开局四席核验实战生命与编队")
	# Visit in reverse blueprint order: intro belongs to one actual lock only.
	var rooms := world.battle_rooms.keys()
	rooms.erase(world.plan.boss)
	if s == 33:
		var hero := run.battle.fighters[0]
		var arena: Kit.Session.BattleRoom = world.battle_rooms[rooms.front()]
		hero.relocate(arena._arrival(hero, []), 120)
		for tick in Kit.Session.RoomGate.DELAY_TICKS - 1:
			run.step([])
		hero.relocate(world.start_points[0], 120)
		run.step([])
		kit.expect(run.first_fight and not run.fighting() and run.gate.waiting(arena.id) == -1,
				"门口折返取消等待，未占用首战名额")
	rooms.reverse()
	var first := true
	for index: int in rooms:
		var arena: Kit.Session.BattleRoom = world.battle_rooms[index]
		var fit := sheet.fittings[index]
		var planned: Director.Pack = fit.encounter
		var chosen: Director.Pack = planned.opening if first else planned
		if fit is Floor.Layout:
			visited[[world.themes[world.plan.rooms[index].plot], fit.variant]] = chosen.ground
		first = false
		var positions: Array[Vector3] = []
		for fighter in run.battle.fighters:
			var start := arena._arrival(fighter, positions)
			positions.append(start)
			fighter.relocate(start, 120)
		var emitted := 0
		var clears := 0
		# Charging death shots keep the doors locked, even when no enemy body remains.
		var ghost := Director.CHOCOLATE.death_shot
		var budget := Kit.Session.RoomGate.DELAY_TICKS + arena.WAVE_GAP + 2
		budget += chosen.waves.size() * (arena.WAVE_GAP + ghost.charge_ticks + ghost.life_ticks + 2)
		var ghost_ticks := 0
		for tick in budget:
			run.step([])
			if run.battle.foes.is_empty() and run.battle.enemies_left() > 0:
				ghost_ticks += 1
			for e in run.battle.events:
				if e.kind == &"room_cleared":
					clears += 1
				if e.kind != &"foe_enter":
					continue
				var foe: Kit.Battle.Foe = e.foe
				# A companion body belongs to its leader's seat.
				emitted += int(Director.tier(foe.def.id) > 0)
				if not arena.contains(foe.position) or not arena.spot_is_clear(foe.position, foe.radius()):
					bad.get_or_add("出生压墙", [s, index, foe.position])
				for other in run.battle.foes:
					if other != foe and other.position.distance_to(foe.position) < other.radius() + foe.radius():
						bad.get_or_add("同波出生重叠", [s, index, other.position, foe.position])
				if not is_equal_approx(foe.hp, original[foe.def.id] * Director.HP[seats-1]):
					bad.get_or_add("实战血量", [s, index])
				foe.hp = 0.
			if clears > 0:
				if tick >= 390:
					print("seed=", s, " room=", index + 1, " cleared_tick=", tick, " ghost_ticks=", ghost_ticks)
				break
		var ids := arena.waves.map(func(row): return row.map(func(foe): return foe.id))
		kit.expect(ids == _ids(chosen) and emitted == chosen.count and clears == 1,
				"seed %d %dP 逆序进房 %d，实际 %d 只，清场 %d 次" % [s, seats, index+1, emitted, clears])
	run.queue_free()
	await process_frame
