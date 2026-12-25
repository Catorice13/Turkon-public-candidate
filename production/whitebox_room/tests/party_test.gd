extends SceneTree
## 共用镜头、出屏限制、进房裁决与带人进房。含随机压力测试，专找卡墙。
const Kit = preload("kit.gd")
const RoomGate = preload("res://rooms/room_gate.gd")
const BattleRoom = preload("res://rooms/battle_room.gd")
const PartyCamera = preload("res://players/party_camera.gd")
const Pilot = preload("../pilot.gd")
var kit: Kit


func _initialize() -> void:
	kit = Kit.new(self)
	await process_frame
	# 分段参数让几段可以同时跑：-- gate / leash / arrive / clear。不写就全跑。
	var only := OS.get_cmdline_user_args()
	if only.is_empty() or "gate" in only:
		_gate()
		_framing()
	if only.is_empty() or "leash" in only:
		await _leash()
	if only.is_empty() or "arrive" in only:
		await _arrivals()
	if only.is_empty() or "clear" in only:
		await _full_clear()
	kit.finish("队伍与房间")


## 给出每位玩家踏入各房间的步数，返回触发的房间与步数。
func _enter(plan: Array) -> Array:
	var gate := RoomGate.new()
	for t in 200:
		var where: Array[StringName] = []
		for item: Array in plan:
			var inside: bool = t >= item[1] and (item.size() < 3 or t < item[2])
			where.append(item[0] if inside else &"")
		var chosen := gate.step(where)
		if chosen != &"":
			return [chosen, t]
	return [&"", -1]


func _gate() -> void:
	print("进房裁决（步）")
	kit.expect(_enter([[&"A", 10]]) == [&"A", 40], "单人踏入 0.5 秒后触发")
	kit.expect(_enter([[&"A", 10], [&"B", 10]])[0] == &"A", "同时踏入两间，以 1P 的房间为准")
	kit.expect(_enter([[&"A", 20], [&"B", 10]])[0] == &"A", "2P 早 0.17 秒，仍算同时，以 1P 为准")
	kit.expect(_enter([[&"A", 30], [&"B", 10]]) == [&"B", 40], "2P 早 0.33 秒，1P 的房间还在延迟内，触发 2P 的房间")
	kit.expect(_enter([[&"A", 40], [&"B", 10]]) == [&"B", 40], "2P 早 0.5 秒，触发 2P 的房间")
	kit.expect(_enter([[&"A", 10], [&"B", 30]]) == [&"A", 40], "1P 先进，触发 1P 的房间")
	kit.expect(_enter([[&"A", 10, 25]])[0] == &"", "延迟内退出，不触发")
	kit.expect(_enter([[&"", 0], [&"B", 10], [&"C", 5], [&"C", 9]])[0] == &"C", "1P 不在房内时，先踏入的房间生效")


func _framing() -> void:
	print("取景")
	var limit := Kit.PartyFrame.limit()
	var seen := limit.x * limit.y
	kit.expect(seen <= 24.0 * 20.0 * 0.76, "战斗最大视野 %.1f × %.1f 米，占 24 × 20 房间面积的 %.0f%%" % [limit.x, limit.y, seen / 4.8])
	for pitch: float in [Kit.PartyFrame.PITCH_CALM, Kit.PartyFrame.PITCH_FIGHT]:
		var corners: Array[Vector3] = [Vector3(-12, 0, -10), Vector3(12, 0, -10), Vector3(12, 0, 10), Vector3(-12, 0, 10)]
		var room := Kit.PartyFrame.spread(corners)
		kit.expect(room.z > Kit.PartyFrame.SIZE_MAX * Kit.PartyFrame.ASPECT, "俯角 %.0f°：房间横向 %.1f 米，画面最宽 %.1f 米，装不下" % [rad_to_deg(pitch), room.z, limit.x])


func _camera(session: Kit.Session) -> PartyCamera:
	var camera := PartyCamera.new()
	session.add_child(camera)
	camera.members = session.battle.fighters
	return camera


## 身体中心距画面边缘的余量，负数表示越界。
func _inside(camera: PartyCamera) -> float:
	var worst := INF
	for fighter in camera.members:
		var local := camera.global_transform.affine_inverse() * (fighter.global_position + Vector3.UP * 0.84)
		worst = minf(worst, minf(camera.height * Kit.PartyFrame.ASPECT * 0.5 - absf(local.x), camera.height * 0.5 - absf(local.y)))
	return worst


func _leash() -> void:
	print("出屏限制（随机乱跑）")
	var worst := INF
	var widest := 0.0
	var rng := RandomNumberGenerator.new()
	for seed_value in 12:
		rng.seed = seed_value
		var s := kit.open([Kit.BAGUETTE, Kit.CORN, Kit.CORN, Kit.BAGUETTE].slice(0, 2 + seed_value % 3))
		var camera := _camera(s)
		var spots := [Vector3(0, 0, -13), Vector3(1.5, 0, -12), Vector3(-1, 0, -11), Vector3(0, 0, -15)]
		for f in s.battle.fighters:
			f.global_position = spots[f.slot]
		var heads: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
		for t in 700:
			await physics_frame
			camera.fighting = (t / 200) % 2 == 1
			var frames := []
			for i in s.battle.fighters.size():
				if t % 90 == i * 7:
					heads[i] = Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
					# 前半程故意让两人背对着跑，顶住上限。
					if t < 350 and i < 2:
						heads[i] = Kit.PartyFrame.right() * (1.0 if i == 0 else -1.0)
				var f := kit.frame(heads[i], heads[i])
				f.dodge = rng.randf() < 0.03
				f.attack = rng.randf() < 0.03
				frames.append(f)
			s.battle.step(frames)
			camera.advance(1.0 / 60.0)
			worst = minf(worst, _inside(camera))
			widest = maxf(widest, camera.height)
		kit.close(s)
	kit.expect(worst > -0.02, "8400 步内，身体中心越过画面边缘最多 %.3f 米" % maxf(-worst, 0.0))
	kit.expect(widest <= Kit.PartyFrame.SIZE_MAX + 0.001, "取景高度最大 %.2f，未超过上限 %.2f" % [widest, Kit.PartyFrame.SIZE_MAX])


func _arrivals() -> void:
	print("带人进房（随机 240 次）")
	var rng := RandomNumberGenerator.new()
	var stuck := 0
	var outside := 0
	var overlapped := 0
	var fired := 0
	var both := 0
	var s := kit.open([Kit.BAGUETTE, Kit.CORN, Kit.CORN, Kit.BAGUETTE])
	for round_index in 240:
		rng.seed = round_index
		s.restart()
		for f in s.battle.fighters:
			# 起点随机散在走廊、门线上和房内浅处。
			var door := Kit.Stage.NORTH_DOOR if rng.randf() < 0.5 else Kit.Stage.SOUTH_DOOR
			var at := door + Vector3(rng.randf_range(-1.25, 1.25), 0, rng.randf_range(-1.4, 1.4))
			if rng.randf() < 0.3:
				at = Vector3(rng.randf_range(-15, 15), 0, rng.randf_range(-2.5, 2.5))
			f.relocate(at, 0)
		var heads: Array[Vector3] = []
		for f in s.battle.fighters:
			heads.append(Vector3(rng.randf_range(-0.4, 0.4), 0, 1.0 if f.global_position.z > 0.0 else -1.0).normalized())
		for t in 90:
			await physics_frame
			var frames := []
			for i in 4:
				var f := kit.frame(heads[i])
				f.dodge = rng.randf() < 0.05
				frames.append(f)
			s.step(frames)
			if s.current != null:
				break
		if s.current == null:
			continue
		fired += 1
		both += int(s.rooms.all(func(r: BattleRoom) -> bool: return r.locked()))
		await physics_frame
		for f in s.battle.fighters:
			if not s.current.contains(f.global_position):
				outside += 1
			if not s.current.spot_is_clear(f.global_position, f.radius() - 0.08):
				overlapped += 1
		# 四个方向都走不动才算卡住；正对摊台走不动是正常的。
		var free := [false, false, false, false]
		for turn in 4:
			var before: Array[Vector3] = []
			for f in s.battle.fighters:
				before.append(f.global_position)
			var push: Vector3 = s.current.doors[0].inward.rotated(Vector3.UP, turn * PI * 0.5)
			for t in 24:
				await physics_frame
				s.battle.step(range(4).map(func(_i: int) -> Kit.InputFrame: return kit.frame(push)))
			for f in s.battle.fighters:
				free[f.slot] = free[f.slot] or f.global_position.distance_to(before[f.slot]) > 0.3
			if not free.has(false):
				break
		for f in s.battle.fighters:
			if not free[f.slot]:
				stuck += 1
				print("    第 %d 轮 %dP 卡在 %s" % [round_index, f.slot + 1, f.global_position.snappedf(0.01)])
	kit.expect(fired > 200, "触发 %d 次" % fired)
	kit.expect(both == 0, "从未同时锁上两间房")
	kit.expect(outside == 0, "留在房外 %d 人次" % outside)
	kit.expect(overlapped == 0, "压在墙或门里 %d 人次" % overlapped)
	kit.expect(stuck == 0, "四个方向都走不动 %d 人次" % stuck)
	kit.close(s)


func _full_clear() -> void:
	print("整间清场（自动操作）")
	for weapons: Array in [[Kit.BAGUETTE], [Kit.CORN], [Kit.BAGUETTE, Kit.CORN]]:
		var s := kit.open(weapons, 3)
		var cleared := {}
		var pilots := weapons.map(func(_w: Resource) -> Pilot: return Pilot.new())
		var downs := 0
		var t := 0
		while t < 60 * 150 and cleared.size() < 2:
			t += 1
			await physics_frame
			s.step(s.battle.fighters.map(func(f: Kit.Fighter) -> Kit.InputFrame: return pilots[f.slot].drive(s, f, t)))
			for e in s.battle.events:
				if e.kind == &"room_cleared":
					cleared[e.room.id] = t
				downs += int(e.kind == &"down")
		if cleared.size() < 2:
			print("    停在 ", s.battle.fighters.map(func(o): return o.global_position.snappedf(0.1)), " 当前房 ", s.current.id if s.current else &"无", " 已清 ", cleared, " 敌人 ", s.battle.foes.map(func(o): return [o.def.id, o.global_position.snappedf(0.1), o.hp]))
		var names := " + ".join(weapons.map(func(w: Resource) -> String: return w.label))
		kit.expect(cleared.size() == 2, "%s：两间房都能打完，用时 %.0f 秒，倒地 %d 次" % [names, t / 60.0, downs])
		kit.close(s)
