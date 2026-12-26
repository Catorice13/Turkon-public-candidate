extends SceneTree
## 换角色不改变任何命中结果；手柄加入与操作；战斗中途加入。
const Kit = preload("kit.gd")
const ActorView = preload("../view/actor_view.gd")
const DeviceInput = preload("res://players/device_input.gd")
const NumbersView = preload("../view/numbers_view.gd")
const Pilot = preload("../pilot.gd")
const WarmUp = preload("../warm_up.gd")
const ActionDef = preload("res://combat/data/action_def.gd")
const Sauces = preload("res://combat/content/sauces/all.gd")
const SauceView = preload("../view/sauce_view.gd")
const ShotDef = preload("res://combat/data/shot_def.gd")
const BeamDef = preload("res://combat/data/beam_def.gd")
const PAD := 3
var kit: Kit
## 打这场戏用的酱。
var _sauced := []


func _initialize() -> void:
	kit = Kit.new(self)
	await process_frame
	# 分段参数让两段可以同时跑：-- hits / room。不写就全跑。
	var only := OS.get_cmdline_user_args()
	if only.is_empty() or "hits" in only:
		await _same_hits()
	if only.is_empty() or "room" in only:
		await _pad()
		await _late_join()
		await _whole_room()
	kit.finish("换角色与加入")


## 同一套输入打同一场战斗，三遍：不带画面、木叶、织丝者。
func _same_hits() -> void:
	print("换角色")
	for case: Array in [[Kit.BAGUETTE, false], [Kit.CORN, false], [Kit.BAGUETTE, true], [Kit.CORN, true], [Kit.BAGUETTE, false, [0, 1, 3]], [Kit.CORN, false, [2, 0, 1]]]:
		var name: String = case[0].label + ("＋测试道具" if case[1] else "")
		_sauced = case[2].map(func(i: int) -> Resource: return Sauces.ALL[i]) if case.size() > 2 else []
		if not _sauced.is_empty():
			name += "＋" + "、".join(_sauced.map(func(sauce: Resource) -> String: return sauce.label))
		var plain := await _fight(case[0], -1, case[1])
		var muye := await _fight(case[0], ActorView.Look.MUYE, case[1])
		var weaver := await _fight(case[0], ActorView.Look.WEAVER, case[1])
		var hits: int = plain.log.filter(func(line: String) -> bool: return line.contains("hit")).size()
		kit.expect(hits > 12 and plain.log == muye.log and muye.log == weaver.log,
			"%s：900 步内 %d 条战斗记录（命中 %d 次）三遍逐条相同" % [name, plain.log.size(), hits])
		kit.expect(plain.at == muye.at and muye.at == weaver.at, "%s：每一步的站位相同" % name)
		kit.expect(muye.blade.size() == 900 and muye.blade == weaver.blade, "%s：武器轨迹逐步相同" % name)
		kit.expect(muye.hands != weaver.hands, "%s：两位角色的手部动作不同" % name)
		if case[1]:
			kit.expect(plain.fired == muye.fired and muye.fired == weaver.fired and plain.fired.filter(func(n: int) -> bool: return n > 0).size() >= 4 and plain.gold > 0,
				"%s：各道具触发次数 %s、金币 %d，三遍相同" % [name, plain.fired, plain.gold])


func _fight(weapon: Resource, look: int, items: bool) -> Dictionary:
	var s := kit.open([weapon], 21)
	if items:
		for rule: Resource in Kit.Items.ALL:
			s.battle.triggers.hold(0, rule)
	var fighter: Kit.Fighter = s.battle.fighters[0]
	s.battle.pantry.fit(fighter, _sauced)
	fighter.relocate(Vector3(-3, 0, -12), 0)
	for i in 3:
		s.battle.add_foe(Kit.BUN if i < 2 else Kit.JIAO, Vector3(-5 + i * 3, 0, -15))
	var view: ActorView
	if look >= 0:
		view = ActorView.new()
		root.add_child(view)
		view.setup(fighter, look as ActorView.Look)
	var out := {"log": [], "at": PackedVector3Array(), "blade": PackedVector3Array(), "hands": PackedVector3Array()}
	for t in 900:
		await physics_frame
		var near: Node3D = null
		for foe in s.battle.foes:
			if near == null or foe.global_position.distance_to(fighter.global_position) < near.global_position.distance_to(fighter.global_position):
				near = foe
		var aim := fighter.global_position.direction_to(near.global_position) if near != null else Vector3.FORWARD
		var f := kit.frame(aim * 0.6, aim)
		f.attack = t % 13 == 0
		f.attack_held = t % 200 < 50
		f.skill = t % 310 == 100
		f.dodge = t % 170 == 90
		s.battle.step([f])
		for e in s.battle.events:
			out.log.append("%d %s %s %s %s" % [t, e.kind, e.get("amount", ""), e.get("at", ""), e.get("by", "")])
		out.at.append(fighter.global_position)
		if view != null:
			view.present(1.0 / 60.0, Vector3.UP)
			out.blade.append(view.weapon.tip)
			out.hands.append(view.performer.pose.wrist[1])
		if s.battle.foes.is_empty():
			s.battle.add_foe(Kit.BUN, Vector3(-3, 0, -15))
	out.fired = s.battle.triggers.holdings(0).map(func(h: RefCounted) -> int: return h.fired)
	out.gold = fighter.gold
	if view != null:
		view.queue_free()
	kit.close(s)
	await process_frame
	return out


func _button(index: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = PAD
	e.button_index = index
	e.pressed = down
	Input.parse_input_event(e)


func _axis(index: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = PAD
	e.axis = index
	e.axis_value = value
	Input.parse_input_event(e)


func _settle() -> void:
	await process_frame
	await physics_frame


func _pad() -> void:
	print("手柄")
	var devices := DeviceInput.new()
	root.add_child(devices)
	var slots: Array[int] = []
	devices.joined.connect(func(slot: int) -> void: slots.append(slot))
	_button(JOY_BUTTON_A, true)
	_button(JOY_BUTTON_A, false)
	await _settle()
	kit.expect(slots.is_empty(), "没加入的手柄按 A 不起作用")
	_button(JOY_BUTTON_START, true)
	_button(JOY_BUTTON_START, false)
	await _settle()
	_button(JOY_BUTTON_START, true)
	_button(JOY_BUTTON_START, false)
	await _settle()
	kit.expect(slots == [1], "按 Start 加入为 2P，重复按不会多占位置 %s" % [slots])
	if slots.is_empty():
		return
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	_axis(JOY_AXIS_RIGHT_X, 0.9)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.9)
	_button(JOY_BUTTON_A, true)
	_button(JOY_BUTTON_A, false)
	_button(JOY_BUTTON_X, true)
	await _settle()
	var pad := devices.read(1, Vector3.ZERO)
	var keys := devices.read(0, Vector3.ZERO)
	kit.expect(pad.move.dot(Kit.PartyFrame.ahead()) > 0.99, "左摇杆向上，朝画面上方走")
	kit.expect(pad.aim.dot(Kit.PartyFrame.right()) > 0.99 and not pad.soft_aim, "右摇杆向右，朝画面右侧瞄准")
	kit.expect(pad.attack and pad.attack_held and pad.dodge and pad.interact_held, "RT 攻击并按住、A 闪避、X 救援都读到")
	kit.expect(keys.move == Vector3.ZERO and not keys.attack and not keys.dodge, "手柄操作不会串到键鼠玩家")
	var again := devices.read(1, Vector3.ZERO)
	kit.expect(not again.attack and again.attack_held and not again.dodge, "按一次只触发一次，按住仍算蓄力")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	_button(JOY_BUTTON_X, false)
	await _settle()
	var idle := devices.read(1, Vector3.ZERO)
	kit.expect(idle.move == Vector3.ZERO and not idle.attack_held and not idle.interact_held, "松手后归零")
	devices.queue_free()


func _late_join() -> void:
	print("战斗中途加入")
	var s := kit.open([Kit.BAGUETTE])
	s.battle.fighters[0].relocate(s.rooms[0].doors[0].at + s.rooms[0].doors[0].inward * 1.4, 60)
	for t in 60:
		await physics_frame
		s.step([kit.frame()])
	kit.expect(s.current == s.rooms[0], "1P 已触发战斗，房门关闭")
	for slot in range(1, 4):
		var fighter := Kit.Fighter.new()
		fighter.setup(slot, Kit.BODY, Kit.WeaponInstance.new(Kit.CORN))
		s.battle.add_fighter(fighter, s.join_spot())
		await physics_frame
	var fighters := s.battle.fighters
	kit.expect(fighters.all(func(f: Node3D) -> bool: return s.current.contains(f.global_position) and s.current.spot_is_clear(f.global_position, 0.28)), "后加入的三人都在房内，没有压墙")
	var gap := INF
	for i in 4:
		for j in i:
			gap = minf(gap, fighters[i].global_position.distance_to(fighters[j].global_position))
	kit.expect(gap > 0.55, "互不重叠，最近相距 %.2f 米" % gap)
	kit.close(s)


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _click(index: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = index
	e.pressed = down
	Input.parse_input_event(e)


func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)
	await _settle()
	await _settle()


## 试酱的按键、外观和预热清单。
func _sauces_in_room(room: Node3D) -> void:
	print("试酱")
	var battle: Kit.Battle = room.session.battle
	var one := battle.fighters[0]
	var two := battle.fighters[1]
	var worn := func(f: Kit.Fighter) -> Array: return f.weapon.sauces.map(func(sauce: Resource) -> String: return sauce.label if sauce != null else "")
	var dressed := func(slot: int) -> bool: return room.coats[slot]._pieces.all(func(piece: GeometryInstance3D) -> bool: return piece.material_overlay != null)
	kit.expect(not dressed.call(0), "没装酱时武器是原样")
	var ring := []
	for i in 5:
		await _tap(KEY_3)
		ring.append(worn.call(one)[0])
	kit.expect(ring == ["番茄酱", "麻酱", "可乐", "沙茶酱", ""], "按 3 把头那一槽换一圈 %s" % [ring])
	for code: Key in [KEY_3, KEY_4, KEY_5]:
		await _tap(code)
	kit.expect(worn.call(one) == ["番茄酱", "麻酱", "可乐"] and dressed.call(0), "3、4、5 依次装满三个槽，已经用掉的酱自动跳过，武器裹上酱")
	_key(KEY_SHIFT, true)
	await _shifted(KEY_4)
	var first: Array = worn.call(two)
	await _shifted(KEY_4)
	var second: Array = worn.call(two)
	await _tap(KEY_U)
	await _shifted(KEY_4)
	_key(KEY_SHIFT, false)
	kit.expect(first == ["", "沙茶酱", ""] and second == ["", "", ""] and worn.call(two) == ["", "番茄酱", ""] and dressed.call(1), "Shift+4 换 2P 的中段；全队唯一时只剩沙茶酱可选，按 U 放开以后可以和 1P 重复")
	one.weapon.combo_index = 0
	for t in 80:
		await physics_frame
	await _tap(KEY_1)
	kit.expect(one.weapon.base == Kit.BAGUETTE and worn.call(one) == ["番茄酱", "麻酱", "可乐"] and battle.triggers.holdings(0).size() == 2 and dressed.call(0), "换武器时酱跟着走，附带效果没有多出一份")
	await _tap(KEY_H)
	var row := battle.foes.filter(func(foe: Node3D) -> bool: return foe.def.id == &"practice")
	await _tap(KEY_H)
	kit.expect(row.size() == 4 and not battle.foes.any(func(foe: Node3D) -> bool: return foe.def.id == &"practice") and battle.enemies_left() == 0, "H 摆出四个练习靶，再按收走，不影响清场")
	await _tap(KEY_0)
	battle.pantry.fit(two, [])
	room.coats[1].dress()
	await _tap(KEY_U)
	kit.expect(worn.call(one) == ["", "", ""] and not dressed.call(0) and battle.triggers.holdings(0).is_empty() and battle.pantry.unique, "0 全部拆下，恢复原样")
	# 敌人先死，留下的子弹再打中玩家，画面不能报错。
	var ghost := battle.add_foe(Kit.JIAO, one.global_position + Vector3(3, 0, 0))
	for shot in battle.fan(ghost, Kit.JIAO.attacks[0].strikes[0].shot, 0.5, 1, 0.0, Vector3.LEFT):
		shot.source = &"ranged"
	ghost.hp = 0.0
	var health := one.hp
	for t in 60:
		await physics_frame
	kit.expect(one.hp < health and not is_instance_valid(ghost), "敌人死后留下的子弹照样打中人")
	one.hp = one.def.max_hp
	# 预热清单要包含酱会用到的每一种飞行物和光束。
	var warm := WarmUp.new(room)
	var jobs := warm.gather([room.WEAPONS]).map(func(job: Array) -> String: return job[0])
	var need := WarmUp.find(Sauces.ALL, ShotDef) + WarmUp.find(Sauces.ALL, BeamDef)
	kit.expect(need.size() == 11 and need.all(func(def: Resource) -> bool: return warm.shown.has(def)), "预热清单包含酱用到的全部 %d 种飞行物和光束（共 %d 件）" % [need.size(), jobs.size()])


func _shifted(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.shift_pressed = true
		e.pressed = down
		Input.parse_input_event(e)
	await _settle()
	await _settle()


## 测试道具、格挡开关、木桩和伤害数字。
func _items_in_room(room: Node3D) -> void:
	var battle: Kit.Battle = room.session.battle
	var hub := battle.triggers
	var owned := func(slot: int) -> int: return hub.holdings(slot).size()
	var steps := []
	for code: Key in [KEY_G, KEY_G, KEY_T, KEY_T, KEY_T]:
		await _tap(code)
		steps.append([owned.call(0), owned.call(1), hub.granted(0, "block")])
	kit.expect(steps == [[1, 1, true], [0, 0, false], [6, 0, true], [0, 0, false], [6, 0, true]], "G 开关全员格挡，T 给 1P 六件测试道具，再按收回")
	for t in 50:
		await physics_frame
	var dummies := battle.foes.filter(func(foe: Node3D) -> bool: return foe.def.practice)
	kit.expect(dummies.size() == 1 and battle.enemies_left() == 0, "走廊里有一个木桩，不算作要清的敌人")
	var fighter := battle.fighters[0]
	fighter.weapon = Kit.WeaponInstance.new(Kit.BAGUETTE)
	fighter.relocate(dummies[0].global_position + Vector3(-1.3, 0, 0), 0)
	fighter.input.aim = Vector3.RIGHT
	room.set_physics_process(false)
	room.pilots = [Sparring.new()] as Array[Pilot]
	var numbers: NumbersView = room.effects.numbers
	var wrong := 0
	var weapon_hits := 0
	var trigger_hits := 0
	var downs := 0
	var nodes := []
	var spot: Vector3 = dummies[0].global_position
	for t in 900:
		await physics_frame
		room.advance()
		if t in [300, 899]:
			nodes.append(room.effects.get_child_count() + numbers.get_child_count())
		for e in battle.events:
			downs += int(e.kind == &"foe_down")
			if e.kind != &"hit" or not e.dealt or e.target is Kit.Fighter:
				continue
			weapon_hits += int(e.by == &"")
			trigger_hits += int(e.by != &"")
			var color: Color = NumbersView.STYLES[NumbersView.Look.WEAPON if e.by == &"" else NumbersView.Look.TRIGGER][0]
			var fresh := numbers._labels.filter(func(l: Label3D) -> bool: return l.visible and l.modulate == color and numbers._age[numbers._labels.find(l)] < 0.02)
			wrong += int(fresh.is_empty())
	kit.expect(weapon_hits > 20 and trigger_hits > 20 and wrong == 0, "武器命中 %d 次、道具命中 %d 次，每次都在同一步出现对应颜色的数字" % [weapon_hits, trigger_hits])
	kit.expect(downs >= 2 and fighter.gold == 0 and dummies[0] != battle.foes[0] and battle.foes[0].global_position.is_equal_approx(spot), "木桩被打掉 %d 次后在原地重新立起，金币一直是 %d" % [downs, fighter.gold])
	kit.expect(nodes[1] - nodes[0] <= 12, "打了 15 秒，火花、数字和弹丸的节点数没有持续增加 %s" % [nodes])


class Sparring:
	extends "../pilot.gd"

	func drive(_s: Session, _f: Fighter, t: int) -> InputFrame:
		var frame := InputFrame.new()
		frame.aim = Vector3.RIGHT
		frame.attack = t % 9 == 0
		return frame


## 在完整的测试房里按真实按键走一遍。
func _whole_room() -> void:
	print("完整测试房")
	var room: Node3D = load("res://../production/whitebox_room/room.tscn").instantiate()
	root.add_child(room)
	await _settle()
	var fighter: Kit.Fighter = room.session.battle.fighters[0]
	var seen := {}
	var watch := func() -> void:
		for e in room.session.battle.events:
			seen[e.kind] = seen.get(e.kind, 0) + 1
	physics_frame.connect(watch)
	var start := fighter.global_position
	_key(KEY_D, true)
	for t in 30:
		await physics_frame
	_key(KEY_D, false)
	var moved := fighter.global_position - start
	kit.expect(moved.dot(Kit.PartyFrame.right()) > 0.8 and absf(moved.dot(Kit.PartyFrame.ahead())) < 0.05, "按 D 朝画面右侧走 %.2f 米" % moved.length())
	_click(MOUSE_BUTTON_LEFT, true)
	_click(MOUSE_BUTTON_LEFT, false)
	for t in 60:
		await physics_frame
	kit.expect(seen.get(&"commit", 0) == 1, "单击左键出一次攻击")
	_click(MOUSE_BUTTON_RIGHT, true)
	_click(MOUSE_BUTTON_RIGHT, false)
	for t in 90:
		await physics_frame
	kit.expect(seen.get(&"weapon_skill", 0) == 1, "右键放出技能")
	_key(KEY_SPACE, true)
	_key(KEY_SPACE, false)
	for t in 40:
		await physics_frame
	kit.expect(seen.get(&"dodge", 0) == 1, "空格闪避")
	_key(KEY_2, true)
	_key(KEY_2, false)
	_key(KEY_C, true)
	_key(KEY_C, false)
	_key(KEY_F2, true)
	_key(KEY_F2, false)
	await _settle()
	await _settle()
	kit.expect(fighter.weapon.def == Kit.CORN and room.actors[0].look == ActorView.Look.WEAVER, "按 2 换成玉米，按 C 换成织丝者")
	kit.expect(room.session.battle.fighters.size() == 2 and room.actors.size() == 2, "F2 加入方向键 2P")
	_key(KEY_LEFT, true)
	var second: Vector3 = room.session.battle.fighters[1].global_position
	var first := fighter.global_position
	for t in 20:
		await physics_frame
	_key(KEY_LEFT, false)
	kit.expect(second.distance_to(room.session.battle.fighters[1].global_position) > 0.4 and first.distance_to(fighter.global_position) < 0.01, "方向键只移动 2P")
	_key(KEY_R, true)
	_key(KEY_R, false)
	await _settle()
	await _settle()
	kit.expect(fighter.global_position.distance_to(room.session.start_points[0]) < 0.05, "R 回到起点")
	# 开场预热靠它找全弹丸。拿武器、敌人、道具实际会发射的逐一核对。
	var ready := WarmUp.find([room.WEAPONS, room.Items.ALL, room.session.rooms.map(func(r: Node3D) -> Array: return r.waves)], WarmUp.ShotDef)
	var used := {}
	for action: Resource in WarmUp.find([room.WEAPONS, room.session.rooms.map(func(r: Node3D) -> Array: return r.waves)], ActionDef):
		for strike in action.strikes:
			if strike.shot != null:
				used[strike.shot] = true
				if strike.shot.burst_shot != null:
					used[strike.shot.burst_shot] = true
	for rule: Resource in room.Items.ALL:
		if rule.shot != null:
			used[rule.shot] = true
	kit.expect(used.size() >= 4 and ready.size() == used.size() and used.keys().all(func(s: Resource) -> bool: return s in ready), "开场预热的清单包含全部 %d 种弹丸" % used.size())
	physics_frame.disconnect(watch)
	await _sauces_in_room(room)
	await _items_in_room(room)
	room.queue_free()
	await process_frame
