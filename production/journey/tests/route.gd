extends SceneTree
## Replay the real hall and game input, not a second implementation of the journey.
const Kit = preload("../../whitebox_room/tests/kit.gd")
const Fragile = preload("../../room_props/fragile.gd")
const ENTRY := "res://../production/journey/journey.tscn"
var kit: Kit
var game: Node
var shots := ""
var touch_captured := false


func _initialize() -> void:
	kit = Kit.new(self)
	await process_frame
	if not ResourceLoader.exists(ENTRY):
		kit.expect(false, "同工程的启程整合入口可用")
		kit.finish("启程与归厅")
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("shots="):
			shots = arg.trim_prefix("shots=")
	game = load(ENTRY).instantiate()
	game.memory_path = ""
	game.display_path = ""
	game.seed_override = 33
	root.add_child(game)
	await _wait(func(): return game.phase == game.Phase.HALL, "大厅就绪")
	await _snap("hall")
	await _garden(true)
	_key(KEY_F)
	await _wait(func(): return game.phase == game.Phase.PACK, "确认进庭后才可备行")
	await _snap("invite")
	_click(0)
	kit.expect(game.bento.draft.guest == &"weaver", "鼠标选择试型追画人")
	_key(KEY_DOWN)
	_key(KEY_RIGHT)
	await _snap("other")
	_key(KEY_ESCAPE)
	kit.expect(game.bento.last.is_empty() and game.floor_scene == null, "只预览不发物、不记忆")
	_key(KEY_HOME)
	await _wait(func(): return game.hall.mode == game.hall.Mode.WATCH, "庭中重新观画")
	_key(KEY_HOME)
	await _wait(func(): return game.hall.mode == game.hall.Mode.WATCH and game.hall.preview == 0, "预览灶间大厅")
	_key(KEY_F)
	await _wait(func(): return game.hall.mode == game.hall.Mode.WALK and game.hall.room == 0, "从庭院折回大厅")
	_key(KEY_F)
	await _wait(func(): return game.hall.mode == game.hall.Mode.WATCH, "折返后仍能观画")
	_key(KEY_UP)
	await _wait(func(): return game.hall.mode == game.hall.Mode.WATCH and game.hall.preview == 3, "再次选择庭院")
	_key(KEY_F)
	await _wait(func(): return game.hall.mode == game.hall.Mode.WALK and game.hall.room == 3, "能折回启程之庭")
	_key(KEY_F)
	kit.expect(game.bento.draft.guest == "muye" and game.bento.draft.weapon == "baguette", "取消还原未提交的选择")
	_key(KEY_DOWN)
	_key(KEY_RIGHT)
	_key(KEY_DOWN)
	_key(KEY_RIGHT)
	await _snap("ingredient")
	_key(KEY_DOWN)
	_key(KEY_RIGHT)
	var picked: Dictionary = game.bento.draft.duplicate()
	kit.expect(picked.weapon == "corn" and picked.item != "layers" and picked.sauce != "tomato", "选定玉米、食材与酱")
	await _snap("bento")
	_key(KEY_DOWN)
	_key(KEY_F, true)
	_key(KEY_ENTER)
	await _wait(func(): return game.phase == game.Phase.PLAY, "连续确认只进入一个随机层")
	var place: Node = game.floor_scene
	var battle: Node = place.session.battle
	var hero: Node3D = battle.fighters[0]
	kit.expect(place.stops.plot_themes[0] == &"morning" and place.stops.by_lift(), "早市在前，百货电梯回井口")
	kit.expect(game._cover.opened() and game._cover.cover == 0., "首层揭幕后归厅幕布已复位")
	kit.expect(game.bento.last == picked and game.bento.serial == 1, "只记本次实际出发的四格")
	kit.expect(place.world.plan.start == place.world.plan.room_at(place.Dungeon.flat(hero.position)), "出生在层首休息处")
	kit.expect(hero.weapon.base.id == picked.weapon and hero.weapon.sauces[0].id == picked.sauce, "真实武器和头槽与便当一致")
	kit.expect(battle.triggers.held(0, picked.item) != null and battle.triggers.holdings(0).filter(func(h): return h.weapon == 0).size() == 1, "初始食材只发一次")
	kit.expect(place.escort.leader == hero and battle.fighters.size() == 1, "银龙跟随而不占玩家席位")
	await _frames(5)
	kit.expect(not hero.input.interact_held and not hero.input.attack_held, "跨界长按不触发厨房交互")
	_up(KEY_F)
	_key(KEY_F, true)
	await _frames(1)
	kit.expect(hero.input.interact_held, "交接后同一步内松开再按，接受新的 F")
	_up(KEY_F)
	await _snap("kitchen")
	var start := hero.position
	_key(KEY_D, true)
	await _frames(26)
	_up(KEY_D)
	kit.expect(hero.position.distance_to(start) > 0.1, "入画后直接控制追画人")
	_key(KEY_1)
	_key(KEY_N)
	_key(KEY_6)
	_key(KEY_M)
	kit.expect(place.hud.map.large, "M 仍可切换地图")
	_key(KEY_M)
	await _frames(3)
	kit.expect(hero.weapon.base.id == "corn" and not place.crossing.busy and hero.run == null, "禁用换武器、跳层和试招键")
	await _event_pause(place)
	await _battle_room(place)
	game.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	var ticks: int = battle.ticks
	await _frames(5)
	kit.expect(game.phase == game.Phase.PAUSE and battle.ticks == ticks, "暂停时规则停步")
	_key(KEY_DOWN)
	for limit in [60, 90, 144, 240, 300, 0]:
		_key(KEY_RIGHT)
		kit.expect(Engine.max_fps == limit and Engine.physics_ticks_per_second == 60, "帧帽 %d 不改变规则步频" % limit)
	_key(KEY_DOWN)
	var old_sync: bool = game.display.sync
	_key(KEY_ENTER)
	kit.expect(game.display.sync != old_sync, "暂停时可切换垂直同步")
	_key(KEY_LEFT)
	kit.expect(game.display.sync == old_sync and battle.ticks == ticks, "恢复垂直同步仍在暂停")
	await _snap("pause")
	_click(0)
	await _frames(3)
	kit.expect(battle.ticks > ticks and not hero.input.attack_held and not hero.input.attack, "鼠标继续后仍是同一局，不透传攻击")
	_key(KEY_ESCAPE)
	_key(KEY_UP)
	_key(KEY_F)
	kit.expect(game.phase == game.Phase.CONFIRM and game._menu.cursor == 0, "放弃须二次确认，默认继续")
	_key(KEY_ESCAPE)
	kit.expect(game.phase == game.Phase.PLAY and game.floor_scene == place, "取消放弃能回原局")
	_key(KEY_ESCAPE)
	_key(KEY_UP)
	_key(KEY_F)
	_key(KEY_DOWN)
	_key(KEY_F)
	await _frames(6)
	kit.expect(game._cover.cover > 0. and game._cover.cover < 1. and is_instance_valid(place), "归厅先平滑遮镜，后拆旧层")
	await _wait(func(): return game.phase == game.Phase.HALL, "放弃后回到灶间大厅")
	kit.expect(not is_instance_valid(place) and game.hall.room == 0 and game.hall.hero.has_method("drive"), "旧层释放，控制交还龙女")
	await _garden(false)
	_key(KEY_F)
	kit.expect(game.bento.draft == picked, "再开沿用上次实际出发的四格")
	_key(KEY_DOWN)
	_key(KEY_LEFT)
	picked.weapon = &"baguette"
	kit.expect(game.bento.draft == picked and game.bento.last.weapon == "corn", "改一格保留三格，未出发不覆盖记忆")
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	game.seed_override = 78
	_key(KEY_ENTER)
	await _wait(func(): return game.phase == game.Phase.PLAY, "第二局成功启程")
	kit.expect(game.bento.serial == 2 and game.floor_scene.session.battle.fighters.size() == 1 and game.bento.last == picked, "新局只有一名追画人，便当已更新")
	place = game.floor_scene
	kit.expect(place.stops.plot_themes[0] == &"mall" and not place.stops.by_lift(), "百货在前，早市雾渡回船厅")
	await _snap("kitchen_mall")
	await _battle_room(place)
	hero = place.session.battle.fighters[0]
	# Exercise the actual floor replacement, not a simulated boss victory.
	var old_world: Node = place.world
	var companion: Node = place.escort
	var weapon: Resource = hero.weapon.base
	var holding = place.session.battle.triggers.held(0, picked.item)
	var health: float = hero.hp
	place.change_floor(place.Blueprint.next_seed(place.floor_seed))
	_key(KEY_ESCAPE)
	await _wait(func(): return not place.crossing.busy and place.curtain.opened(), "换层期间不能打开暂停，准备完成才揭幕")
	await _frames(4)
	kit.expect(not is_instance_valid(old_world) and place.session.depth == 2 and game.bento.serial == 2, "换层释放旧世界，不创建新局")
	kit.expect(place.session.battle.fighters[0] == hero and hero.weapon.base == weapon and hero.hp == health, "人物武器和生命延续")
	kit.expect(place.escort == companion and companion.visible and companion.leader == hero and place.session.battle.triggers.held(0, picked.item) == holding, "伙伴和食材实例不重复")
	kit.expect(not place.world.secret_open and place.stops.accessible(place.world.plan.secret().b) and not place.stops.accessible(place.world.plan.secret().a), "新层重新执行第二地块开放规则")
	var last_stop = place.world.invitations[0]
	hero.relocate(last_stop.at, 0)
	place.camera.snap()
	place.actors[0].snap()
	await _frames(5)
	_key(KEY_F, true)
	await _wait(func(): return place.activity and place.curtain.opened(), "新层可以再次进入事件")
	_up(KEY_F)
	await _frames(5)
	hero.safe = 0
	kit.expect(hero.hurt(10000., Vector3.ZERO, 0., 0., {}) and not hero.alive(), "第二局模拟致命伤害")
	await _frames(12)
	kit.expect(game.phase == game.Phase.PLAY and place.session.wiped_ticks >= 0, "倒地反馈未被直接截断")
	await _wait(func(): return game.phase == game.Phase.HALL, "全员倒下归厅")
	kit.expect(not is_instance_valid(place) and game.bento.serial == 2 and game.bento.last == picked, "团灭后不在原层满血重启，保留便当")
	kit.expect(not root.disable_3d and root.get_camera_3d() != null, "事件内归厅恢复主视口和相机")
	await _snap("event_return_hall")
	game.queue_free()
	await _frames(3)
	kit.finish("启程与归厅")


func _event_pause(place: Node) -> void:
	var invite = place.world.invitations[0]
	var hero: Kit.Fighter = place.session.battle.fighters[0]
	hero.relocate(invite.at - Kit.PartyFrame.ahead(), 0)
	place.actors[0].snap()
	place.camera.snap()
	await _frames(6)
	_key(KEY_F, true)
	await _wait(func(): return place.activity and place.curtain.opened(), "大厅出发的玉米进入事件")
	_up(KEY_F)
	await _frames(4)
	_key(KEY_ESCAPE)
	var now: int = place.session.battle.ticks
	await _frames(8)
	kit.expect(game.phase == game.Phase.PAUSE and game._menu.buttons.size() == 5
			and place.session.battle.ticks == now, "事件暂停不推进，提供返回选项")
	_key(KEY_UP)
	_key(KEY_UP)
	_key(KEY_F)
	await _wait(func(): return not place.activity and place.curtain.opened(), "从小憩菜单返回地牢")
	await _frames(7)
	kit.expect(game.phase == game.Phase.PLAY and not invite.used and hero.weapon.base.id == &"corn"
			and hero.input.interact_held == false and not root.disable_3d, "继续原局，不透传确认，不更换武器")


func _battle_room(place: Node) -> void:
	var battle := place.session.battle as Kit.Battle
	var hero := battle.fighters[0]
	var set_ok := true
	var warm := true
	var displayed := true
	var arena: Kit.Session.BattleRoom
	var flagship: int = place.scenery.mall.dining_room
	kit.expect(flagship >= 0 and place.world.plan.rooms[flagship].plot == place.scenery.mall.plot,
			"按地块选择百货店面，不与卸货码头混用编号")
	for room in place.world.plan.rooms:
		if room.kind != place.Plan.Kind.FIGHT:
			continue
		var allowed := ["bun", "jiao", "soy", "stick", "milk"] if place.stops.plot_themes[room.plot] == &"morning" else ["chocolate", "tea", "lasagna", "ice"]
		var fit = place.world.sheet.fittings[room.index]
		var view = place.scenery.mall if room.plot == place.scenery.mall.plot else place.scenery.market
		for prop in fit.props:
			if prop is Fragile:
				var parts: Array = place.world.parts.get(prop, [])
				displayed = displayed and parts.size() == prop.count
				for piece in parts:
					var item = view._breaks._pieces.get(piece)
					displayed = displayed and item != null and item.model.mesh != null and item.edge.mesh == item.model.mesh
		for pack in [fit.encounter, fit.encounter.opening]:
			for wave in pack.waves:
				for foe in wave.foes:
					set_ok = set_ok and String(foe.id) in allowed
					warm = warm and place.warm.shown.has(foe)
		if not arena and room.plot == 0:
			arena = place.world.battle_rooms[room.index]
	kit.expect(set_ok and warm, "两个地块按主题配置，预热覆盖首战和常规编队")
	kit.expect(displayed, "每件可破坏物均绑定到所在主题的模型和高光")
	kit.expect(place.world.boss_room().waves.size() == 2, "首领保留两波队长占位")
	kit.expect(arena != null, "该种子第一地块含普通战斗房")
	if not arena:
		return
	# Only the test moves to the door. The real gate, timers and spawner start the fight.
	hero.relocate(arena._arrival(hero, []), 0)
	place.actors[0].snap()
	place.camera.snap()
	await _frames(82)
	var foes := battle.foes.filter(func(f): return not f.def.practice)
	kit.expect(place.session.current == arena and arena.locked() and foes.size() == arena.waves[0].size(), "通过房门裁决锁门，整波敌人实际生成")
	kit.expect(foes.all(func(f): return arena.contains(f.position) and arena.spot_is_clear(f.position, f.radius())), "出生点没有压住墙或摆件")
	await _frames(76)
	_key(KEY_J)
	await _frames(4)
	kit.expect(hero.run != null, "正常攻击输入交给战斗角色")
	await _snap("fight_" + String(place.stops.plot_themes[0]))


func _garden(cancel_first: bool) -> void:
	var hall: Node = game.hall
	_key(KEY_W, true)
	await _wait(func(): return hall.in_range(), "走近画卷")
	_up(KEY_W)
	await _frames(10)
	if cancel_first:
		_key(KEY_F)
		await _frames(15)
		_key(KEY_ESCAPE)
		await _wait(func(): return hall.mode == hall.Mode.WALK, "接近途中可取消")
	_key(KEY_F)
	await _wait(func(): return hall.mode == hall.Mode.WATCH, "触画后聚焦")
	_key(KEY_UP)
	await _wait(func(): return hall.mode == hall.Mode.WATCH and hall.preview == 3, "上折预览")
	kit.expect(hall.room == 0 and game.floor_scene == null, "预览不切房")
	if cancel_first:
		_key(KEY_ESCAPE)
		await _wait(func(): return hall.mode == hall.Mode.WALK, "预览撤回")
		_key(KEY_F)
		await _wait(func(): return hall.mode == hall.Mode.WATCH, "撤回后能再触画")
		_key(KEY_UP)
		await _wait(func(): return hall.mode == hall.Mode.WATCH and hall.preview == 3, "再次上折")
	_key(KEY_F)
	await _wait(func(): return hall.mode == hall.Mode.WALK and hall.room == 3, "退镜进入启程之庭")
	await _snap("garden")


func _wait(check: Callable, label: String) -> void:
	var deadline := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < deadline:
		if check.call():
			kit.expect(true, label)
			return
		if not touch_captured and not shots.is_empty() and game.phase == game.Phase.HALL and game.hall and game.hall.mode == game.hall.Mode.TOUCH and game.hall.hero.reach >= .94:
			touch_captured = true
			await _snap("touch")
		await process_frame
	if game.hall:
		print("hall=", game.hall.mode, " xyz=", game.hall.hero.position, " reach=", game.hall.hero.reach)
	kit.expect(false, label + " 超时")
	kit.finish("启程与归厅")
	await process_frame


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _click(row: int) -> void:
	var menu: Control = game._menu
	var at: Vector2 = menu.areas[row].get_center()
	var point: Vector2 = menu.size * .5 + (at - menu.box * .5) * menu._zoom()
	# Input.parse_input_event takes window pixels before canvas_items scaling.
	var pixel := root.get_final_transform() * point
	print("Click ", menu.title, " canvas=", point, " pixel=", pixel)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pixel
		event.global_position = pixel
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _key(code: Key, hold := false) -> void:
	_send(code, true)
	if not hold:
		_up(code)


func _up(code: Key) -> void:
	_send(code, false)


func _send(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _snap(label: String) -> void:
	if shots.is_empty():
		return
	await _frames(5)
	await RenderingServer.frame_post_draw
	kit.expect(root.get_texture().get_image().save_jpg(shots.path_join(label + ".jpg"), .96) == OK, label)
