extends SceneTree
## 触发系统的规矩：连锁、信号登记、连续、完美闪避、格挡、站立、击杀与奖励。
## 全部用真实武器在真实战斗里跑。规则见 docs/decisions/2026-12-24-触发系统.md。
const Kit = preload("kit.gd")
const Signals = preload("res://combat/triggers/signal_table.gd")
const Hub = preload("res://combat/triggers/trigger_hub.gd")
const Holder = preload("res://combat/triggers/holder.gd")
const Deed = preload("res://combat/triggers/deed.gd")
const Tags = Kit.Tags
const Battle = Kit.Battle
const UP := Vector3.FORWARD
const PELLET = preload("../items/pellet.tres")
var kit: Kit


func _initialize() -> void:
	kit = Kit.new(self)
	await physics_frame
	await physics_frame
	_chain()
	_inherit()
	_contract()
	_limits()
	_streaks()
	_dodge()
	_block()
	_still()
	_party()
	_kills()
	_restart()
	_details()
	await _walls()
	kit.finish("触发规矩")


# --- 搭建 ---------------------------------------------------------------

## 空场，外加几个只在测试里用的效果。
func field(weapons: Array, gap := 30.0) -> Battle:
	var b := kit.field(weapons, gap)
	b.triggers.add_effect(&"none", false, func(_r: Kit.Rule, _f: RefCounted, _s: int) -> void: pass)
	# 故意写得很马虎的道具：被触发时又报告同一个信号，也不说明来源。
	b.triggers.add_effect(&"echo", true, func(_r: Kit.Rule, f: RefCounted, s: int) -> void: b.triggers.tell(f.kind, s))
	b.triggers.add_effect(&"relay", false, func(r: Kit.Rule, _f: RefCounted, s: int) -> void: b.triggers.tell(StringName("link%d" % int(r.value)), s))
	return b


func give(b: Battle, slot: int, d: Dictionary) -> Holder:
	if d.get("effect") == &"shots" and not d.has("shot"):
		d.shot = PELLET
	return b.triggers.hold(slot, Kit.Rule.make(d))


func times(b: Battle, id: StringName, slot := 0) -> int:
	return b.triggers.held(slot, id).fired


func still_frames(b: Battle) -> Array:
	return b.fighters.map(func(_f: Kit.Fighter) -> Kit.InputFrame: return kit.frame(Vector3.ZERO, UP))


## slot 每 press 步按一次攻击，press 小于 0 不按。返回期间的全部事件。
func go(b: Battle, steps: int, press := -1, move := Vector3.ZERO, slot := 0) -> Array[Dictionary]:
	var log: Array[Dictionary] = []
	for t in steps:
		var frames := still_frames(b)
		frames[slot].attack = press > 0 and t % press == 0
		frames[slot].move = move
		b.step(frames)
		log.append_array(b.events)
	return log


func of(log: Array[Dictionary], kind: StringName) -> Array[Dictionary]:
	return log.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func enemy_shot(b: Battle, at: Vector3, way: Vector3) -> void:
	b._launch(Kit.JIAO.attacks[0].strikes[0].shot, &"foes", at, way)


## 一次外来攻击，走正式的受伤流程。
func strike_player(b: Battle, amount: float) -> void:
	var f := b.fighters[0]
	f.safe = 0
	b.deal(f, f.global_position + Vector3.LEFT, amount, 0.0, 0.0, {"action": 0, "strike": 0, "weapon": 0, "source": &"melee", "owner": null})


# --- 连锁 ---------------------------------------------------------------

func _chain() -> void:
	print("连锁")
	var b := field([Kit.CORN])
	kit.target(b, Vector3(0, 0, -4))
	for id: StringName in [&"A", &"B"]:
		give(b, 0, {"id": id, "on": &"hit", "need": Tags.SHOT, "effect": &"shots"})
	var shot := b._launch(Kit.CORN.recipe.combo[0].strikes[0].shot, &"crew", Vector3(0, 0, -2.5), UP)
	shot.owner = b.fighters[0]
	shot.deed = Deed.new(Tags.of_attack(&"ranged", &"combo"), 77)
	var hits := of(go(b, 200), &"hit").size()
	kit.expect(times(b, &"A") == 2 and times(b, &"B") == 2 and hits == 5, "设计者的例子：武器弹命中 → A1、B1 → B2、A2 → 停。A %d 次、B %d 次、共命中 %d 次" % [times(b, &"A"), times(b, &"B"), hits])
	b.free()

	for i in 6:
		Signals.table[StringName("link%d" % i)] = Signals.RESULT
	b = field([Kit.BAGUETTE])
	for i in 6:
		give(b, 0, {"id": StringName("item%d" % i), "on": StringName("link%d" % i), "effect": &"relay", "value": float((i + 1) % 6)})
	b.triggers.tell(&"link0", 0)
	go(b, 1)
	var each := range(6).map(func(i: int) -> int: return times(b, StringName("item%d" % i)))
	kit.expect(each == [2, 1, 1, 1, 1, 1], "六件不同道具首尾相接：能一路接力，绕回第一件时停下 %s" % [each])
	b.free()
	for i in 6:
		Signals.table.erase(StringName("link%d" % i))

	b = field([Kit.BAGUETTE])
	kit.target(b, Vector3(0, 0, -1.3))
	give(b, 0, {"id": &"D", "on": &"hit", "need": Tags.WEAPON, "effect": &"oil"})
	give(b, 0, {"id": &"E", "on": &"hit", "need": Tags.SHOT, "effect": &"none"})
	give(b, 0, {"id": &"F", "on": &"hit", "need": Tags.WEAPON, "effect": &"shots"})
	give(b, 0, {"id": &"G", "on": &"hit", "need": Tags.SHOT, "target_has": Tags.OIL, "effect": &"none"})
	give(b, 0, {"id": &"H", "on": &"hit", "need": Tags.WEAPON, "target_has": Tags.OIL, "effect": &"strike", "value": 5.0})
	go(b, 1, 1)
	go(b, 90)
	var got := ["D", "E", "F", "G", "H"].map(func(k: String) -> int: return times(b, StringName(k)))
	kit.expect(got == [1, 1, 1, 1, 0], "设计文档的油渍样本 %s，应为 1/1/1/1/0" % [got])
	b.free()

	b = field([Kit.BAGUETTE])
	kit.target(b, Vector3(0, 0, -1.3))
	give(b, 0, {"id": &"bonus", "on": &"hit", "need": Tags.WEAPON, "effect": &"strike", "value": 7.0})
	give(b, 0, {"id": &"echo", "on": &"hit", "need": Tags.FOOD, "effect": &"strike", "value": 3.0})
	var seen := []
	for t in 30:
		var amounts := of(go(b, 1, 1 if t == 0 else -1), &"hit").map(func(e: Dictionary) -> Array: return [e.amount, e.by])
		if not amounts.is_empty():
			seen.append(amounts)
	kit.expect(seen == [[[10.0, &""], [7.0, &"bonus"], [3.0, &"echo"]]], "武器伤害、触发伤害、再触发伤害在同一步出现，且能分清是谁造成的 %s" % [seen])
	b.free()

	var logs := []
	for order: Array in [[0, 1, 2, 3], [3, 1, 0, 2]]:
		b = field([Kit.CORN])
		for i in 4:
			kit.target(b, Vector3(-1.5 + i, 0, -3.0))
		b.fighters[0].hp = 50.0
		var deck := [
			{"id": &"a_oil", "on": &"hit", "need": Tags.WEAPON, "chance": 0.3, "effect": &"oil"},
			{"id": &"b_boom", "on": &"hit", "need": Tags.SHOT, "target_has": Tags.OIL, "wait_ticks": 20, "effect": &"blast", "radius": 1.5, "value": 3.0},
			{"id": &"c_egg", "on": &"attack", "every": 3, "effect": &"shots", "count": 5, "spread_deg": 360.0},
			{"id": &"d_heal", "on": &"hit", "chance": 0.1, "effect": &"heal", "value": 1.0}]
		for i: int in order:
			give(b, 0, deck[i])
		var log := go(b, 400, 6)
		logs.append([deck.map(func(d: Dictionary) -> int: return times(b, d.id)), log.map(func(e: Dictionary) -> Array: return [e.kind, e.get("amount"), e.get("at"), e.get("by")])])
		b.free()
	kit.expect(not logs[0][0].has(0) and logs[0] == logs[1], "换捡取顺序，触发次数 %s 和 %d 条战斗记录完全相同" % [logs[0][0], logs[0][1].size()])


## 写道具的人不标来源，来源也不会丢。
func _inherit() -> void:
	print("来源自动继承")
	var b := field([Kit.BAGUETTE])
	kit.target(b, Vector3(0, 0, -1.3))
	var egg: Resource = PELLET.duplicate()
	egg.burst_shot = PELLET
	egg.burst_count = 6
	egg.blast_radius = 1.0
	egg.blast_damage = 2.0
	give(b, 0, {"id": &"egg", "on": &"hit", "effect": &"shots", "shot": egg})
	var log := go(b, 90, 90)
	var strays := of(log, &"hit").filter(func(e: Dictionary) -> bool: return e.by == &"" and e.amount != 10.0)
	var pellets := of(log, &"hit").filter(func(e: Dictionary) -> bool: return e.by == &"egg")
	kit.expect(strays.is_empty() and pellets.size() >= 2 and times(b, &"egg") == 1, "会爆开的弹丸：直击、爆炸和子弹丸共 %d 次命中都记在道具名下，没有再触发自己" % pellets.size())
	b.free()

	b = field([Kit.BAGUETTE])
	kit.target(b, Vector3(0, 0, -1.3))
	for id: StringName in [&"r1", &"r2"]:
		give(b, 0, {"id": id, "item": &"twin", "on": &"hit", "effect": &"strike", "value": 1.0})
	go(b, 40, 40)
	kit.expect(times(b, &"r1") == 1 and times(b, &"r2") == 1, "一件道具带两条规则：各生效一次，不会互相触发（同一件道具不直接触发自己）")
	b.free()


# --- 登记 ---------------------------------------------------------------

## 以后每加一个信号，这里会自动把它也查一遍。
func _contract() -> void:
	print("登记（下面几条 ERROR 是故意触发的）")
	Signals.table[&"tomorrow_signal"] = Signals.RESULT
	var broken := []
	for kind: StringName in Signals.table:
		var b := field([Kit.BAGUETTE])
		for id: StringName in [&"A", &"B", &"C"]:
			give(b, 0, {"id": id, "on": kind, "effect": &"echo", "portion": 1.0})
		b.triggers.begin(1)
		if Signals.table[kind] == Signals.PULSE:
			b.triggers.pulse(b.triggers.held(0, &"A"))
		else:
			b.triggers.tell(kind, 0)
		b.triggers.settle()
		var sum := times(b, &"A") + times(b, &"B") + times(b, &"C")
		if not b.triggers.idle() or sum > 9 or sum < 1:
			broken.append([kind, sum])
		b.free()
	kit.expect(broken.is_empty(), "%d 个信号（含一个新造的）各放三件互相触发的马虎道具，全部自己停下 %s" % [Signals.table.size(), broken])
	Signals.table.erase(&"tomorrow_signal")

	var b := field([Kit.BAGUETTE])
	b.triggers.tell(&"typo", 0)
	b.triggers.settle()
	kit.expect(b.triggers.refused.get(&"typo") == 1 and b.triggers.idle(), "没登记的信号发不出去，并报错")
	var bad := {
		"奖励信号配了造成攻击的效果": {"id": &"x", "on": &"kill_reward", "effect": &"strike"},
		"听没登记的信号": {"id": &"x", "on": &"typo", "effect": &"gold"},
		"没有这种效果": {"id": &"x", "on": &"hit", "effect": &"typo"},
		"持续信号没填一份多少": {"id": &"x", "on": &"still", "effect": &"gold"},
		"连续条件配在别的信号上": {"id": &"x", "on": &"dodge", "effect": &"gold", "streak": "every", "n": 3}}
	var slipped := bad.keys().filter(func(name: String) -> bool: return give(b, 0, bad[name]) != null)
	kit.expect(slipped.is_empty(), "填错的规则登记时就被拒绝：%s %s" % ["、".join(bad.keys()), slipped])
	give(b, 0, {"id": &"once", "on": &"hit", "effect": &"gold"})
	kit.expect(give(b, 0, {"id": &"once", "on": &"hit", "effect": &"gold"}) == null, "同一名玩家不能重复持有同一条规则")
	b.free()


func _limits() -> void:
	print("保险丝与每步上限")
	var b := field([Kit.CORN])
	for i in 40:
		kit.target(b, Vector3(i % 8 * 0.3 - 1.0, 0, -2.0 - i / 8 * 0.3))
	give(b, 0, {"id": &"many", "on": &"hit", "effect": &"none"})
	var deed := Deed.new(Tags.of_attack(&"ranged", &"combo"), 1)
	for pass_index in 2:
		b.blast(&"crew", Vector3(0, 0, -2.6), 5.0, 1.0, 0.0, 0.0, {"weapon": 1, "source": &"ranged", "owner": b.fighters[0], "deed": deed if pass_index == 0 else Deed.new()})
		b.triggers.settle()
		kit.expect(times(b, &"many") == 30 * (pass_index + 1), "第 %d 次出手打中 40 个敌人：一件道具触发 30 次为止，累计 %d" % [pass_index + 1, times(b, &"many")])
	b.free()

	b = field([Kit.BAGUETTE])
	for i in 9:
		give(b, 0, {"id": StringName("n%d" % i), "on": &"hit", "effect": &"none"})
	for i in 30:
		b.triggers.tell(&"hit", 0)
	var per_step := []
	for t in 5:
		var before := b.triggers.executed
		go(b, 1)
		per_step.append(b.triggers.executed - before)
	kit.expect(per_step == [100, 100, 70, 0, 0], "一步里要执行 270 个效果：每步最多 100 个，其余顺延，一个不少 %s" % [per_step])
	b.free()


# --- 连续 ---------------------------------------------------------------

func _streaks() -> void:
	print("连续攻击与连续命中")
	var b := field([Kit.BAGUETTE])
	kit.target(b, Vector3(0, 0, -1.3))
	for style: String in ["every", "from", "next"]:
		give(b, 0, {"id": StringName(style), "on": &"attack", "streak": style, "n": 4, "effect": &"none"})
	give(b, 0, {"id": &"lasting", "on": &"attack", "streak": "lasting", "n": 120, "effect": &"none"})
	give(b, 0, {"id": &"total", "on": &"attack", "every": 5, "effect": &"none"})
	var fighter := b.fighters[0]
	while fighter.weapon.actions_committed < 12:
		go(b, 6, 6)
	var got := [times(b, &"every"), times(b, &"from"), times(b, &"next")]
	kit.expect(got == [3, 9, 2], "连打 12 次：每 4 次触发 %d 回；第 4 次起每次触发 %d 回；满 4 次后的下一次触发 %d 回" % got)
	kit.expect(times(b, &"lasting") >= 1, "连续攻击每满 2 秒触发，共 %d 回（同一份记录）" % times(b, &"lasting"))
	var run: RefCounted = b._reporter.attack_runs[0].values()[0]
	var hit_run: RefCounted = b._reporter.hit_runs[0].values()[0]
	go(b, 100)
	kit.expect(run.live(b.ticks) >= 12, "停手 1.7 秒：还连着")
	fighter.burn(10.0)
	kit.expect(run.live(b.ticks) >= 12 and fighter.hp == 90.0, "自己烧血：不断")
	fighter.shield = 10.0
	strike_player(b, 10.0)
	kit.expect(run.live(b.ticks) >= 12 and fighter.hp == 90.0, "被打中但护盾全挡住：不断")
	strike_player(b, 15.0)
	kit.expect(run.live(b.ticks) == 0 and hit_run.live(b.ticks) == 0 and fighter.hp == 75.0, "被打中并且掉血：连续攻击、连续命中都断")
	go(b, 40, 20)
	var alive: int = run.live(b.ticks)
	go(b, 185)
	kit.expect(alive >= 1 and run.live(b.ticks) == 0, "超过 3 秒没出手：断")
	var committed := fighter.weapon.actions_committed
	kit.expect(times(b, &"total") == committed / 5 and committed >= 13, "“累计每 5 次”不看连续：%d 次出手触发 %d 回，中间断过也照数" % [committed, times(b, &"total")])
	go(b, 20, 20)
	go(b, 30)
	var linked: int = hit_run.live(b.ticks)
	fighter.global_position = Vector3(0, 0, 20)
	var whiffs := 0
	give(b, 0, {"id": &"whiff", "on": &"whiff", "effect": &"none"})
	go(b, 20, 20)
	go(b, 30)
	whiffs = times(b, &"whiff")
	kit.expect(linked > 0 and hit_run.live(b.ticks) == 0 and run.live(b.ticks) >= 2 and whiffs == 1, "一次出手全部落空：落空信号 %d 次，连续命中断，连续攻击不断" % whiffs)
	b.free()

	b = field([Kit.BAGUETTE])
	kit.target(b, Vector3(0, 0, -1.3))
	give(b, 0, {"id": &"fourth", "on": &"hit", "streak": "every", "n": 2, "effect": &"none"})
	give(b, 0, {"id": &"extra", "on": &"hit", "need": Tags.WEAPON, "effect": &"strike", "value": 1.0})
	while b.fighters[0].weapon.actions_committed < 2:
		go(b, 6, 6)
	go(b, 20)
	kit.expect(times(b, &"extra") == 2 and times(b, &"fourth") == 1, "连续命中只数武器自己打中的：道具补的伤害不推进，也不会让“每 2 次”重复触发")
	b.free()

	b = field([Kit.CORN])
	var log := go(b, 160, 40)
	go(b, 60)
	kit.expect(of(log, &"commit").size() == 4 and b._reporter._swings.is_empty(), "远程出手等弹丸全部飞完才判定落空，之后不留记录")
	b.free()


# --- 完美闪避与格挡 -----------------------------------------------------

func _dodge() -> void:
	print("完美闪避")
	var report := []
	# 闪避开始后第几步，子弹飞到起点那条轨迹上。
	for wait: int in [2, 6, 11, 20, 40]:
		var b := field([Kit.BAGUETTE])
		give(b, 0, {"id": &"perfect", "on": &"perfect_dodge", "effect": &"none"})
		var passed := 0
		for t in 70:
			var f := kit.frame(Vector3.RIGHT if t == 2 else Vector3.ZERO)
			f.dodge = t == 2
			if t == 2 + wait:
				for i in 3:
					enemy_shot(b, Vector3(0.05 * i, 0, -0.5), Vector3.BACK)
			b.step([f])
			passed = maxi(passed, b.shots.filter(func(s: RefCounted) -> bool: return s.at.z > 0.5).size())
		report.append([wait, times(b, &"perfect"), passed, b.fighters[0].hp])
		b.free()
	kit.expect(report.map(func(r: Array) -> int: return r[1]) == [1, 1, 0, 0, 0], "子弹在闪避后第 2/6/11/20/40 步到达原位置，完美闪避 %s 次" % [report.map(func(r: Array) -> int: return r[1])])
	kit.expect(report.all(func(r: Array) -> bool: return r[2] == 3 and r[3] == 100.0), "三发子弹都穿过去、没有消失；一次闪避只算一次完美")

	var late := field([Kit.BAGUETTE])
	give(late, 0, {"id": &"perfect", "on": &"perfect_dodge", "effect": &"none"})
	for t in 40:
		var f := kit.frame(Vector3.RIGHT if t == 2 else Vector3.ZERO)
		f.dodge = t == 2
		if t == 16:
			enemy_shot(late, late.fighters[0].global_position + Vector3(0, 0, -0.5), Vector3.BACK)
		late.step([f])
	kit.expect(times(late, &"perfect") == 0 and late.fighters[0].hp < 100.0, "闪避停下后站在终点中弹：掉血，不算完美闪避")
	late.free()

	# 肉包跳砸第 36 步落地。闪避开始的早晚决定是身体、轨迹还是都没赶上。
	var slams := []
	for early: int in [3, 7, 30]:
		var b := field([Kit.BAGUETTE])
		give(b, 0, {"id": &"perfect", "on": &"perfect_dodge", "effect": &"none"})
		var foe := b.add_foe(Kit.BUN, Vector3(0, 0, -1.6))
		foe.state = foe.State.ROAM
		foe.rest = 0
		var asked := false
		for t in 90:
			var f := kit.frame(Vector3.RIGHT)
			f.dodge = not asked and foe.run != null and foe.run.clock == 36 - early
			f.move = Vector3.RIGHT if f.dodge else Vector3.ZERO
			asked = asked or f.dodge
			b.step([f])
			if foe.state == foe.State.ROAM and asked:
				foe.rest = 999
		slams.append([times(b, &"perfect"), b.fighters[0].hp])
		b.free()
	kit.expect(slams == [[1, 100.0], [1, 100.0], [0, 100.0]], "近身跳砸落地前 3、7、30 步闪开：完美闪避 %s 次，都没受伤" % [slams.map(func(r: Array) -> int: return r[0])])


func _block() -> void:
	print("格挡")
	for item: bool in [false, true]:
		var b := field([Kit.BAGUETTE])
		give(b, 0, {"id": &"block", "on": &"block", "effect": &"none", "grants": "block" if item else "none"})
		give(b, 0, {"id": &"whiff", "on": &"whiff", "effect": &"none"})
		for t in 60:
			var f := kit.frame(Vector3.ZERO, UP)
			f.attack = t == 0
			if t == 0:
				enemy_shot(b, Vector3(0, 0, -1.9), Vector3.BACK * 0.7)
			b.step([f])
		var hurt := b.fighters[0].hp < 100.0
		var got := [times(b, &"block"), times(b, &"whiff"), hurt]
		kit.expect(got == ([1, 0, false] if item else [0, 1, true]), "%s格挡道具：格挡 %d 次，%s，%s" % ["有" if item else "没有", got[0], "中弹" if hurt else "子弹被消灭", "算落空" if got[1] else "碰到子弹不算落空"])
		b.free()


# --- 站立与移动 ---------------------------------------------------------

func _still() -> void:
	print("站立与移动")
	var b := field([Kit.BAGUETTE])
	give(b, 0, {"id": &"still", "on": &"still", "portion": 120.0, "effect": &"none"})
	go(b, 370)
	kit.expect(times(b, &"still") == 3, "站 6 秒，每 2 秒一次，共 %d 次" % times(b, &"still"))
	b.free()
	var cases := {
		"原地连打（带上步）": [1, func(_b: Battle, t: int, f: Kit.InputFrame) -> void: f.attack = t % 6 == 0],
		"传送带带着走": [1, func(b: Battle, _t: int, _f: Kit.InputFrame) -> void: b.travel(b.fighters[0], Vector3.RIGHT * 0.02)],
		"中途走一步": [0, func(_b: Battle, t: int, f: Kit.InputFrame) -> void: f.move = Vector3.RIGHT if t == 60 else Vector3.ZERO],
		"边打边按着方向": [0, func(_b: Battle, t: int, f: Kit.InputFrame) -> void:
			f.attack = t % 6 == 0
			f.move = Vector3.RIGHT if t > 60 and t < 70 else Vector3.ZERO],
		"中途闪避": [0, func(_b: Battle, t: int, f: Kit.InputFrame) -> void: f.dodge = t == 60],
		"中途被敌人击退": [0, func(b: Battle, t: int, _f: Kit.InputFrame) -> void:
			if t == 60:
				b.deal(b.fighters[0], Vector3.LEFT, 1.0, 0.3, 0.0, {"weapon": 0, "source": &"melee", "owner": null})]}
	for name: String in cases:
		b = field([Kit.BAGUETTE])
		give(b, 0, {"id": &"still", "on": &"still", "portion": 120.0, "effect": &"none"})
		give(b, 0, {"id": &"far", "on": &"moved_far", "portion": 0.5, "effect": &"none"})
		for t in 125:
			var f := kit.frame(Vector3.ZERO, UP)
			cases[name][1].call(b, t, f)
			b.step([f])
		var moved := b.fighters[0].global_position.length()
		kit.expect(times(b, &"still") == cases[name][0] and (times(b, &"far") > 0) == (name == "中途闪避"), "%s（位移 %.2f 米）：%s，自己走的路每 0.5 米触发 %d 次" % [name, moved, "仍算站立" if cases[name][0] else "重新计时", times(b, &"far")])
		b.free()
	b = field([Kit.BAGUETTE])
	give(b, 0, {"id": &"far", "on": &"moved_far", "portion": 5.0, "effect": &"shots"})
	go(b, 600, -1, Vector3.RIGHT)
	var far := b.fighters[0].global_position.length()
	kit.expect(times(b, &"far") == int(far / 5.0) and times(b, &"far") >= 4, "一直走 %.1f 米不停，每 5 米一次，共 %d 次，没有被次数限制拦住" % [far, times(b, &"far")])
	b.free()


# --- 多人 ---------------------------------------------------------------

func _party() -> void:
	print("多人")
	var b := field([Kit.BAGUETTE, Kit.CORN])
	kit.target(b, Vector3(0, 0, -1.3))
	kit.target(b, Vector3(30, 0, -3.0))
	give(b, 1, {"id": &"same", "on": &"hit", "need": Tags.WEAPON, "effect": &"none"})
	give(b, 1, {"id": &"friend", "on": &"hit", "need": Tags.WEAPON, "whose": "others", "effect": &"none"})
	go(b, 60, 60)
	kit.expect(times(b, &"same", 1) == 0 and times(b, &"friend", 1) == 1, "1P 命中：2P 的“我命中”不动，“队友命中”触发一次")
	b.free()


# --- 击杀与奖励 ---------------------------------------------------------

func _foe(b: Battle, practice: bool, hp: float) -> Node3D:
	var foe := b.add_foe(Kit.Items.DUMMY, Vector3(0, 0, -1.3)) if practice else kit.target(b, Vector3(0, 0, -1.3))
	foe.state = foe.State.ROAM
	foe.hp = hp
	return foe


func _kills() -> void:
	print("击杀与奖励")
	for practice: bool in [false, true]:
		var b := field([Kit.BAGUETTE])
		# 武器 10，A1 与 B1 各 1，剩下的由只出效果的 A2 或 B2 打掉。
		_foe(b, practice, 12.5)
		for id: StringName in [&"A", &"B"]:
			give(b, 0, {"id": id, "on": &"hit", "effect": &"strike", "value": 1.0})
		give(b, 0, {"id": &"boom", "on": &"kill", "effect": &"none"})
		give(b, 0, {"id": &"coin", "on": &"kill_reward", "effect": &"gold", "value": 5.0})
		give(b, 0, {"id": &"after_coin", "on": &"kill_reward", "effect": &"echo"})
		give(b, 0, {"id": &"leech", "on": &"hit", "need": Tags.WEAPON, "effect": &"heal", "value": 1.0})
		var fighter := b.fighters[0]
		fighter.hp = 50.0
		var left := -1
		for t in 40:
			go(b, 1, 1 if t == 0 else -1)
			if left < 0 and not b.events.filter(func(e: Dictionary) -> bool: return e.kind == &"hit").is_empty():
				left = b.foes.size()
		var chain := times(b, &"A") + times(b, &"B")
		if practice:
			kit.expect(chain >= 3 and fighter.gold == 0 and fighter.hp == 50.0, "木桩被打死：金币 %d，命中回血也不给" % fighter.gold)
		else:
			kit.expect(chain >= 3 and times(b, &"boom") == 0 and fighter.gold == 5 and times(b, &"after_coin") == 1 and fighter.hp == 51.0, "只出效果的道具收尾：金币 +%d，“击杀时爆炸”不触发，奖励不会引出循环" % fighter.gold)
			kit.expect(left == 0, "触发打死的敌人当步就清掉")
		b.free()
	for practice: bool in [false, true]:
		var b := field([Kit.BAGUETTE])
		_foe(b, practice, 5.0)
		give(b, 0, {"id": &"boom", "on": &"kill", "effect": &"none"})
		give(b, 0, {"id": &"coin", "on": &"kill_reward", "effect": &"gold", "value": 5.0})
		go(b, 40, 40)
		kit.expect(times(b, &"boom") == 1 and b.fighters[0].gold == (0 if practice else 5), "武器直接打死%s：“击杀时爆炸”触发，金币 +%d" % ["木桩" if practice else "敌人", b.fighters[0].gold])
		b.free()
	var b := field([Kit.BAGUETTE])
	_foe(b, true, 100.0)
	# 打木桩引出的爆炸波及旁边的真敌人。
	kit.target(b, Vector3(3.2, 0, -1.3), 1.0)
	give(b, 0, {"id": &"boom", "on": &"hit", "need": Tags.WEAPON, "effect": &"blast", "radius": 3.0, "value": 5.0})
	give(b, 0, {"id": &"coin", "on": &"kill_reward", "effect": &"gold", "value": 5.0})
	go(b, 40, 40)
	kit.expect(b.foes.size() == 1 and b.fighters[0].gold == 0, "由打木桩引出的爆炸炸死真敌人：也不给金币")
	b.free()


func _restart() -> void:
	print("重新开局")
	var b := field([Kit.BAGUETTE])
	kit.target(b, Vector3(0, 0, -1.3))
	give(b, 0, {"id": &"third", "on": &"attack", "every": 3, "effect": &"none"})
	give(b, 0, {"id": &"luck", "on": &"hit", "chance": 0.5, "effect": &"none"})
	var rounds := []
	for pass_index in 2:
		var fighter := b.fighters[0]
		fighter.relocate(Vector3.ZERO, 0)
		fighter.weapon = Kit.WeaponInstance.new(Kit.BAGUETTE)
		go(b, 200, 6)
		rounds.append([times(b, &"third"), times(b, &"luck")])
		b.reset()
		fighter.run = null
		fighter.revive(1.0, 0)
		kit.target(b, Vector3(0, 0, -1.3))
	kit.expect(rounds[0] == rounds[1] and rounds[0][1] > 0, "道具还在，计数和随机数回到起点，两遍触发次数相同 %s" % [rounds])
	b.triggers.drop(0, &"third")
	kit.expect(b.triggers.held(0, &"third") == null and b.triggers.holdings(0).size() == 1, "收回一条规则后不再持有")
	b.free()


## 实现时补定的细节，见决策记录“工程取舍”后半段。
func _details() -> void:
	print("补定的细节")
	var b := field([Kit.BAGUETTE, Kit.BAGUETTE])
	kit.target(b, Vector3(0, 0, -1.3))
	b.fighters[1].global_position = Vector3(0, 0, 20)
	give(b, 0, {"id": &"twin", "on": &"hit", "need": Tags.WEAPON, "effect": &"strike", "value": 1.0})
	give(b, 1, {"id": &"twin", "on": &"hit", "need": Tags.WEAPON, "whose": "others", "effect": &"strike", "value": 1.0})
	var firsts := {}
	for e in of(go(b, 40, 40), &"trigger"):
		if not firsts.has(e.slot):
			firsts[e.slot] = e.chains
	kit.expect(firsts == {0: true, 1: true}, "两名玩家拿同名道具：同一次出手里各记各的账，都还能接着触发 %s" % [firsts])
	b.free()

	b = field([Kit.BAGUETTE])
	for i in 3:
		kit.target(b, Vector3(-0.5 + 0.5 * i, 0, -1.2))
	give(b, 0, {"id": &"third", "on": &"hit", "streak": "every", "n": 3, "effect": &"none"})
	var struck := of(go(b, 40, 40), &"hit").size()
	kit.expect(struck == 3 and times(b, &"third") == 1, "一次扫到 %d 个敌人：连续命中加 %d，“每 3 次”触发 %d 回" % [struck, struck, times(b, &"third")])
	b.free()

	var report := []
	for wait: int in [6, 30]:
		b = field([Kit.BAGUETTE])
		give(b, 0, {"id": &"perfect", "on": &"perfect_dodge", "effect": &"none"})
		for t in 60:
			var f := kit.frame(Vector3.RIGHT if t == 2 else Vector3.ZERO)
			f.dodge = t == 2
			if t == 2 + wait:
				b.blast(&"foes", Vector3.ZERO, 0.4, 5.0, 0.0, 0.0, {"weapon": 0, "source": &"ranged", "owner": null})
			b.step([f])
		report.append([times(b, &"perfect"), b.fighters[0].hp])
		b.free()
	kit.expect(report == [[1, 100.0], [0, 100.0]], "敌方爆炸在闪避后第 6、30 步炸在原位置：完美闪避 %s 次" % [report.map(func(r: Array) -> int: return r[0])])

	b = field([Kit.BAGUETTE])
	give(b, 0, {"id": &"far", "on": &"moved_far", "portion": 0.5, "effect": &"none"})
	go(b, 300, 6, Vector3.RIGHT)
	kit.expect(times(b, &"far") >= 1, "一直按着方向连打 5 秒：走出来的路照样累计，每 0.5 米触发 %d 次" % times(b, &"far"))
	b.free()


# --- 墙 -----------------------------------------------------------------

func _walls() -> void:
	print("弹丸、爆炸与墙")
	var s := kit.open([Kit.CORN])
	await physics_frame
	await physics_frame
	var b := s.battle
	var fast: Resource = PELLET.duplicate()
	fast.speed = 30.0
	fast.life_ticks = 200
	fast.radius = 0.05
	var room := s.rooms[0]
	room._set_blocked(true)
	await physics_frame
	var outside := 0
	for i in 720:
		b._launch(fast, &"crew", Vector3(-1 + i % 5, 0, -13 + i % 3), UP.rotated(Vector3.UP, TAU * i / 720.0)).owner = b.fighters[0]
	for t in 100:
		b.step([null])
		for shot in b.shots:
			outside += 0 if room.contains(shot.at) else 1
	kit.expect(outside == 0 and b.shots.is_empty(), "720 枚每秒 30 米的弹丸朝四面八方射出，没有一枚穿出房间")
	# 弹丸正朝开着的门飞，门在半路关上。
	room._set_blocked(false)
	await physics_frame
	var leaked := {}
	for closing: bool in [false, true]:
		b.shots.clear()
		b._launch(fast, &"crew", room.doors[0].at + room.doors[0].inward * 6.0, -room.doors[0].inward).owner = b.fighters[0]
		leaked[closing] = false
		for t in 30:
			if closing and t == 5:
				room._set_blocked(true)
			b.step([null])
			for shot in b.shots:
				leaked[closing] = leaked[closing] or not room.contains(shot.at)
	kit.expect(leaked == {false: true, true: false}, "门开着能飞出去；飞到半路关门，会被挡住")
	# 墙两侧各站一个敌人。
	var near := kit.target(b, Vector3(-8, 0, -4.2))
	var far := kit.target(b, Vector3(-8, 0, -2.2))
	b.blast(&"crew", Vector3(-8, 0, -4.6), 4.0, 5.0, 0.0, 0.0, {"weapon": 0, "source": &"food", "owner": b.fighters[0]})
	kit.expect(near.hp < 1e6 and far.hp == 1e6, "爆炸不会隔着墙炸到人")
	# 顶着墙一直走。
	b.reset()
	var walker := b.fighters[0]
	walker.relocate(Vector3(-8, 0, -4.6), 0)
	b.triggers.hold(0, Kit.Rule.make({"id": &"far", "on": &"moved_far", "portion": 0.5, "effect": &"gold", "value": 1.0}))
	for t in 120:
		await physics_frame
		b.step([kit.frame(Vector3.BACK, Vector3.BACK)])
	var gone := walker.global_position.distance_to(Vector3(-8, 0, -4.6))
	var counted := b.triggers.held(0, &"far").fired
	kit.expect(gone < 2.0 and counted <= int(gone / 0.5), "顶着墙走 2 秒：只前进 %.2f 米，每 0.5 米只触发 %d 次" % [gone, counted])
	walker.gold = 7
	s.restart()
	kit.expect(walker.gold == 0 and b.triggers.held(0, &"far") != null, "整局重来：金币清零，道具保留")
	kit.close(s)
