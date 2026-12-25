extends SceneTree
## 自动玩家从起点走到首领、打完、走进下一层。分段参数：-- seeds=1,2,3 crew=1 style=rush
## 血量加厚，这里只查路能不能走通：卡墙、卡门、掉出地图都算失败。
const Kit = preload("kit.gd")
const Pilot = preload("../pilot.gd")
const MINUTES := 14
var kit: Kit


func _initialize() -> void:
	kit = Kit.new(self)
	await process_frame
	var options := {"seeds": "1", "crew": "1", "style": "rush", "tough": "1"}
	for option in OS.get_cmdline_user_args():
		var pair := option.split("=")
		options[pair[0]] = pair[1]
	for word: String in options.seeds.split(","):
		await _run(int(word), int(options.crew), {"rush": Pilot.Style.RUSH, "tour": Pilot.Style.TOUR, "secret": Pilot.Style.SECRET}[options.style], options.tough == "1", options.style)
	kit.finish("走完一层（%s人，%s）" % [options.crew, options.style])


func _run(seed_value: int, crew: int, style: Pilot.Style, tough: bool, title: String) -> void:
	var s := kit.dungeon([Kit.BAGUETTE, Kit.CORN, Kit.CORN, Kit.BAGUETTE].slice(0, crew), seed_value)
	var pilots := kit.pilots(crew, style)
	var body: Resource = Kit.BODY.duplicate()
	if tough:
		body.max_hp = 100000.0
		for f in s.battle.fighters:
			f.def = body
			f.hp = body.max_hp
	var plan := s.world.plan
	var t := 0
	var lost := 0
	var downs := 0
	var wipes := 0
	var still := 0
	var stuck := 0
	var last := Vector3.INF
	var span := 0.0
	while t < 60 * 60 * MINUTES and not s.left and stuck == 0:
		t += 1
		await physics_frame
		s.step(s.battle.fighters.map(func(f: Kit.Fighter) -> Kit.InputFrame: return pilots[f.slot].drive(s, f, t)))
		for e in s.battle.events:
			downs += int(e.kind == &"down")
			wipes += int(e.kind == &"wiped")
		if not kit.grounded(s):
			lost += 1
		for f in s.battle.fighters:
			span = maxf(span, f.global_position.distance_to(s.battle.fighters[0].global_position))
		var lead := s.battle.fighters[0]
		# 没在打架却长时间原地不动，就是卡住了。
		still = still + 1 if s.current == null and lead.alive() and last.distance_to(lead.global_position) < 0.6 else 0
		if still == 0:
			last = lead.global_position
		stuck = int(still > 60 * 12)
	var ok := s.left and lost == 0
	kit.expect(ok, "种子 %d：首领第 %d 间，走过 %d/%d 间，用时 %.0f 秒，倒地 %d 次，两人最远 %.1f 米%s" % [
		seed_value, plan.boss_order(), s.seen_rooms.size(), plan.rooms.size(), t / 60.0, downs, span, "" if ok else "；离开地面 %d 步，停在 %s，房间 %d 走廊 %d 目标 %d，战斗中 %s，敌人 %s，暗门 %s" % [
			lost, s.battle.fighters.map(func(f: Node3D) -> Vector3: return f.global_position.snappedf(0.01)), s.room_of(s.battle.fighters[0]), s.link_of(s.battle.fighters[0]), pilots[0].target,
			s.fighting(), s.battle.foes.map(func(f: Node3D) -> Array: return [f.def.id, f.global_position.snappedf(0.1), f.hp]), s.world.secret_open]])
	if style == Pilot.Style.TOUR:
		kit.expect(s.seen_rooms.size() == plan.rooms.size() and s.world.spots.all(func(p: RefCounted) -> bool: return p.used), "种子 %d：全部房间走遍，每个互动点都用过" % seed_value)
	if style == Pilot.Style.SECRET:
		kit.expect(s.world.secret_open and s.seen_links.has(plan.secret().index) and pilots[0]._went_back, "种子 %d：砸开暗门，从第二地块走回第一地块" % seed_value)
	kit.close(s)
	await process_frame
	await process_frame
