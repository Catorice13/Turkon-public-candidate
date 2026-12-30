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
const Crystal = preload("../view/foes/crystal.gd")
const Shards = preload("../view/foes/shards.gd")
const Plate = preload("../view/foes/plate.gd")
const PlayLog = preload("../play_log.gd")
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
	_shards_meet_rules()
	_shard_flies_over()
	_blocked_looks_blocked()
	_both_react()
	_small_mimics()
	_surf_meets_rules()
	_sesame_flies()
	_warms_up()
	_logs()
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


## 花生之心和碗身上各留几层。
func leave(stage: Stage, heart: int, bowl: int) -> void:
	var barrier: RefCounted = stage.b.foes[0].duo.barrier
	barrier._left = {barrier.giver: heart, barrier.taker: bowl}
	barrier._chipped.clear()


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
	for pair: Array in [["fan", "gap"], ["water_spot", "ripe"], ["crystal", "lit"], ["jade", "crack"], ["jade", "stroke"], ["eye", "gaze"], ["filling", "bubble"], ["plate", "body_alpha"], ["butter", "flow"], ["glass", "lit"], ["spout", "broken"]]:
		var shader: Shader = load("../production/whitebox_room/view/foes/%s.gdshader" % pair[0])
		kit.expect(shader.get_shader_uniform_list().any(func(u: Dictionary) -> bool: return u.name == pair[1]), pair[0] + " 着色器语法有效")
	kit.expect(preload("../view/toss.gdshader").get_shader_uniform_list().any(func(u: Dictionary) -> bool: return u.name == "now"), "水珠和碎渣的着色器语法有效")
	kit.expect(("open[%d]" % Effects.Surf.Ground.RAYS) in preload("../view/foes/fan.gdshader").code, "扇形量墙的份数两边一致")


func _volume(points: PackedVector3Array, indices: PackedInt32Array) -> float:
	var sum := 0.0
	for t in range(0, indices.size(), 3):
		sum += points[indices[t]].dot(points[indices[t + 1]].cross(points[indices[t + 2]])) / 6.0
	return sum


func _meshes() -> void:
	var ball := SphereMesh.new().get_mesh_arrays()
	var way := signf(_volume(ball[Mesh.ARRAY_VERTEX], ball[Mesh.ARRAY_INDEX]))
	var bowl := Bowl.new(BOWL)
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
	kit.expect(sizes.size() == 1 + Bowl.KEYS.size() and sizes.all(func(one: Array) -> bool: return absf(one[0]) < 0.011 and one[2]), "团子、碗、塌下来的碗，左右挨打陷下去，底下摊开、顶上坠下来：底都贴地，外皮都朝外 %s" % [sizes])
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
	var gem := Crystal.mesh().surface_get_arrays(0)
	var points: PackedVector3Array = gem[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = gem[Mesh.ARRAY_NORMAL]
	var outward := true
	for i in range(0, points.size(), 3):
		outward = outward and normals[i].dot(points[i] + points[i + 1] + points[i + 2]) > 0.0 and normals[i] == normals[i + 2]
	kit.expect(outward and signf(_volume(points, PackedInt32Array(range(points.size())))) == way, "结晶每一面都朝外，一面一个方向，共 %d 面" % (points.size() / 3))
	# 屏障的水晶片：每一块碎块自己都是封口的，面都朝外。
	var plate := Plate.mesh().surface_get_arrays(0)
	points = plate[Mesh.ARRAY_VERTEX]
	normals = plate[Mesh.ARRAY_NORMAL]
	var tags: PackedVector2Array = plate[Mesh.ARRAY_TEX_UV2]
	outward = points.size() == Plate.PIECES * 36
	for piece in Plate.PIECES:
		var faces := range(points.size()).filter(func(i: int) -> bool: return int(tags[i].x) == piece)
		outward = outward and signf(_volume(points, PackedInt32Array(faces))) == way
		for i in range(0, faces.size(), 3):
			var middle: Vector3 = (points[faces[i]] + points[faces[i + 1]] + points[faces[i + 2]]) / 3.0
			outward = outward and normals[faces[i]].dot(middle - Plate.heart(piece)) > -0.02
	kit.expect(outward, "水晶片碎成的 %d 块，每一块的面都朝外" % Plate.PIECES)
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
		lit = stage.actor(old)._paint.get_shader_parameter("crack")
		stage.step()
	var actor := stage.actor(b.foes[0])
	var now: Transform3D = actor.body.global_transform
	var moved := 0.0
	for way: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD, Vector3.ZERO]:
		moved = maxf(moved, (was * way).distance_to(now * way))
	kit.expect(moved < 0.05, "换形态那一步，身子最多动了 %.3f 米" % moved)
	kit.expect(actor.dough.get_blend_shape_value(0) < 0.02 and not actor.filling.visible and absf(actor._paint.get_shader_parameter("crack") - lit) < 0.2, "还是一颗团子，裂缝也一样亮")
	var heart: RefCounted = stage.actor(b.foes[1])
	kit.expect(not heart.body.visible or heart.shown[Heart.SIZE] < 0.6, "结晶这时还藏在团子里面")
	b.free()


## 从开场到倒下，在各种时候打断，每条通道一步变多少都有上限。
func _poses() -> void:
	# 碗：离地、高矮、前后倾、左右歪、开成碗、碗沿塌、芝麻、鼓大、裂缝、底下坠多少。
	# 结晶：离地、高矮、前后倾、左右歪、自转、大小、多亮。小青团：离地、高矮、前后倾、左右晃、底下坠多少。
	var limits := {
		&"qingtuan_bowl": [0.30, 0.42, 0.16, 0.08, 0.15, 0.13, 0.06, 0.06, 0.09, 0.42],
		&"peanut_heart": [0.22, 0.10, 0.13, 0.13, 0.34, 0.09, 0.16],
		&"xiao_qingtuan": [0.24, 0.30, 0.16, 0.20, 0.42],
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
						leave(stage, 1, 0)
						poke(stage.b, heart)
					else:
						leave(stage, heart.shield, 0)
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
	kit.expect(smooth, "碗、结晶和小青团从开场到各种打断再醒来，每一步的姿势都接得上")
	# 碗大了一成多，能陷的深度也跟着放宽一成多。
	kit.expect(good and sunk > -0.13 * BOWL.radius / 0.85, "碗歪倒趴下时不会大块插进地里，最深 %.2f 米（%s）" % [-sunk, sunk_at])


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
			var point: Vector3 = actor._sized(way, &"") * (1.0 - open) + actor._sized(way, &"bowl") * open * (1.0 - slump) + actor._sized(way, &"slump") * open * slump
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
	var column := 0.0
	var harmless := true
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
		for entry: Dictionary in actor.mirror._shown.values():
			if entry.burst < 0:
				harmless = harmless and not entry.spout.visible and not entry.ripple.visible
				continue
			harmless = harmless and dial(entry.pool, "ring") == 0.0 and entry.ripple.visible
			if entry.spout.visible:
				column = maxf(column, dial(entry.spout, "tall"))
	kit.expect(glued and closed and most == 2, "水面一直在脚下，红圈合拢的那一步正好停住")
	kit.expect(leapt == 3, "爆的那一步，花生正好从水里蹿出来，三颗都对得上")
	kit.expect(column > 0.9 and harmless, "爆开时带起 %.2f 米高的水柱和一圈涟漪；没爆之前没有，爆了以后红圈就没了" % column)
	# 屏障碎了，还没爆的淡掉，不蹿出来。
	heart._begin(HEART.attacks[0])
	while heart.seeds.is_empty():
		stage.step()
	for i in 20:
		stage.step()
	leave(stage, 1, 0)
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


func words(stage: Stage) -> Array:
	return stage.effects.numbers._labels.filter(func(l: Label3D) -> bool: return l.visible)


## 两圈小片各自等于规则里各自的层数；打谁就掉谁那一圈的一片，崩出去碎掉。
func _shards_meet_rules() -> void:
	var stage := calm()
	var rings := [stage.actor(stage.b.foes[0]).ring, stage.actor(stage.b.foes[1]).ring]
	for t in 40:
		stage.step()
	var before := rings.map(func(r: Node3D) -> int: return r.ring.size())
	kit.expect(before == [6, 6] and rings[0].ring.all(func(s: RefCounted) -> bool: return s.size == 1.0), "开打时两边身边各绕着几片：%s" % [before])
	var right := true
	for i in 3:
		poke(stage.b, stage.b.foes[0], 0.0, 30.0)
		stage.draw()
		right = right and rings[0].ring.size() == stage.b.foes[0].shield and rings[0].loose.size() == 1
		for t in 60:
			stage.b.foes[0].duo.barrier.settle()
			stage.step()
	kit.expect(right and rings[0].ring.size() == 3 and rings[1].ring.size() == 6 and rings[0].loose.is_empty(), "打碗就掉碗的，当步崩飞一片，随后碎掉；花生之心那一圈没动")
	# 掉了几片以后，剩下的又匀开。碗的脸前面一直空着，花生之心没有脸，绕一整圈。
	var angles: Array = rings[0].ring.map(func(s: RefCounted) -> float: return s.angle)
	var apart := (TAU - Shards.GAP) / 2.0
	kit.expect(absf(angles[1] - angles[0] - apart) < 0.1 and absf(angles[2] - angles[1] - apart) < 0.1, "剩下的重新匀开")
	var face: Vector3 = stage.b.foes[0].facing
	kit.expect(angles.all(func(a: float) -> bool: return Vector3.RIGHT.rotated(Vector3.UP, a).angle_to(face) > Shards.GAP * 0.5 - 0.25), "没有一片挡在碗的眼睛前面")
	angles = rings[1].ring.map(func(s: RefCounted) -> float: return s.angle)
	kit.expect(range(1, 6).all(func(i: int) -> bool: return absf(angles[i] - angles[i - 1] - TAU / 6.0) < 0.1), "花生之心的六片绕一整圈匀开")
	stage.b.free()


## 挪一片：从花生之心那一圈脱出来，一路飞到碗那一圈，落下的地方正好接上。
func _shard_flies_over() -> void:
	var stage := calm()
	var barrier: RefCounted = stage.b.foes[0].duo.barrier
	var bowl: Node3D = stage.actor(stage.b.foes[0]).ring
	var heart: Node3D = stage.actor(stage.b.foes[1]).ring
	var path: Array[Vector3] = []
	var joined := Vector3.INF
	for t in 400:
		stage.step()
		if heart.flight.is_finite():
			path.append(heart._on_way(barrier))
		if not path.is_empty() and barrier.flying == 0:
			joined = bowl.place(bowl.ring.reduce(func(a: RefCounted, b: RefCounted) -> RefCounted: return a if a.flare > b.flare else b))
			break
	var jump := 0.0
	for i in range(1, path.size()):
		jump = maxf(jump, path[i].distance_to(path[i - 1]))
	kit.expect(path.size() == HEART.shift_fly_ticks and path[0].distance_to(heart.middle) < 1.2 and jump < 0.6, "从花生之心身边飞出来，路上 %d 步，一步最多 %.2f 米" % [path.size(), jump])
	kit.expect(path[-1].distance_to(joined) < 0.35, "落下的地方和并进碗那一圈的地方差 %.2f 米" % path[-1].distance_to(joined))
	kit.expect(bowl.ring.size() == 7 and heart.ring.size() == 5, "到了才换手：碗 %d 片，花生之心 %d 片" % [bowl.ring.size(), heart.ring.size()])
	stage.b.free()


## 打在有层的身体上：身体不闪白、不飘数字；没层的照常。
func _blocked_looks_blocked() -> void:
	var stage := calm()
	for i in 80:
		stage.step()
	for foe: Foe in stage.b.foes.duplicate():
		poke(stage.b, foe, 0.0, 30.0)
	stage.draw()
	kit.expect(stage.b.foes.all(func(f: Foe) -> bool: return stage.views[f]._meshes.all(func(m: MeshInstance3D) -> bool: return m.material_overlay == null)) and words(stage).is_empty(), "被挡下的，两个身体都不闪白，也不飘数字")
	leave(stage, 6, 0)
	poke(stage.b, stage.b.foes[0], 0.0, 30.0)
	stage.draw()
	kit.expect(stage.views[stage.b.foes[0]]._meshes[0].material_overlay != null and words(stage).size() == 1, "没层的照常闪白、飘一个数字")
	stage.b.free()


## 一下打中叠在一起的两个身体：结晶从碗里弹起来又落回去，碗往下一压再弹回，两个数字往两边分开，中间闪一道光。
func _both_react() -> void:
	var stage := calm()
	leave(stage, 0, 0)
	var bowl: Foe = stage.b.foes[0]
	var heart: Foe = stage.b.foes[1]
	bowl.duo._lie(S.SPENT, 400)
	for t in 120:
		stage.step()
	var actors := [stage.actor(bowl), stage.actor(heart)]
	var rest: float = actors[1].body.position.y
	kit.expect(absf(rest - Heart.NEST) < 0.03 and flat(heart.global_position).distance_to(flat(bowl.global_position)) < 0.05, "累倒时结晶插在碗里，中心离地 %.2f 米" % rest)
	stage.b.events.clear()
	for foe: Foe in [bowl, heart]:
		stage.b.deal(foe, stage.b.fighters[0].global_position, 12.0, 0.0, 0.0, {"action": 77, "strike": 0, "weapon": 1, "source": &"melee", "owner": stage.b.fighters[0], "deed": null})
	stage.draw()
	var labels := words(stage)
	kit.expect(labels.size() == 2 and labels[0].position.distance_to(labels[1].position) > 1.0, "两个数字隔开 %.2f 米" % (labels[0].position.distance_to(labels[1].position) if labels.size() == 2 else 0.0))
	kit.expect(stage.effects._flash_line.visible and stage.effects._lit.size() >= 2, "两处火花，中间一道光")
	var high := 0.0
	var low := 0.0
	var step := 0.0
	var was: float = actors[1].body.position.y
	for t in 60:
		stage.step()
		high = maxf(high, actors[1].body.position.y - rest)
		low = minf(low, actors[0].flow.jelly)
		step = maxf(step, absf(actors[1].body.position.y - was))
		was = actors[1].body.position.y
	kit.expect(high > 0.3 and high < 0.6 and absf(was - rest) < 0.05 and step < 0.12, "结晶弹起 %.2f 米又落回碗里，一步最多动 %.2f 米" % [high, step])
	kit.expect(low < -0.08 and absf(actors[0].flow.jelly) < 0.01, "碗往下压了 %d%% 再弹回来" % roundi(-low * 100.0))
	kit.expect(not stage.effects._flash_line.visible, "光一闪就没")
	stage.b.free()


## 小青团跟着撒：自己画一小把扇面，和判定一致；撒出去的那一刻正好泼到底；扑人时用的还是落点圈。
func _small_mimics() -> void:
	var stage := calm()
	var bowl: Foe = stage.b.foes[0]
	var small := stage.b.add_foe(SMALL, Vector3(2.9, 0, 0))
	small.keeper = bowl
	small.state = S.ROAM
	small.rest = 100000
	bowl._begin(BOWL.attacks[0])
	var same := true
	var seen := 0
	var leaned := []
	var ringed := false
	for t in 260:
		stage.step()
		var fan: MeshInstance3D = stage.actor(small).pour.fan
		if small.pouring() == 0:
			seen += 1
			var strike: Resource = SMALL.echo.strikes[0]
			same = same and fan.visible and is_equal_approx(dial(fan, "radius"), strike.reach + strike.shot.speed * strike.shot.life_ticks * STEP) and is_equal_approx(dial(fan, "cell"), deg_to_rad(strike.fan.cell_deg)) and dial(fan, "gap") == -1.0 and Vector2.from_angle(dial(fan, "heading")).distance_to(flat(small.facing)) < 0.001
		ringed = ringed or (small.echoing() and stage.views[small]._warn.visible)
		if stage.b.events.any(func(e: Dictionary) -> bool: return e.kind == &"fire" and e.owner == small):
			leaned.append(snappedf(stage.actor(small).shown[Small.TILT], 0.01))
	kit.expect(seen >= 3 * 26 and same and not ringed, "三把小扇面的朝向、宽窄、远近都和判定一致，没有多画落点圈")
	kit.expect(leaned.size() == 3 and leaned.min() > 0.4, "撒出去的那一刻也学着碗泼到底 %s" % [leaned])
	small.rest = 0
	small.target = stage.b.fighters[0]
	stage.b.fighters[0].global_position = small.global_position + Vector3(0, 0, 2.8)
	var warned := false
	for t in 60:
		stage.step()
		warned = warned or stage.views[small]._warn.visible
	kit.expect(warned, "扑过来时地上照样有落点圈")
	stage.b.free()


# --- 水浪和芝麻 ---------------------------------------------------------

## 浪身的内外沿就是判定的内外沿；规则一结束红色当步就没，水再散掉；浪不高过膝盖。
func _surf_meets_rules() -> void:
	var stage := calm()
	var at := Vector3(0, 0, 6)
	var same := true
	var gone := []
	var tall := []
	for def: Resource in BOWL.attacks[1].strikes.map(func(s: Resource) -> Resource: return s.wave).filter(func(w: Resource) -> bool: return w != null):
		var wave := stage.b.launch_wave(def, &"foes", at)
		var top := 0.0
		while not wave.over:
			stage.step()
			if wave.over:
				break
			var node: MeshInstance3D = stage.effects.surf.shown[wave.id].node
			same = same and dial(node, "radius") == wave.radius and dial(node, "band") == def.band and dial(node, "harm") == 1.0 and node.visible
			top = maxf(top, dial(node, "tall"))
		tall.append(snappedf(top, 0.01))
		stage.b.step([])
		stage.draw()
		var left: Dictionary = stage.effects.surf.shown[wave.id]
		same = same and dial(left.node, "harm") == 0.0 and dial(left.node, "broken") > 0.0
		var after := 0
		while stage.effects.surf.shown.has(wave.id):
			stage.step()
			after += 1
		gone.append(after)
	kit.expect(same, "三圈浪的半径和厚薄都等于判定，规则一结束红边当步就没")
	kit.expect(gone.all(func(n: int) -> bool: return n >= 12 and n <= 24), "随后矮下去散成水珠，各用 %s 步" % [gone])
	kit.expect(tall[0] < tall[2] and tall[2] < 0.32, "浪高 %s 米，不高过膝盖" % [tall])
	kit.expect(stage.effects.surf._idle.size() == 1, "几圈浪循环用同一份")
	stage.b.free()


## 芝麻从沿口的高度撒出去，寿命走完时落到地上；画的位置就是判定的位置；没打中的弹一下才没。
func _sesame_flies() -> void:
	var stage := calm()
	stage.b.fighters[0].global_position = Vector3(0, 0, 40)
	var bowl: Foe = stage.b.foes[0]
	bowl._begin(BOWL.attacks[0])
	var view: Node3D = stage.effects.sesame
	var began := {}
	var ended := {}
	var on_spot := true
	var most := 0
	var poured := false
	for t in 400:
		stage.step()
		poured = poured or (stage.b.shots.is_empty() and view.chips.visible)
		for shot in stage.b.shots:
			var high: float = view.height(shot)
			began.get_or_add(shot.id, high)
			ended[shot.id] = high
			on_spot = on_spot and flat(view.spots[shot.id]).distance_to(flat(shot.at)) < 0.001 and is_equal_approx(view.spots[shot.id].y, maxf(high, 0.03))
		most = maxi(most, stage.b.shots.size())
	kit.expect(poured, "撒出去之前，先看得见芝麻从碗沿往外倒")
	kit.expect(on_spot and most > 10, "每一撮里的大黑芝麻都在判定的位置上，同时最多 %d 撮" % most)
	kit.expect(began.values().min() > 0.6 and ended.values().min() < 0.15, "从 %.2f 米高的沿口撒出，飞完时离地 %.2f 米" % [began.values().min(), ended.values().min()])
	kit.expect(view._grains.visible_instance_count == 0 and view._from.is_empty() and not view.chips.visible, "撒完都收干净")
	stage.b.free()


# --- 日志 ---------------------------------------------------------------

class Notes:
	extends PlayLog
	var lines: Array[String] = []

	func line(words: String) -> void:
		lines.append(words)


## 挨打按招式分开；两个身体各掉几层、挪了几片、一下打中两个几次、小青团冒出和清掉几只都写得出来。
func _logs() -> void:
	var stage := calm()
	var note := Notes.new()
	var bowl: Foe = stage.b.foes[0]
	bowl.duo._rest = 0
	for t in 2600:
		var before := stage.b.events.size()
		stage.step()
		if t % 50 == 0:
			for foe: Foe in stage.b.foes:
				if foe.def == HEART and t < 500 or foe.def == BOWL and t > 1200 or foe.def == SMALL and t > 1500:
					stage.b.deal(foe, Vector3.ZERO, 8.0, 0.0, 0.0, {"action": 100000 + t, "strike": 0, "weapon": 1, "source": &"melee", "owner": stage.b.fighters[0], "deed": null})
			stage.draw()
		note.step(stage.b.events, 0.0)
	note._write_sheet("结束时")
	var all := "\n".join(note.lines)
	print(all)
	kit.expect("青团碗·撒芝麻 " in all and "·打水漂的冲击波 " in all and "花生之心·水镜花生 " in all, "挨打按招式分开记")
	kit.expect("青团碗掉 " in all and "花生之心掉 " in all and "挪给碗 " in all and "小青团冒出 " in all, "屏障和小青团的账都写进去了")
	note.free()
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
	var effects := Effects.new()
	shelf.add_child(effects)
	effects.show_off(Vector3.ZERO)
	for node: MeshInstance3D in Effects.Surf.make():
		shelf.add_child(node)
		node.show()
	var ready := {}
	_paints(shelf, ready)
	shelf.free()
	# 从头打到尾，凡是露过面的着色器，都已经在开场时亮过一次。
	var stage := calm()
	stage.b.foes[0].duo._rest = 0
	var used := {}
	for t in 2400:
		stage.step(kit.frame(Vector3.RIGHT.rotated(Vector3.UP, t * 0.02)))
		if t == 1500:
			leave(stage, 1, 0)
			poke(stage.b, stage.b.foes[1])
		if t % 6 == 0:
			_paints(stage.b, used)
	stage.b.free()
	var late := used.keys().filter(func(path: String) -> bool: return not ready.has(path))
	kit.expect(used.size() >= 10 and late.is_empty(), "战斗里用到 %d 种着色器，开场都预热过%s" % [used.size(), "" if late.is_empty() else "，漏了 %s" % [late]])


## 正露着面的都用了哪些着色器。
func _paints(under: Node, into: Dictionary) -> void:
	for node: GeometryInstance3D in under.find_children("*", "GeometryInstance3D", true, false):
		if node.is_visible_in_tree() and node.material_override is ShaderMaterial and node.material_override.shader != null:
			into[node.material_override.shader.resource_path.get_file()] = true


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
				foe.duo.barrier._left = {foe: 1}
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
