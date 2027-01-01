extends SceneTree
## 咕噜茶叶蛋：滚得快也不穿墙、按镜面弹三次、一次滚动同一个人最多挨一下、弹完急停晕住。只推进规则。

const Kit = preload("kit.gd")
const Duel = preload("duel.gd")
const Battle = Kit.Battle
const Foe = preload("res://combat/foe.gd")
const EGG = preload("res://combat/content/egg.tres")
const S := Foe.State

var kit := Kit.new(self)


func _initialize() -> void:
	await physics_frame
	await _bounces()
	await _thin_walls()
	await _hits_once()
	await _dodged()
	_ice_stops_it()
	await _open_ground()
	await _whole_room()
	kit.finish("茶叶蛋专项")


## 四面薄墙围一块地。
func pen(b: Battle, half: Vector2, thick := 0.1) -> void:
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var wall := StaticBody3D.new()
		wall.collision_layer = 1
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(thick if side.x != 0 else half.x * 2 + 2, 3, thick if side.z != 0 else half.y * 2 + 2)
		shape.shape = box
		wall.add_child(shape)
		b.add_child(wall)
		wall.global_position = side * (half.x if side.x != 0 else half.y) + Vector3.UP


func egg(b: Battle, at: Vector3, way: Vector3) -> Foe:
	var foe := b.add_foe(EGG, at)
	foe.state = S.ROAM
	foe.rest = 0
	launch(foe, way)
	return foe


## 跳过蓄力，朝指定方向滚出去。
func launch(foe: Foe, way: Vector3) -> void:
	foe.target = null
	foe.facing = way.normalized()
	foe.run = foe.AttackRun.new(EGG.attacks[0], foe)
	foe.run.kind = &"foe"
	foe.run.clock = EGG.attacks[0].first_open() - 1
	foe._enter(S.ATTACK)


func noted(b: Battle, kind: StringName) -> Array:
	return b.events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func _bounces() -> void:
	print("三次镜面反弹")
	var b := kit.field([Kit.BAGUETTE])
	b.fighters[0].global_position = Vector3(500, 0, 0)
	pen(b, Vector2(6, 5))
	await physics_frame
	var foe := egg(b, Vector3.ZERO, Vector3(1, 0, 0.6))
	var turns: Array[Array] = []
	var was := foe.facing
	var far := -99.0
	var top := 0.0
	var dizzy_at := -1
	for i in 400:
		var from := foe.global_position
		b.step([])
		top = maxf(top, from.distance_to(foe.global_position) * 60.0)
		far = maxf(far, maxf(absf(foe.global_position.x) - 6.0, absf(foe.global_position.z) - 5.0))
		for e: Dictionary in noted(b, &"bounce"):
			turns.append([was, e.way, foe.heading])
		was = foe.heading
		if dizzy_at < 0 and foe.dizzy():
			dizzy_at = i
	kit.expect(turns.size() == 3, "正好弹三次（%d）" % turns.size())
	kit.expect(turns.all(func(t: Array) -> bool: return t[0].bounce(t[1]).angle_to(t[2]) < 0.01), "每次都照镜面弹开")
	kit.expect(top > 22.0 and top < 24.5, "最快约 24 m/s（%.1f）" % top)
	kit.expect(far < 0.0, "始终在墙里（离墙最近 %.2f 米）" % -far)
	kit.expect(dizzy_at > 0 and foe.run == null and foe.state == S.ROAM, "弹完停下晕住，之后恢复（第 %d 步晕）" % dizzy_at)
	b.free()


func _thin_walls() -> void:
	print("各个角度都不穿薄墙")
	var b := kit.field([Kit.BAGUETTE])
	b.fighters[0].global_position = Vector3(500, 0, 0)
	pen(b, Vector2(3, 2.5), 0.06)
	await physics_frame
	var foe := egg(b, Vector3.ZERO, Vector3.RIGHT)
	var out := 0
	var wrong := 0
	for k in 48:
		foe.global_position = Vector3(0.3, 0, 0.1)
		launch(foe, Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 48.0 + 0.013))
		var count := 0
		for i in 90:
			b.step([])
			count += noted(b, &"bounce").size()
			if absf(foe.global_position.x) > 3.0 or absf(foe.global_position.z) > 2.5:
				out += 1
			if foe.dizzy():
				break
		wrong += 0 if count == 3 and foe.dizzy() else 1
	kit.expect(out == 0, "48 个方向都没穿出去")
	kit.expect(wrong == 0, "48 个方向都弹满三次再停（不对的 %d）" % wrong)
	b.free()


func _hits_once() -> void:
	print("一次滚动最多挨一下")
	var b := kit.field([Kit.BAGUETTE])
	var fighter: Node3D = b.fighters[0]
	pen(b, Vector2(4, 4))
	await physics_frame
	fighter.global_position = Vector3(1.55, 0, 0)
	var foe := egg(b, Vector3(-2.5, 0, 0), Vector3.RIGHT)
	var hits := 0
	for i in 120:
		# 每步扶回原地、撤掉受击保护，来回滚过去时只有规则本身能拦住第二下。
		fighter.global_position = Vector3(1.55, 0, 0)
		fighter.safe = 0
		b.step([])
		hits += noted(b, &"hit").filter(func(e: Dictionary) -> bool: return e.target == fighter and e.dealt).size()
	kit.expect(hits == 1, "来回经过只挨一下（%d）" % hits)
	kit.expect(is_equal_approx(fighter.def.max_hp - fighter.hp, EGG.attacks[0].strikes[0].damage), "伤害正好一份（%.0f）" % (fighter.def.max_hp - fighter.hp))
	launch(foe, fighter.global_position - foe.global_position)
	hits = 0
	for i in 60:
		fighter.global_position = Vector3(1.55, 0, 0)
		fighter.safe = 0
		b.step([])
		hits += noted(b, &"hit").filter(func(e: Dictionary) -> bool: return e.target == fighter and e.dealt).size()
	kit.expect(hits == 1, "下一次滚动重新算（%d）" % hits)
	b.free()


func _dodged() -> void:
	print("冲刺穿过去不挨打")
	var b := kit.field([Kit.BAGUETTE])
	var fighter: Node3D = b.fighters[0]
	pen(b, Vector2(9, 9))
	await physics_frame
	fighter.global_position = Vector3(1.5, 0, 0)
	egg(b, Vector3(-1.5, 0, 0), Vector3.RIGHT)
	var hp: float = fighter.hp
	for i in 16:
		var f: RefCounted = kit.frame(Vector3.BACK, Vector3.BACK)
		f.dodge = i == 0
		b.step([f])
	kit.expect(fighter.hp == hp, "迎面滚来时冲刺躲开")
	b.free()


func _ice_stops_it() -> void:
	print("冻结和打断")
	var b := kit.field([Kit.BAGUETTE])
	b.fighters[0].global_position = Vector3(500, 0, 0)
	var foe := egg(b, Vector3.ZERO, Vector3.RIGHT)
	for i in 4:
		b.step([])
	b.deal(foe, foe.global_position - Vector3.RIGHT, 1.0, 2.0, 99.0, {"action": 1, "strike": 0, "weapon": b.fighters[0].weapon.id, "source": &"melee", "owner": b.fighters[0], "deed": null})
	kit.expect(foe.tumbling(), "滚着的时候打不断")
	foe.freeze()
	var at := foe.global_position
	for i in 20:
		b.step([])
	kit.expect(foe.frozen > 0 and foe.global_position.distance_to(at) < 0.01, "冻住就停在原地")
	b.free()


func _open_ground() -> void:
	print("空地也会停")
	var b := kit.field([Kit.BAGUETTE])
	b.fighters[0].global_position = Vector3(0, 0, 900)
	await physics_frame
	var foe := egg(b, Vector3.ZERO, Vector3.RIGHT)
	var stopped := false
	for i in 420:
		b.step([])
		stopped = stopped or foe.dizzy()
	kit.expect(stopped, "一直没撞到东西，滚满时间也会急停晕住")
	b.free()


func _whole_room() -> void:
	print("真正的对练入口")
	var room := await Duel.open(self, ["foe=egg", "seed=3"])
	var b: Battle = room.session.battle
	var stops := 0
	var bounces := 0
	var through := 0
	var warned := 0
	var fine := true
	var last := {}
	for i in 2400:
		room.tick()
		stops += noted(b, &"roll_stop").size()
		bounces += noted(b, &"bounce").size()
		for foe: Foe in b.foes:
			if foe.def != EGG:
				continue
			if last.has(foe) and foe.tumbling() and last[foe].distance_to(foe.global_position) > 0.001 and not b.clear_line(last[foe], foe.global_position):
				through += 1
			last[foe] = foe.global_position
			if foe.state == S.ATTACK and foe.run.clock == 10:
				warned += 1
				var area: Dictionary = foe.warned_area()
				fine = fine and area.length < 40.0 and area.length > 0.4 and room.foe_views[foe]._warn.visible
		if i % 60 == 0:
			await process_frame
	kit.expect(stops >= 3 and bounces >= stops * 3 - 3, "反复滚撞（%d 次，弹 %d 次）" % [stops, bounces])
	kit.expect(warned > 0 and fine, "蓄力时有预警，只画到第一面墙")
	kit.expect(through == 0, "在有摊位的房间里一步都没穿过去")
	kit.expect(room.logged("landed") == room.landed and room.logged("thrown") >= stops, "日志对得上：出手 %d，打中 %d，被躲开 %d" % [room.logged("thrown"), room.logged("landed"), room.logged("missed")])
	kit.expect(room.log_book._plates.get("bounce", 0) == bounces, "日志里的反弹次数对得上")
	room.shut()
