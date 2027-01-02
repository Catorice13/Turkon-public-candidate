extends SceneTree
## 硬核锅盔：饼盾管 210 度、飞行物看先碰到哪一面、破盾不溢出、盾的冰和本体的冰分开、冰雕照样冲锋。只推进规则。

const Kit = preload("kit.gd")
const Duel = preload("duel.gd")
const Battle = Kit.Battle
const Foe = preload("res://combat/foe.gd")
const ShotDef = preload("res://combat/data/shot_def.gd")
const GUOKUI = preload("res://combat/content/guokui.tres")
const S := Foe.State

var kit := Kit.new(self)


func _initialize() -> void:
	await physics_frame
	_angles()
	_shots()
	_blasts()
	_no_spill()
	_two_ices()
	_statue_charges()
	await _charge_stops()
	_charge_breaks()
	_slam()
	_naked()
	_breathes()
	await _dazed()
	await _whole_room()
	kit.finish("锅盔专项")


## 面朝 +Z 站着，不找人。
func guokui(b: Battle, at := Vector3.ZERO) -> Foe:
	var foe := b.add_foe(GUOKUI, at)
	foe.state = S.ROAM
	foe.rest = 100000
	foe.facing = Vector3.BACK
	return foe


func noted(b: Battle, kind: StringName) -> Array:
	return b.events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


## 近战：人站在离正面 deg 度的地方打一下。
func poke(b: Battle, foe: Foe, deg: float, amount := 5.0, impact := 1.0) -> void:
	var who: Node3D = b.fighters[0]
	who.global_position = foe.global_position + foe.facing.rotated(Vector3.UP, deg_to_rad(deg)) * 1.4
	b.deal(foe, who.global_position, amount, 0.0, impact, {"action": 1, "strike": 0, "weapon": b.fighters[0].weapon.id, "source": &"melee", "owner": who, "deed": null})


func start(foe: Foe, id: StringName, skip := true) -> void:
	foe.run = foe.AttackRun.new(foe.move(id), foe)
	foe.run.kind = &"foe"
	if skip:
		foe.run.clock = foe.run.def.first_open() - 1
	foe._enter(S.ATTACK)


func _angles() -> void:
	print("210 度")
	var b := kit.field([Kit.BAGUETTE])
	var foe := guokui(b)
	for deg: float in [0.0, 60.0, 104.0, -104.0]:
		var was := Vector2(foe.hp, foe.plate)
		poke(b, foe, deg)
		kit.expect(foe.hp == was.x and foe.plate == was.y - 5.0, "偏 %.0f 度打在盾上" % deg)
	for deg: float in [106.0, -106.0, 180.0]:
		var was := Vector2(foe.hp, foe.plate)
		poke(b, foe, deg)
		kit.expect(foe.hp == was.x - 5.0 and foe.plate == was.y, "偏 %.0f 度打在身上" % deg)
	b.free()


## 直着飞的小弹丸。way 是飞的方向，aside 是弹道离中心偏多少。
func shoot(b: Battle, foe: Foe, way: Vector3, aside: float) -> void:
	var def := ShotDef.new()
	def.speed = 12.0
	def.radius = 0.1
	def.life_ticks = 60
	def.damage = 5.0
	way = way.normalized()
	b._launch(def, &"crew", foe.global_position - way * 2.0 + way.cross(Vector3.UP) * aside, way, b.fighters[0])
	for i in 30:
		b._step_shots()


func _shots() -> void:
	print("飞行物看先碰到哪一面")
	var b := kit.field([Kit.BAGUETTE])
	# 出手的人站在正面，弹却是从背后飞来的：看弹，不看人。
	b.fighters[0].global_position = Vector3(0, 0, 8)
	var foe := guokui(b)
	shoot(b, foe, Vector3.FORWARD, 0.0)
	kit.expect(foe.plate < foe.def.plate_hp and foe.hp == foe.def.max_hp, "正面飞来的由盾挡下")
	foe.plate = foe.def.plate_hp
	shoot(b, foe, Vector3.BACK, 0.0)
	kit.expect(foe.plate == foe.def.plate_hp and foe.hp == foe.def.max_hp - 5.0, "背后飞来的打在身上，哪怕人站在正面")
	# 从正侧面横飞，擦着前半身和擦着后半身，碰到的面不一样。
	foe.hp = foe.def.max_hp
	shoot(b, foe, Vector3.RIGHT, -0.5)
	var back := foe.hp < foe.def.max_hp
	foe.hp = foe.def.max_hp
	foe.plate = foe.def.plate_hp
	shoot(b, foe, Vector3.RIGHT, 0.5)
	var front := foe.hp < foe.def.max_hp
	kit.expect(front != back, "同样横着飞，擦前半身算盾、擦后半身算身子")
	b.free()


func _blasts() -> void:
	print("爆炸和持续伤害")
	var b := kit.field([Kit.BAGUETTE])
	b.fighters[0].global_position = Vector3(0, 0, 8)
	var foe := guokui(b)
	var info := {"action": 2, "strike": -1, "weapon": b.fighters[0].weapon.id, "source": &"blast", "owner": b.fighters[0], "deed": null}
	b.deal(foe, Vector3(0, 0, 1.0), 5.0, 0.0, 0.0, info.duplicate())
	kit.expect(foe.hp == foe.def.max_hp, "爆心在身前，盾挡")
	b.deal(foe, Vector3(0, 0, -1.0), 5.0, 0.0, 0.0, info.duplicate())
	kit.expect(foe.hp == foe.def.max_hp - 5.0, "爆心在背后，打在身上")
	var long := info.duplicate()
	long["lasting"] = true
	b.deal(foe, Vector3(0, 0, 1.0), 5.0, 0.0, 0.0, long)
	kit.expect(foe.hp == foe.def.max_hp - 10.0, "持续伤害不归盾管")
	b.free()


func _no_spill() -> void:
	print("破盾不溢出")
	var b := kit.field([Kit.BAGUETTE])
	var foe := guokui(b)
	foe.plate = 3.0
	poke(b, foe, 0.0, 500.0)
	kit.expect(foe.hp == foe.def.max_hp and not foe.has_plate(), "多出来的伤害不转给本体")
	kit.expect(noted(b, &"plate_broken").size() == 1 and noted(b, &"hit")[-1].amount == 3.0, "只记盾剩下的那几点")
	kit.expect(foe.state == S.STAGGER, "碎盾后踉跄一下")
	poke(b, foe, 0.0, 5.0)
	kit.expect(foe.hp == foe.def.max_hp - 5.0, "下一击就打在身上")
	b.free()


func _two_ices() -> void:
	print("盾的冰和本体的冰")
	var b := kit.field([Kit.BAGUETTE])
	var foe := guokui(b)
	poke(b, foe, 0.0)
	foe.freeze()
	kit.expect(foe.plate_ice > 0 and foe.frozen == 0, "正面挨的冰只冻住盾")
	var way := foe.facing
	b.fighters[0].global_position = Vector3(5, 0, 0)
	foe.rest = 0
	for i in 20:
		b.step([])
	kit.expect(foe.facing.angle_to(way) > 0.01, "盾冻着，锅盔照样转身行动")
	for i in foe.def.plate_ice_ticks:
		b.step([])
	kit.expect(foe.plate_ice == 0, "盾上的冰自己会化")
	b.free()
	b = kit.field([Kit.BAGUETTE])
	foe = guokui(b)
	poke(b, foe, 180.0)
	foe.freeze()
	kit.expect(foe.frozen > 0 and foe.plate_ice == 0, "背后挨的冰冻住本体")
	var was: float = foe.plate
	poke(b, foe, 0.0)
	kit.expect(foe.plate < was and foe.frozen > 0, "本体冻着，盾照样挡、照样掉血")
	b.free()


func _statue_charges() -> void:
	print("冰雕冲锋")
	var b := kit.field([Kit.BAGUETTE])
	var fighter: Node3D = b.fighters[0]
	var foe := guokui(b)
	start(foe, &"charge")
	fighter.global_position = Vector3(50, 0, 0)
	for i in 10:
		b.step([])
	kit.expect(foe.charging(), "冲出去了")
	poke(b, foe, 180.0)
	foe.freeze()
	kit.expect(foe.frozen > 0 and foe.charging(), "冲锋中冻住本体，冲锋不停")
	var at := foe.global_position
	fighter.global_position = at + Vector3(0, 0, 3.5)
	fighter.safe = 0
	var hp: float = fighter.hp
	for i in 60:
		b.step([])
	kit.expect(foe.global_position.z - at.z > 3.0, "冰雕往前冲了 %.1f 米" % (foe.global_position.z - at.z))
	kit.expect(hp - fighter.hp == foe.move(&"charge").strikes[0].damage, "冰雕照样撞伤人，只撞一下（%.0f）" % (hp - fighter.hp))
	poke(b, foe, 180.0, 1.0, 999.0)
	kit.expect(foe.charging(), "再大的打断也停不下")
	poke(b, foe, 180.0, 9999.0)
	b.step([])
	at = foe.global_position
	for i in 10:
		b.step([])
	kit.expect(not foe.alive() and foe.global_position.distance_to(at) < 0.3, "打死就停")
	b.free()


func wall(b: Battle, z: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12, 3, 0.1)
	shape.shape = box
	body.add_child(shape)
	b.add_child(body)
	body.global_position = Vector3(0, 1, z)


func _charge_stops() -> void:
	print("撞墙停下")
	var b := kit.field([Kit.BAGUETTE])
	b.fighters[0].global_position = Vector3(50, 0, 0)
	wall(b, 4.0)
	await physics_frame
	var foe := guokui(b)
	start(foe, &"charge")
	var crashed := 0
	for i in 120:
		b.step([])
		crashed += noted(b, &"charge_stop").filter(func(e: Dictionary) -> bool: return e.crashed).size()
	kit.expect(crashed == 1 and not foe.charging() and foe.global_position.z < 4.0, "撞上墙停住，没穿过去（z=%.2f）" % foe.global_position.z)
	foe.global_position = Vector3.ZERO
	foe.facing = Vector3.BACK
	start(foe, &"charge")
	b.step([])
	poke(b, foe, 180.0)
	foe.freeze()
	b.fighters[0].global_position = Vector3(50, 0, 0)
	for i in 100:
		b.step([])
	var at := foe.global_position
	kit.expect(not foe.charging() and foe.frozen > 0, "冰雕撞停以后，冰没化就停在那里继续冻着")
	for i in 20:
		b.step([])
	kit.expect(foe.global_position.distance_to(at) < 0.01, "冻着不动")
	b.free()


func _charge_breaks() -> void:
	print("冲锋里碎盾")
	var b := kit.field([Kit.BAGUETTE])
	var foe := guokui(b)
	b.fighters[0].global_position = Vector3(50, 0, 0)
	start(foe, &"charge")
	for i in 10:
		b.step([])
	poke(b, foe, 0.0, 9999.0)
	b.fighters[0].global_position = Vector3(50, 0, 0)
	kit.expect(not foe.has_plate() and foe.charging(), "盾碎了，冲锋不停")
	var hurt := foe.hp
	for i in foe.def.charge_ticks:
		b.step([])
	kit.expect(not foe.charging() and foe.hp == hurt, "冲完这一程才停")
	for i in 120:
		b.step([])
	kit.expect(not foe.reeling and foe.choose_attack(1.0).id == &"butt", "站稳后换成铁锅头槌")
	b.free()


func _slam() -> void:
	print("举盾砸地")
	var b := kit.field([Kit.BAGUETTE])
	var fighter: Node3D = b.fighters[0]
	var foe := guokui(b)
	fighter.global_position = Vector3(0, 0, 2.2)
	kit.expect(foe.has_plate(), "有盾")
	foe.target = fighter
	kit.expect(foe.choose_attack(2.2).id == &"smash", "人在身前够近就砸")
	start(foe, &"smash")
	var hp: float = fighter.hp
	b.step([])
	b.step([])
	kit.expect(fighter.hp < hp and not foe.guarding(), "砸中身前的人，盾嵌进地里")
	poke(b, foe, 0.0)
	kit.expect(foe.hp == foe.def.max_hp - 5.0 and foe.plate == foe.def.plate_hp, "这段时间正面也打得着本体")
	fighter.global_position = Vector3(0, 0, 60)
	var open := 0
	for i in foe.def.planted_ticks + 20:
		b.step([])
		open += 0 if foe.guarding() else 1
	kit.expect(foe.guarding() and open > foe.def.planted_ticks * 0.8, "约 %.1f 秒后重新举盾" % (open / 60.0))
	b.free()


func _naked() -> void:
	print("没盾以后")
	var b := kit.field([Kit.BAGUETTE])
	var fighter: Node3D = b.fighters[0]
	fighter.global_position = Vector3(0, 0, 5)
	var foe := guokui(b)
	foe.plate = 0.0
	foe.rest = 0
	var hits := 0
	var damage := 0.0
	var far := 0.0
	var ids := {}
	for i in 600:
		if foe.state == S.ATTACK and foe.run.clock == 1:
			ids[foe.run.def.id] = true
			far = maxf(far, foe.global_position.distance_to(fighter.global_position))
		fighter.hp = fighter.def.max_hp
		b.step([])
		for e: Dictionary in noted(b, &"hit"):
			if e.target == fighter and e.dealt:
				hits += 1
				damage = e.amount
	kit.expect(ids.keys() == [&"butt"] and hits >= 2, "只用头槌，撞得到人（%d 下）" % hits)
	kit.expect(far <= foe.def.bare_reach + 0.3, "追近了才撞（最远 %.1f 米起手）" % far)
	kit.expect(damage > 0.0 and damage < foe.move(&"smash").strikes[0].damage, "伤害比有盾时低（%.0f）" % damage)
	b.free()


func _breathes() -> void:
	print("连撞三下喘一口气")
	var b := kit.field([Kit.BAGUETTE])
	var man: Node3D = b.fighters[0]
	var foe := guokui(b)
	foe.plate = 0.0
	foe.rest = 0
	man.global_position = Vector3(0, 0, 3)
	var order: Array[String] = []
	var still := 0
	var moved := 0.0
	for i in 900:
		man.hp = man.def.max_hp
		man.global_position = foe.global_position + foe.facing * 2.4
		if foe.state == S.ATTACK and foe.run.clock == 1:
			order.append("撞")
		if foe.winded == foe.def.winded_ticks:
			order.append("喘")
		var at := foe.global_position
		var panting: bool = foe.winded > 0
		b.step([])
		if panting:
			still += 1
			moved += at.distance_to(foe.global_position)
		if order.size() >= 8:
			break
	kit.expect("".join(order) == "撞撞撞喘撞撞撞喘", "每三下喘一次（%s）" % "".join(order))
	kit.expect(still >= 70 and moved < 0.5, "喘气时站着不动")
	for i in 400:
		if foe.butts == 2 and foe.run == null:
			break
		man.hp = man.def.max_hp
		man.global_position = foe.global_position + foe.facing * 2.4
		b.step([])
	foe.steady = 0
	poke(b, foe, 180.0, 1.0, 99.0)
	kit.expect(foe.state == S.STAGGER and foe.butts == 0, "被打断就重新数")
	b.free()


func _dazed() -> void:
	print("砸地和撞墙各 1.5 秒")
	var b := kit.field([Kit.BAGUETTE])
	b.fighters[0].global_position = Vector3(50, 0, 0)
	wall(b, 4.0)
	await physics_frame
	var foe := guokui(b)
	start(foe, &"charge")
	var out := 0
	for i in 400:
		b.step([])
		if foe.dazed():
			out += 1
		elif out > 0:
			break
	kit.expect(absi(out - 90) <= 2 and foe.rest <= 24, "撞停到恢复行动 %d 步，之后最多再等 %d 步" % [out, foe.rest])
	foe.global_position = Vector3(0, 0, -3)
	start(foe, &"smash")
	out = 0
	for i in 400:
		b.step([])
		out += 0 if foe.guarding() else 1
		if out > 0 and foe.guarding():
			break
	kit.expect(absi(out - 90) <= 2 and foe.rest <= 24, "砸地到举好盾 %d 步，之后最多再等 %d 步" % [out, foe.rest])
	b.free()


func _whole_room() -> void:
	print("真正的对练入口")
	var room := await Duel.open(self, ["foe=guokui", "seed=3"])
	var b: Battle = room.session.battle
	var man: Node3D = b.fighters[0]
	var ids := {}
	var fine := true
	var broken := 0
	for i in 4200:
		room.tick()
		broken += noted(b, &"plate_broken").size()
		for foe: Foe in b.foes:
			if foe.def != GUOKUI or not foe.alive():
				continue
			if foe.state == S.ATTACK and foe.run.clock == 10 and foe.frozen == 0:
				ids[foe.run.def.id] = ids.get(foe.run.def.id, 0) + 1
				fine = fine and foe.warned_area().length > 0.0 and room.foe_views[foe]._warn.visible
			if i == 1500:
				foe.freeze()
			elif i == 1700 or i == 2600:
				# 从正面打，先打裂，再打碎。
				foe.planted = 0
				b.events.clear()
				b.deal(foe, foe.global_position + foe.facing, foe.def.plate_hp * 0.5 if i == 1700 else 9999.0, 0.0, 0.0, {"action": 7, "strike": -1, "weapon": man.weapon.id, "source": &"melee", "owner": man, "deed": null})
				room.record()
				broken += noted(b, &"plate_broken").size()
		if i % 60 == 0:
			await process_frame
	kit.expect(ids.has(&"charge") and ids.has(&"smash") and ids.has(&"butt"), "三招都用过（%s）" % [ids])
	kit.expect(fine, "每招都先有预警")
	kit.expect(broken == 1 and room.log_book._plates.get("broken", 0) == 1 and room.log_book._plates.get("blocked", 0) == room.blocked and room.blocked == 2, "日志记了盾挡下 %d 次、碎 1 次" % room.blocked)
	kit.expect(room.logged("landed") == room.landed and room.logged("thrown") > 0, "日志对得上：出手 %d，打中 %d，被躲开 %d" % [room.logged("thrown"), room.logged("landed"), room.logged("missed")])
	room.shut()
