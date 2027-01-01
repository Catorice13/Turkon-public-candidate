extends SceneTree
## 甜咸豆花：血条各管各的、对泼穿过对方不伤自己人、每拨留一道空、对泼完轮流泼、死一只另一只愣一秒。只推进规则。

const Kit = preload("kit.gd")
const Duel = preload("duel.gd")
const Battle = Kit.Battle
const Foe = preload("res://combat/foe.gd")
const DOUHUA = preload("res://combat/content/douhua.tres")
const Pair = preload("res://combat/foes/douhua_pair.gd")
const S := Foe.State

var kit := Kit.new(self)


func _initialize() -> void:
	await physics_frame
	_two_bars()
	_quarrel()
	_gap()
	_turns()
	_left_alone()
	_left_later()
	_all_around()
	await _whole_room()
	kit.finish("甜咸豆花专项")


func open(at := Vector3(0, 0, 4)) -> Battle:
	var b := kit.field([Kit.BAGUETTE])
	b.add_foe(DOUHUA, at)
	for foe: Foe in b.foes:
		foe.state = S.ROAM
		foe.rest = 0
	return b


func noted(b: Battle, kind: StringName) -> Array:
	return b.events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func kill(b: Battle, foe: Foe) -> void:
	b.deal(foe, foe.global_position + Vector3.RIGHT, 9999.0, 0.0, 0.0, {"action": 1, "strike": 0, "weapon": b.fighters[0].weapon.id, "source": &"melee", "owner": b.fighters[0], "deed": null})


## 走到对泼起手。返回用了几步，走不到就是 -1。
func until_quarrel(b: Battle) -> int:
	for i in 600:
		b.step([])
		if b.foes[0].run != null and b.foes[0].run.def.id == &"quarrel":
			return i
	return -1


func _two_bars() -> void:
	print("一次两只，血条各管各的")
	var b := open()
	kit.expect(b.foes.size() == 2 and b.foes[0].def.id != b.foes[1].def.id, "一次出甜咸两只")
	var salty: Foe = b.foes[1]
	var was := salty.hp
	b.deal(b.foes[0], Vector3.ZERO, 10.0, 0.0, 0.0, {"action": 1, "strike": 0, "weapon": b.fighters[0].weapon.id, "source": &"melee", "owner": b.fighters[0], "deed": null})
	kit.expect(salty.hp == was and b.foes[0].hp == b.foes[0].def.max_hp - 10.0, "打一只不掉另一只的血")
	b.free()


func _quarrel() -> void:
	print("对泼")
	var b := open()
	var fighter: Node3D = b.fighters[0]
	kit.expect(until_quarrel(b) >= 0, "两只站到玩家两边，一起起手")
	kit.expect(b.foes.all(func(f: Foe) -> bool: return f.run != null and f.run.def.id == &"quarrel"), "两只同一步开始")
	var a: Vector3 = b.foes[0].global_position
	var c: Vector3 = b.foes[1].global_position
	var mid := a.lerp(c, 0.5)
	kit.expect(fighter.global_position.distance_to(mid) < 1.0, "玩家夹在中间（偏 %.2f 米）" % fighter.global_position.distance_to(mid))
	# 人挪开，只看它们互相泼。
	fighter.global_position = Vector3(0, 0, 200)
	var waves := 0
	var past := 0
	var seen := {}
	var hit_foe := 0
	for i in 260:
		if b.foes.any(func(f: Foe) -> bool: return f.run != null and f.run.def.id == &"pour"):
			break
		b.step([])
		waves += noted(b, &"splash").size()
		hit_foe += noted(b, &"hit").filter(func(e: Dictionary) -> bool: return e.target is Foe).size()
		for shot in b.shots:
			var far: Foe = b.foes[1] if shot.def.look == &"curd_sweet" else b.foes[0]
			var from: Foe = b.foes[0] if far == b.foes[1] else b.foes[1]
			if shot.at.distance_to(from.global_position) > a.distance_to(c) + 1.0 and not seen.has(shot.id):
				seen[shot.id] = true
				past += 1
	kit.expect(waves == 4, "每只泼两拨（共 %d 拨）" % waves)
	kit.expect(past > 8, "豆花块穿过对方继续飞（%d 块）" % past)
	kit.expect(hit_foe == 0 and b.foes.all(func(f: Foe) -> bool: return f.hp == f.def.max_hp), "不伤自己人")
	b.free()


func _gap() -> void:
	print("每一拨都留一道空")
	var b := open()
	until_quarrel(b)
	b.fighters[0].global_position = Vector3(0, 0, 200)
	var good := true
	var count := 0
	for i in 120:
		b.step([])
		for e: Dictionary in noted(b, &"splash"):
			count += 1
			var turns: Array[float] = []
			for shot in b.shots:
				if shot.owner == e.foe and shot.at.distance_to(e.at) < 1.6:
					turns.append(rad_to_deg(e.way.signed_angle_to(shot.flight, Vector3.UP)))
			turns.sort()
			var widest := 0.0
			for k in turns.size() - 1:
				widest = maxf(widest, turns[k + 1] - turns[k])
			good = good and turns.size() == 6 and widest > 28.0
	kit.expect(count == 4 and good, "六块加一道约 30 度的空（%d 拨）" % count)
	b.free()


func _turns() -> void:
	print("对泼完轮流朝玩家泼")
	var b := open()
	until_quarrel(b)
	var order: Array[StringName] = []
	var both := 0
	var was := [null, null]
	var hp := 0.0
	for i in 1200:
		b.fighters[0].hp = b.fighters[0].def.max_hp
		b.step([])
		var busy := 0
		for k in 2:
			var run: Variant = b.foes[k].run
			if run != null and run.def.id == &"pour":
				busy += 1
				if run != was[k]:
					order.append(b.foes[k].def.id)
			was[k] = run
		both += 1 if busy == 2 else 0
		hp += noted(b, &"hit").filter(func(e: Dictionary) -> bool: return e.target == b.fighters[0] and e.dealt).size()
		if order.size() > 0 and b.foes[0].run != null and b.foes[0].run.def.id == &"quarrel":
			break
	kit.expect(order.size() == 4, "一轮里一共泼四次（%d）" % order.size())
	var swapping := true
	for k in order.size() - 1:
		swapping = swapping and order[k] != order[k + 1]
	kit.expect(swapping and both == 0, "一前一后交替，不会同时泼")
	kit.expect(hp > 0, "站着不动会被泼中（%d 下）" % hp)
	b.free()


func _left_alone() -> void:
	print("对泼时倒下一只")
	for dead in 2:
		var b := open()
		until_quarrel(b)
		for i in 20:
			b.step([])
		var left: Foe = b.foes[1 - dead]
		kill(b, b.foes[dead])
		var said := noted(b, &"shocked").size()
		b.step([])
		said = maxi(said, noted(b, &"shocked").size())
		kit.expect(left.run == null and left.shocked > 0, "另一只手上的停下，愣住")
		var at := 0
		while left.run == null and at < 200:
			b.step([])
			at += 1
		kit.expect(absi(at - 59) <= 2 and left.run != null and left.run.def.id == &"pour", "愣 1 秒就朝玩家泼（%d 步）" % (at + 1))
		var again := false
		for i in 900:
			b.fighters[0].hp = b.fighters[0].def.max_hp
			b.step([])
			again = again or (left.run != null and left.run.def.id == &"quarrel")
		kit.expect(not again and left.alive(), "以后只用窄弹道")
		b.free()


func _left_later() -> void:
	print("别的时候倒下一只")
	var b := open()
	kill(b, b.foes[0])
	b.step([])
	kit.expect(b.foes[-1].shocked == 0, "不在对泼，不额外愣")
	b.free()


func _all_around() -> void:
	print("冻住一只不会卡死")
	var b := open()
	until_quarrel(b)
	b.foes[0].freeze()
	var poured := 0
	for i in 900:
		b.fighters[0].hp = b.fighters[0].def.max_hp
		b.step([])
		poured += noted(b, &"fire").size()
	kit.expect(poured > 12, "化冻后照常打（%d 下）" % poured)
	b.free()


func _whole_room() -> void:
	print("真正的对练入口")
	var room := await Duel.open(self, ["foe=douhua", "seed=3"])
	var b: Battle = room.session.battle
	var ids := {}
	var fine := true
	var most := 0
	var shocked := 0
	var killed := false
	for i in 3600:
		room.tick()
		shocked += noted(b, &"shocked").size()
		var pairs := b.foes.filter(func(f: Foe) -> bool: return f.def.id in [&"douhua", &"sweet_douhua", &"salty_douhua"])
		most = maxi(most, pairs.size())
		for foe: Foe in pairs:
			if foe.run == null or not foe.alive():
				continue
			if foe.run.clock == 10:
				ids[foe.run.def.id] = ids.get(foe.run.def.id, 0) + 1
				fine = fine and room.foe_views[foe]._warn.visible
			if i > 2000 and not killed and foe.run.def.id == &"quarrel" and foe.run.clock == 40:
				killed = true
				kill(b, foe)
		if i % 60 == 0:
			await process_frame
	kit.expect(most == 2, "进房就是两只")
	kit.expect(ids.has(&"quarrel") and ids.has(&"pour"), "对泼和窄弹道都会用（%s）" % [ids])
	kit.expect(fine, "每次都先有预警")
	kit.expect(shocked == 1, "对泼时打倒一只，另一只愣住")
	kit.expect(room.logged("landed") == room.landed and room.logged("thrown") > 0, "日志对得上：出手 %d，打中 %d 下，被躲开 %d" % [room.logged("thrown"), room.logged("landed"), room.logged("missed")])
	room.shut()
