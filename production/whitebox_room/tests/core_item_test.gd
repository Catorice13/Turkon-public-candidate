extends SceneTree
## 伤害公式、暴击、护盾、反弹、爆炸弹、自动复活，以及六件早市食材。
## -- 后面写段名只跑那几段：formula items shield shots revive keys water rise cast，不写就全跑。

const Kit = preload("kit.gd")
const Pen = preload("pen.gd")
const Battle = Kit.Battle
const ShotDef = preload("res://combat/data/shot_def.gd")
const Damage = preload("res://combat/damage.gd")
const Pond = preload("../view/pond.gd")
const Lilies = preload("../view/lilies.gd")
const Stance = preload("../view/twin/stance.gd")
const Reflection = preload("../view/twin/reflection.gd")
const Build = preload("res://players/look/build.gd")
const ITEMS := "res://combat/content/items/"

var kit: Kit


func _initialize() -> void:
	kit = Kit.new(self)
	await physics_frame
	var asked := OS.get_cmdline_user_args()
	for part: String in ["formula", "items", "shield", "shots", "revive", "keys", "water", "rise", "cast"]:
		if (asked.is_empty() or part in asked) and has_method("_" + part):
			print(part)
			await call("_" + part)
	kit.finish("早市六件")


func rule(id: String, chance := -1.0) -> Kit.Rule:
	var made: Kit.Rule = load(ITEMS + id + ".tres").duplicate()
	if chance >= 0.0:
		made.chance = chance
	return made


func give(b: Battle, id: String, chance := -1.0, slot := 0) -> RefCounted:
	return b.triggers.hold(slot, rule(id, chance))


## 从 0 号玩家身边打它一下，返回掉了多少血。with 补充或盖掉命中信息。
func poke(b: Battle, foe: Node3D, raw: float, with := {}) -> float:
	var f := b.fighters[0]
	var before: float = foe.hp
	var info := {"action": 0, "strike": 0, "weapon": f.weapon.id, "source": &"melee", "owner": f, "deed": null}
	info.merge(with, true)
	b.deal(foe, f.global_position, raw, 0.0, 0.0, info)
	return before - foe.hp


func noted(b: Battle, kind: StringName) -> Array:
	return b.events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


# --- 公式 ---------------------------------------------------------------

func _formula() -> void:
	var b := kit.field([Kit.BAGUETTE])
	var f := b.fighters[0]
	var foe = kit.target(b, Vector3.RIGHT * 1.5)
	f.boons.give(&"test", {&"add": 2.0, &"all": 0.5, &"flat": 5.0, &"final": 0.2})
	var calm := b.rng.state
	kit.expect(poke(b, foe, 7.2) == 23.0, "法棍 A=6、B=2、倍率 120%、增伤 50%、附加 5、最终 120%：不暴击 23")
	kit.expect(b.rng.state == calm and b._luck == null, "暴击率 0 时不掷骰")
	f.boons.give(&"luck", {&"crit_chance": 1.0})
	kit.expect(poke(b, foe, 7.2) == 32.0 and noted(b, &"hit")[-1].crit, "同一下暴击：32")
	kit.expect(b.rng.state == calm, "掷暴击不动敌人用的随机数")
	f.boons.give(&"luck", {&"crit_chance": 0.5})
	var sides := {}
	for i in 60:
		sides[poke(b, foe, 7.2)] = true
	kit.expect(sides.size() == 2, "暴击率 50%%：两种数字都出现 %s" % [sides.keys()])
	foe.state = foe.State.BROKEN
	f.boons.take(&"luck")
	kit.expect(poke(b, foe, 7.2) == roundf(23.28 * foe.def.break_damage), "破韧增伤乘在最后，只取整一次")
	foe.state = foe.State.ROAM
	# 只吃自己那几类。
	f.boons.take(&"test")
	f.boons.give(&"kind", {&"weapon": 0.5, &"item": 1.0, &"shot": 0.25})
	kit.expect(poke(b, foe, 20.0) == 30.0 and poke(b, foe, 20.0, {"shot": 1}) == 35.0, "武器伤害和投射物伤害各加各的")
	f.boons.take(&"kind")
	kit.expect(poke(b, foe, 0.2) == 1.0 and poke(b, foe, 0.0) == 0.0, "大于 0 的伤害至少为 1，0 还是 0")
	kit.expect(poke(b, foe, 9.0, {"by": &"pit"}) == 9.0, "场地机关不吃加成")

	# 道具、酱、转移都不暴击。
	f.boons.give(&"luck", {&"crit_chance": 1.0, &"add": 6.0, &"flat": 5.0, &"all": 0.5, &"item": 0.5})
	b.triggers.hold(0, Kit.Rule.make({"id": &"jab", "on": &"hit", "effect": &"strike", "value": 10.0}))
	b.events.clear()
	poke(b, foe, 6.0)
	b.triggers.settle()
	var hits := noted(b, &"hit")
	kit.expect(hits.size() == 2 and hits[0].crit and hits[0].amount == 32.0 and not hits[1].crit and hits[1].amount == 20.0, "暴击率 100%% 时道具照样不暴击，只吃全部和道具的增伤：%s" % [hits.map(func(e: Dictionary) -> float: return e.amount)])
	b.triggers.drop(0, &"jab")
	b.triggers.hold(0, Kit.Rule.make({"id": &"fang", "on": &"hit", "effect": &"strike", "value": 10.0, "can_crit": true}))
	b.events.clear()
	poke(b, foe, 6.0)
	b.triggers.settle()
	kit.expect(noted(b, &"hit")[1].crit and noted(b, &"hit")[1].amount == 30.0, "写明可以暴击的道具才暴击")
	b.triggers.drop(0, &"fang")
	b.triggers.hold(0, Kit.Rule.make({"id": &"jam", "on": &"attack", "effect": &"coat", "value": 10.0, "radius": 1.0}), f.weapon.id)
	b.events.clear()
	var shot := b._launch(ShotDef.new(), &"crew", foe.global_position + Vector3.LEFT, Vector3.RIGHT, f)
	shot.coat = b.triggers.intercept(b.triggers.held(0, &"jam", f.weapon.id), Kit.Battle.AttackRun.Deed.new(0, f.weapon.id), f.weapon.id, 6.0, Vector3.ZERO)
	shot.edge = f.boons.edge(f)
	b._pop_coat(shot, foe.global_position)
	kit.expect(noted(b, &"hit").size() == 1 and not noted(b, &"hit")[0].crit, "裹着的酱炸开不暴击")
	f.hp = 90.0
	kit.expect(is_equal_approx(poke(b, foe, 7.3, {"transferred": true, "by": &"layers", "source": &"food"}), 7.3), "转移过去的伤害原样不动")
	b.deal(f, Vector3.LEFT, 9.4, 0.0, 0.0, {"owner": foe})
	kit.expect(is_equal_approx(f.hp, 80.6), "敌人打玩家的数字不套公式")
	b.free()
	_same_numbers()


## 没有加成时，每一段打出来的就是招式上写的数取整。
func _same_numbers() -> void:
	for weapon: Resource in [Kit.BAGUETTE, Kit.CORN]:
		var b := kit.field([weapon])
		var f := b.fighters[0]
		var foe = kit.target(b, Vector3.RIGHT * 1.3)
		var wrong := []
		var seen := {}
		var input := kit.frame(Vector3.ZERO, Vector3.RIGHT)
		input.attack = true
		input.attack_held = false
		for i in 420:
			b.step([input])
			for e in noted(b, &"hit"):
				var wanted := -1.0
				for action: Resource in weapon.recipe.combo:
					for s: Resource in action.strikes:
						for raw: float in _raws(s):
							if maxf(roundf(raw), 1.0) == e.amount:
								wanted = e.amount
				seen[e.amount] = true
				if wanted < 0.0 or e.crit:
					wrong.append(e.amount)
		kit.expect(wrong.is_empty() and not seen.is_empty(), "%s没有加成时，打出的都是原值取整：%s" % [weapon.label, seen.keys()])
		b.free()


func _raws(s: Resource) -> Array:
	var raws := [s.damage]
	if s.beam != null:
		raws.append(s.beam.damage)
	var line: Array = [s.shot, s.back_shot]
	while not line.is_empty():
		var def: Resource = line.pop_back()
		if def != null:
			raws.append_array([def.damage, def.blast_damage])
			line.append_array([def.burst_shot, def.back_shot])
	return raws


# --- 尖牙夹、三角冠、春卷 -----------------------------------------------

func _items() -> void:
	var b := kit.field([Kit.BAGUETTE])
	var f := b.fighters[0]
	var foe = kit.target(b, Vector3.RIGHT * 1.5)
	give(b, "crown")
	var table := {70.0: 7.0, 69.9: 10.0, 35.0: 10.0, 34.9: 13.0}
	for hp: float in table:
		f.hp = hp
		var got := poke(b, foe, 7.2)
		kit.expect(got == table[hp], "三角冠，%.1f 血，倍率 120%% 的一下：%d" % [hp, got])
	f.boons.give(&"luck", {&"crit_chance": 1.0})
	kit.expect(poke(b, foe, 7.2) == 20.0, "三角冠低于 35% 又暴击：20")
	f.boons.take(&"luck")
	# 出手以后血量再变，不影响这一招和它的弹。
	var frozen := f.boons.edge(f)
	f.hp = 100.0
	kit.expect(poke(b, foe, 7.2, {"edge": frozen}) == 13.0 and poke(b, foe, 7.2) == 7.0, "加成按出手那一刻算")

	var jaws := give(b, "jaws")
	kit.expect(is_equal_approx(f.boons.edge(f).crit_chance, 0.08) and f.boons.edge(f).crit_damage == 1.5, "尖牙夹：暴击率 8%，暴击伤害从 150% 起")
	for i in 3:
		poke(b, kit.target(b, Vector3.RIGHT * 1.5, 1.0), 9.0)
		b.triggers.settle()
	var dummy = kit.target(b, Vector3.RIGHT * 1.5, 1.0)
	dummy.def.practice = true
	poke(b, dummy, 9.0)
	b.triggers.settle()
	kit.expect(jaws.fired == 3 and is_equal_approx(f.boons.edge(f).crit_damage, 1.515), "三个击杀 +1.5%，木桩不给")
	b.clear_foes()
	b.triggers.drop(0, &"jaws")
	give(b, "jaws")
	kit.expect(is_equal_approx(f.boons.edge(f).crit_damage, 1.515), "换房、重新拿起都不会掉")
	b.reset()
	f.new_run()
	kit.expect(f.boons.edge(f).crit_damage == 1.5, "重开一局才清掉")
	b.free()

	b = kit.field([Kit.BAGUETTE, Kit.CORN])
	f = b.fighters[0]
	var roll := give(b, "spring_roll", 1.0)
	var ring: Array[Node3D] = []
	for i in 6:
		ring.append(kit.target(b, Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0) * 1.6))
	f.boons.give(&"might", {&"add": 2.0, &"crit_chance": 1.0})
	var attack := kit.frame(Vector3.ZERO, Vector3.RIGHT)
	attack.attack = true
	b.step([attack])
	var wheels := 0
	var struck := []
	for i in 30:
		b.step([kit.frame(Vector3.ZERO, Vector3.RIGHT)])
		wheels += noted(b, &"wheel").size()
		struck.append_array(noted(b, &"hit").filter(func(e: Dictionary) -> bool: return e.by == &"spring_roll"))
	kit.expect(wheels == 1 and roll.fired == 1, "春卷：一次出手打中几个都只转一圈")
	kit.expect(struck.size() == 6 and struck.all(func(e: Dictionary) -> bool: return e.amount == 12.0 and not e.crit), "身边六个都挨一下，(6+2)×150%% = 12，不暴击：%d 个" % struck.size())
	var far := kit.target(b, Vector3(30, 0, 1.0))
	poke(b, far, 5.0, {"owner": b.fighters[1], "source": &"ranged", "weapon": b.fighters[1].weapon.id})
	poke(b, ring[0], 5.0, {"shot": 1})
	b.triggers.settle()
	kit.expect(roll.fired == 1, "远程武器、近战甩出去的弹打中都不转")
	b.free()


# --- 护盾 ---------------------------------------------------------------

## 让敌人那边来一下。
func bite(b: Battle, amount: float) -> Dictionary:
	var info := {"owner": null, "safe_ticks": 0}
	b.deal(b.fighters[0], b.fighters[0].global_position + Vector3.RIGHT, amount, 1.0, 0.0, info)
	return info


func _shield() -> void:
	var b := kit.field([Kit.BAGUETTE])
	var f := b.fighters[0]
	f.shields.put(&"talent", 10.0)
	give(b, "pot_helmet")
	b.step([])
	kit.expect(f.shield == 30.0, "锅盔护罩给 20，和别处给的 10 分开记")
	kit.expect(f.max_hp == 80.0 and f.hp == 80.0, "护罩是拿 20 点最大生命换的，超出来的血压掉")
	bite(b, 12.0)
	kit.expect(f.shields.of(&"pot_helmet").left == 8.0 and f.shields.of(&"talent").left == 10.0, "先扣剩得最多的，哪怕它是后拿到的")
	var info := bite(b, 10.0)
	kit.expect(f.shields.of(&"talent").left == 0.0 and f.shields.of(&"pot_helmet").left == 8.0 and f.hp == 80.0, "护罩剩 8 就轮到剩 10 的那份")
	kit.expect(info.lost == 0.0 and info.soaked == 10.0 and f.push == Vector3.ZERO, "全挡下来：不掉血、不击退")
	info = bite(b, 13.0)
	kit.expect(f.shield == 0.0 and f.hp == 75.0 and info.lost == 5.0 and noted(b, &"guard_hit")[-1].broken, "打穿以后，溢出的 5 点扣血")
	f.burn(3.0)
	kit.expect(f.hp == 72.0, "自己烧血不碰护盾")

	# 脱离战斗才恢复，开打就停。
	var steps := func(count: int) -> void:
		for i in count:
			b.step([])
	steps.call(150)
	kit.expect(is_equal_approx(f.shield, 10.0) and f.shields.of(&"talent").left == 0.0, "脱离战斗 2.5 秒回一半，天赋那份不会自己回")
	var foe = kit.target(b, Vector3.RIGHT * 8)
	steps.call(60)
	kit.expect(is_equal_approx(f.shield, 10.0), "恢复到一半又开打：停下，已经回的留着")
	foe.def.practice = true
	steps.call(30)
	kit.expect(is_equal_approx(f.shield, 12.0), "只有木桩不算在打架")
	b.engaged = true
	steps.call(30)
	kit.expect(is_equal_approx(f.shield, 12.0), "房间还锁着（两波之间）不恢复")
	b.engaged = false
	var full := [0]
	for i in 125:
		b.step([])
		full[0] += noted(b, &"guard_full").size()
	kit.expect(f.shield == 20.0 and full[0] == 1, "补满时报一次")
	bite(b, 15.0)
	b.triggers.drop(0, &"pot_helmet")
	b.step([])
	kit.expect(f.shield == 0.0 and f.max_hp == 100.0 and f.hp == 72.0, "收回护罩，护盾跟着没，上限还回来，不补血")
	give(b, "pot_helmet")
	f._keep_shields()
	kit.expect(f.shield == 5.0, "再拿起来接着原来剩的")
	f.new_run()
	kit.expect(f.shield == 20.0 and f.shields.layers.size() == 1, "重开一局：道具的补满，别的清掉")
	f.shield = 32.0
	f.shield -= 15.0
	kit.expect(f.shield == 17.0, "旧写法 fighter.shield 读写的是合计")
	b.free()

	# 整间房里：锁门、两波之间、清完、走廊。
	var session := kit.open([Kit.BAGUETTE])
	b = session.battle
	f = b.fighters[0]
	give(b, "pot_helmet")
	session.step([])
	kit.expect(b.calm, "走廊里算脱离战斗")
	var room = session.rooms[0]
	f.global_position = _middle(room.floor_shape)
	var gap := 0
	var leaked := false
	for i in 1500:
		bite(b, maxf(f.shield - 1.0, 0.0)) if session.fighting() and f.shield > 1.0 else {}
		var before := f.shield
		var was_fighting: bool = session.fighting()
		session.step([])
		if was_fighting:
			leaked = leaked or f.shield > before
			gap += 1 if b.enemies_left() == 0 else 0
			for foe_now in b.foes:
				if foe_now.state != foe_now.State.ENTER:
					foe_now.hurt(1e9, Vector3.FORWARD, 0.0, 0.0, {})
			f.hp = 100.0
		elif gap > 0:
			break
	kit.expect(gap > 0 and not leaked, "锁着门一直不恢复，两波之间的 %d 步也不恢复" % gap)
	var low := f.shield
	for i in 60:
		session.step([])
	kit.expect(not session.fighting() and is_equal_approx(f.shield, low + 4.0), "清完房间开始恢复：%.1f → %.1f" % [low, f.shield])
	kit.close(session)


func _middle(shape: PackedVector2Array) -> Vector3:
	var sum := Vector2.ZERO
	for point in shape:
		sum += point / shape.size()
	return Vector3(sum.x, 0.0, sum.y)


# --- 弹 -----------------------------------------------------------------

func pellet(data := {}) -> ShotDef:
	var def := ShotDef.new()
	def.speed = 12.0
	def.radius = 0.12
	def.life_ticks = 120
	def.damage = 10.0
	def.knockback = 0.0
	for key: String in data:
		def.set(key, data[key])
	return def


## 打一颗弹，一直走到它没了，返回途中的事件。
func fly(b: Battle, def: ShotDef, at: Vector3, way: Vector3, gift := Vector2i.ZERO) -> Array:
	var f := b.fighters[0]
	var shot := b._launch(def, &"crew", at, way.normalized(), f)
	shot.weapon_id = f.weapon.id
	shot.edge = f.boons.edge(f)
	if gift != Vector2i.ZERO:
		shot.empower(gift)
	var out := []
	for i in 400:
		b.step([])
		out.append_array(b.events)
		if b.shots.is_empty():
			break
	return out


func count(events: Array, kind: StringName, target: Node3D = null) -> int:
	return events.filter(func(e: Dictionary) -> bool: return e.kind == kind and (target == null or e.target == target)).size()


func _shots() -> void:
	var b := kit.field([Kit.BAGUETTE])
	var f := b.fighters[0]
	f.global_position = Vector3(-4, 0, 6)
	Pen.walls(b, Vector2(8, 8))
	await physics_frame
	await physics_frame
	var foe = kit.target(b, Vector3(3, 0, 0))
	var out := fly(b, pellet(), Vector3(-2, 0, 0), Vector3.RIGHT, Vector2i(1, 1))
	kit.expect(count(out, &"hit", foe) == 2 and count(out, &"wall_bounce") == 1, "穿透 1、反弹 1：穿过去、撞墙、回来再打中同一个，一共 %d 次" % count(out, &"hit", foe))
	out = fly(b, pellet({"speed": 1.5, "life_ticks": 200}), Vector3(1.9, 0, 0.55), Vector3.RIGHT, Vector2i(5, 0))
	kit.expect(count(out, &"hit", foe) == 1, "贴着敌人慢慢飞，也只中一次")
	out = fly(b, pellet({"wall_bounce": 1, "life_ticks": 200}), Vector3(-2, 0, 3), Vector3.RIGHT)
	var flown: int = out.filter(func(e: Dictionary) -> bool: return e.kind == &"shot_end").size()
	var end: Dictionary = out.filter(func(e: Dictionary) -> bool: return e.kind == &"shot_end")[0]
	kit.expect(flown == 1 and count(out, &"wall_bounce") == 1 and end.at.x < -7.0, "反弹 1 次后再撞墙就停")
	var slant: Dictionary = {}
	out = fly(b, pellet({"wall_bounce": 1, "life_ticks": 50}), Vector3(3, 0, 3), Vector3(1, 0, 0.5))
	slant = out.filter(func(e: Dictionary) -> bool: return e.kind == &"wall_bounce")[0]
	kit.expect(slant.shot.flight.normalized().is_equal_approx(Vector3(-1, 0, 0.5).normalized()) and slant.shot.life == 0, "斜着撞按法线折返，飞行时间不变长")

	# 墙角、贴墙、夹缝：不穿墙、不卡死。
	var bad := []
	for turn in 72:
		for spot: Vector3 in [Vector3(7.8, 0, 7.8), Vector3(7.5, 0, 7.9), Vector3(-7.9, 0, -7.7)]:
			var shot := b._launch(pellet({"wall_bounce": 30, "radius": 0.35, "life_ticks": 90, "speed": 20.0}), &"crew", spot, Vector3.RIGHT.rotated(Vector3.UP, TAU * turn / 72.0 + 0.01), f)
			shot.struck.append(foe)
	for i in 95:
		b.step([])
		for shot in b.shots:
			if absf(shot.at.x) > 8.05 or absf(shot.at.z) > 8.05:
				bad.append([shot.id, shot.at])
	kit.expect(bad.is_empty() and b.shots.is_empty(), "墙角里 216 颗弹乱撞：没有穿墙的，到时间都停 %s" % [bad.slice(0, 3)])

	# 水道照旧：碰到就停，不反弹。
	Pen.channel(b, Vector3(0, 0, -5), Vector2(1.0, 3.0))
	await physics_frame
	await physics_frame
	out = fly(b, pellet({"wall_bounce": 3}), Vector3(-3, 0, -5), Vector3.RIGHT)
	kit.expect(count(out, &"wall_bounce") == 0 and count(out, &"shot_end") == 1, "水道照旧拦下，不反弹")

	# 三种爆炸弹。
	var second = kit.target(b, Vector3(5, 0, 0))
	var bomb := {"blast_radius": 0.8, "blast_damage": 4.0}
	var hit_kind := bomb.merged({"blast_kind": ShotDef.Blast.ON_HIT, "pierce": 1, "wall_bounce": 1})
	out = fly(b, pellet(hit_kind), Vector3(-2, 0, 0), Vector3.RIGHT)
	kit.expect(count(out, &"blast") == 2 and count(out, &"hit", foe) == 1 and not out.filter(func(e: Dictionary) -> bool: return e.kind == &"shot_end")[0].bang, "命中爆：两个人各爆一次，直接打中的不吃自己那次爆炸")
	out = fly(b, pellet(bomb.merged({"blast_kind": ShotDef.Blast.ON_HIT})), Vector3(-2, 0, 3), Vector3.RIGHT)
	kit.expect(count(out, &"blast") == 0 and count(out, &"hit") == 0, "命中爆：没打中就不爆")
	var foe_kind := pellet(bomb.merged({"blast_kind": ShotDef.Blast.ON_FOE, "pierce": 4, "wall_bounce": 1}))
	out = fly(b, foe_kind, Vector3(6.5, 0, 0), Vector3.RIGHT)
	end = out.filter(func(e: Dictionary) -> bool: return e.kind == &"shot_end")[0]
	kit.expect(count(out, &"wall_bounce") == 1 and end.hit and end.bang, "自爆只认敌人：撞墙照常反弹，打中才炸，不穿透")
	out = fly(b, foe_kind, Vector3(-2, 0, 5), Vector3.LEFT)
	end = out.filter(func(e: Dictionary) -> bool: return e.kind == &"shot_end")[0]
	kit.expect(not end.hit and not end.bang and count(out, &"hit") == 0, "自爆只认敌人：没打中就安静消失")
	var corn_bomb: ShotDef
	for action: Resource in Kit.CORN.recipe.combo + [Kit.CORN.recipe.charge, Kit.CORN.recipe.skill]:
		for s: Resource in action.strikes:
			if s.shot != null and s.shot.blast_radius > 0.0:
				corn_bomb = s.shot
	kit.expect(corn_bomb != null and corn_bomb.bursts() == ShotDef.Blast.ON_END, "爆米花弹归自爆、碰墙也爆")
	var shot := b._launch(corn_bomb, &"crew", Vector3(0, 0, 0), Vector3.RIGHT, f)
	shot.edge = f.boons.edge(f)
	shot.empower(Vector2i(1, 1))
	kit.expect(shot.pierce == 0 and shot.bounce == 0, "茶叶蛋的加成它自己用不上")
	while b.shots.has(shot):
		b.step([])
	kit.expect(noted(b, &"shot_end").any(func(e: Dictionary) -> bool: return e.shot == shot and e.bang and e.hit) and b.shots.size() == corn_bomb.burst_count and b.shots.all(func(s: RefCounted) -> bool: return s.pierce == 1 and s.bounce == 1), "打中照样就炸，加成传给 %d 颗小粒" % b.shots.size())
	b.shots.clear()

	# 特效避让只看同一个玩家、挨得近、隔得短。
	b._loud = [[], [], [], []] as Array[Array]
	var plain := [b.crowded(f, Vector3.ZERO), b.crowded(f, Vector3(0.6, 0, 0)), b.crowded(f, Vector3(4, 0, 0)), b.crowded(foe, Vector3.ZERO)]
	b.ticks += Battle.CROWD_TICKS + 1
	kit.expect(plain == [false, true, false, false] and not b.crowded(f, Vector3.ZERO), "爆炸避让：挨着的收着点，隔远、隔久、敌人的都照常")
	b.free()
	_tea_egg()


func press(attack := false, dodge := false) -> Kit.InputFrame:
	var frame := kit.frame(Vector3.ZERO, Vector3.RIGHT)
	frame.attack = attack
	frame.attack_held = false
	frame.dodge = dodge
	return frame


func _tea_egg() -> void:
	var b := kit.field([Kit.CORN])
	var f := b.fighters[0]
	var held := give(b, "tea_egg")
	var at := 0
	b.step([press(false, true)])
	at = b.ticks
	kit.expect(f.primed.size() == 1 and noted(b, &"primed").size() == 1, "闪避后攒好一份")
	for i in 40:
		b.step([press()])
	b.step([press(false, true)])
	for i in 40:
		b.step([press()])
	kit.expect(f.primed.size() == 1 and held.fired == 1, "冷却里再闪避不叠加")
	# 换武器不丢。
	b.pantry.arm(f, Kit.WeaponInstance.new(Kit.CORN))
	var volleys := []
	var was := {}
	for i in 90:
		b.step([press(i % 8 == 0)])
		for shot in b.shots:
			if not was.has(shot.id):
				was[shot.id] = true
				volleys.append([shot.action_id, shot.gift])
	var first: int = volleys[0][0]
	kit.expect(volleys.all(func(v: Array) -> bool: return (v[1] == Vector2i(1, 1)) == (v[0] == first)) and volleys.any(func(v: Array) -> bool: return v[0] != first), "换了武器还在；只有下一次出手的弹全部加强，再下一次没有（共 %d 颗）" % volleys.size())
	while b.ticks < at + 179:
		b.step([press()])
	b.step([press(false, true)])
	kit.expect(held.fired == 2 and f.primed.size() == 1, "从闪避那一刻算满 3 秒，可以再攒")
	b.free()
	# 近战没发弹就不消耗；道具发的弹不吃。
	b = kit.field([Kit.BAGUETTE])
	f = b.fighters[0]
	give(b, "tea_egg")
	b.triggers.hold(0, Kit.Rule.make({"id": &"sprinkle", "on": &"attack", "effect": &"shots", "value": 1.0, "shot": pellet(), "count": 3, "spread_deg": 40.0}))
	b.step([press(false, true)])
	var seen := []
	for i in 60:
		b.step([press(i == 30)])
		seen.append_array(b.shots.map(func(s: RefCounted) -> Vector2i: return s.gift))
	kit.expect(f.primed.size() == 1 and not seen.is_empty() and seen.all(func(g: Vector2i) -> bool: return g == Vector2i.ZERO), "没发弹的挥砍不消耗，道具甩出来的弹不吃")
	b.free()


# --- 复活 ---------------------------------------------------------------

func fall(f: Node3D) -> void:
	f.safe = 0
	f.shield = 0.0
	f.battle.deal(f, f.global_position + Vector3.RIGHT, 1e6, 0.0, 0.0, {"owner": null})


func _revive() -> void:
	var session := kit.open([Kit.BAGUETTE])
	var b: Battle = session.battle
	var f := b.fighters[0]
	var held := give(b, "twin_bloom")
	var near = kit.target(b, f.global_position + Vector3(3, 0, 0), 1000.0)
	var far = kit.target(b, f.global_position + Vector3(0, 0, 14), 1000.0)
	session.step([])
	fall(f)
	var wiped := false
	var hits := []
	var stood := -1
	var held_steps := 0
	var moved := 0
	b.fan(f, pellet({"life_ticks": 400, "speed": 0.5}), 0.4, 1, 0.0, Vector3.FORWARD)
	for i in 365:
		var before := [b.ticks, b.shots.map(func(s: RefCounted) -> Vector3: return s.at), b.foes.map(func(foe: Node3D) -> Array: return [foe.global_position, foe.hp]), session.wiped_ticks]
		session.step([])
		if b.held:
			held_steps += 1
			if before != [b.ticks, b.shots.map(func(s: RefCounted) -> Vector3: return s.at), b.foes.map(func(foe: Node3D) -> Array: return [foe.global_position, foe.hp]), session.wiped_ticks]:
				moved += 1
		wiped = wiped or session.wiped_ticks >= 0
		hits.append_array(noted(b, &"hit").filter(func(e: Dictionary) -> bool: return e.by == &"twin_bloom"))
		if stood < 0 and f.alive():
			stood = i
			kit.expect(f.hp == f.def.max_hp and f.safe == 120, "站起来是满血，无敌 2 秒")
	kit.expect(stood == 150 and not wiped and f.spent[&"twin_bloom"] == 1, "单人倒下：停 %d 步自己站起来，不算输" % stood)
	kit.expect(held_steps == 149 and moved == 0, "等他站起来的 %d 步里，时刻、弹和敌人都没动" % held_steps)
	kit.expect(held.fired == 1 and hits.size() == 4 and near.hp == 760.0 and far.hp == 760.0 and hits.all(func(e: Dictionary) -> bool: return not e.crit), "双生轮转：两道各打每个敌人一次 120，隔墙也打得到")
	fall(f)
	session.step([])
	session.step([])
	kit.expect(session.wiped_ticks >= 0, "次数用完再倒下才算输")
	for i in 160:
		session.step([])
	kit.expect(f.alive() and f.spent.is_empty() and f.revive_rule() != null, "重开一局，次数回来")
	# 换房、换层时清场，次数不会回来。
	fall(f)
	for i in 165:
		session.step([])
	b.clear_foes()
	b.triggers.drop(0, &"twin_bloom")
	give(b, "twin_bloom")
	kit.expect(f.alive() and f.revive_rule() == null, "清场、重新拿起，次数都不会回来")
	kit.close(session)

	# 多人：全倒下才生效；没次数的接着躺着，再由人扶。
	session = kit.open([Kit.BAGUETTE, Kit.BAGUETTE, Kit.BAGUETTE])
	b = session.battle
	give(b, "twin_bloom", -1.0, 0)
	var spare := Kit.Rule.make({"id": &"spare", "revives": 1, "revive_hp": 0.3, "revive_safe_ticks": 50, "revive_order": -1})
	b.triggers.hold(0, spare)
	b.triggers.hold(1, spare)
	fall(b.fighters[0])
	for i in 120:
		session.step([])
	kit.expect(not b.fighters[0].alive() and b.rising < 0, "还有队友站着，不自动复活")
	fall(b.fighters[1])
	fall(b.fighters[2])
	for i in 50:
		session.step([])
	var hp := b.fighters.map(func(p: Node3D) -> float: return p.hp)
	kit.expect(b.fighters[0].alive() and b.fighters[1].alive() and not b.fighters[2].alive() and is_equal_approx(hp[0], 30.0) and is_equal_approx(hp[1], 30.0), "全员倒下：有次数的各用一次，优先用排在前面的来源 %s" % [hp])
	kit.expect(b.triggers.held(0, &"twin_bloom").fired == 1 and b.fighters[0].spent == {&"spare": 1}, "用别的来源站起来，也触发双生轮转")
	var fired: int = b.triggers.held(0, &"twin_bloom").fired
	fall(b.fighters[0])
	b.fighters[0].revive(0.3, 60)
	session.step([])
	session.step([])
	kit.expect(b.triggers.held(0, &"twin_bloom").fired == fired and not b.fighters[0].spent.has(&"twin_bloom"), "队友救起、换层站起不触发，也不花次数")
	kit.close(session)

	# 一个有演出、一个没有：等最久的那个，同一步站起来。
	session = kit.open([Kit.BAGUETTE, Kit.BAGUETTE])
	b = session.battle
	give(b, "twin_bloom", -1.0, 0)
	b.triggers.hold(1, spare)
	fall(b.fighters[0])
	fall(b.fighters[1])
	var order := [-1, -1]
	for i in 200:
		session.step([])
		for k in 2:
			if order[k] < 0 and b.fighters[k].alive():
				order[k] = i
	kit.expect(order == [150, 150], "两人一起复活，等最久的那一个 %s" % [order])
	kit.close(session)

	# 同归于尽：最后一个敌人和玩家同一步倒下。
	session = kit.open([Kit.BAGUETTE])
	b = session.battle
	f = b.fighters[0]
	give(b, "twin_bloom")
	var last = kit.target(b, f.global_position + Vector3(1, 0, 0), 5.0)
	session.step([])
	last.hurt(1e6, Vector3.RIGHT, 0.0, 0.0, {})
	fall(f)
	wiped = false
	for i in 165:
		session.step([])
		wiped = wiped or session.wiped_ticks >= 0
	kit.expect(f.alive() and not wiped and b.foes.is_empty(), "和最后的敌人同归于尽：先复活")
	kit.close(session)

	# 首领：第一道浪只打到剩 1 滴血，换阶段时第二道打不动。
	b = kit.field([Kit.BAGUETTE])
	f = b.fighters[0]
	give(b, "twin_bloom")
	var boss = b.add_foe(load("res://combat/content/qingtuan.tres"), Vector3(4, 0, 0))
	while boss.state in [boss.State.ENTER, boss.State.OPENING]:
		b.step([])
	boss.hp = 60.0
	fall(f)
	var lowest := 60.0
	var blows := 0
	for i in 215:
		b.step([])
		blows += noted(b, &"hit").filter(func(e: Dictionary) -> bool: return e.by == &"twin_bloom" and e.dealt).size()
		if is_instance_valid(boss) and b.foes.has(boss):
			lowest = minf(lowest, boss.hp)
	kit.expect(lowest == 1.0 and blows == 1, "首领锁在 1 滴血，换阶段的无敌挡住第二道（最低 %s，打中 %d 次）" % [lowest, blows])
	b.free()


# --- 白盒房里的按键和日志 -----------------------------------------------

func tap(room: Node3D, key: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	event.shift_pressed = shift
	room._unhandled_input(event)


func _keys() -> void:
	var room: Node3D = load("res://../production/whitebox_room/room.tscn").instantiate()
	room.live = false
	root.add_child(room)
	room.set_physics_process(false)
	await physics_frame
	await physics_frame
	room.add_child(room.play_log)
	room.play_log.open(room, PackedStringArray(), 1)
	var b: Battle = room.session.battle
	var f := b.fighters[0]
	var kinds := {}
	var steps := func(count: int) -> void:
		for i in count:
			room.advance()
			room.play_log.step(b.events, 0.0)
			for e: Dictionary in b.events:
				kinds[e.kind] = kinds.get(e.kind, 0) + 1
	var held := func() -> Array:
		return room.EARLY_ITEMS.map(func(r: Resource) -> bool: return b.triggers.held(0, r.id) != null)
	tap(room, KEY_Y)
	kit.expect(not false in held.call(), "Y 一次拿满六件")
	tap(room, KEY_Y)
	kit.expect(not true in held.call(), "再按 Y 全收回")
	var singles := true
	for i in 6:
		tap(room, KEY_F5 + i as Key)
		singles = singles and held.call().count(true) == 1 and held.call()[i]
		tap(room, KEY_F5 + i as Key)
	kit.expect(singles and not true in held.call(), "F5–F10 各开关一件")
	tap(room, KEY_Y)
	steps.call(2)
	tap(room, KEY_J)
	kit.expect(f.hp == 48.0 and f.boons.edge(f).all == 0.2, "J：血量是上限 80 的六成，三角冠生效")
	tap(room, KEY_J)
	kit.expect(f.hp == 24.0 and f.boons.edge(f).all == 0.4, "再按 J：三成，翻倍")
	tap(room, KEY_J)
	tap(room, KEY_L)
	steps.call(1)
	kit.expect(f.hp == 80.0 and f.shield < 9.0 and kinds.get(&"guard_hit", 0) == 1, "L：挨 12 点，护盾挡下")
	b.step([])
	f.boons.give(&"test", {&"crit_chance": 1.0})
	room._next_hp()
	poke(b, kit.target(b, f.global_position + Vector3.RIGHT), 10.0)
	room.play_log.step(b.events, 0.0)
	tap(room, KEY_K)
	steps.call(175)
	kit.expect(f.alive() and f.hp == 80.0 and kinds.get(&"revived", 0) == 1 and room.session.wiped_ticks < 0, "K：当场倒下，靠双生花站起来")
	tap(room, KEY_K)
	steps.call(200)
	kit.expect(f.alive() and kinds.get(&"wiped", 0) == 1 and f.spent.is_empty() and not false in held.call(), "再按 K：次数用完，判负重来，六件还在手上")
	var path: String = room.play_log.path
	room.queue_free()
	await process_frame
	var words := FileAccess.get_file_as_string(path)
	DirAccess.remove_absolute(path)
	kit.expect(words.contains("暴击 1 次，护盾挡下") and words.contains("自己站起来 1 次") and words.contains("1P 靠 twin_bloom 自己站起来"), "日志记下暴击、护盾和复活")


# --- 水体登记 -----------------------------------------------------------

func _water() -> void:
	var dyes: Array[Color] = [Color.PINK, Color.SKY_BLUE]
	kit.expect(Pond.bodies().is_empty() and Pond.at(Vector3.ZERO) == null and not Pond.here(), "没登记时哪里都不是水")
	Pond.splash(Vector3.ZERO, 1.0)
	Pond.hush(Vector3.ZERO, 1.0)
	Pond.sweep(1, 0, 5.0)
	kit.expect(Pond.sow(Vector3.ZERO, 9.0, dyes, 1) == 0 and not Pond.bloom(Vector3.ZERO, dyes), "没有水：溅水、静水、种花、开花都安静跳过")
	var garden := Lilies.new()
	root.add_child(garden)
	# 右边一片深水，起涟漪和静下来都会；左边薄薄一层湿地，什么都不会。
	var sea := Node.new()
	var floor_of := Node.new()
	root.add_child(sea)
	root.add_child(floor_of)
	var told := {"ripple": 0, "hush": 0}
	var deep := Pond.Body.new(sea)
	deep.covers = func(at: Vector3) -> float: return at.x
	deep.level = -0.3
	deep.ripple = func(_at: Vector3, _size: float, _wait: float) -> void: told.ripple += 1
	deep.hush = func(_at: Vector3, _radius: float, _amount: float) -> void: told.hush += 1
	Pond.add(deep)
	var thin := Pond.Body.new(floor_of)
	thin.covers = func(at: Vector3) -> float: return minf(-at.x, 6.0 + at.x)
	thin.deep = false
	Pond.add(thin)
	kit.expect(Pond.at(Vector3.RIGHT * 2) == deep and Pond.at(Vector3.LEFT * 2) == thin and Pond.at(Vector3.LEFT * 9) == null, "两片水各管各的，外面不算水")
	Pond.splash(Vector3.RIGHT * 2, 1.0)
	Pond.hush(Vector3.RIGHT * 2, 1.0)
	Pond.splash(Vector3.LEFT * 2, 1.0)
	Pond.hush(Vector3.LEFT * 2, 1.0)
	kit.expect(told.ripple == 1 and told.hush == 1, "只有踩着的那片水起涟漪、静下来，做不到的跳过")
	var bed := Pond.sow(Vector3.ZERO, 9.0, dyes, 7)
	var grown := func() -> Array: return range(Lilies.STEMS).filter(func(i: int) -> bool: return garden._body[i] != null)
	var right_place := true
	for i: int in grown.call():
		var at: Vector3 = garden._at[i]
		right_place = right_place and Pond.at(at) == garden._body[i] and is_equal_approx(at.y, garden._body[i].level) and (at.x > 0.0) == (garden._body[i] == deep)
	kit.expect(bed > 0 and grown.call().size() > 10 and grown.call().size() <= Lilies.STEMS and right_place, "花只长在水上，高度跟着各自的水面（%d 枝）" % grown.call().size())
	var spots: Array = grown.call().map(func(i: int) -> Vector3: return garden._at[i])
	garden.rest()
	garden._next = 0
	Pond.sow(Vector3.ZERO, 9.0, dyes, 7)
	kit.expect(spots == grown.call().map(func(i: int) -> Vector3: return garden._at[i]), "同一个种子长在同样的地方，用的是自己的随机数")
	Pond.sweep(garden._count, 0, 4.0)
	Pond.sweep(garden._count, 0, 20.0)
	Pond.sweep(garden._count, 1, 20.0)
	kit.expect(garden._until > garden._now and garden._beds.is_empty(), "两道浪扫完，粉蓝都开了")
	sea.queue_free()
	await process_frame
	kit.expect(Pond.bodies() == [thin] and Pond.at(Vector3.RIGHT * 2) == null and grown.call().all(func(i: int) -> bool: return garden._body[i] == thin), "水的主人离场，那片水连同上面的花一起注销")
	floor_of.queue_free()
	await process_frame
	kit.expect(Pond.bodies().is_empty() and grown.call().is_empty(), "全部离场后一片不剩")
	garden.queue_free()
	await process_frame
	kit.expect(Pond.garden == null, "花圃跟着房间一起走")


# --- 复活演出 -----------------------------------------------------------

## 演出时动过的东西：声道上的效果、镜头、人的图层和武器、褪色、正在看的招呼语。
func _marks(room: Node3D) -> Array:
	var actor: Node3D = room.actors[0]
	var layers := actor.find_children("*", "GeometryInstance3D", true, false).map(func(n: GeometryInstance3D) -> int: return n.layers)
	return [range(AudioServer.bus_count).map(func(i: int) -> int: return AudioServer.get_bus_effect_count(i)), room.camera.shot_mix, hash(layers), actor.weapon.visible, room.effects.rebirth.reflection.sheet.visible,
		room.effects.rebirth.muffle.pressed(), room.effects.rebirth.clock]


func _rise() -> void:
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, &"试音乐")
	AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")
	var music := AudioServer.bus_count - 1
	var room: Node3D = load("res://../production/whitebox_room/room.tscn").instantiate()
	room.live = false
	root.add_child(room)
	room.set_physics_process(false)
	await physics_frame
	await physics_frame
	var b: Battle = room.session.battle
	var f := b.fighters[0]
	var steps := func(count: int) -> void:
		for i in count:
			room.advance()
	room.item_sound.listening = true
	tap(room, KEY_F10)
	steps.call(30)
	var calm := _marks(room)
	tap(room, KEY_K)
	steps.call(40)
	var staged := _marks(room)
	kit.expect(b.held and staged[0][music] == 2 and staged[1] > 0.5 and staged[4] and staged[5], "演出中：别的声道压闷，镜头推近，世界褪色")
	var aims: Array = b.foes.map(func(foe: Node3D) -> Vector3: return foe.global_position)
	steps.call(60)
	kit.expect(b.held and aims == b.foes.map(func(foe: Node3D) -> Vector3: return foe.global_position), "演出中敌人一步没动")
	steps.call(60)
	kit.expect(not b.held and f.alive() and room.hud.note != "1P 倒地" and not room.hud.note.contains("倒"), "站起来以后不再写着倒地")
	steps.call(120)
	kit.expect(_marks(room) == calm, "演完：声道、镜头、人的图层和武器都和之前一样")
	var heard: Array = room.item_sound.said.map(func(s: Dictionary) -> String: return s.key)
	var order := ["rise_drop", "rise_under", "rise_touch", "rise_turn", "rise_bloom", "rise_land", "wave_sweet", "wave_salty"]
	kit.expect(heard.filter(func(key: String) -> bool: return key in order) == order, "复活整段和两道浪按顺序响 %s" % [heard])
	# 演到一半重开。
	for step: int in [20, 80, 125]:
		tap(room, KEY_R)
		steps.call(20)
		calm = _marks(room)
		tap(room, KEY_K)
		steps.call(step)
		var midway: bool = b.held and _marks(room) != calm
		tap(room, KEY_R)
		steps.call(2)
		var back := _marks(room)
		kit.expect(midway and not b.held and back[0] == calm[0] and back.slice(2) == calm.slice(2), "第 %d 步重开：声音、画面马上复原" % step)
		steps.call(60)
		kit.expect(_marks(room) == calm, "第 %d 步重开：镜头也平顺回来" % step)
	# 演到一半离开房间。
	tap(room, KEY_K)
	steps.call(70)
	room.queue_free()
	await process_frame
	await process_frame
	kit.expect(AudioServer.get_bus_effect_count(AudioServer.get_bus_index(&"试音乐")) == 0, "演到一半离开房间：音乐的声道也复原")
	AudioServer.remove_bus(AudioServer.get_bus_index(&"试音乐"))


# --- 换别的角色来演 -----------------------------------------------------

## 没有人形骨架的假角色，只有一团模型。steady 是每步自己摆不摆位置，两种都要能演。
class Blob:
	extends Node3D
	var fighter: Node3D
	var steady := false

	func _init(who: Node3D, still: bool) -> void:
		fighter = who
		steady = still
		for tall: float in [0.4, 1.1]:
			var part := MeshInstance3D.new()
			part.mesh = BoxMesh.new()
			part.position.y = tall
			add_child(part)

	func present() -> void:
		if steady and global_position != Vector3.ZERO:
			return
		var ahead := fighter.facing as Vector3
		global_transform = Transform3D(Basis(ahead.cross(Vector3.UP), Vector3.UP, -ahead), fighter.global_position)


## legs、arms、body 各是木叶的几倍。
func frame_of(legs: float, arms: float, body: float) -> Build:
	var out := Build.new()
	var trunk := out.chest_height - out.hip_height
	for key: String in ["hip_height", "thigh", "shin", "ankle"]:
		out.set(key, out.get(key) * legs)
	for key: String in ["upper_arm", "forearm"]:
		out.set(key, out.get(key) * arms)
	for key: String in ["hip_half", "stance_half", "shoulder"]:
		out.set(key, out.get(key) * body)
	out.chest_height = out.hip_height + trunk * body
	return out


func _cast() -> void:
	var pose := Stance.Pose.new()
	Stance.shape(pose, Build.new(), Stance.RISER, 62.0, Transform3D.IDENTITY)
	var reach := pose.wrist[1].y
	for kind: Array in [["木叶", 1.0, 1.0, 1.0], ["高个", 1.35, 1.35, 1.35], ["矮个", 0.7, 0.7, 0.7], ["长腿短手", 1.3, 0.75, 1.0], ["短腿长手", 0.75, 1.3, 1.0]]:
		var build := frame_of(kind[1], kind[2], kind[3])
		var worst := 0.0
		for step in 157:
			Stance.shape(pose, build, Stance.RISER, step, Transform3D.IDENTITY)
			if Stance.along(Stance.RISER.lift, step) <= 0.0:
				for i in 2:
					var foot: Vector3 = Stance.along(Stance.RISER.foot_l if i == 0 else Stance.RISER.foot_r, step)
					worst = maxf(worst, absf(pose.ankle[i].y - build.ankle - foot.y * kind[1]))
		Stance.shape(pose, build, Stance.RISER, 62.0, Transform3D.IDENTITY)
		kit.expect(worst < 0.01 and pose.wrist[1].y < reach * kind[2] + 0.01 and pose.hips.origin.y > build.ankle, "%s：脚一直踩着水面（最多差 %.3f 米），手和木叶一样够向水面（手腕离水 %.3f 米）" % [kind[0], worst, pose.wrist[1].y])
	var room: Node3D = load("res://../production/whitebox_room/room.tscn").instantiate()
	room.live = false
	root.add_child(room)
	room.set_physics_process(false)
	await physics_frame
	await physics_frame
	var f: Node3D = room.session.battle.fighters[0]
	var stage: Node3D = room.effects.rebirth
	tap(room, KEY_F10)
	for kind: Array in [["木叶", 0, 1.0], ["占位角色", 1, 1.0], ["高个子", 1, 1.35], ["矮个子", 1, 0.7]]:
		room._dress(0, kind[1])
		room.actors[0].performer.build = frame_of(kind[2], kind[2], kind[2])
		await _star(room, kind[0], room.actors[0], func() -> void: pass)
		kit.expect(is_equal_approx(stage._twins[0][1].scale(), clampf(kind[2], 0.75, 1.5)), "%s：花和水镜按身高放大 %.2f 倍" % [kind[0], stage._twins[0][1].scale()])
	for steady: bool in [false, true]:
		var blob := Blob.new(f, steady)
		room.add_child(blob)
		stage.actors = [blob]
		await _star(room, "没有骨架、%s的角色" % ("站着不管" if steady else "每步自己摆位置"), blob, blob.present)
		stage.actors = room.actors
		blob.queue_free()
	room.queue_free()
	await process_frame
	await process_frame


## 让 view 从头演到尾，看中间每一段有没有真的动起来，结束后是不是原样。
func _star(room: Node3D, title: String, view: Node3D, own: Callable) -> void:
	var b: Battle = room.session.battle
	var stage: Node3D = room.effects.rebirth
	var go := func(count: int) -> void:
		for i in count:
			own.call()
			room.advance()
	# 多高：人形看肩膀，别的看整个模型。
	var person: bool = view.get("performer") != null
	var high := func() -> float: return view.performer.pose.shoulder[0].y if person else view.global_position.y
	var looks := func() -> Array: return [view.find_children("*", "VisualInstance3D", true, false).map(func(n: VisualInstance3D) -> int: return n.layers), not person or (view.weapon.visible and view._link.visible), Transform3D.IDENTITY if person else view.global_transform]
	tap(room, KEY_R)
	go.call(90)
	var calm: Array = looks.call()
	var stood: float = high.call()
	tap(room, KEY_K)
	go.call(50)
	var twin: Node3D = stage.souls[0].twin.view
	var seen := twin.visible and twin.find_children("*", "VisualInstance3D", true, false).all(func(n: VisualInstance3D) -> bool: return n.layers == Reflection.ECHO)
	while stage.clock < 92:
		go.call(1)
	# 翻过去了：水面上的是倒影，本人在水里。
	var crossed: bool = stage._turned(92.0) > 0.5 and twin.find_children("*", "VisualInstance3D", true, false).all(func(n: VisualInstance3D) -> bool: return n.layers & Reflection.KEPT) \
		and view.find_children("*", "VisualInstance3D", true, false).all(func(n: VisualInstance3D) -> bool: return n.layers == Reflection.ECHO)
	while stage.clock < 120:
		go.call(1)
	var afloat: float = high.call() - stood
	while stage.clock >= 0 and stage.clock < 400:
		go.call(1)
	go.call(60)
	var ended: Array = looks.call()
	# 站起来以后人会转向准星，自己摆位置的再摆一次来对。
	own.call()
	if not person and not view.steady:
		calm[2] = view.global_transform
	kit.expect(seen and crossed and not twin.visible, "%s：倒影先在水里，翻过去以后换它站在水面上" % title)
	kit.expect(afloat > 0.15, "%s：花开时浮起 %.2f 米" % [title, afloat])
	kit.expect(b.fighters[0].alive() and stage.clock == -1 and ended[0] == calm[0] and ended[1] and ended[2].is_equal_approx(calm[2]) and absf(high.call() - stood) < 0.02, "%s：演完后图层、武器、姿势都复原" % title)
