extends SceneTree
## 早市后三只各从真正的对练入口打一遍：出招不停、不穿墙、站得下、日志对得上、打倒以后收干净。后面跟 id 只做一只。

const Kit = preload("kit.gd")
const Pen = preload("pen.gd")
const Duel = preload("duel.gd")
const S := preload("res://combat/foe.gd").State
const MOVES := {&"roujiamo": ["潜跃", "连咬"], &"chunjuan": ["甩皮旋"], &"tangsanjiao": ["两面夹"]}

var kit := Kit.new(self)


func _initialize() -> void:
	await physics_frame
	var only := OS.get_cmdline_user_args()
	for id: StringName in MOVES:
		if only.is_empty() or String(id) in only:
			await _bout(id)
	kit.finish("后三只对练入口")


func _bout(id: StringName) -> void:
	print(id)
	var room := await Duel.open(self, ["foe=" + id, "seed=3"])
	var b: Node3D = room.session.battle
	var man: Node3D = b.fighters[0]
	var used := {}
	var through := 0
	var inside := 0
	var last := {}
	var seen := 0
	for i in 2700:
		# 在场里慢慢绕圈，远近和方向都会变。
		if i % 300 < 90 and i > 300:
			man.global_position = Duel.SPOT + Vector3(1.6 * sin(i * 0.01), 0, 1.2 * cos(i * 0.01) - 1.2)
		room.tick()
		for foe: Node3D in b.foes:
			if foe.def.id != id:
				continue
			seen += 1
			if foe.state == S.ATTACK:
				used[foe.run.def.label] = true
			if foe.solid() and foe.alive():
				if last.has(foe) and last[foe].distance_to(foe.global_position) > 0.001 and not b.clear_line(last[foe], foe.global_position):
					through += 1
				last[foe] = foe.global_position
			else:
				last.erase(foe)
		if i % 60 == 0:
			await process_frame
	kit.expect(seen > 2000 and MOVES[id].all(func(word: String) -> bool: return used.has(word)), "每一招都出过 %s" % [used.keys()])
	kit.expect(through == 0, "在有摊位的房间里没有穿墙（%d 步）" % through)
	kit.expect(room.logged("landed") == room.landed and room.logged("thrown") > 3, "日志对得上：出手 %d，打中 %d，被躲开 %d" % [room.logged("thrown"), room.logged("landed"), room.logged("missed")])
	# 挑它能挨打的时候一下打倒，看最后收不收得干净。
	var left: Array = b.foes.filter(func(foe: Node3D) -> bool: return foe.def.id == id)
	for i in 400:
		if left.is_empty() or not left[0].untouchable():
			break
		room.tick()
	Pen.slap(b, left[0], man, 9999.0, 0.4, 99.0)
	room.record()
	for i in 150:
		room.tick()
		if i % 60 == 0:
			await process_frame
	# 清场后会站出一个练习木桩，不算。
	var stay: Array = b.foes.filter(func(foe: Node3D) -> bool: return foe.def.id == id)
	kit.expect(stay.is_empty() and b.shots.is_empty() and room.foe_views.size() == b.foes.size(), "倒下以后人、弹、模型都收走")
	kit.expect(room.session.current == null, "清场，门开了")
	room.shut()
	await process_frame
