extends SceneTree
## 整层地牢的规则：小地图不泄露、单向门、暗门、互动点、进房裁决、出口、全员倒下。分段参数：map passages exit
const Kit = preload("kit.gd")
const MiniMap = preload("../view/mini_map.gd")
const Gifts = preload("../gifts.gd")
const BattleRoom = Kit.Session.BattleRoom
var kit: Kit


func _initialize() -> void:
	kit = Kit.new(self)
	await process_frame
	var parts := OS.get_cmdline_user_args()
	if parts.is_empty() or "map" in parts:
		await _map()
	if parts.is_empty() or "passages" in parts:
		await _one_way()
		await _one_way_downed()
		await _secret()
		await _spots()
	if parts.is_empty() or "exit" in parts:
		await _doors()
		await _exit()
		await _wipe()
	kit.finish("整层规则")


func _steps(s: Kit.Dungeon, count: int, drive := Callable()) -> Array[StringName]:
	var seen: Array[StringName] = []
	for t in count:
		await physics_frame
		var frames := []
		for f in s.battle.fighters:
			frames.append(drive.call(f, t) if drive.is_valid() else Kit.InputFrame.new())
		s.step(frames)
		for e in s.battle.events:
			seen.append(e.kind)
	return seen


## 朝平面上某点走。
func _toward(f: Kit.Fighter, to: Vector2) -> Kit.InputFrame:
	return kit.frame(Kit.World.solid(Kit.Dungeon.flat(f.global_position).direction_to(to)))


func _put(f: Kit.Fighter, at: Vector2) -> void:
	f.relocate(Kit.World.solid(at), 0)


# --- 小地图 -------------------------------------------------------------

func _map() -> void:
	print("小地图")
	var leaks := 0
	var strangers := 0
	var wrong_drawn := 0
	var looked := 0
	for seed_value in range(1, 13):
		var s := kit.dungeon([Kit.BAGUETTE], seed_value)
		var plan := s.world.plan
		var secret := plan.secret()
		var map := MiniMap.new()
		map.session = s
		map.tints = [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]
		root.add_child(map)
		# 逐间走进去（直接放进房间中央），不经过暗门。
		var orders := plan.orders(plan.start)
		var line := range(plan.rooms.size())
		line.sort_custom(func(a: int, b: int) -> bool: return orders[a] < orders[b])
		for room: int in line:
			if s.world.battle_rooms.has(room):
				s.world.battle_rooms[room].phase = BattleRoom.Phase.CLEARED
			_put(s.battle.fighters[0], s.world.sheet.fittings[room].center + Vector2(1.6, 0))
			await _steps(s, 2)
			map.queue_redraw()
			await process_frame
			looked += 1
			var known := s.known_rooms()
			leaks += int(secret.index in s.known_links())
			for other: int in known:
				var near := s.seen_rooms.has(other)
				for i in plan.rooms[other].links:
					near = near or (i != secret.index and s.seen_rooms.has(plan.links[i].other(other)))
				strangers += int(not near)
			map.drawn_rooms.sort()
			var expected := known.keys()
			expected.sort()
			wrong_drawn += int(map.drawn_rooms != Array(expected, TYPE_INT, "", null) or secret.index in map.drawn_links)
		var before := s.known_links().size()
		s.world.open_secret()
		if seed_value == 1:
			kit.expect(s.known_links().size() == before + 1 and secret.index in s.known_links(), "找到暗门后，小地图才画出那条走廊")
		map.free()
		kit.close(s)
		await process_frame
	kit.expect(looked > 100 and leaks == 0, "12 张图逐间走遍（%d 次），没找到的暗门从不出现在小地图上" % looked)
	kit.expect(strangers == 0 and wrong_drawn == 0, "小地图上只有走过的房间和隔壁的房间")


# --- 单向门 -------------------------------------------------------------

func _lane(s: Kit.Dungeon) -> Array:
	var line: Kit.Plan.Link = s.world.plan.one_way()
	return [line, s.world.one_way_line()]


func _one_way() -> void:
	print("单向门")
	var stopped := 0
	var passed := 0
	var together := 0
	for seed_value in range(20, 26):
		var s := kit.dungeon([Kit.BAGUETTE, Kit.CORN, Kit.CORN], seed_value)
		var lane := _lane(s)
		var line: Kit.Plan.Link = lane[0]
		for f in s.battle.fighters:
			_put(f, line.along(lane[1] - 2.0)[0] + line.along(0.0)[1].orthogonal() * (f.slot - 1.0))
		var ahead: Vector2 = line.along(lane[1] + 1.8)[0]
		# 只有 1P 往前走。
		var seen := await _steps(s, 150, func(f: Kit.Fighter, _t: int) -> Kit.InputFrame: return _toward(f, ahead) if f.slot == 0 else Kit.InputFrame.new())
		passed += int(s.past_line(s.battle.fighters[0]) > 0.5)
		together += int(s.battle.fighters.all(func(f: Kit.Fighter) -> bool: return s.past_line(f) > 0.3) and &"one_way_passed" in seen)
		var back: Vector2 = line.along(lane[1] - 3.0)[0]
		await _steps(s, 200, func(f: Kit.Fighter, _t: int) -> Kit.InputFrame: return _toward(f, back))
		stopped += int(s.battle.fighters.all(func(f: Kit.Fighter) -> bool: return s.past_line(f) > 0.0))
		kit.close(s)
		await process_frame
	kit.expect(passed == 6, "能往前走过单向门（%d/6 张图）" % passed)
	kit.expect(together == 6, "一个人过去后，其余两人也被带过去（%d/6）" % together)
	kit.expect(stopped == 6, "过去以后三个人一起往回顶三秒多也回不来（%d/6）" % stopped)


func _one_way_downed() -> void:
	var s := kit.dungeon([Kit.BAGUETTE, Kit.CORN], 21)
	var lane := _lane(s)
	var line: Kit.Plan.Link = lane[0]
	_put(s.battle.fighters[0], line.along(lane[1] - 1.5)[0])
	_put(s.battle.fighters[1], line.along(lane[1] - 3.0)[0])
	s.battle.fighters[1].safe = 0
	s.battle.fighters[1].hurt(9999.0, Vector3.FORWARD, 0.0, 0.0, {})
	await _steps(s, 2)
	var down := not s.battle.fighters[1].alive()
	var ahead: Vector2 = line.along(lane[1] + 1.8)[0]
	await _steps(s, 120, func(f: Kit.Fighter, _t: int) -> Kit.InputFrame: return _toward(f, ahead))
	kit.expect(down and s.past_line(s.battle.fighters[1]) > 0.0 and not s.battle.fighters[1].alive(), "倒地的队友也会被带过单向门，不会留在救不到的地方")
	var friend := Kit.Dungeon.flat(s.battle.fighters[1].global_position)
	await _steps(s, 60 * 7, func(f: Kit.Fighter, _t: int) -> Kit.InputFrame:
		var frame := Kit.InputFrame.new()
		if Kit.Dungeon.flat(f.global_position).distance_to(friend) > 0.9:
			return _toward(f, friend)
		frame.interact_held = f.slot == 0
		return frame)
	kit.expect(s.battle.fighters[1].alive(), "带过去以后可以照常救起来")
	kit.close(s)
	await process_frame


# --- 暗门 ---------------------------------------------------------------

func _secret() -> void:
	print("暗门")
	var shut := 0
	var blocked := 0
	var found := {"swing": 0, "hold": 0, "shot": 0}
	var walked := 0
	for seed_value in range(30, 34):
		for way: String in found:
			var s := kit.dungeon([Kit.CORN if way == "shot" else Kit.BAGUETTE], seed_value)
			var secret := s.world.plan.secret()
			for i: int in s.world.battle_rooms:
				s.world.battle_rooms[i].phase = BattleRoom.Phase.CLEARED
			var side := secret.b
			var door := secret.door(side)
			var f := s.battle.fighters[0]
			var try_door := func(_who: Kit.Fighter, t: int) -> Kit.InputFrame:
				var frame := kit.frame(Vector3.ZERO, Kit.World.solid(-door[1]))
				frame.interact_held = way == "hold"
				frame.attack = way != "hold" and t % 30 == 5
				return frame
			var back := secret.door(secret.a)
			_put(f, back[0] + back[1] * (5.0 if way == "shot" else 1.0))
			await _steps(s, 90, func(_who: Kit.Fighter, t: int) -> Kit.InputFrame:
				var frame: Kit.InputFrame = try_door.call(_who, t)
				frame.aim = Kit.World.solid(-back[1])
				return frame)
			blocked += int(not s.world.secret_open and secret.index not in s.known_links())
			_put(f, door[0] + door[1] * (5.0 if way == "shot" else 1.0))
			if way == "swing":
				# 没找到时就是一面墙，走不过去。
				await _steps(s, 60, func(who: Kit.Fighter, _t: int) -> Kit.InputFrame: return _toward(who, door[0] - door[1] * 3.0))
				shut += int(s.world.plan.room_at(Kit.Dungeon.flat(f.global_position)) == side and not s.world.secret_open)
			await _steps(s, 90, try_door)
			found[way] += int(s.world.secret_open)
			# 从这一头走到那一头，再走回来。
			var home := side
			var far := secret.other(side)
			var pilot := kit.pilots(1, Kit.FloorPilot.Style.RUSH)[0]
			pilot.nav = Kit.FloorPilot.Nav.new(s.world)
			pilot.nav.refresh()
			var arrived := 0
			for goal: int in [far, home]:
				var to := secret.door(goal)
				await _steps(s, 60 * 16, func(who: Kit.Fighter, _t: int) -> Kit.InputFrame:
					var frame := Kit.InputFrame.new()
					pilot._go(who, frame, to[0] + to[1] * 1.5, 0.3)
					return frame)
				arrived += int(s.world.plan.room_at(Kit.Dungeon.flat(f.global_position)) == goal)
			walked += int(arrived == 2)
			kit.close(s)
			await process_frame
	kit.expect(shut == 4, "没找到时暗门是一面走不过去的墙")
	kit.expect(blocked == 12, "第一地块不能通过攻击、射击或互动开启暗门（%d/12）" % blocked)
	kit.expect(found.swing == 4 and found.shot == 4 and found.hold == 4, "打一下、射一发、按住互动键都能发现暗门 %s" % [found])
	kit.expect(walked == 12, "找到以后从哪一头都能走过去再走回来（%d/12）" % walked)


# --- 互动点 -------------------------------------------------------------

func _spots() -> void:
	print("互动点")
	var s := kit.dungeon([Kit.BAGUETTE, Kit.CORN], 40)
	var used := {}
	for spot in s.world.spots:
		for f in s.battle.fighters:
			f.hp = 40.0
			_put(f, Kit.Dungeon.flat(spot.at) + Vector2(1.5, 0.4 * f.slot))
		var gold := s.battle.fighters.map(func(f: Kit.Fighter) -> int: return f.gold)
		await _steps(s, 25, func(f: Kit.Fighter, _t: int) -> Kit.InputFrame:
			var frame := Kit.InputFrame.new()
			frame.interact_held = f.slot == 0
			return frame)
		var early := spot.used
		await _steps(s, 3)
		var kept := spot.used
		for t in 40:
			await physics_frame
			var hold := Kit.InputFrame.new()
			hold.interact_held = true
			s.step([hold, Kit.InputFrame.new()])
			for e in s.battle.events.duplicate():
				if e.kind == &"spot_used":
					Gifts.give(s, e.spot)
		var better := s.battle.fighters.all(func(f: Kit.Fighter) -> bool: return f.gold > gold[f.slot] or f.hp > 40.0)
		used[spot.kind] = used.get(spot.kind, true) and not early and not kept and spot.used and better
	kit.expect(used == {&"stove": true, &"chest": true, &"shrine": true} or used.values().all(func(ok: bool) -> bool: return ok) and used.size() == 3, "灶台、宝箱、签筒：松手重新计时，按满半秒用成，好处两人都有 %s" % [used])
	kit.close(s)
	await process_frame


# --- 进房与出口 ---------------------------------------------------------

## 房间变多以后，进房裁决、带人和关门照旧成立。
func _doors() -> void:
	print("进房")
	var good := 0
	var tried := 0
	for seed_value in range(50, 56):
		var s := kit.dungeon([Kit.BAGUETTE, Kit.CORN, Kit.CORN, Kit.BAGUETTE], seed_value)
		for index: int in s.world.battle_rooms:
			for i: int in s.world.plan.rooms[index].links:
				var link := s.world.plan.links[i]
				# 单向门和暗门另有测试；这里从普通走廊进门。
				if link.way != Kit.Plan.Way.OPEN:
					continue
				tried += 1
				s.restart()
				var arena: BattleRoom = s.world.battle_rooms[index]
				var door := link.door(index)
				_put(s.battle.fighters[0], door[0] + door[1] * 1.6)
				for k in 3:
					_put(s.battle.fighters[k + 1], door[0] - door[1] * (1.6 + 0.9 * k))
				await _steps(s, 50)
				var inside := s.battle.fighters.all(func(f: Kit.Fighter) -> bool: return arena.contains(f.global_position, 0.3) and arena.spot_is_clear(f.global_position, f.radius()))
				good += int(s.current == arena and inside and arena.doors.all(func(d: RefCounted) -> bool: return d.blocker.collision_layer != 0))
		kit.close(s)
		await process_frame
	kit.expect(good == tried and tried > 40, "6 张图的每间战斗房、每扇普通门各进一次：一人进门，四人都在房里、没压墙、所有门关上（%d/%d）" % [good, tried])


func _exit() -> void:
	print("出口")
	var s := kit.dungeon([Kit.BAGUETTE, Kit.CORN, Kit.CORN], 60)
	var arena := s.world.boss_room()
	for f in s.battle.fighters:
		_put(f, Kit.Dungeon.flat(s.world.exit_at) + Vector2(4.0, f.slot))
	await _steps(s, 60)
	var closed := s.current == arena and not s.exit_open
	while s.fighting():
		for foe in s.battle.foes:
			foe.hurt(9999.0, Vector3.FORWARD, 0.0, 0.0, {})
		await _steps(s, 1)
	kit.expect(closed and s.exit_open, "首领房打完以后出口才打开")
	_put(s.battle.fighters[0], Kit.Dungeon.flat(s.world.exit_at))
	_put(s.battle.fighters[1], Kit.Dungeon.flat(s.world.exit_at) + Vector2(5.0, 0))
	s.battle.fighters[2].hp = 1.0
	s.battle.fighters[2].safe = 0
	s.battle.fighters[2].hurt(50.0, Vector3.FORWARD, 0.0, 0.0, {})
	await _steps(s, 120)
	var waits := not s.left
	_put(s.battle.fighters[1], Kit.Dungeon.flat(s.world.exit_at) + Vector2(0.9, 0))
	await _steps(s, 60)
	kit.expect(waits and s.left, "活着的人没到齐就不走，到齐才走；倒地的人不挡路")
	s.battle.fighters[0].hp = 33.0
	var old := s.world
	s.leave()
	old.free()
	s.enter(kit.world(61, s))
	await _steps(s, 2)
	var third := s.battle.fighters[2]
	kit.expect(third.alive() and is_equal_approx(third.hp, third.def.max_hp * third.def.rescue_hp) and is_equal_approx(s.battle.fighters[0].hp, 33.0), "进下一层：倒地的人带着四成血站起来，其他人血量不变")
	kit.expect(s.depth == 2 and s.world.plan.seed_used == 61 and s.seen_rooms.size() == 1 and not s.exit_open and s.battle.foes.is_empty(), "第二层是新的一张图，走过的房间重新记")
	kit.close(s)
	await process_frame


func _wipe() -> void:
	print("全员倒下")
	var s := kit.dungeon([Kit.BAGUETTE, Kit.CORN], 62)
	var same := s.world.plan.fingerprint()
	s.world.open_secret()
	s.world.spots[0].used = true
	_put(s.battle.fighters[0], Kit.Dungeon.flat(s.world.boss_room().doors[0].at + s.world.boss_room().doors[0].inward * 3.0))
	await _steps(s, 60)
	for f in s.battle.fighters:
		f.safe = 0
		f.hurt(9999.0, Vector3.FORWARD, 0.0, 0.0, {})
	await _steps(s, 170)
	kit.expect(s.depth == 1 and s.world.plan.fingerprint() == same and s.battle.fighters.all(func(f: Kit.Fighter) -> bool: return f.alive() and f.global_position.distance_to(s.start_points[f.slot]) < 0.1), "回到同一张图的起点")
	kit.expect(not s.world.secret_open and not s.world.spots[0].used and s.current == null and s.seen_rooms.size() == 1 and s.world.boss_room().phase == BattleRoom.Phase.IDLE, "暗门、互动点、战斗房和小地图都恢复原样")
	kit.close(s)
	await process_frame
