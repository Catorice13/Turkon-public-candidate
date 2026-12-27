extends SceneTree

const Kit = preload("kit.gd")
const DUELS = Kit.Stage.DUELS
var kit := Kit.new(self)


func _initialize() -> void:
	await physics_frame
	for key in DUELS:
		var s := Kit.Session.new()
		root.add_child(s)
		Kit.Stage.new().build(s, key)
		kit.expect(s.rooms.size() == 2 and s.rooms.all(func(room): return room.waves == [[DUELS[key]]]), "单敌房 " + key)
		s.free()
	_lasagna()
	_track_pasta(false)
	_track_pasta(true)
	_tea()
	_snow()
	_spin()
	_ghosts()
	_market()
	await _wall()
	kit.finish("敌人专项")


func duel(key: String, distance: float) -> Kit.Battle:
	var b := kit.field([Kit.BAGUETTE])
	b.fighters[0].hp = 10000.0
	var foe := b.add_foe(DUELS[key], Vector3.FORWARD * distance)
	foe.state = foe.State.ROAM
	foe.rest = 0
	b.step([])
	return b


func _lasagna() -> void:
	var b := duel("lasagna", 5)
	var foe := b.foes[0]
	var throws := []
	var health := []
	var at := Vector3.ZERO
	for t in 2100:
		b.step([])
		for e in b.events:
			if e.kind == &"shed":
				throws.append(b.ticks)
				health.append(e.hp)
				if throws.size() == 5:
					at = foe.global_position
		if throws.size() == 10:
			break
	kit.expect(health == [180.0,160.0,140.0,120.0,100.0,80.0,60.0,40.0,20.0,20.0], "200 血每次扣一成，余一成停止：" + str(health))
	kit.expect(throws.size() == 10 and throws[9] - throws[4] == 900 and at == foe.global_position, "第五张后不再移动，每 180 步补一张：" + str(throws))
	kit.expect(foe.def.attacks[0].strikes[0].shot.big, "面饼可按大弹拍回")
	b.free()


func _track_pasta(seated: bool) -> void:
	var b := duel("lasagna", 4.)
	var foe = b.foes[0]
	if seated:
		foe.sheets = 0
		foe.recover()
		foe.refill_at = b.ticks + foe.REFILL
		for i in foe.REFILL - foe.def.attacks[0].first_open():
			b.step([])
	var start: Vector3 = foe.facing
	var locked := Vector3.ZERO
	var last_turn := 0
	for tick in range(1, 43):
		var before: Vector3 = foe.facing
		b.step([kit.frame(Vector3.RIGHT)])
		if not before.is_equal_approx(foe.facing):
			last_turn = tick
		if tick == 34:
			locked = foe.facing
	var label := "补射" if seated else "站射"
	print(label, " 最后转向步=", last_turn, " 转角=", rad_to_deg(start.angle_to(locked)))
	kit.expect(last_turn == 34 and start.angle_to(locked) > .15, label + " 横移时跟到第 34 步")
	var shot := b.shots[0]
	for i in 6:
		b.step([kit.frame(Vector3.LEFT)])
	kit.expect(shot.flight.normalized().is_equal_approx(locked), label + " 第 42 步按锁定朝向发射，离手不追踪")
	b.free()


func _tea() -> void:
	var b := duel("tea", 5)
	var fired := []
	var hits := 0
	for t in 235:
		b.step([])
		for e in b.events:
			if e.kind == &"fire":
				fired.append(t + 1)
			if e.kind == &"hit" and e.dealt:
				hits += 1
	kit.expect(fired == [44,80,116,152,188] and hits == 5, "珍珠 36 步间隔 %s，实扣 %d 次" % [fired,hits])
	b.free()
	b = duel("tea", 5)
	for t in 44:
		b.step([])
	b.foes[0].hurt(1, Vector3.RIGHT, 0, 10, {})
	kit.expect(b.foes[0].run == null and b.shots.size() == 1, "鞠躬中断只留离手的弹")
	b.free()


func _snow() -> void:
	var b := duel("ice", 6)
	var f := b.fighters[0]
	for t in 48:
		b.step([])
	var snow := b.shots.front() as Kit.Battle.Shot
	b.foes[0].hp = 0
	for t in 27:
		b.step([])
	kit.expect(snow.height() > 3.3 and f.hp == 10000, "雪球越过半程，不在空中扣血")
	for t in 29:
		b.step([])
	kit.expect(b.shots.is_empty() and f.hp == 9985 and b.patches.size() == 1, "本体倒下后雪球仍在落点爆开一次")
	b.stain(Vector3.ZERO, 1.75, 480, 1.3)
	kit.expect(b.patches.size() == 1 and is_equal_approx(b.floor_speed(Vector3.ZERO), 1.3), "轨道重叠只刷新，速度 +30%")
	f.push = Vector3.ZERO
	f.move_ticks = 100
	for t in 22:
		b.step([kit.frame(Vector3.RIGHT)])
	kit.expect(is_equal_approx(f.steer.length(), 1.3 * f.def.walk), "实测冰上行走速度")
	b.step([])
	kit.expect(f.steer.length() > 2.8, "松手仍有惯性")
	for t in 457:
		b.step([])
	kit.expect(b.patches.size() == 1, "8 秒内仍在")
	b.step([])
	kit.expect(b.patches.is_empty(), "8 秒后消失")
	b.free()


func _spin() -> void:
	var b := duel("ice", 1.6)
	var foe := b.foes[0]
	var f := b.fighters[0]
	for t in 60:
		b.step([])
	kit.expect(foe.radius() == foe.def.radius and foe.position.z < -2 and b.patches.is_empty(), "后退一步，第一秒没有扩大体积")
	var damage := []
	for t in 480:
		f.position = foe.position + Vector3.BACK * (2.0 if t in [1, 7] else 0.98)
		b.step([])
		if t == 0:
			foe.hurt(1, Vector3.RIGHT, 0.4, 100, {})
			kit.expect(foe.radius() > foe.def.radius and foe.hp < foe.def.max_hp and foe.run != null, "旋转中扩大、受伤、不打断")
		if t == 7:
			f.safe = 0
		for e in b.events:
			if e.kind == &"hit" and e.dealt:
				damage.append(t)
	kit.expect(damage.size() == 24 and damage[0] == 4 and damage[1] == 24, "蹭一帧不扣，重新接触 3 步才扣，离开不重置 20 步间隔，8 秒 24 次：" + str(damage))
	kit.expect(b.patches.any(func(p): return p.expires == b.ticks + 300), "连续受击后旋转拖尾仍持续 5 秒")
	b.step([])
	kit.expect(foe.radius() == foe.def.radius and not foe.armored(), "转晕恢复原半径并能打断")
	for t in 119:
		b.step([])
	kit.expect(foe.run == null, "转晕两秒后恢复")
	foe.hp = 0
	for t in 180:
		b.step([])
	kit.expect(not b.patches.is_empty(), "停转后最后一段冰轨保留至第 300 步")
	b.step([])
	kit.expect(b.patches.is_empty(), "停转后第 301 步轨道消失")
	b.stain(Vector3.ZERO, 1.75, 480, 1.3)
	b.reset()
	kit.expect(b.patches.is_empty(), "重开不留轨道")
	b.free()


func _ghosts() -> void:
	var b := kit.field([Kit.CORN, Kit.CORN], 6)
	var foe := b.add_foe(DUELS.chocolate, Vector3(3,0,-4))
	foe.hp = 0
	b.step([])
	kit.expect(b.foes.is_empty() and b.enemies_left() == 2 and b.shots.size() == 2 and b.shots[0].flight.x * b.shots[1].flight.x < 0, "两块不可选的幻影各选一人，仍阻止清场")
	var start := b.shots[0].at
	for t in 30:
		b.step([])
	kit.expect(b.shots[0].at == start, "半秒预警时不动")
	for t in 85:
		b.step([])
	kit.expect(b.enemies_left() == 0 and b.fighters.all(func(f): return f.hp == f.def.max_hp - 11), "冲锋各命中一次后清场")
	b.free()
	b = duel("chocolate", 1.5)
	for t in 40:
		b.step([])
	kit.expect(b.fighters[0].safe == 36, "普通招式仍有 0.6 秒保护")
	b.free()


func _market() -> void:
	var b := duel("milk", 4)
	var duration := 0
	for t in 159:
		b.step([])
		duration += b.beams.size()
	kit.expect(duration == 91 and b.fighters[0].hp < 9997, "鲜奶持续 91 步，能多次命中")
	b.free()
	b = duel("soy", 3)
	for t in 73:
		b.step([])
	kit.expect(b.patches.size() > 4 and b.floor_speed(Vector3.ZERO) == 1.0, "豆皮沿路打滑但不额外加速")
	b.free()
	b = duel("stick", 2.2)
	for t in 54:
		b.step([])
	kit.expect(b.foes[0].position.z > -1.5 and b.fighters[0].hp == 9986, "油条边追边蓄力，爆心跟脚走")
	b.free()


func _wall() -> void:
	var s := kit.open([Kit.BAGUETTE])
	await physics_frame
	var b := s.battle
	b.fighters[0].position = Vector3(-6, 0, -15)
	for key in ["milk", "tea"]:
		var foe := b.add_foe(DUELS[key], Vector3(-6,0,-12))
		foe.state = foe.State.ATTACK
		foe.run = Kit.Battle.AttackRun.new(foe.def.attacks[0], foe)
		foe.target = b.fighters[0]
		for t in 200:
			b.step([])
		kit.expect(b.fighters[0].hp == Kit.BODY.max_hp, key + " 被桌子挡住")
		b.clear_foes()
	var ice := b.add_foe(DUELS.ice, Vector3(-6,0,-11))
	ice.state = ice.State.ROAM
	ice.rest = 0
	b.fighters[0].position = Vector3(-6,0,-12.05)
	b.step([])
	var bounced := false
	for t in 118:
		await physics_frame
		b.step([])
		if ice.drift.z > 0.5:
			bounced = true
	kit.expect(bounced, "陀螺撞到桌子反弹")
	s.free()
