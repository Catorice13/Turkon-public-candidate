extends SceneTree
## 早市第二批登记的六只，轻量：1200 间抽签和一间空房，几秒跑完。完整的两万间统计在 threat.gd，只在宿主机跑。
const Kit = preload("../../whitebox_room/tests/kit.gd")
const Director = preload("../encounters.gd")
const Loot = preload("../loot.gd")
const WarmUp = preload("../../whitebox_room/warm_up.gd")
const Ground = Director.Ground
const FRESH: Array[StringName] = [&"egg", &"guokui", &"sweet_douhua", &"roujiamo", &"chunjuan", &"tangsanjiao"]
var kit := Kit.new(self)


func _initialize() -> void:
	await process_frame
	_draws()
	_pay()
	await _pair_in_room()
	kit.expect(WarmUp.find([Director.EGG, Director.GUOKUI, Director.DOUHUA, Director.ROUJIAMO, Director.CHUNJUAN, Director.TANGSANJIAO], Kit.FoeDef).size() == 7, "开场预热找得到这六只和咸豆花")
	kit.finish("早市新敌人登记")


func _draws() -> void:
	var seen := {}
	var narrow := {}
	var doubled := 0
	var fishes := 0
	var wrong := 0
	var crew := Director.new(4)
	var solo := Director.new(1)
	for s in 1200:
		for ground: int in [0, Ground.NARROW]:
			var tally: Dictionary = narrow if ground else seen
			for pack: Director.Pack in [solo.draw(s, &"morning", ground), crew.draw(s, &"morning", ground)]:
				var points := 0
				for wave in pack.waves:
					doubled += int(wave.foes.filter(func(foe: Kit.FoeDef) -> bool: return foe.id == &"sweet_douhua").size() > 1)
					fishes += int(wave.foes.filter(func(foe: Kit.FoeDef) -> bool: return foe.id == &"roujiamo").size() > 1)
					for foe: Kit.FoeDef in wave.foes:
						tally[foe.id] = tally.get(foe.id, 0) + 1
						points += 3 + Director.tier(foe.id)
				wrong += int(points != pack.quarters)
	print("  平地 ", seen, "\n  窄房 ", narrow)
	kit.expect(FRESH.all(func(id: StringName) -> bool: return seen.get(id, 0) > 100), "六只都会被抽到")
	kit.expect(doubled == 0, "同一波没有两对豆花")
	kit.expect(fishes == 0, "同一波没有两只肉夹馍")
	kit.expect(wrong == 0, "一对豆花按一份 1.25 点算，预算对得上")
	var all := func(tally: Dictionary) -> float: return tally.values().reduce(func(a: int, b: int) -> int: return a + b, 0)
	for id: StringName in Director.RUNNERS:
		kit.expect(narrow.get(id, 0) / all.call(narrow) < 0.8 * seen[id] / all.call(seen) and narrow.get(id, 0) > 0, "窄房里 %s 少见但还有" % id)
	var big := crew._for_party(Director.DOUHUA)
	kit.expect(is_equal_approx(big.max_hp, Director.DOUHUA.max_hp * 2.8) and is_equal_approx(big.bodies[0].max_hp, Director.DOUHUA.bodies[0].max_hp * 2.8)
			and crew._for_party(Director.DOUHUA) == big, "四人时甜咸的血都乘 2.8")
	kit.expect([Director.ROUJIAMO, Director.CHUNJUAN, Director.TANGSANJIAO].all(func(def: Kit.FoeDef) -> bool: return is_equal_approx(crew._for_party(def).max_hp, def.max_hp * 2.8)), "四人时肉夹馍、春卷、糖三角的血也乘 2.8")
	kit.expect(is_equal_approx(Director.DOUHUA.max_hp, 70.0) and is_equal_approx(Director.DOUHUA.bodies[0].max_hp, 64.0), "原件没被改动")


func _pay() -> void:
	var paid := func(id: StringName) -> int:
		var sum := 0
		for roll in 10000:
			sum += Loot.enemy_amount(id, roll)
		return sum
	kit.expect(paid.call(&"egg") == paid.call(&"bun"), "茶叶蛋按 1 点档给金币")
	kit.expect(paid.call(&"chunjuan") == paid.call(&"bun") and paid.call(&"tangsanjiao") == paid.call(&"bun") and paid.call(&"roujiamo") == paid.call(&"soy"), "春卷、糖三角按 1 点档，肉夹馍按 1.25 点档")
	kit.expect(paid.call(&"guokui") == paid.call(&"soy"), "锅盔按 1.25 点档给金币")
	kit.expect(paid.call(&"sweet_douhua") == paid.call(&"soy") and paid.call(&"salty_douhua") == 0, "一对豆花只给一份，按 1.25 点档")


## 一间 11×9 的小房，四名玩家，一波里一对豆花加两只别的。
func _pair_in_room() -> void:
	var packed := 0
	var outside := 0
	var signed := 0
	var early := 0
	var hurt_right := true
	var cleared := 0
	for s in 12:
		var arena := Kit.Session.BattleRoom.new()
		root.add_child(arena)
		arena.floor_shape = PackedVector2Array([Vector2(0, 0), Vector2(11, 0), Vector2(11, 9), Vector2(0, 9)])
		for side: Array in [[Vector3(5.5, 1, -0.1), Vector3(11.4, 3, 0.2)], [Vector3(5.5, 1, 9.1), Vector3(11.4, 3, 0.2)], [Vector3(-0.1, 1, 4.5), Vector3(0.2, 3, 9.4)], [Vector3(11.1, 1, 4.5), Vector3(0.2, 3, 9.4)]]:
			var wall := StaticBody3D.new()
			wall.collision_layer = Kit.Battle.WALL
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			shape.shape.size = side[1]
			wall.add_child(shape)
			arena.add_child(wall)
			wall.position = side[0]
		var battle := Kit.Battle.new()
		root.add_child(battle)
		battle.rng.seed = s
		for i in 4:
			var hero := Kit.Fighter.new()
			hero.setup(i, Kit.BODY, Kit.WeaponInstance.new(Kit.BAGUETTE))
			battle.add_fighter(hero, Vector3(1.0, 0, 1.5 + 2.0 * i))
		await physics_frame
		var crew := Director.new(4)
		var row: Array[Kit.FoeDef] = [crew._for_party(Director.GUOKUI), crew._for_party(Director.DOUHUA), crew._for_party(Director.EGG)]
		arena.waves.assign([row])
		var roots := [0]
		arena.wave_member.connect(func(_foe: Node3D, _wave: int, _member: int) -> void: roots[0] += 1)
		arena.phase = arena.Phase.FIGHT
		arena._gap = 1
		arena.step(battle)
		signed += roots[0]
		for foe in battle.foes:
			outside += int(not arena.contains(foe.global_position) or not arena.spot_is_clear(foe.global_position, foe.radius() - 0.06))
			for other in battle.foes:
				packed += int(other != foe and other.global_position.distance_to(foe.global_position) < other.radius() + foe.radius())
			var base: float = {&"guokui": 150.0, &"egg": 46.0, &"sweet_douhua": 70.0, &"salty_douhua": 64.0}[foe.def.id]
			hurt_right = hurt_right and is_equal_approx(foe.hp, base * 2.8)
		# 先倒三只，只剩咸的，门不能开。
		for foe in battle.foes:
			if foe.def.id != &"salty_douhua":
				foe.hp = 0.0
		for i in 120:
			battle.step([])
			arena.step(battle)
		early += int(arena.phase != arena.Phase.FIGHT)
		for foe in battle.foes:
			foe.hp = 0.0
		for i in 120:
			battle.step([])
			arena.step(battle)
		cleared += int(arena.phase == arena.Phase.CLEARED)
		battle.queue_free()
		arena.queue_free()
		await physics_frame
	kit.expect(signed == 36, "一对豆花只占一个名额（十二间共 %d 个）" % signed)
	kit.expect(packed == 0 and outside == 0, "上场时不重叠、不出界（重叠 %d，出界 %d）" % [packed, outside])
	kit.expect(hurt_right, "上场的每一只都是四人血量")
	kit.expect(early == 0 and cleared == 12, "甜的先倒不开门，两只都倒才清场")
