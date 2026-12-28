extends SceneTree
## 招式对账：把现有全部连招、蓄力、技能、调味料和九种敌人的攻击各演一遍，
## 逐步记下位置、朝向、血量、飞行物、事件，以及武器和三套角色姿势，数字一位不差地存起来。
## 改战斗或动作代码之前 record，改完 compare，旧招式必须逐步相同。
## godot --headless --fixed-fps 60 --path turkon --script <本文件> -- record=<目录> part=0/4
## godot --headless --fixed-fps 60 --path turkon --script <本文件> -- compare=<目录> part=0/4
## 加 rules 就只记规则、不记姿势：有意换身体动作、但判定不许变时用。
## 记录只在同一台电脑上对比，不进仓库。

const Kit = preload("kit.gd")
const ActorView = preload("../view/actor_view.gd")
const FoeView = preload("../view/foe_view.gd")
const Sauces = preload("res://combat/content/sauces/all.gd")
const PRACTICE = preload("../items/practice.tres")
const FOES := ["bun", "jiao", "milk", "soy", "stick", "lasagna", "ice", "chocolate", "tea"]
const SETS := [[], [0], [1], [2], [3], [0, 1, 3], [2, 0, 1]]
const DT := 1.0 / 60.0

var kit: Kit
var _nums := PackedFloat32Array()
var _words := PackedStringArray()
var _only_rules := false


func _initialize() -> void:
	kit = Kit.new(self)
	await process_frame
	var options := {}
	for option in OS.get_cmdline_user_args():
		var pair := option.split("=")
		options[pair[0]] = pair[1] if pair.size() > 1 else ""
	_only_rules = options.has("rules")
	var share: PackedStringArray = options.get("part", "0/1").split("/")
	var jobs := []
	for weapon: Resource in [Kit.BAGUETTE, Kit.CORN]:
		for list: Array in SETS:
			jobs.append(["%s %s" % [weapon.id, list], _player.bind(weapon, list)])
	for key: String in FOES:
		jobs.append(["敌人 %s" % key, _foe.bind(key)])
	var hits := 0
	var seen := {}
	for i in jobs.size():
		if i % int(share[1]) != int(share[0]):
			continue
		_nums = PackedFloat32Array()
		_words = PackedStringArray()
		await jobs[i][1].call()
		var file: String = "%s/%02d.dat" % [options.get("record", options.get("compare")), i]
		for word in _words:
			hits += int(word.contains(" hit "))
			if word.contains("出手"):
				seen[word.get_slice(" ", 2)] = true
		if options.has("record"):
			var out := FileAccess.open(file, FileAccess.WRITE)
			out.store_var([_nums, _words])
			out.close()
			print("  录下 %s：%d 个数，%d 条事件" % [jobs[i][0], _nums.size(), _words.size()])
			continue
		var was: Array = FileAccess.open(file, FileAccess.READ).get_var()
		var off := -1
		for k in mini(_nums.size(), was[0].size()):
			if _nums[k] != was[0][k]:
				off = k
				break
		var word_off := -1
		for k in mini(_words.size(), was[1].size()):
			if _words[k] != was[1][k]:
				word_off = k
				break
		var same: bool = off < 0 and word_off < 0 and _nums.size() == was[0].size() and _words.size() == was[1].size()
		kit.expect(same, "%s：%d 个数、%d 条事件与改之前逐步相同%s" % [jobs[i][0], _nums.size(), _words.size(),
			"" if same else "。第一处不同：数 %d，事件 %s → %s" % [off, was[1][word_off] if word_off >= 0 else "", _words[word_off] if word_off >= 0 else ""]])
	print("共 %d 次命中记录；出过的招：%s" % [hits, "、".join(seen.keys())])
	kit.finish("招式对账")


func _v(at: Vector3) -> void:
	_nums.append(at.x)
	_nums.append(at.y)
	_nums.append(at.z)


func _b(turn: Basis) -> void:
	_v(turn.x)
	_v(turn.y)


func _rules(battle: Kit.Battle, t: int) -> void:
	for f in battle.fighters:
		_v(f.global_position)
		_v(f.facing)
		for n: float in [f.state, f.state_ticks, f.hp, f.safe, f.hold, f.charge_ticks, f.weapon.combo_index, f.weapon.skill_wait, f.run.clock if f.run != null else -1]:
			_nums.append(n)
	for foe in battle.foes:
		_v(foe.global_position)
		_v(foe.facing)
		for n: float in [foe.state, foe.state_ticks, foe.hp, foe.poise, foe.hold, foe.run.clock if foe.run != null else -1]:
			_nums.append(n)
	for shot in battle.shots:
		_v(shot.at)
		_v(shot.flight)
	for e in battle.events:
		if e.kind == &"segment":
			# 只是告诉画面“进入新一段了”，不影响任何结果。
			continue
		_words.append("%d %s %s %s %s %s" % [t, e.kind, e.get("amount", ""), e.get("at", ""), e.get("by", ""), e.get("dealt", "")])
		if e.kind == &"commit":
			_words.append("%d 出手 %s" % [t, e.run.def.id])


func _views(actors: Array) -> void:
	for actor: ActorView in [] if _only_rules else actors:
		actor.present(DT, Vector3.UP)
		_v(actor.weapon.hub)
		_v(actor.weapon.tip)
		_b(actor.weapon.model.global_basis)
		var p: RefCounted = actor.performer.pose
		_v(p.hips.origin)
		_b(p.hips.basis)
		_v(p.chest.origin)
		_b(p.chest.basis)
		_b(p.head)
		for i in 2:
			for at: Vector3 in [p.knee[i], p.ankle[i], p.elbow[i], p.wrist[i]]:
				_v(at)
			_b(p.sole[i])


func _dress(fighter: Kit.Fighter) -> Array:
	var actors := []
	for case: Array in [[ActorView.Look.MUYE, true], [ActorView.Look.MUYE, false], [ActorView.Look.WEAVER, true]]:
		ActorView.Wear.fresh = case[1]
		var view := ActorView.new()
		root.add_child(view)
		view.setup(fighter, case[0])
		actors.append(view)
	ActorView.Wear.fresh = true
	return actors


## 站着打、边走边打、点一下、蓄满、技能、提前闪避、贴墙打，身边有推得动的靶子和会还手的敌人。
func _player(weapon: Resource, list: Array) -> void:
	var s := kit.open([weapon], 21)
	var battle: Kit.Battle = s.battle
	var fighter: Kit.Fighter = battle.fighters[0]
	battle.pantry.unique = false
	battle.pantry.fit(fighter, list.map(func(i: int) -> Resource: return Sauces.ALL[i]))
	fighter.relocate(Vector3(-3, 0, -12), 0)
	for at: Vector3 in [Vector3(-1.5, 0, -12), Vector3(-0.4, 0, -12.3), Vector3(-3, 0, -14.5)]:
		battle.add_foe(PRACTICE, at)
	battle.add_foe(Kit.BUN, Vector3(-5, 0, -15))
	battle.add_foe(Kit.JIAO, Vector3(1, 0, -15))
	var actors := _dress(fighter)
	for t in 1000:
		await physics_frame
		if t >= 860 and 2 in list and fighter.state == Kit.Fighter.State.FREE:
			# 直接攒满，让可乐的光束也出一次。
			var layers: RefCounted = battle._reporter.hits_of(0, fighter.weapon.id)
			layers.add(battle.ticks)
			layers.landed = 6
			fighter.weapon.combo_index = list.find(2)
		var aim := Vector3.RIGHT.rotated(Vector3.UP, floorf(t / 150.0) * 1.1)
		var f := kit.frame(aim.rotated(Vector3.UP, 0.7) * (0.8 if t % 300 >= 150 else 0.0), aim)
		f.soft_aim = t >= 500
		f.attack = t % 12 == 0
		f.attack_held = t % 250 > 180 and t % 250 < 180 + (20 if t % 500 < 250 else 52)
		f.skill = t % 330 == 150
		f.dodge = t % 190 == 97
		battle.step([f])
		_rules(battle, t)
		_views(actors)
		fighter.hp = maxf(fighter.hp, 40.0)
	for actor: Node in actors:
		actor.queue_free()
	kit.close(s)
	await process_frame


func _foe(key: String) -> void:
	var s := kit.open([Kit.BAGUETTE], 5)
	var battle: Kit.Battle = s.battle
	var fighter: Kit.Fighter = battle.fighters[0]
	fighter.relocate(Vector3(-3, 0, -12), 0)
	battle.add_foe(load("res://combat/content/%s.tres" % key), Vector3(-1, 0, -15))
	battle.foes[0].hp = 400.0
	var views := {}
	for t in 1800:
		await physics_frame
		var way := Vector3.RIGHT.rotated(Vector3.UP, t * 0.02)
		var near: Node3D = battle.foes[0] if not battle.foes.is_empty() else null
		var aim := fighter.global_position.direction_to(near.global_position) if near != null else way
		var f := kit.frame(way * (0.9 if t % 400 < 220 else 0.0), aim)
		f.attack = t > 900 and t % 40 == 0
		f.dodge = t % 260 == 130
		battle.step([f])
		_rules(battle, t)
		for foe in battle.foes:
			if not views.has(foe):
				var view := FoeView.new()
				root.add_child(view)
				view.setup(foe)
				views[foe] = view
			views[foe].present(DT)
			_v(views[foe].body.position)
			_b(views[foe].body.basis)
		fighter.hp = maxf(fighter.hp, 40.0)
	for view: Node in views.values():
		view.queue_free()
	kit.close(s)
	await process_frame
