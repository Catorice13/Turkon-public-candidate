extends SceneTree
## 在真的房间里按 F10 拿双生花、按 K 倒下：能不能站起来，水上开不开花，换层时水体注销得干不干净。
## -- 后面写 in=boss|morning|mall|sushi|white，一次一间；加 duo 两个人一起倒下。不看画面，不测性能。

const Kit = preload("kit.gd")
const Pond = preload("../view/pond.gd")
const ROOMS := {"boss": "morning_boss", "morning": "morning_room", "mall": "mall_room", "sushi": "sushi_shop", "white": "whitebox_room"}
## 哪几间有水可以开花。
const WET := ["boss", "morning"]


func _initialize() -> void:
	var place := "boss"
	for word in OS.get_cmdline_user_args():
		if word.begins_with("in="):
			place = word.trim_prefix("in=")
	await physics_frame
	var kit := Kit.new(self)
	var room: Node3D = load("res://../production/%s/room.tscn" % ROOMS[place]).instantiate()
	room.live = false
	root.add_child(room)
	room.set_physics_process(false)
	# 大房间开场先走一遍过场和预热，过场按真实时间走。
	await physics_frame
	while "crossing" in room and room.crossing.busy:
		await physics_frame
	print("  开场等了 %.1f 秒" % (Time.get_ticks_msec() / 1000.0))
	for i in 30:
		await physics_frame
		room.advance()
	var battle: Object = room.session.battle
	var f: Node3D = battle.fighters[0]
	kit.expect(Pond.bodies().is_empty() != (place in WET), "登记着 %d 片水" % Pond.bodies().size())
	_tap(room, KEY_F10)
	kit.expect(battle.triggers.held(0, &"twin_bloom") != null, "F10 拿到双生花")
	for i in 300:
		f.hp = f.def.max_hp
		room.advance()
		if i % 10 == 0:
			await physics_frame
	var rolled: int = battle.rng.state
	var everyone: Array = battle.fighters.duplicate()
	for other: Node3D in everyone.slice(1):
		battle.triggers.hold(other.slot, room.EARLY_ITEMS[5])
	_tap(room, KEY_K, everyone.size() > 1)
	var apart := true
	var held := 0
	var stems := 0
	var still := true
	for i in 260:
		room.advance()
		if battle.held:
			held += 1
			if held == 2:
				rolled = battle.rng.state
			if held == 30:
				var souls: Array = room.effects.rebirth.souls
				apart = souls.size() == everyone.size()
				for soul: RefCounted in souls:
					apart = apart and soul.set_of.pool.visible and Vector2(soul.set_of.pool.global_position.x - soul.fighter.global_position.x, soul.set_of.pool.global_position.z - soul.fighter.global_position.z).length() < 0.05
			still = still and (held < 2 or battle.rng.state == rolled)
		f.hp = maxf(f.hp, 1.0)
		if i % 10 == 0:
			await physics_frame
		stems = maxi(stems, range(room.effects.lilies.STEMS).filter(func(k: int) -> bool: return room.effects.lilies._body[k] != null).size())
	kit.expect(apart, "%d 个人脚下各有一片水镜" % everyone.size())
	kit.expect(everyone.all(func(one: Node3D) -> bool: return one.alive()) and held >= 148 and still, "K 倒下，停了 %d 步后站起来，期间随机数没动" % held)
	kit.expect((stems > 8) == (place in WET), "水上长了 %d 枝花" % stems)
	var at: Vector3 = f.global_position
	print("  站在 %s，脚下%s水" % [at, "是" if Pond.at(at) != null else "不是"])
	if room.has_method("change_floor"):
		var before := Pond.bodies()
		room.change_floor(room.floor_seed + 1)
		while room.crossing.busy:
			await physics_frame
		var now := Pond.bodies()
		kit.expect(not now.any(func(body: RefCounted) -> bool: return body in before) and now.size() == before.size(), "换层后旧的水体注销，新的 %d 片登记好" % now.size())
	room.queue_free()
	for i in 3:
		await process_frame
	kit.expect(Pond.bodies().is_empty(), "离开房间，一片水也不剩")
	kit.finish("双生花在" + ROOMS[place])


func _tap(room: Node3D, key: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	event.shift_pressed = shift
	room._unhandled_input(event)
