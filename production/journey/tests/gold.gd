extends SceneTree
## Real floor, deterministic waves. Only the test moves the hero and shortens enemy HP.
const Kit = preload("../../whitebox_room/tests/kit.gd")
const Floor = preload("../floor.gd")
const Bento = preload("res://journey/departure.gd")
const Loot = Floor.Loot
var kit := Kit.new(self)
var place: Floor
var hero: Kit.Fighter
var shots := ""


func _initialize() -> void:
	await process_frame
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("shots="):
			shots = arg.trim_prefix("shots=")
	var pack := Bento.new(Floor.WEAPONS, Floor.MALL_ITEMS, Floor.Sauces.ALL, "")
	pack.begin()
	place = Floor.new()
	place.crossing.least_seconds = 0.
	place.configure(pack.submit(), pack.pools, 33)
	root.add_child(place)
	hero = place.dungeon.battle.fighters[0]
	await _ready_floor()
	kit.expect(hero.gold == 5, "开局试发五金")
	kit.expect(place.wallet.collected(0) == 0, "开局金不是战斗收入")
	await _fight(0)
	var first := hero.gold
	var ledger := place.wallet
	place.change_floor(78)
	await _ready_floor()
	kit.expect(ledger == place.wallet and first == hero.gold and place.session.depth == 2,
			"换层延续钱包，不重发开局金")
	kit.expect(place.loot.fields.is_empty() and place.loot.chests.is_empty() and place.loot_view.models.is_empty(),
			"上一层未拾取的币和箱随旧场景清空")
	await _fight(1)
	place.queue_free()
	await _steps(4)
	kit.finish("整合掉金")


func _fight(plot: int) -> void:
	var host := place.dungeon.battle
	var loot := place.loot
	var room := -1
	for r in place.world.plan.rooms:
		if r.kind == Floor.Plan.Kind.FIGHT and r.plot == plot:
			room = r.index
			break
	var arena: Loot.Arena = place.world.battle_rooms[room]
	var seat := arena._arrival(hero, [])
	_move(seat)
	await _steps(82)
	kit.expect(arena.locked() and loot.chests.is_empty(), "开战未刷箱")
	var count := 0
	for row in arena.waves:
		count += row.size()
	kit.expect(count >= 4 and count <= 9 and arena.waves.all(func(row): return row.size() in range(1, 5)),
			"本间 %d 只，单波不超过四只" % count)
	if place.session.depth == 1:
		kit.expect(count == 5 and arena.waves.size() == 2, "首战五只分两波")
	var start := hero.gold
	var expected := 0
	var wave := 0
	for tick in 350:
		if not arena.locked():
			break
		if arena.wave != wave:
			wave = arena.wave
			var members := 0
			for foe in host.foes:
				if foe.def.practice:
					continue
				if Floor.Encounters.tier(foe.def.id) == 0:
					# A companion body shares its leader's seat and its roll.
					foe.hp = 0.
					continue
				var roll := loot._roll(room, &"enemy", Vector2i(wave - 1, members))
				expected += Loot.enemy_amount(foe.def.id, roll)
				foe.hp = 0.
				members += 1
			kit.expect(members == arena.waves[wave-1].size(), "按真实波次生成")
		await _steps(1)
	kit.expect(loot.chests.size() == 1 and loot.chests.has(room), "所有波次结束只放一箱")
	if not loot.chests.has(room):
		return
	var chest: Loot.Chest = loot.chests[room]
	kit.expect(arena.spot_is_clear(chest.at, .7) and host.clear_line(seat, chest.at), "箱在干地、同岸")
	var label := String(place.stops.plot_themes[plot])
	await _steps(36)
	kit.expect(hero.gold - start + _value(room) == expected, "波次掉金守恒 %d" % expected)
	await _snap(label + "_chest")
	_move(chest.at + chest.at.direction_to(seat) * 1.55)
	await _steps(5)
	var before := hero.gold + _value(room)
	_interact(true)
	await _steps(16)
	kit.expect(not chest.used, "按住不足半秒不开箱")
	await _steps(19)
	kit.expect(chest.used and loot.flights.size() in [3, 4, 5, 7], "F 只产生待落地的币，不直接入账")
	var payout := loot.flights.size()
	kit.expect(before == hero.gold + _value(room), "抛物途中不收款")
	await _snap(label + "_flight")
	await _steps(42)
	_interact(false)
	kit.expect(hero.gold + _value(room) == before + payout, "长按不重复发奖，面值 %d" % payout)
	await _snap(label + "_coins")
	_move(place.world.start_points[0])
	await _steps(4)
	_move(chest.at)
	await _steps(36)
	kit.expect(loot.chests.size() == 1 and chest.used and hero.gold + _value(room) == before + payout,
			"重访不重抽")
	kit.expect(hero.gold >= start + payout and hero.gold == place.wallet.balance(0), "走近实收，HUD 同步")
	await _break_and_merge(room, arena)


func _break_and_merge(room: int, arena: Loot.Arena) -> void:
	var host := place.dungeon.battle
	var loot := place.loot
	var world := place.world as Floor.EventWorld
	var parts := []
	for group in world.sheet.fittings[room].props:
		if world.parts.has(group):
			parts.append_array(world.parts[group])
	var rng := host.rng.state
	place.wallet.break_bonus_bp[0] = 8500
	for piece in parts:
		for repeat in 2:
			world._break(piece, host.ticks, Vector3.RIGHT, piece.center, 1., hero)
	kit.expect(parts.size() >= 2 and loot.flights.size() == parts.size(), "一刀碎多件、每件只抽一次")
	place.wallet.break_bonus_bp[0] = 0
	kit.expect(host.rng.state == rng, "经济不推进战斗随机流")
	await _steps(25)
	var spot: Vector3 = loot.chests[room].at
	var stand := arena._arrival(hero, [])
	_move(stand)
	loot.scatter(room, spot, 7)
	await _steps(32)
	var field: Loot.Piles = loot.fields[room]
	kit.expect(field.pieces.any(func(p): return p.amount >= 7 and place.loot_view.models[p].mesh == place._mint.ingot),
			"同处第七枚替换为战斗距离金条网格")
	_move(spot + spot.direction_to(stand) * 1.55)
	await _steps(3)
	await _snap(String(place.stops.plot_themes[world.plan.rooms[room].plot]) + "_bar")


func _value(room: int) -> int:
	var total := 0
	if place.loot.fields.has(room):
		for p in place.loot.fields[room].pieces:
			total += p.amount
	return total


func _move(at: Vector3) -> void:
	hero.relocate(at, 180)
	place.camera.snap()
	place.actors[0].snap()


func _interact(down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_F
	e.keycode = KEY_F
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _snap(label: String) -> void:
	if shots.is_empty():
		return
	await RenderingServer.frame_post_draw
	kit.expect(root.get_texture().get_image().save_jpg(shots.path_join(label + ".jpg"), .96) == OK, label)


func _ready_floor() -> void:
	while place.crossing.busy or not place.curtain.opened():
		await process_frame
	await _steps(3)


func _steps(count: int) -> void:
	for i in count:
		await physics_frame
