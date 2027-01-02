extends SceneTree

const Kit = preload("kit.gd")
const Battle = Kit.Battle
const ICE = preload("res://combat/content/ice.tres")
const BRICK = preload("res://combat/content/chocolate.tres")
const PELLET = preload("../items/pellet.tres")
const ITEMS := "res://combat/content/items/"
var kit: Kit


func _initialize() -> void:
	kit = Kit.new(self)
	await physics_frame
	for id in ["layers", "snow", "chocolate", "pearl"]:
		if not ResourceLoader.exists(ITEMS + id + ".tres"):
			kit.expect(false, "缺道具 " + id)
	if not kit.failures:
		_transfer()
		_snow()
		_volley()
		_tail()
		_pearl()
	kit.finish("商场四道具")


func give(b: Battle, id: String, chance := 1.0, slot := 0):
	var r: Kit.Rule = load(ITEMS + id + ".tres").duplicate()
	kit.expect(r.label != "" and r.description != "" and r.hint != "" and r.chance == {"layers": 0.1, "snow": 0.1, "chocolate": 1.0, "pearl": 0.13}[id], id + " 三项文案与概率")
	r.chance = chance
	return b.triggers.hold(slot, r)


func hurt(b: Battle) -> void:
	b.deal(b.fighters[0], Vector3.LEFT, 9, 0, 0, {"safe_ticks": 17})
	b.triggers.settle()


func _transfer() -> void:
	var b := kit.field([Kit.BAGUETTE])
	var f := b.fighters[0]
	give(b, "layers")
	for kind in [&"hit", &"kill", &"kill_reward", &"struck", &"wounded"]:
		b.triggers.hold(0, Kit.Rule.make({"id": kind, "on": kind, "effect": &"gold", "value": 1.0}))
	hurt(b)
	kit.expect(f.hp == 91 and f.safe == 17, "没有目标照常扣血")
	var dummy = kit.target(b, Vector3.RIGHT * 2, 8)
	dummy.def.practice = true
	var real = kit.target(b, Vector3.LEFT * 2, 6)
	hurt(b)
	f.safe = 0
	f.shield = 12
	hurt(b)
	kit.expect(f.shield == 3 and real.hp == 6, "保护和全盾都不转移")
	f.safe = 0
	b._reporter.hits_of(0, f.weapon.id).landed = 3
	hurt(b)
	kit.expect(f.hp == 91 and f.safe == 17 and real.hp == 0 and dummy.hp == 8 and b.layers(f) == 3, "盾后伤害转给真敌，保留连续和本次保护")
	kit.expect(f.gold == 5 and b.triggers.held(0, &"struck").fired == 3 and b.triggers.held(0, &"wounded").fired == 1, "只记受击和击杀奖励，不生额外连锁")
	f.safe = 0
	hurt(b)
	kit.expect(dummy.hp == 0 and f.gold == 6 and b.triggers.held(0, &"kill_reward").fired == 1, "木桩兜底但不给奖励")
	var eligible = kit.target(b, Vector3.LEFT * 4, 25)
	f.hp = 1
	f.safe = 0
	hurt(b)
	kit.expect(f.hp == 1 and eligible.hp == 16, "致死攻击按盾后伤害转移，不按玩家剩余血量截断")
	var mixed: Kit.Rule = load(ITEMS + "layers.tres").duplicate()
	mixed.on = &"wounded"
	kit.expect(b.triggers.problem(mixed) != "", "事前改写不能再注册为触发信号")
	b.free()


func dodge() -> Kit.InputFrame:
	var frame := kit.frame(Vector3.RIGHT)
	frame.dodge = true
	return frame


func _snow() -> void:
	for rank in 3:
		var b := kit.field([Kit.BAGUETTE])
		give(b, "snow")
		var other = kit.target(b, Vector3.RIGHT * 3, 200)
		other.hp = 50
		var foe = kit.target(b, Vector3.RIGHT * 7, 100)
		foe.def.rank = rank
		b.step([dodge()])
		b.fighters[0].weapon = Kit.WeaponInstance.new(Kit.CORN)
		kit.expect(b.shots.size() == 1 and b.shots[0].def.arc_height > 0, "闪避高抛一颗雪球")
		for i in b.shots[0].life:
			b.step([])
		var duration: int = [240, 120, 0][rank]
		kit.expect(foe.hp == 85 and other.hp == 50 and foe.frozen == duration and b.patches.is_empty(), "按当前生命选敌，法棍 15，冻结 %d 步，不铺冰" % duration)
		b.step([])
		foe.freeze()
		kit.expect(foe.frozen == duration, "重冻只刷新")
		b.free()
	var b := kit.field([Kit.BAGUETTE])
	var top := b.add_foe(ICE, Vector3.RIGHT * 2)
	top.state = top.State.ROAM
	top.rest = 0
	for i in 65:
		b.step([])
	kit.expect(top.contact_active(), "冻结前陀螺已展开")
	top.freeze()
	var at := top.global_position
	for i in 240:
		b.step([])
	kit.expect(not top.contact_active() and top.run == null and top.global_position == at and top.frozen == 0 and not b.patches.is_empty(), "打断陀螺、收回碰撞、保留原冰轨")
	b.free()
	b = kit.field([Kit.CORN])
	give(b, "snow")
	var gone = kit.target(b, Vector3.LEFT * 3, 90)
	var survivor = kit.target(b, Vector3.LEFT * 3.8, 80)
	b.step([dodge()])
	gone.hp = 0
	for i in 40:
		b.step([])
	kit.expect(b.shots.is_empty() and survivor.hp == 80 and survivor.frozen == 0, "原目标提前死亡时落空，不改打邻居")
	b.step([dodge()])
	for i in 36:
		b.step([])
	kit.expect(survivor.hp == 42.0 and survivor.frozen == 240, "玉米雪球 37.5，取整打 38")
	b.free()


func _volley() -> void:
	var b := kit.field([Kit.BAGUETTE])
	var h = give(b, "chocolate")
	var targets := []
	for i in [4, 3, 2, 1]:
		targets.append(kit.target(b, Vector3.FORWARD * i * 2, 100))
	var bomb := Kit.CORN.recipe.charge.strikes[0].shot
	var bad := b._launch(bomb, &"foes", Vector3.ZERO, Vector3.RIGHT)
	b.step([dodge()])
	kit.expect(bad.over and b.shots.size() == 1 and b.shots[0].team == &"crew" and h.fired == 1, "湮灭炸弹不爆炸不分裂")
	var first := b.shots[0]
	var extra := b._launch(PELLET, &"foes", Vector3.RIGHT * 0.6, Vector3.RIGHT)
	var ghost := b._launch(BRICK.death_shot, &"foes", Vector3.RIGHT * 0.6, Vector3.RIGHT)
	ghost.warning = 0
	b.step([])
	kit.expect(extra.over and not ghost.over and h.fired == 1 and b.shots.size() == 3, "同闪第二颗也转换，冲锋幻影不转")
	b.shots.assign([first])
	for i in 12:
		b.step([])
	var late := b._launch(PELLET, &"foes", Vector3.RIGHT * 1.8, Vector3.FORWARD)
	b.step([])
	kit.expect(late.over and h.fired == 1, "闪避结束后仍能转换轨迹上的弹")
	b.shots.assign([first])
	for i in 25:
		b.step([])
	kit.expect(targets.map(func(t): return t.hp) == [100.0, 91.0, 91.0, 91.0], "法棍幻影只打沿途前三个，各 9")
	b.fighters[0].weapon = Kit.WeaponInstance.new(Kit.CORN)
	var blocked := b._launch(PELLET, &"foes", b.fighters[0].global_position, Vector3.RIGHT)
	b.step([dodge()])
	kit.expect(not blocked.over and h.fired == 1, "换武器不绕过冷却")
	while b.ticks < 360:
		b.step([])
	b._launch(PELLET, &"foes", b.fighters[0].global_position, Vector3.RIGHT)
	b.step([dodge()])
	kit.expect(h.fired == 2, "第 360 步重新可用")
	for i in 31:
		b.step([])
	kit.expect(targets[3].hp == 68.0, "切换玉米，幻影 22.5，取整打 23")
	b.free()


func _tail() -> void:
	var b := kit.field([Kit.BAGUETTE, Kit.CORN])
	var h = give(b, "chocolate")
	var other = give(b, "chocolate", 1.0, 1)
	var f := b.fighters[0]
	var aim = kit.target(b, Vector3.FORWARD * 7)
	kit.target(b, Vector3.BACK * 10)
	b.step([dodge()])
	b.blast(&"foes", f.global_position, 1, 5, 0, 0, {})
	kit.expect(h.fired == 0 and b.shots.is_empty(), "爆炸完闪不消耗转弹")
	for i in f.def.dodge_ticks - 1:
		b.step([])
	var path := Vector3.RIGHT * 1.8
	for i in 8:
		b.step([])
	var a := b._launch(PELLET, &"foes", path, Vector3.FORWARD)
	var d := b._launch(PELLET, &"foes", path, Vector3.BACK)
	b._launch(PELLET, &"foes", b.fighters[1].global_position, Vector3.RIGHT)
	b.step([null, dodge()])
	kit.expect(a.over and d.over and h.fired == 1 and other.fired == 1, "结束后第 9 步同闪多弹，两个玩家冷却独立")
	kit.expect(b.shots.size() == 3 and b.shots[0].flight.z < 0 and b.shots[1].flight.z > 0 and b.shots[2].power == 22.5, "最近目标优先分散；玉米幻影伤害 22.5")
	var way := b.shots[0].flight
	aim.position += Vector3.RIGHT * 3
	var expired := b._launch(PELLET, &"foes", path, Vector3.FORWARD)
	b.step([])
	kit.expect(not expired.over and b.shots[0].flight == way, "结束后第 10 步不再转换，已发幻影不追踪")
	b.free()


func _pearl() -> void:
	var b := kit.field([Kit.CORN, Kit.CORN])
	var h = give(b, "pearl", 0.13)
	var bomb := Kit.CORN.recipe.charge.strikes[0].shot
	var roll := func():
		return b.fan(b.fighters[0], bomb, 0, 80, 60, Vector3.FORWARD).map(func(s): return s.def.look == &"pearl")
	var first: Array = roll.call()
	b.reset()
	kit.expect(first.has(true) and first.has(false) and first == roll.call(), "逐弹独立，重开可重放")
	b.reset()
	h.rule.chance = 1.0
	var pearl := b.fan(b.fighters[0], bomb, 0, 1, 0, Vector3.FORWARD)[0]
	kit.expect(pearl.def.radius == bomb.radius * 1.5 and pearl.def.damage == bomb.damage * 1.5 and pearl.def.blast_damage == bomb.blast_damage * 1.5 and pearl.def.blast_radius == bomb.blast_radius and pearl.def.burst_count == bomb.burst_count, "直径与直击、爆伤都乘 1.5，范围与分裂不变")
	kit.expect(pearl.cause == null and b.triggers.idle() and b.fan(b.fighters[1], bomb, 0, 1, 0, Vector3.FORWARD)[0].def == bomb, "不产生触发、不污染队友")
	b.shots.assign([pearl])
	var direct = kit.target(b, Vector3.FORWARD, 100)
	var nearby = kit.target(b, Vector3.LEFT * 1.4, 100)
	b.step([])
	kit.expect(direct.hp == 88 and nearby.hp == 76, "实弹直击 12、旁人爆伤 24，不双算")
	kit.expect(b.shots.size() == 10 and b.shots.all(func(s): return s.def.damage == 6 and s.power == 1.0), "分裂子弹独立改写，不叠乘父弹倍率")
	h.rule.chance = 0.0
	kit.expect(b.fan(b.fighters[0], bomb, 0, 1, 0, Vector3.FORWARD)[0].def == bomb, "零概率保留原弹")
	b.triggers.drop(0, h.rule.id)
	kit.expect(b.fan(b.fighters[0], bomb, 0, 1, 0, Vector3.FORWARD)[0].def == bomb, "卸下后恢复原弹")
	b.free()
