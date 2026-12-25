extends SceneTree
## 战斗规则：连招、蓄力、提交与取消、反制弹幕、救援、双人独立。
const Kit = preload("kit.gd")
var kit: Kit


func _initialize() -> void:
	kit = Kit.new(self)
	await process_frame
	await _combo()
	await _tap_and_hold()
	await _cancel()
	_quick_dodge()
	await _counter()
	await _corn()
	await _skills()
	await _rescue()
	await _independent()
	kit.finish("战斗规则")


func _run(session: Kit.Session, ticks: int, feed: Callable) -> Array[Dictionary]:
	var log: Array[Dictionary] = []
	for t in ticks:
		await physics_frame
		session.battle.step(feed.call(t))
		for e in session.battle.events:
			e["t"] = t
			log.append(e)
	return log


func _of(log: Array[Dictionary], kind: StringName) -> Array[Dictionary]:
	return log.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func _dummy(session: Kit.Session, at: Vector3, def: Resource = Kit.BUN) -> Node3D:
	var foe: Node3D = session.battle.add_foe(def, at)
	foe.state = 1
	foe.rest = 100000
	foe.hp = 100000.0
	foe.poise = 100000.0
	return foe


func _combo() -> void:
	print("连招")
	var s := kit.open([Kit.BAGUETTE])
	_dummy(s, s.start_points[0] + Vector3(1.4, 0, 0))
	var log := await _run(s, 150, func(t: int) -> Array:
		var f := kit.frame(Vector3.ZERO, Vector3.RIGHT)
		f.attack = t in [2, 14, 32, 60]
		return [f])
	var names := _of(log, &"commit").map(func(e: Dictionary) -> StringName: return e.run.def.id)
	kit.expect(names == [&"baguette_sweep", &"baguette_backsweep", &"baguette_double_thrust", &"baguette_heavy"], "四段依次为轻扫、反扫、连刺、重扫 %s" % [names])
	kit.expect(s.battle.fighters[0].weapon.actions_committed == 4, "四次攻击计数，双刺只算一次")
	kit.expect(_of(log, &"hit").size() == 5, "共命中 5 次（双刺两次）")
	kit.expect(s.battle.fighters[0].weapon.combo_index == 0, "停手后连招归零")
	kit.close(s)
	s = kit.open([Kit.BAGUETTE])
	s.battle.fighters[0].facing = Vector3.LEFT
	s.battle.fighters[0].aim = Vector3.LEFT
	var foe := _dummy(s, s.start_points[0] + Vector3(1.6, 0, 0))
	await _run(s, 30, func(t: int) -> Array:
		var f := kit.frame(Vector3.ZERO, Vector3.RIGHT)
		f.attack = t == 0
		return [f])
	kit.expect(foe.hp < 100000.0 and s.battle.fighters[0].facing.dot(Vector3.RIGHT) > 0.999, "向正后方出手也完全对准")
	kit.close(s)


func _tap_and_hold() -> void:
	print("轻点与蓄力")
	for weapon: Resource in [Kit.BAGUETTE, Kit.CORN]:
		var s := kit.open([weapon])
		var log := await _run(s, 140, func(t: int) -> Array:
			var f := kit.frame(Vector3.ZERO, Vector3.RIGHT)
			f.attack = t in [2, 50]
			f.attack_held = t in [2, 3, 4, 5] or (t >= 50 and t < 105)
			return [f])
		var runs := _of(log, &"commit").map(func(e: Dictionary) -> Array: return [e.run.kind, snappedf(e.run.power, 0.01)])
		kit.expect(runs == [[&"combo", 1.0], [&"charge", 1.8]], "%s：4 步轻点出轻击，长按出满蓄力 %s" % [weapon.label, runs])
		kit.close(s)


func _cancel() -> void:
	print("取消")
	var s := kit.open([Kit.BAGUETTE])
	var log := await _run(s, 60, func(t: int) -> Array:
		var f := kit.frame(Vector3.ZERO, Vector3.RIGHT)
		f.attack = t == 2
		f.dodge = t == 5
		return [f])
	kit.expect(_of(log, &"commit").is_empty() and _of(log, &"dodge").size() == 1, "提交前闪避：不计攻击")
	kit.expect(s.battle.fighters[0].weapon.combo_index == 0, "提交前闪避：连招不推进")
	var dashed := s.battle.fighters[0].global_position.distance_to(s.start_points[0])
	kit.expect(absf(dashed - 2.75) < 0.12, "闪避位移 %.2f 米" % dashed)
	kit.close(s)
	s = kit.open([Kit.BAGUETTE])
	log = await _run(s, 60, func(t: int) -> Array:
		var f := kit.frame(Vector3.ZERO, Vector3.RIGHT)
		f.attack = t == 2
		f.dodge = t == 10
		return [f])
	var dodge := _of(log, &"dodge")
	kit.expect(_of(log, &"commit").size() == 1 and dodge.size() == 1, "提交后提前按闪避：攻击仍计数，闪避不丢")
	kit.expect(dodge[0].t - 1 >= 12, "闪避在取消窗口打开后执行（第 %d 步）" % (dodge[0].t - 1))
	kit.close(s)


## 按下闪避到真正冲出去隔几步。0 = 同一步，-1 = 没冲出去。stage 为 -1 时不出手。
func _dodge_wait(weapon: Resource, stage: int, press: int, hit: bool) -> int:
	var battle := kit.field([weapon])
	var me: Kit.Fighter = battle.fighters[0]
	if hit:
		kit.target(battle, me.global_position + Vector3.FORWARD * 1.2)
	me.weapon.combo_index = maxi(stage, 0)
	var out := -1
	for t in press + 40:
		var f := kit.frame(Vector3.RIGHT if t >= press else Vector3.ZERO, Vector3.FORWARD)
		f.attack = stage >= 0 and t == 0
		f.dodge = t == press
		var from := me.global_position.x
		battle.step([f])
		if t >= press and me.global_position.x - from > 0.12:
			out = t - press
			break
	root.remove_child(battle)
	battle.free()
	return out


func _quick_dodge() -> void:
	print("闪避不慢半拍、不吞键")
	kit.expect(_dodge_wait(Kit.BAGUETTE, -1, 5, false) == 0, "站着按闪避，当步就冲出去")
	for weapon: Resource in [Kit.BAGUETTE, Kit.CORN]:
		var lost := 0
		var late := 0
		var tried := 0
		for stage: int in weapon.recipe.combo.size():
			var action: Resource = weapon.recipe.combo[stage]
			for hit: bool in [false, true]:
				for press in range(1, action.total_ticks):
					var wait := _dodge_wait(weapon, stage, press, hit)
					tried += 1
					lost += int(wait < 0)
					# 顿帧最多再冻 8 步，取消窗口之后按的必须当步生效。
					late += int(press >= action.cancel_tick + 8 and wait > 0)
		kit.expect(lost == 0 and late == 0, "%s：连招里任何一步按闪避都不丢，收招时当步冲出（试 %d 次，丢 %d，慢 %d）" % [weapon.label, tried, lost, late])


func _counter() -> void:
	print("近战反制弹幕（需要格挡道具）")
	var small: Resource = Kit.JIAO.attacks[0].strikes[0].shot
	var big: Resource = Kit.JIAO.attacks[1].strikes[0].shot
	var s: Kit.Session
	var log: Array[Dictionary]
	var at := Vector3.ZERO
	for lid: bool in [false, true]:
		s = kit.open([Kit.BAGUETTE])
		at = s.start_points[0]
		if lid:
			s.battle.triggers.hold(0, Kit.Rule.make({"id": &"lid", "grants": "block"}))
		s.battle._launch(small, &"foes", at + Vector3(2.4, 0, 0), Vector3.LEFT)
		log = await _run(s, 40, func(t: int) -> Array:
			var f := kit.frame(Vector3.ZERO, Vector3.RIGHT)
			f.attack = t == 2
			return [f])
		if lid:
			kit.expect(_of(log, &"cut").size() == 1 and s.battle.fighters[0].hp == 100.0, "有格挡道具：轻击切碎小弹，未受伤")
		else:
			kit.expect(_of(log, &"cut").is_empty() and s.battle.fighters[0].hp < 100.0, "没有格挡道具：轻击碰不到小弹，会受伤")
		kit.close(s)
	s = kit.open([Kit.BAGUETTE])
	s.battle.fighters[0].weapon.combo_index = 3
	s.battle._launch(big, &"foes", at + Vector3(2.9, 0, 0), Vector3.LEFT)
	log = await _run(s, 90, func(t: int) -> Array:
		var f := kit.frame(Vector3.ZERO, Vector3.RIGHT)
		f.attack = t == 2
		return [f])
	kit.expect(_of(log, &"reflect").is_empty() and s.battle.fighters[0].hp < 100.0, "没有格挡道具：重扫也拍不回大弹")
	kit.close(s)
	for heavy: bool in [false, true]:
		s = kit.open([Kit.BAGUETTE])
		s.battle.triggers.hold(0, Kit.Rule.make({"id": &"lid", "grants": "block"}))
		var foe := _dummy(s, at + Vector3(5.0, 0, 0), Kit.JIAO)
		var fighter: Kit.Fighter = s.battle.fighters[0]
		if heavy:
			fighter.weapon.combo_index = 3
		s.battle._launch(big, &"foes", at + Vector3(2.9, 0, 0), Vector3.LEFT)
		log = await _run(s, 90, func(t: int) -> Array:
			var f := kit.frame(Vector3.ZERO, Vector3.RIGHT)
			f.attack = t == 2
			return [f])
		if heavy:
			kit.expect(_of(log, &"reflect").size() == 1 and fighter.hp == 100.0, "有格挡道具：重扫把大弹拍回")
			kit.expect(foe.hp < 100000.0, "拍回的大弹打中敌人，伤害 %.0f" % (100000.0 - foe.hp))
		else:
			kit.expect(_of(log, &"reflect").is_empty() and fighter.hp < 100.0, "轻击拍不动大弹，会受伤")
		kit.close(s)


func _corn() -> void:
	print("玉米")
	var s := kit.open([Kit.CORN])
	var foe := _dummy(s, s.start_points[0] + Vector3(6.0, 0, 0))
	var log := await _run(s, 160, func(t: int) -> Array:
		var f := kit.frame(Vector3.ZERO, Vector3.RIGHT)
		f.attack = t in [2, 18, 36, 80]
		f.attack_held = t >= 80 and t < 130
		return [f])
	var shots := _of(log, &"fire").size()
	kit.expect(shots == 8, "两次三连、一次扇射、一发爆米花，共 8 次出弹 (%d)" % shots)
	var hits := _of(log, &"hit")
	kit.expect(hits.all(func(e: Dictionary) -> bool: return e.source == &"ranged"), "命中来源均标为远程")
	kit.expect(hits.any(func(e: Dictionary) -> bool: return e.amount > 13.0), "满蓄力直击 %.1f" % hits.map(func(e): return e.amount).max())
	kit.expect(foe.hp < 100000.0 - 40.0, "6 米外累计伤害 %.0f" % (100000.0 - foe.hp))
	kit.close(s)


func _skills() -> void:
	print("配方技能")
	for weapon: Resource in [Kit.BAGUETTE, Kit.CORN]:
		var s := kit.open([weapon])
		var log := await _run(s, 400, func(t: int) -> Array:
			var f := kit.frame(Vector3.ZERO, Vector3.RIGHT)
			f.skill = t in [2, 100, 330]
			return [f])
		kit.expect(_of(log, &"weapon_skill").size() == 2, "%s：冷却 5 秒内的第二次不触发" % weapon.label)
		kit.close(s)


func _rescue() -> void:
	print("倒地与救援")
	for case: String in ["完成", "移动打断", "攻击打断", "受伤打断"]:
		var s := kit.open([Kit.BAGUETTE, Kit.CORN])
		var a: Kit.Fighter = s.battle.fighters[0]
		var b: Kit.Fighter = s.battle.fighters[1]
		b.global_position = a.global_position + Vector3(1.0, 0, 0)
		b.hurt(999.0, Vector3.RIGHT, 0.0, 0.0, {})
		var revived_at := [-1]
		for t in 420:
			await physics_frame
			var f := kit.frame()
			f.interact_held = t >= 5
			if t == 150:
				if case == "移动打断":
					f.move = Vector3.LEFT * 0.4
				elif case == "攻击打断":
					f.attack = true
				elif case == "受伤打断":
					a.hurt(5.0, Vector3.LEFT, 0.0, 0.0, {})
			s.battle.step([f, null])
			if b.alive() and revived_at[0] < 0:
				revived_at[0] = t
		if case == "完成":
			kit.expect(revived_at[0] == 304 and is_equal_approx(b.hp, 40.0), "按住 5 秒救起，血量 40%%（第 %d 步）" % revived_at[0])
		else:
			kit.expect(revived_at[0] < 0, "%s：救援取消，须松开重按" % case)
		kit.close(s)
	var solo := kit.open([Kit.BAGUETTE])
	solo.battle.fighters[0].hurt(999.0, Vector3.RIGHT, 0.0, 0.0, {})
	await physics_frame
	solo.step([null])
	kit.expect(solo.wiped_ticks == 0, "全员倒下判定失败")
	for t in 160:
		await physics_frame
		solo.step([null])
	kit.expect(solo.battle.fighters[0].hp == 100.0 and solo.wiped_ticks < 0, "失败后重置回起点")
	kit.close(solo)


func _independent() -> void:
	print("双人独立")
	var feed_a := func(t: int) -> Kit.InputFrame:
		var f := kit.frame(Vector3.RIGHT if t < 60 else Vector3.ZERO, Vector3.RIGHT)
		f.attack = t in [30, 52, 90]
		f.dodge = t == 130
		return f
	var traces: Array[Array] = [[], []]
	for pass_index in 2:
		var s := kit.open([Kit.BAGUETTE] if pass_index == 0 else [Kit.BAGUETTE, Kit.CORN])
		for t in 180:
			await physics_frame
			var frames := [feed_a.call(t)]
			if pass_index == 1:
				var g := kit.frame(Vector3.BACK * float(t % 40 < 20), Vector3.LEFT)
				g.attack = t % 17 == 0
				frames.append(g)
			s.battle.step(frames)
			var a: Kit.Fighter = s.battle.fighters[0]
			traces[pass_index].append([a.global_position.snappedf(1e-5), a.state, a.weapon.combo_index])
		kit.close(s)
	var differ := 0
	for i in 180:
		differ += int(str(traces[0][i]) != str(traces[1][i]))
	kit.expect(differ == 0, "2P 在场不影响 1P 的操作结果（180 步中 %d 步不同）" % differ)
