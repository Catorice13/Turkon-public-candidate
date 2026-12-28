extends SceneTree
## 一招分几段：段与段的切换、位移、墙和画面边缘、无敌、瞄准处、挑目标、出手账本、换角色、试招键。
const Kit = preload("kit.gd")
const Moves = preload("res://combat/content/moves/all.gd")
const Sauces = preload("res://combat/content/sauces/all.gd")
const ActorView = preload("../view/actor_view.gd")
const ActionDef = preload("res://combat/data/action_def.gd")
const SegmentDef = preload("res://combat/data/segment_def.gd")
const Performer = preload("res://players/look/performer.gd")
const NAMES := {ActorView.Look.MUYE: "木叶", ActorView.Look.WEAVER: "织丝者"}
var kit: Kit


func _initialize() -> void:
	kit = Kit.new(self)
	await process_frame
	# 分段参数让几段可以同时跑：-- rules / aim / looks / keys。不写就全跑。
	var only := OS.get_cmdline_user_args()
	if only.is_empty() or "rules" in only:
		await _segments()
		await _walls()
		await _edge()
		await _ledger()
	if only.is_empty() or "aim" in only:
		await _aim()
		await _chase()
	if only.is_empty() or "looks" in only:
		await _same_for_all()
		await _missing()
	if only.is_empty() or "keys" in only:
		await _keys()
	kit.finish("分段的招式")


## 放一招，逐步记下来。aims 是瞄准方向；each 每步规则走完后叫一次。
func _play(battle: Kit.Battle, move: ActionDef, aim: Vector3, each := Callable()) -> Dictionary:
	var fighter: Kit.Fighter = battle.fighters[0]
	fighter.ask(move, &"trial")
	var out := {"run": null, "opened": {}, "log": [], "hits": [], "steps": 0, "from": fighter.global_position}
	for t in 220:
		await physics_frame
		var frames := []
		for i in battle.fighters.size():
			frames.append(kit.frame(Vector3.ZERO, aim))
		battle.step(frames)
		if fighter.run != null:
			out.run = fighter.run
			out.steps += 1
		for e in battle.events:
			out.log.append("%d %s %s %s" % [t, e.kind, e.get("amount", ""), e.get("at", "")])
			if e.kind == &"segment":
				out.opened[e.index] = e.run.clock
			elif e.kind == &"hit":
				out.hits.append(e)
			elif e.kind == &"commit":
				out["commits"] = out.get("commits", 0) + 1
		if each.is_valid():
			each.call(t, fighter)
		if out.run != null and fighter.run == null:
			break
	out["moved"] = fighter.global_position - out.from
	return out


func _segments() -> void:
	print("分段、位移和无敌（空场，没有敌人）")
	var travelled := {Moves.POLE_VAULT: 2.6, Moves.RIFT_CUT: 0.0, Moves.SHADE_DASH: 8.8}
	for move: ActionDef in Moves.ALL:
		var battle := kit.field([Kit.BAGUETTE])
		var wrong := []
		var safe := []
		var each := func(_t: int, fighter: Kit.Fighter) -> void:
			if fighter.run == null:
				return
			var now := 0
			for i in move.segments.size():
				if fighter.run.clock >= move.segments[i].from_tick:
					now = i
			if fighter.run.gesture() != move.segments[now].gesture or fighter.run.segment_index() != now:
				wrong.append(fighter.run.clock)
			if fighter.slipping():
				safe.append(fighter.run.clock)
			elif fighter.hurt(1.0, Vector3.ZERO, 0.0, 0.0, {}):
				# 真的挨一下，再还原，好接着往下数。
				fighter.hp = fighter.def.max_hp
				fighter.safe = 0
		var seen := await _play(battle, move, Vector3.RIGHT, each)
		var due := {}
		for i in move.segments.size():
			due[i] = maxi(move.segments[i].from_tick, 1)
		kit.expect(seen.opened == due and wrong.is_empty(), "%s：%d 段依次在第 %s 步开始，每一步问到的动作都对" % [move.label, due.size(), str(due.values())])
		var side := absf(seen.moved.z) + absf(seen.moved.y)
		kit.expect(absf(seen.moved.x - travelled[move]) < 0.01 and side < 0.01, "%s：一共向前 %.3f 米（该是 %.1f），没有偏" % [move.label, seen.moved.x, travelled[move]])
		if move == Moves.SHADE_DASH:
			kit.expect(safe.size() == seen.steps and seen.steps > 60, "%s：%d 步全程无敌" % [move.label, seen.steps])
		else:
			kit.expect(safe.is_empty() and seen.steps > 40, "%s：%d 步里没有一步无敌，照常受伤" % [move.label, seen.steps])
		battle.queue_free()


func _walls() -> void:
	print("撞墙（北房，贴着远处的墙和摊台）")
	# 空场里放完一招再走 30 步能走多远，拿来比。
	var open := kit.field([Kit.BAGUETTE])
	await _play(open, Moves.SHADE_DASH, Vector3.RIGHT)
	var free := await _leave(open, Vector3.LEFT)
	open.queue_free()
	for case: Array in [[Moves.POLE_VAULT, Vector3(0, 0, -21.8), Vector3.FORWARD, "远墙"], [Moves.SHADE_DASH, Vector3(0, 0, -19.6), Vector3.FORWARD, "远墙"], [Moves.SHADE_DASH, Vector3(-9.6, 0, -13.5), Vector3.RIGHT, "摊台"], [Moves.SHADE_DASH, Vector3(10.4, 0, -21.4), Vector3(1, 0, -1).normalized(), "墙角"]]:
		var s := kit.open([Kit.BAGUETTE])
		var fighter: Kit.Fighter = s.battle.fighters[0]
		fighter.relocate(case[1], 0)
		var through := []
		var last := [fighter.global_position]
		var each := func(t: int, f: Kit.Fighter) -> void:
			if not s.battle.clear_line(last[0], f.global_position):
				through.append(t)
			last[0] = f.global_position
		var seen := await _play(s.battle, case[0], case[2], each)
		# 停下以后还能朝反方向走开，才算没有卡进去。
		var stop := fighter.global_position
		var left := await _leave(s.battle, -case[2])
		var inside := absf(stop.x) <= 12.0 - 0.2 and stop.z >= -23.4 + 0.2
		kit.expect(through.is_empty() and inside and left > free - 0.02, "%s冲向%s：走了 %.2f 米停在 (%.2f, %.2f)，没有穿过去，之后照常走得开" % [case[0].label, case[3], seen.moved.length(), stop.x, stop.z])
		kit.close(s)
	# 墙那边的敌人不挑、不打。
	var s := kit.open([Kit.BAGUETTE])
	s.battle.fighters[0].relocate(Vector3(6, 0, -4.4), 0)
	var foe := kit.target(s.battle, Vector3(6, 0, -2.0))
	var seen := await _play(s.battle, Moves.SHADE_DASH, Vector3.BACK)
	kit.expect(seen.hits.is_empty() and seen.run.met.is_empty() and s.battle.fighters[0].global_position.z < -3.4 and foe.alive(), "影分身冲刺不挑墙那边的敌人，也打不到")
	kit.close(s)


func _leave(battle: Kit.Battle, way: Vector3) -> float:
	var from: Vector3 = battle.fighters[0].global_position
	for t in 30:
		await physics_frame
		battle.step([kit.frame(way, way)])
	return (battle.fighters[0].global_position - from).dot(way)


func _edge() -> void:
	print("画面边缘（两人背对背冲）")
	var s := kit.open([Kit.BAGUETTE, Kit.BAGUETTE])
	var way := Kit.PartyFrame.right()
	var a: Kit.Fighter = s.battle.fighters[0]
	var b: Kit.Fighter = s.battle.fighters[1]
	a.global_position = Vector3(-1, 0, 0)
	b.global_position = Vector3(1, 0, 0)
	var most := Kit.PartyFrame.limit().x
	var worst := 0.0
	for round_index in 3:
		a.ask(Moves.SHADE_DASH, &"trial")
		b.ask(Moves.SHADE_DASH, &"trial")
		for t in 90:
			await physics_frame
			s.battle.step([kit.frame(Vector3.ZERO, -way), kit.frame(Vector3.ZERO, way)])
			worst = maxf(worst, absf((b.global_position - a.global_position).dot(way)))
	kit.expect(worst > most * 0.6 and worst <= most + 0.02, "各冲三回，最远拉开 %.2f 米，没有超过一屏的 %.2f 米" % [worst, most])
	kit.close(s)


func _ledger() -> void:
	print("出手账本")
	for move: ActionDef in Moves.ALL:
		var battle := kit.field([Kit.BAGUETTE])
		for i in 3:
			kit.target(battle, Vector3(2.2 + i * 0.6, 0, -0.7 + i * 0.7))
		var deeds := {}
		var each := func(_t: int, fighter: Kit.Fighter) -> void:
			if fighter.run != null:
				deeds[fighter.run.deed] = true
		var seen := await _play(battle, move, Vector3.RIGHT, each)
		var fighter: Kit.Fighter = battle.fighters[0]
		var ids := {}
		for e: Dictionary in seen.hits:
			ids[e.get("action", -1)] = true
		kit.expect(seen.get("commits", 0) == 1 and fighter.weapon.actions_committed == 1 and deeds.size() == 1 and seen.hits.size() >= 3 and seen.run.deed.landed,
			"%s：分 %d 段、命中 %d 次，只算一次出手，用同一本账" % [move.label, move.segments.size(), seen.hits.size()])
		battle.queue_free()


func _aim() -> void:
	print("瞄准处")
	var move: ActionDef = Moves.RIFT_CUT
	var battle := kit.field([Kit.BAGUETTE])
	var seen := await _play(battle, move, Vector3.RIGHT)
	kit.expect(seen.run.aimed.distance_to(Vector3(move.aim_empty, 0, 0)) < 0.01, "没有敌人：落在身前 %.1f 米" % seen.run.aimed.x)
	battle.queue_free()

	battle = kit.field([Kit.BAGUETTE])
	var foe := kit.target(battle, Vector3(6, 0, 1))
	var spots := {}
	var run_off := func(_t: int, fighter: Kit.Fighter) -> void:
		if fighter.run != null and fighter.run.committed:
			spots[fighter.run.aimed] = true
			foe.global_position = Vector3(6, 0, 6)
	seen = await _play(battle, move, Vector3.RIGHT, run_off)
	kit.expect(spots.keys() == [Vector3(6, 0, 1)] and seen.hits.is_empty(), "提交那一步锁定在敌人脚下；敌人跑开以后不跟，也打不到")
	battle.queue_free()

	battle = kit.field([Kit.BAGUETTE])
	foe = kit.target(battle, Vector3(6, 0, 1))
	seen = await _play(battle, move, Vector3.RIGHT)
	var hurts: Array = seen.hits.map(func(e: Dictionary) -> float: return e.amount)
	kit.expect(hurts == [6.0, 6.0, 6.0, 6.0, 18.0], "敌人不动：四道轻的加一道重的 %s，每道只打一次" % str(hurts))
	battle.queue_free()

	battle = kit.field([Kit.BAGUETTE])
	foe = kit.target(battle, Vector3(0.5, 0, 5))
	seen = await _play(battle, move, Vector3.RIGHT)
	kit.expect(seen.run.aimed.distance_to(Vector3(move.aim_empty, 0, 0)) < 0.01 and seen.hits.is_empty(), "敌人在瞄准方向 %d 度以外：不去找他" % move.aim_cone_deg)
	battle.queue_free()

	var s := kit.open([Kit.BAGUETTE])
	s.battle.fighters[0].relocate(Vector3(6, 0, -5.4), 0)
	foe = kit.target(s.battle, Vector3(6, 0, -2.2))
	seen = await _play(s.battle, move, Vector3.BACK)
	kit.expect(seen.run.aimed.z < -3.4 and seen.hits.is_empty(), "敌人隔着墙：不算，落在墙这边 z=%.2f，打不到墙那边" % seen.run.aimed.z)
	kit.close(s)


func _chase() -> void:
	print("影分身冲刺挑目标")
	var orders := []
	for again in 2:
		var battle := kit.field([Kit.BAGUETTE])
		var foes := [kit.target(battle, Vector3(1.6, 0, 0.5)), kit.target(battle, Vector3(3.2, 0, -0.4)), kit.target(battle, Vector3(2.8, 0, 1.2))]
		var order := []
		var each := func(_t: int, fighter: Kit.Fighter) -> void:
			if fighter.run == null:
				return
			for i in foes.size():
				if fighter.run.met.get(foes[i], 0) > order.count(i):
					order.append(i)
		var seen := await _play(battle, Moves.SHADE_DASH, Vector3.RIGHT, each)
		orders.append([order, seen.log, battle.fighters[0].global_position])
		if again == 0:
			var burst: Array = seen.hits.filter(func(e: Dictionary) -> bool: return e.amount == 16.0)
			var steps := {}
			for line: String in seen.log:
				if line.contains("hit 16"):
					steps[line.get_slice(" ", 0)] = true
			kit.expect(order.size() == 4 and order.slice(0, 3).all(func(i: int) -> bool: return order.slice(0, 3).count(i) == 1), "三个敌人：先各穿一次，第四段再回头，次序 %s" % str(order))
			kit.expect(burst.size() == 3 and steps.size() == 1, "最后所有斩痕同一步炸开，路上的三个敌人各挨一下重的")
		battle.queue_free()
	kit.expect(orders[0] == orders[1], "同样的局面放两遍：次序、命中、终点都一样")

	var battle := kit.field([Kit.BAGUETTE])
	kit.target(battle, Vector3(2, 0, 1.2))
	kit.target(battle, Vector3(2, 0, -1.2))
	var first := battle.pick(battle.fighters[0], Vector3.RIGHT, 3.4, 180.0)
	kit.expect(first == battle.foes[0], "两个敌人一样远一样偏：先挑先入场的")
	battle.queue_free()

	battle = kit.field([Kit.BAGUETTE])
	kit.target(battle, Vector3(1.6, 0, 0))
	var turns := []
	var each := func(_t: int, fighter: Kit.Fighter) -> void:
		if fighter.run != null and fighter.run.segment_index() in [1, 2, 3, 4] and (turns.is_empty() or turns[-1].distance_to(fighter.run.way) > 0.1):
			turns.append(fighter.run.way)
	var seen := await _play(battle, Moves.SHADE_DASH, Vector3.RIGHT, each)
	kit.expect(turns.size() == 4 and seen.run.met.values() == [4], "只有一个敌人：来回穿四次")
	battle.queue_free()


## 放三招加沙茶上挑，记下规则、武器轨迹和身体。
func _act(look: int, seed_value := 21) -> Dictionary:
	var battle := kit.field([Kit.BAGUETTE], 30.0, seed_value)
	battle.pantry.fit(battle.fighters[0], [Sauces.ALL[3]])
	for i in 3:
		kit.target(battle, Vector3(2.4 + i, 0, -0.8 + i * 0.8))
	var view: ActorView
	if look >= 0:
		view = ActorView.new()
		root.add_child(view)
		view.setup(battle.fighters[0], look as ActorView.Look)
	var out := {"log": [], "at": PackedVector3Array(), "blade": PackedVector3Array(), "plain": {}, "own": {}, "wild": 0}
	var each := func(_t: int, fighter: Kit.Fighter) -> void:
		out.at.append(fighter.global_position)
		if view == null:
			return
		view.present(1.0 / 60.0, Vector3.UP)
		out.blade.append(view.weapon.hub)
		out.blade.append(view.weapon.tip)
		if fighter.run != null:
			(out.plain if view.performer.plainly else out.own)[fighter.run.gesture()] = true
		for hand: Vector3 in view.performer.pose.wrist:
			if not hand.is_finite() or hand.distance_to(fighter.global_position) > 4.0:
				out.wild += 1
	var lift: ActionDef = battle.fighters[0].weapon.step_action(0, 0)
	for move: ActionDef in Moves.ALL + [lift]:
		var seen := await _play(battle, move, Vector3.RIGHT, each)
		out.log.append_array(seen.log)
	battle.queue_free()
	if view != null:
		view.queue_free()
	return out


func _same_for_all() -> void:
	print("换角色、换种子")
	var bare := await _act(-1)
	var muye := await _act(ActorView.Look.MUYE)
	var weaver := await _act(ActorView.Look.WEAVER)
	var again := await _act(ActorView.Look.MUYE)
	var hits: int = bare.log.filter(func(line: String) -> bool: return line.contains(" hit ")).size()
	kit.expect(hits > 15 and bare.log == muye.log and muye.log == weaver.log, "三招加上挑：%d 条战斗记录（命中 %d 次），不带画面、木叶、织丝者逐条相同" % [bare.log.size(), hits])
	kit.expect(bare.at == muye.at and muye.at == weaver.at, "%d 步的站位相同" % bare.at.size())
	kit.expect(muye.blade == weaver.blade and muye.blade.size() == bare.at.size() * 2, "武器轨迹逐步相同")
	kit.expect(again.log == muye.log and again.at == muye.at and again.blade == muye.blade, "同一个种子再打一遍，逐条相同")
	kit.expect(muye.wild == 0 and weaver.wild == 0, "两位角色的手都没有飞出去")
	_acted = {ActorView.Look.MUYE: muye, ActorView.Look.WEAVER: weaver}


var _acted := {}


func _missing() -> void:
	print("每个角色缺哪几种身体动作（用公共的普通版顶上）")
	for look: int in NAMES:
		var view := ActorView.new()
		root.add_child(view)
		var battle := kit.field([Kit.BAGUETTE])
		view.setup(battle.fighters[0], look as ActorView.Look)
		var able := view.performer.can()
		var lacks := Performer.ACTIONS.filter(func(what: String) -> bool: return what not in able)
		print("    %s缺：%s" % [NAMES[look], "、".join(lacks) if not lacks.is_empty() else "没有"])
		kit.expect(able.all(func(what: String) -> bool: return what in Performer.ACTIONS), "%s列出的 %d 种动作都是认得的" % [NAMES[look], able.size()])
		var plain: Dictionary = _acted[look].plain
		var own: Dictionary = _acted[look].own
		kit.expect(plain.keys().all(func(what: String) -> bool: return what in lacks) and own.keys().all(func(what: String) -> bool: return what in able),
			"%s实际演出：自己的 %s，普通版 %s，和清单一致" % [NAMES[look], "、".join(own.keys()), "、".join(plain.keys()) if not plain.is_empty() else "没有用到"])
		battle.queue_free()
		view.queue_free()
	# 表里能选的动作，演出那边都认得。
	var listed: PackedStringArray
	for property in ActionDef.new().get_property_list():
		if property.name == "gesture":
			listed = property.hint_string.split(",")
	var again: PackedStringArray
	for property in SegmentDef.new().get_property_list():
		if property.name == "gesture":
			again = property.hint_string.split(",")
	kit.expect(Array(listed) == Performer.ACTIONS and listed == again, "招式表、分段表和演出用的是同一份动作清单，共 %d 种" % listed.size())


func _press(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _keys() -> void:
	print("试招键")
	var room: Node3D = load("res://../production/whitebox_room/room.tscn").instantiate()
	root.add_child(room)
	for t in 20:
		await physics_frame
	var fighter: Kit.Fighter = room.session.battle.fighters[0]
	kit.expect("6" in room.MOVES_HELP and room.hud.help.contains(room.MOVES_HELP.strip_edges()), "屏幕提示写了 6、7、8")
	for i in 3:
		_press((KEY_6 + i) as Key)
		var shown: ActionDef = null
		for t in 130:
			await physics_frame
			if fighter.run != null:
				shown = fighter.run.def
		kit.expect(shown == Moves.ALL[i], "按 %d 放出%s" % [6 + i, Moves.ALL[i].label])
	_press(KEY_2)
	for t in 10:
		await physics_frame
	_press(KEY_6)
	var none := true
	for t in 40:
		await physics_frame
		none = none and fighter.run == null
	kit.expect(none and fighter.weapon.def == Kit.CORN, "拿着玉米时按 6 不出招，只提示换法棍")
	# 预热时每样新特效都要真的画出来一次，画完收干净。
	var kinds := {}
	room.effects.show_off(Vector3.ZERO)
	for mark: RefCounted in room.effects.moves._marks:
		kinds[mark.kind] = true
	room.actors[0].show_off()
	var shown_shades: int = room.actors[0].shades.count()
	room.effects.rest()
	room.actors[0].snap()
	kit.expect(kinds.size() == room.effects.moves.Kind.size() and shown_shades == 1, "预热画过 %d 种痕迹和一道墨影" % kinds.size())
	kit.expect(room.actors[0].shades.count() == 0, "预热完收干净")
	room.queue_free()
	for path: String in ["dungeon_floor/floor", "morning_room/room", "mall_room/room"]:
		var script := load("res://../production/%s.gd" % path) as Script
		if script == null:
			kit.expect(false, "找不到 %s" % path)
			continue
		kit.expect(script.get_base_script() != null, "%s 是继承来的，没有试招键" % path)
