extends SceneTree
## 地上的红色预警只在出手前播完，一出手就收掉，把地面留给攻击特效。所有敌人的每一招都查。只算参数，不出图。

const Kit = preload("kit.gd")
const Foe = preload("res://combat/foe.gd")
const StrikeDef = preload("res://combat/data/strike_def.gd")
const FoeView = preload("../view/foe_view.gd")
const Effects = preload("../view/effects_view.gd")
const Models = preload("../view/models.gd")
const DEFS := ["bun", "chocolate", "ice", "jiao", "lasagna", "milk", "soy", "stick", "tea", "egg", "guokui", "douhua", "salty_douhua", "roujiamo", "chunjuan", "tangsanjiao", "qingtuan", "qingtuan_bowl", "xiao_qingtuan"]
## 波跟在砸地后面，提示随砸地那一下播完；水镜花生的红圈在水面上，等它冒出来才算出手；叫小的出来不伤人。
const APART := [StrikeDef.Shape.WAVE, StrikeDef.Shape.SEED, StrikeDef.Shape.SUMMON]
const S := Foe.State

var kit := Kit.new(self)


func _initialize() -> void:
	await physics_frame
	for id: String in DEFS:
		var def: Resource = load("res://combat/content/%s.tres" % id)
		for index in def.attacks.size():
			_one(def, index)
	Models.forget()
	kit.finish("出手就收预警")


func _one(def: Resource, index: int) -> void:
	var b := kit.field([Kit.BAGUETTE])
	b.fighters[0].hp = 1e9
	# 首领能直接点招；别的敌人只留这一招，让它自己走到出手。
	var move: Resource = def.attacks[index]
	if not def.id in [&"qingtuan", &"qingtuan_bowl", &"xiao_qingtuan"]:
		def = def.duplicate()
		def.attacks = def.attacks.slice(index, index + 1)
	var foe := b.add_foe(def, Vector3.FORWARD * minf(def.attack_range - 0.2, 3.0))
	var view := FoeView.new()
	var effects := Effects.new()
	b.add_child(view)
	b.add_child(effects)
	effects.setup(b)
	view.setup(foe)
	foe.state = S.ROAM
	foe.state_ticks = 0
	foe.rest = 0
	if foe.has_method("_begin"):
		foe._begin(move)
	for i in 200:
		if foe.run != null:
			break
		b.step([])
		view.present(Kit.Battle.DT)
	# 每一次出手的时刻。
	var opens := []
	for strike: Resource in move.strikes:
		if strike.shape in APART:
			continue
		var at: int = strike.open_tick
		opens.append(at)
		while strike.every_ticks >= FoeView.AGAIN and at + strike.every_ticks <= strike.close_tick:
			at += strike.every_ticks
			opens.append(at)
	var warned := 0
	var late := []
	var done := -1
	var ahead := {}
	while foe.run != null and foe.run.clock >= done and foe.run.clock < move.total_ticks:
		var clock := foe.run.clock
		done = maxi(done, clock)
		b.fighters[0].hp = 1e9
		b.step([])
		view.present(Kit.Battle.DT)
		effects.present(Kit.Battle.DT)
		if foe.run == null or foe.run.clock == clock:
			continue
		clock = foe.run.clock
		var red := _red(view, effects)
		# 鲜奶锁定方向以后就不画了，所以往前看二十步。
		for at: int in opens:
			if red != "" and clock < at and clock >= at - 20:
				ahead[at] = true
		warned = ahead.size()
		# 刚出手的六步里在淡出。之后到下一次预警开始前，地上不许有红。
		var last: int = opens.filter(func(at: int) -> bool: return at <= clock).max() if opens.any(func(at: int) -> bool: return at <= clock) else -1
		var last_one: bool = last == opens.max()
		if red != "" and last >= 0 and (clock == last + 6 or last_one and clock > last + 6):
			late.append([clock, red])
	kit.expect(warned == opens.size() and late.is_empty(), "%s 第 %d 招：出手 %d 次，每次之前都有预警，出手后收干净 %s" % [def.id, index, opens.size(), late.slice(0, 3)])
	b.free()


## 地上现在亮着的红色预警，没有就是空的。
func _red(view: Node3D, effects: Node3D) -> String:
	if view._warn.visible:
		return "预警圈"
	var marks: RefCounted = view._actor.get("marks") if view._actor != null else null
	if marks != null:
		for key: String in ["spot", "halo", "strip", "fan"]:
			if marks.get(key) != null and marks.get(key).visible:
				return key
	var own: Variant = view._actor.get("red") if view._actor != null else null
	if own is Array and own.any(func(mesh: MeshInstance3D) -> bool: return mesh.visible):
		return "自己画的"
	if view._actor != null and view._actor.get("pour") != null and view._actor.pour.fan.visible:
		return "扇面"
	for i in effects._marked:
		if effects._marks[i].visible and effects._marks[i].material_override.shader == Effects.WARNING:
			return "弹丸落点"
	return ""
