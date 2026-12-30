extends SceneTree
## 青团第二阶段的占位画面：每一步的姿势都接得上，画出来的和判定一致，对练房整场走得通。
## 规则见 bowl_test.gd 和 bowl_moves_test.gd。只算姿势和参数，不出图。

const Kit = preload("kit.gd")
const Battle = Kit.Battle
const Foe = preload("res://combat/foe.gd")
const FoeView = preload("../view/foe_view.gd")
const Effects = preload("../view/effects_view.gd")
const Dough = preload("../view/foes/dough.gd")
const Bowl = preload("../view/foes/qingtuan_bowl.gd")
const Heart = preload("../view/foes/peanut_heart.gd")
const Small = preload("../view/foes/small_qingtuan.gd")
const Peanut = preload("../view/foes/peanut.gd")
const QINGTUAN = preload("res://combat/content/qingtuan.tres")
const BOWL = preload("res://combat/content/qingtuan_bowl.tres")
const HEART = preload("res://combat/content/peanut_heart.tres")
const SMALL = preload("res://combat/content/xiao_qingtuan.tres")
const S := Foe.State
const STEP := 1.0 / 60.0

var kit := Kit.new(self)


func _initialize() -> void:
	await physics_frame
	_shaders()
	_meshes()
	_seam()
	_poses()
	_fan_meets_rules()
	_hops_meet_rules()
	_mirror_meets_rules()
	_plates_meet_rules()
	_warms_up()
	await _whole_room()
	kit.finish("青团第二阶段画面专项")


# --- 共用 ---------------------------------------------------------------

## 照对练房那样给每个敌人配画面：这一步先收走离场的，再给新来的配上。
class Stage:
	extends RefCounted
	var b: Battle
	var views := {}
	var effects := Effects.new()

	func _init(battle: Battle) -> void:
		b = battle
		b.add_child(effects)
		effects.setup(b)

	func step(frame: RefCounted = null) -> void:
		for man in b.fighters:
			man.hp = 1e6
		b.step([frame])
		draw()

	func draw() -> void:
		for e: Dictionary in b.events:
			if e.kind in [&"foe_down", &"foe_left"] and views.has(e.foe):
				views[e.foe].queue_free()
				views.erase(e.foe)
		for foe in b.foes:
			if not views.has(foe):
				var view := FoeView.new()
				b.add_child(view)
				view.setup(foe)
				views[foe] = view
			views[foe].present(STEP)
		effects.present(STEP)

	func actor(foe: Foe) -> RefCounted:
		return views[foe]._actor


func poke(b: Battle, foe: Foe, impact := 0.0, amount := 1.0) -> void:
	b.deal(foe, b.fighters[0].global_position, amount, 0.0, impact, {"action": 0, "strike": 0, "weapon": b.fighters[0].weapon.id, "source": &"melee", "owner": b.fighters[0], "deed": null})


func second(gap := 6.0) -> Stage:
	var b := kit.field([Kit.BAGUETTE])
	b.add_foe(BOWL, Vector3.FORWARD * gap)
	return Stage.new(b)


## 已经开打，两边都不自己出招。
func calm() -> Stage:
	var stage := second()
	while stage.b.foes[0].state != S.ROAM:
		stage.step()
	stage.b.foes[0].duo._rest = 1000000
	for i in 60:
		stage.step()
	return stage


func flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func dial(node: MeshInstance3D, key: String) -> Variant:
	return node.material_override.get_shader_parameter(key)


# --- 着色器和模型 -------------------------------------------------------

func _shaders() -> void:
	for pair: Array in [["fan", "gap"], ["water_spot", "ripe"], ["shell", "left"]]:
		var shader: Shader = load("../production/whitebox_room/view/foes/%s.gdshader" % pair[0])
		kit.expect(shader.get_shader_uniform_list().any(func(u: Dictionary) -> bool: return u.name == pair[1]), pair[0] + " 着色器语法有效")
	kit.expect(("open[%d]" % Effects.GroundSheet.RAYS) in preload("../view/foes/fan.gdshader").code, "扇形量墙的份数两边一致")


func _volume(points: PackedVector3Array, indices: PackedInt32Array) -> float:
	var sum := 0.0
	for t in range(0, indices.size(), 3):
		sum += points[indices[t]].dot(points[indices[t + 1]].cross(points[indices[t + 2]])) / 6.0
	return sum


func _meshes() -> void:
	var ball := SphereMesh.new().get_mesh_arrays()
	var way := signf(_volume(ball[Mesh.ARRAY_VERTEX], ball[Mesh.ARRAY_INDEX]))
	var bowl := Bowl.new()
	var body := bowl.build()
	var mesh: ArrayMesh = bowl.dough.mesh
	var arrays := mesh.surface_get_arrays(0)
	var sizes := []
	for shape: Array in [arrays] + mesh.surface_get_blend_shape_arrays(0):
		var low := INF
		var wide := 0.0
		for point: Vector3 in shape[Mesh.ARRAY_VERTEX]:
			low = minf(low, point.y)
			wide = maxf(wide, Vector2(point.x, point.z).length())
		sizes.append([snappedf(low, 0.01), snappedf(wide, 0.01), signf(_volume(shape[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_INDEX])) == way])
	kit.expect(sizes.size() == 3 and sizes.all(func(one: Array) -> bool: return absf(one[0]) < 0.011 and one[2]), "团子、碗、塌下来的碗：底都贴地，外皮都朝外 %s" % [sizes])
	kit.expect(absf(sizes[1][1] - BOWL.radius) < 0.02, "碗口和身体判定一样宽：%.2f 米" % sizes[1][1])
	# 还是团子时，和第一阶段那颗一模一样。
	var old := preload("../view/foes/qingtuan.gd").new(QINGTUAN)
	var before := old.build()
	var worst := 0.0
	var first: PackedVector3Array = old.dough.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for i in first.size():
		worst = maxf(worst, first[i].distance_to(arrays[Mesh.ARRAY_VERTEX][i]))
	kit.expect(worst < 0.001 and old.dough.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] == arrays[Mesh.ARRAY_COLOR], "没裂开时，外形和颜色跟第一阶段的团子完全一样")
	var nut := Peanut.mesh().surface_get_arrays(0)
	kit.expect(signf(_volume(nut[Mesh.ARRAY_VERTEX], nut[Mesh.ARRAY_INDEX])) == way, "花生的壳朝外")
	body.free()
	before.free()


# --- 姿势 ---------------------------------------------------------------

## 换形态那一步：旧团子收走、新身体出现，看上去还是同一颗。
func _seam() -> void:
	var b := kit.field([Kit.BAGUETTE])
	var old := b.add_foe(QINGTUAN, Vector3.FORWARD * 4.0)
	old.state = S.ROAM
	old.rest = 30
	var stage := Stage.new(b)
	for t in 90:
		stage.step()
	poke(b, old, 0.0, 1e6)
	var was: Transform3D
	var lit := 0.0
	while b.foes[0] == old:
		was = stage.actor(old).body.global_transform
		lit = stage.actor(old)._paint.emission_energy_multiplier
		stage.step()
	var actor := stage.actor(b.foes[0])
	var now: Transform3D = actor.body.global_transform
	var moved := 0.0
	for way: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD, Vector3.ZERO]:
		moved = maxf(moved, (was * way).distance_to(now * way))
	kit.expect(moved < 0.05, "换形态那一步，身子最多动了 %.3f 米" % moved)
	kit.expect(actor.dough.get_blend_shape_value(0) < 0.02 and not actor.sesame.visible and absf(actor._paint.emission_energy_multiplier - lit) < 0.2, "还是一颗团子，裂缝也一样亮")
	var heart: RefCounted = stage.actor(b.foes[1])
	kit.expect(heart.body.position.y < 1.0 and heart.shown[Heart.SIZE] < 0.6, "花生这时还藏在团子里面")
	b.free()


## 从开场到倒下，在各种时候打断，每条通道一步变多少都有上限。
func _poses() -> void:
	# 碗：离地、高矮、前后倾、左右歪、开成碗、碗沿塌、芝麻、鼓大、裂缝。
	# 花生：离地、高矮、前后倾、左右歪、自转、大小、屏障。小青团：离地、高矮、前后倾、左右晃。
	var limits := {
		&"qingtuan_bowl": [0.30, 0.42, 0.16, 0.08, 0.15, 0.13, 0.06, 0.06, 0.09],
		&"peanut_heart": [0.22, 0.10, 0.13, 0.08, 0.34, 0.09, 0.16],
		&"xiao_qingtuan": [0.24, 0.30, 0.08, 0.20],
	}
	kit.expect(limits[&"qingtuan_bowl"].size() == Bowl.CHANNELS and limits[&"peanut_heart"].size() == Heart.CHANNELS and limits[&"xiao_qingtuan"].size() == Small.CHANNELS, "每条姿势通道都量到了")
	var most := {}
	var where := {}
	var sunk := 0.0
	var sunk_at := ""
	var good := true
	# [打断的时刻, 做什么]：碎是打碎屏障，破是打空韧性。
	var cuts := [[-1, ""], [30, "碎"], [60, "破"], [100, "碎破"], [150, "破碎"], [200, "碎"], [255, "破"], [300, "碎破"], [340, "破碎"], [420, "破"], [475, "碎"], [490, "碎破"], [560, "破碎"], [600, "碎破"]]
	for cut: Array in cuts:
		var stage := second(5.0)
		var before := {}
		var began := -1
		for t in 1900 if cut[0] < 0 else 220 + cut[0] + 560:
			stage.step(kit.frame(Vector3.RIGHT.rotated(Vector3.UP, t * 0.012)))
			var bowl: Foe = stage.b.foes[0]
			var heart: Foe = stage.b.foes[1]
			if began < 0 and bowl.state == S.ROAM:
				began = t
			for i in String(cut[1]).length():
				if began >= 0 and t == began + cut[0] + i * 70:
					if cut[1][i] == "碎":
						heart.shield = 1
						heart._peeled.clear()
						poke(stage.b, heart)
					else:
						poke(stage.b, bowl, 99.0)
			for foe: Foe in stage.views:
				var actor := stage.actor(foe)
				var limit: Array = limits[foe.def.id]
				if before.has(foe):
					for i in limit.size():
						var key := [foe.def.id, i]
						var change: float = absf(actor.shown[i] - before[foe][i])
						if foe.def == HEART and i == Heart.SPIN:
							change = absf(angle_difference(actor.shown[i], before[foe][i]))
						if change > most.get(key, 0.0):
							most[key] = change
							where[key] = "%s 第 %d 步，在第 %d 步%s" % [S.keys()[foe.state], foe.state_ticks, cut[0], cut[1]]
				before[foe] = actor.shown.duplicate()
				good = good and actor.body.transform.is_finite()
				if foe.def == BOWL:
					var low := _lowest(actor)
					if low < sunk:
						sunk = low
						sunk_at = "%s 第 %d 步" % [S.keys()[foe.state], foe.state_ticks]
		stage.b.free()
	var smooth := true
	for id: StringName in limits:
		for i in limits[id].size():
			var key := [id, i]
			var ok: bool = most.get(key, 0.0) <= limits[id][i]
			smooth = smooth and ok
			print("    %s 通道 %d：一步最多变 %.3f（%s）%s" % [id, i, most.get(key, 0.0), where.get(key, ""), "" if ok else "　超了"])
	kit.expect(smooth, "碗、花生和小青团从开场到各种打断再醒来，每一步的姿势都接得上")
	kit.expect(good and sunk > -0.13, "碗歪倒趴下时不会大块插进地里，最深 %.2f 米（%s）" % [-sunk, sunk_at])


## 碗上最低的一点离地多高。取碗沿外圈和碗底一圈来量。
func _lowest(actor: RefCounted) -> float:
	var open: float = actor.shown[Bowl.OPEN]
	var slump: float = actor.shown[Bowl.SLUMP]
	if open < 0.9:
		return 0.0
	var low := INF
	for i in 24:
		var turn := TAU * i / 24.0
		for down: float in [0.51, 0.56, 0.70, 0.89]:
			var way := Vector3(sin(down * PI) * cos(turn), cos(down * PI), sin(down * PI) * sin(turn))
			var point := Bowl._shape(way, &"") * (1.0 - open) + Bowl._shape(way, &"bowl") * open * (1.0 - slump) + Bowl._shape(way, &"slump") * open * slump
			low = minf(low, (actor.body.transform * point).y)
	return low


# --- 和判定一致 ---------------------------------------------------------

func _fan_meets_rules() -> void:
	var stage := calm()
	var bowl: Foe = stage.b.foes[0]
	bowl._begin(BOWL.attacks[0])
	var actor := stage.actor(bowl)
	var seen := {}
	var same := true
	var placed := true
	var shown := true
	var leaned := []
	var gone := true
	while bowl.run != null:
		stage.step(kit.frame(Vector3.RIGHT))
		if bowl.run == null:
			break
		var fan: MeshInstance3D = actor.marks.fan
		var next: int = bowl.pouring()
		if next >= 0:
			var strike: Resource = bowl.run.def.strikes[next]
			seen[next] = dial(fan, "gap")
			shown = shown and fan.visible
			same = same and dial(fan, "gap") == float(bowl.gap_of(next)) and is_equal_approx(dial(fan, "cell"), deg_to_rad(strike.fan.cell_deg)) and dial(fan, "cells") == float(strike.fan.cells)
			# 正前方的角度和朝向一致，圆心就在碗底下。
			placed = placed and Vector2.from_angle(dial(fan, "heading")).distance_to(flat(bowl.facing)) < 0.001 and flat(fan.global_position).distance_to(flat(bowl.global_position)) < 0.001
			if strike.open_tick - bowl.run.clock == 1:
				same = same and dial(fan, "progress") > 0.95
		for strike: Resource in bowl.run.def.strikes:
			if bowl.run.clock == strike.open_tick:
				leaned.append(snappedf(actor.shown[Bowl.TILT], 0.01))
			elif bowl.run.clock == strike.open_tick + 9:
				gone = gone and not fan.visible
	kit.expect(seen.size() == 3 and same and placed and shown, "三波扇形都画出来了，空着的那格、朝向、宽窄和判定一致，填满就撒")
	kit.expect(gone and leaned.size() == 3 and leaned.min() > 0.35, "撒出去的那一刻碗沿正好泼到底 %s，扇形随即淡掉" % [leaned])
	stage.b.free()


func _hops_meet_rules() -> void:
	var stage := calm()
	var bowl: Foe = stage.b.foes[0]
	var man := stage.b.fighters[0]
	bowl._begin(BOWL.attacks[1])
	var actor := stage.actor(bowl)
	var landed := []
	var worst := 0.0
	var red := true
	while bowl.run != null:
		stage.step(kit.frame(Vector3.RIGHT if man.global_position.x < 3.0 else Vector3.LEFT))
		if bowl.run == null:
			break
		if bowl.airborne() and bowl.run.segment_clock() > 20:
			worst = maxf(worst, flat(actor.marks.spot.global_position).distance_to(flat(bowl.landing)))
			red = red and actor.marks.spot.visible and is_equal_approx(actor.marks.spot.scale.x, _slam(bowl).reach * 2.0)
		for e: Dictionary in stage.b.events:
			if e.kind == &"slam":
				landed.append(snappedf(actor.shown[Bowl.UP], 0.01))
	kit.expect(landed.size() == 3 and landed.max() < 0.06 and worst < 0.02 and red, "三跳都是碰到水面那一刻伤人，落点圈和判定同心同大")
	stage.b.free()


func _slam(bowl: Foe) -> Resource:
	for strike: Resource in bowl.run.def.strikes:
		if strike.open_tick >= bowl.run.clock and strike.reach > 0.0 and strike.wave == null:
			return strike
	return null


func _mirror_meets_rules() -> void:
	var stage := calm()
	var heart: Foe = stage.b.foes[1]
	heart._begin(HEART.attacks[0])
	var actor := stage.actor(heart)
	var glued := true
	var closed := true
	var leapt := 0
	var most := 0
	while heart.run != null or not actor.mirror._shown.is_empty():
		stage.step(kit.frame(Vector3.RIGHT))
		most = maxi(most, heart.seeds.size())
		for seed: RefCounted in heart.seeds:
			var entry: Dictionary = actor.mirror._shown[seed.id]
			glued = glued and entry.pool.visible and flat(entry.pool.global_position).distance_to(flat(seed.at)) < 0.001 and dial(entry.pool, "radius") == seed.def.radius
			closed = closed and (dial(entry.pool, "ripe") == 1.0) == seed.stopped()
		for e: Dictionary in stage.b.events:
			if e.kind == &"seed_burst":
				leapt += 1 if actor.mirror._shown[e.seed.id].nut.visible else 0
	kit.expect(glued and closed and most == 2, "水面一直在脚下，红圈合拢的那一步正好停住")
	kit.expect(leapt == 3, "爆的那一步，花生正好从水里蹿出来，三颗都对得上")
	# 屏障碎了，还没爆的淡掉，不蹿出来。
	heart._begin(HEART.attacks[0])
	while heart.seeds.is_empty():
		stage.step()
	for i in 20:
		stage.step()
	heart.shield = 1
	poke(stage.b, heart)
	var jumped := false
	for i in 12:
		stage.step()
		jumped = jumped or actor.mirror._shown.values().any(func(entry: Dictionary) -> bool: return entry.burst >= 0)
	kit.expect(not jumped and actor.mirror._shown.is_empty(), "屏障碎了，没爆的水镜花生淡掉")
	stage.b.free()
	# 召唤：规则里几处冒，水纹就画几处。
	stage = calm()
	heart = stage.b.foes[1]
	actor = stage.actor(heart)
	heart._begin(HEART.attacks[1])
	var right := true
	while heart.run != null:
		stage.step()
		if heart.run != null and not heart.spots.is_empty():
			for i in heart.spots.size():
				right = right and actor.openings._pools[i].visible and flat(actor.openings._pools[i].global_position).distance_to(flat(heart.spots[i])) < 0.001
	kit.expect(right and stage.views.size() == 5, "三处水纹都画在小青团要冒出来的地方，冒出来的都有画面")
	stage.b.free()


func _plates_meet_rules() -> void:
	var stage := calm()
	var heart: Foe = stage.b.foes[1]
	var actor := stage.actor(heart)
	var count := func() -> int: return Array(actor._left).filter(func(v: float) -> bool: return v > 0.5).size()
	var before: int = count.call()
	var words := stage.effects.numbers._labels.filter(func(l: Label3D) -> bool: return l.visible).size()
	for i in 5:
		poke(stage.b, heart, 0.0, 30.0)
		for t in 6:
			stage.step()
	for t in 10:
		stage.step()
	kit.expect(before == 12 and count.call() == 7 and heart.shield == 7, "屏障剩几层，身边就有几片：%d → %d" % [before, count.call()])
	kit.expect(words == 0 and stage.effects.numbers._labels.all(func(l: Label3D) -> bool: return not l.visible), "被挡下的不飘“0”")
	stage.b.free()


# --- 预热和整间房 -------------------------------------------------------

## 开场预热时每个身体都要能单独摆出来，这时它还没有搭档。
func _warms_up() -> void:
	var WarmUp := preload("../warm_up.gd")
	var found := WarmUp.find(QINGTUAN, preload("res://combat/data/foe_def.gd"))
	kit.expect(BOWL in found and HEART in found and SMALL in found, "从第一阶段的数据就能找全后面的身体，开场一起预热")
	var shelf := Node3D.new()
	root.add_child(shelf)
	for def: Resource in [BOWL, HEART, SMALL]:
		var foe: Foe = def.behavior.new() if def.behavior != null else Foe.new()
		foe.setup(def, RandomNumberGenerator.new())
		shelf.add_child(foe)
		var view := FoeView.new()
		shelf.add_child(view)
		view.setup(foe)
		view.show_off(true)
		kit.expect(view._meshes.size() > 0 and view.edge.shells.size() > 0, def.label + " 能单独预热")
	shelf.free()


class Duel:
	extends "../room.gd"

	func _options() -> PackedStringArray:
		return ["foe=qingtuan2", "seed=5"]


func _whole_room() -> void:
	var room := Duel.new()
	root.add_child(room)
	room.set_physics_process(false)
	await physics_frame
	await physics_frame
	var s := room.session
	var man := s.battle.fighters[0]
	kit.expect(s.rooms[0].waves == [[BOWL]], "foe=qingtuan2 直接进第二阶段的对练房")
	var drawn := [0]
	room.hud.draw.connect(func() -> void: drawn[0] += 1)
	man.global_position = Vector3(-3, 0, -6)
	var chiefs := 0
	var small := false
	for t in 1500:
		man.hp = 1e6
		room.advance()
		chiefs = maxi(chiefs, s.battle.foes.filter(func(foe: Foe) -> bool: return foe.def.rank == foe.def.Rank.BOSS and foe.vitals.leads(foe)).size())
		small = small or s.battle.foes.any(func(foe: Foe) -> bool: return foe.def == SMALL)
		for foe: Foe in s.battle.foes:
			if foe.def == HEART and t == 900:
				foe.shield = 1
				poke(s.battle, foe)
			elif foe.def == BOWL and t == 1250:
				poke(s.battle, foe, 99.0)
		if t % 40 == 0:
			await process_frame
	kit.expect(chiefs == 1 and drawn[0] > 20 and small, "首领血条只画一组，画了 %d 次没有报错" % drawn[0])
	s.restart()
	room._react()
	kit.expect(room.foe_views.keys().all(func(foe: Variant) -> bool: return is_instance_valid(foe) and foe.def.practice), "重来以后画面收干净")
	room.free()
