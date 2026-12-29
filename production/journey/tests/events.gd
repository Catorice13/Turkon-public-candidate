extends SceneTree
## Host replay. Position the real party at each invitation; use the normal input and crossing.
const Kit = preload("../../whitebox_room/tests/kit.gd")
const Floor = preload("../floor.gd")
const Rooms = Floor.EventWorld
const Bento = preload("res://journey/departure.gd")
var kit := Kit.new(self)
var place: Floor
var hero: Kit.Fighter
var host: Kit.Battle
var shots := ""
var visited := {}


func _initialize() -> void:
	await process_frame
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("shots="):
			shots = arg.trim_prefix("shots=")
	var pack := Bento.new(Floor.WEAPONS, Floor.MALL_ITEMS, Floor.Sauces.ALL, "")
	pack.begin()
	place = Floor.new()
	place.configure(pack.submit(), pack.pools, 33)
	root.add_child(place)
	host = place.dungeon.battle
	hero = host.fighters[0]
	await _ready_for_input()
	var count := 0
	var scale_visited := false
	for s in [33, 78, 122, 3, 5, 7, 64, 82, 92, 111, 123]:
		if s != 33:
			place.change_floor(s)
			await _ready_for_input()
		var world := place.world as Rooms
		var mall := (place.scenery as Floor.Paired).mall
		var index := mall.dining_room
		if world.plan.rooms.any(func(r): return r.plot == mall.plot and r.kind == Floor.Plan.Kind.FIGHT):
			kit.expect(index >= 0 and world.plan.rooms[index].plot == mall.plot
					and world.plan.rooms[index].kind == Floor.Plan.Kind.FIGHT, "百货精修店面只选百货战斗房")
		if s in [33, 78]:
			kit.expect(mall._shop_lights.any(func(light): return light.lettering != null)
					and mall._displays.has(mall.Court.OVEN), "有足够墙面的百货房实际挂出千层面灯牌和炉火")
		kit.expect(world.invitations.size() == world.plan.rooms.filter(func(r): return r.kind == Floor.Plan.Kind.EVENT).size()
			and not world.spots.any(func(p): return p.kind == &"shrine"), "每个事件房只保留一份邀约")
		for stop in world.invitations:
			var theme := world.themes[world.plan.rooms[stop.index].plot]
			kit.expect(stop.id in Rooms.POOL[theme], "主题匹配 " + String(stop.id))
			if visited.has(stop.id):
				continue
			await _visit(stop)
			visited[stop.id] = true
			count += 1
		if world.scale_stop and not scale_visited:
			await _scale(world.scale_stop)
			scale_visited = true
		elif world.scale_stop:
			await _next_scale(world.scale_stop)
		if count == 5 and scale_visited:
			break
	kit.expect(count == 5, "五间常规事件均从随机层进入")
	kit.expect(scale_visited, "早市奖励房实际进场")
	place.queue_free()
	await _wait(4)
	kit.finish("整合事件")


func _scale(stop: Rooms.Invitation) -> void:
	var before := hero.gold
	var buses := AudioServer.bus_count
	var weapon := hero.weapon
	var slots := host.triggers.holdings(0).size()
	kit.expect(place.world.plan.rooms[stop.index].kind == Floor.Plan.Kind.REWARD and stop.layout_index == -1,
			"扁担秤不占事件位，路过不抽景")
	hero.relocate(stop.at - Kit.PartyFrame.ahead(), 0)
	place.camera.snap()
	place.actors[0].snap()
	await _wait(6)
	var origin := hero.position
	await _enter(stop)
	var scale := stop.rules as Rooms.Scale
	var view := place.activity.stage
	kit.expect(scale.layout.index == 0 and scale.layout.pads.size() == 2 and host.fighters.size() == 1,
			"首次开秤从第一景开始，墨影不占席")
	await _snap("scale_enter")
	hero.relocate(Rooms.Scale.point(scale.layout.pads[0]), 0)
	await _wait(130)
	kit.expect(scale.past.has(0) and not scale.solved(), "已留下墨影，仍未完成")
	await _back()
	kit.expect(not is_instance_valid(view) and scale.past.is_empty() and scale.weight == 0 and not stop.used,
			"未完成离房不残留墨影、承重或视口")
	await _enter(stop)
	kit.expect(stop.rules == scale and scale.layout.index == 0 and place._scale_order.size() == 5,
			"再进不重抽、不消耗下一景")
	hero.relocate(Rooms.Scale.point(scale.layout.pads[1]), 0)
	await _wait(62)
	kit.expect(not scale.solved() and scale.past.is_empty(), "不能借上次来访的记录解锁")
	hero.relocate(Rooms.Scale.point(scale.layout.pads[0]), 0)
	await _wait(73)
	await _snap("scale_ink")
	await _wait(60)
	kit.expect(scale.solved() and scale.age < Rooms.Scale.DELIVERY and stop.receipts.is_empty(),
			"解锁到落盒之间不发奖")
	var progress := scale.age
	await _back()
	await _wait(24)
	kit.expect(scale.age == progress, "离房暂停运送，不在地牢后台推进")
	await _enter(stop)
	await _wait(Rooms.Scale.DELIVERY)
	kit.expect(scale.solved() and scale.age >= Rooms.Scale.DELIVERY and stop.receipts.is_empty(),
			"落盒不发奖")
	await _back()
	await _enter(stop)
	kit.expect(scale.solved() and scale.age >= Rooms.Scale.DELIVERY and scale.claimant == -1,
			"待领重访不重新解锁")
	hero.relocate(Rooms.Scale.point(scale.layout.landing + Vector2(0, 1.13)), 0)
	await _wait(6)
	_key(KEY_F, true)
	await _wait(23)
	await _snap("scale_claim")
	await _wait(45)
	_key(KEY_F, false)
	kit.expect(scale.claimant == 0 and stop.receipts.size() == 1 and not stop.record({"kind": &"claimed"}),
			"重新交互只领取一次")
	await _back()
	kit.expect(stop.used and not stop.rules and not stop.near(hero) and hero.position.distance_to(origin) < .05,
			"领完原位返回，奖励位关闭")
	kit.expect(hero.gold == before and hero.weapon == weapon and slots == host.triggers.holdings(0).size()
			and AudioServer.bus_count == buses and place.escort.visible, "无旧箱金币、无重复授物、回收音频并恢复伙伴")


func _next_scale(stop: Rooms.Invitation) -> void:
	hero.relocate(stop.at, 0)
	place.camera.snap()
	place.actors[0].snap()
	await _wait(6)
	await _enter(stop)
	kit.expect(stop.layout_index != 0 and stop.receipts.is_empty() and place._scale_order.size() == 4,
			"跨层轮换布景，领奖记录按房隔离")
	await _back()


func _ready_for_input() -> void:
	var deadline := Time.get_ticks_msec() + 40000
	while place.crossing.busy or not place.curtain.opened():
		if Time.get_ticks_msec() >= deadline:
			kit.expect(false, "过场超时")
			kit.finish("整合事件")
			return
		await process_frame
	await _wait(5)


func _enter(stop: Rooms.Invitation) -> void:
	_key(KEY_F, true)
	await _wait(35)
	await _ready_for_input()
	_key(KEY_F, false)
	await _wait(3)
	kit.expect(place.activity != null and place.activity.stop == stop and host == place.dungeon.battle
			and host.fighters[0] == hero and hero.battle == host and host.activity == stop.rules, "同一战斗和人物进入 " + String(stop.id))
	kit.expect(not hero.input.interact_held and not place.hud.visible and host.get_viewport() == place.activity.stage,
			"按住 F 不穿透，地牢暂隐")


func _visit(stop: Rooms.Invitation) -> void:
	var before := hero.gold
	var weapon := hero.weapon
	var camera := place.camera
	var floor_marks := host.patches
	var actor := place.actors[0]
	var ledger := host.triggers
	var buses := AudioServer.bus_count
	hero.relocate(stop.at - Kit.PartyFrame.ahead() * 1.12, 0)
	actor.snap()
	camera.snap()
	await _wait(8)
	var start := hero.position
	await _snap("door_" + String(stop.id))
	await _enter(stop)
	var rules := stop.rules
	var viewport := place.activity.stage
	await _snap("event_" + String(stop.id))
	var ticks := host.ticks
	_key(KEY_R, true)
	_key(KEY_R, false)
	await _wait(12)
	kit.expect(host.ticks == ticks + 12 and rules == stop.rules, "单步推进，不吃样板重开键")
	if rules is Rooms.Shadow:
		hero.relocate(Rooms.Shadow.point(rules.socket()), 0)
		await _wait(88)
		kit.expect(rules.phase == Rooms.Shadow.PLAY, "踩盘开镜")
		await _snap("shadow_open")
	if rules is Rooms.Slots:
		_key(KEY_F, true)
		_key(KEY_F, false)
		await _wait(4)
		kit.expect(rules.m.used == 1 and not place.activity.can_leave(), "一次试抽，转动时禁止离开")
		await _wait(340)
		await _snap("slots_roll")
	if rules is Rooms.Tide:
		hero.relocate(Vector3.ZERO, 0)
		await _wait(40)
		kit.expect(rules.gathering > 0 and rules.phase == Rooms.Tide.WAIT, "未站够一秒半不启动")
		hero.relocate(Rooms.Tide.point(rules.entry(0)), 0)
		await _wait(3)
	await _back()
	kit.expect(not is_instance_valid(viewport) and host.get_parent() == place.session and host.activity == null
			and not root.disable_3d and place.hud.visible and place.escort.visible and AudioServer.bus_count == buses, "返回时回收视口、镜头控制和音频总线")
	kit.expect(place.actors[0] == actor and place.camera == camera and hero.weapon == weapon and host.triggers == ledger
			and hero.gold == before and hero.position.distance_to(start) < .05 and is_same(host.patches, floor_marks), "保留角色、构筑、冰面和原位置，不发旧签奖")
	await _enter(stop)
	kit.expect(stop.rules == rules, "回访同一份规则")
	if rules is Rooms.Tide:
		await _catch(stop, rules)
	if rules is Rooms.Slots:
		kit.expect(rules.m.used == 1 and hero.gold == before, "折返不增加试抽次数、不扣款")
	if rules is Rooms.Shadow:
		kit.expect(rules.phase == Rooms.Shadow.PLAY, "回访水镜进度保留")
		hero.relocate(Rooms.Shadow.point(rules.tile(rules.goals[0])), 0)
		await _wait(140)
		kit.expect(rules.phase == Rooms.Shadow.READY and stop.receipts.is_empty(), "宝箱出水未自动发奖")
		hero.relocate(Rooms.Shadow.point(rules.lands[0] + Vector2(1.18, 0)), 0)
		await _wait(4)
		_key(KEY_F, true)
		await _wait(22)
		_key(KEY_F, false)
		kit.expect(stop.receipts.size() == 1 and not stop.record({"kind": &"claimed", "box": 0}), "箱号只结算一次")
		await _snap("shadow_claim")
	await _back()
	if stop.id in [&"shadow", &"catch"]:
		kit.expect(stop.used and not stop.near(hero) and not stop.rules, "领完后不再重抽")


func _catch(stop: Rooms.Invitation, t: Rooms.Tide) -> void:
	hero.relocate(Vector3.ZERO, 0)
	await _wait(94)
	kit.expect(t.phase == Rooms.Tide.PLAY and not place.activity.can_leave(), "集合后进入八轮，不能中途刷新")
	var turn := -1
	for tick in 2600:
		if t.phase != Rooms.Tide.PLAY:
			break
		if t.hunt.open() and turn != t.hunt.turn:
			turn = t.hunt.turn
			# Position only. Use actual equipped primary swings and their commit times.
			hero.relocate(Rooms.Tide.point(t.hunt.pos), 0)
			place.actors[0].snap()
			_key(KEY_J, true)
			_key(KEY_J, false)
		if t.hunt.turn == 7 and t.hunt.elapsed() == 29:
			await _snap("catch_last")
		await process_frame
	kit.expect(t.phase == Rooms.Tide.REVEAL and t.hunt.score == 8 and stop.receipts.is_empty(),
			"八轮直击，结算不自动领奖")
	hero.relocate(Rooms.Tide.point(t.prize), 0)
	_key(KEY_F, true)
	await _wait(65)
	kit.expect(stop.receipts.is_empty(), "长按不提前领取")
	_key(KEY_F, false)
	await _wait(3)
	_key(KEY_F, true)
	await _wait(72)
	_key(KEY_F, false)
	kit.expect(stop.receipts.size() == 1 and stop.receipts[0].tier == 3, "重新交互才记一份三档占位奖")
	await _snap("catch_claim")


func _back() -> void:
	kit.expect(place.activity.can_leave(), "允许返回地牢")
	place.leave_event()
	await _ready_for_input()


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _snap(id: String) -> void:
	if shots.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	kit.expect(image.save_jpg(shots.path_join(id + ".jpg"), .96) == OK, id)
