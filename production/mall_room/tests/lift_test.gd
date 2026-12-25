extends SceneTree
## 抬升和虚化。分段参数：
##   align   角色、脚、武器、弹丸、火花、数字、界面、镜头是不是都抬到同一个高度
##   see     虚化：谁露出来、谁不受影响、出现和消失都是渐变
##   same    有画面和没画面，规则结果一模一样

const Kit = preload("kit.gd")
const Riser = Kit.Riser
const Fighter = Kit.Fighter
const SeeThrough = preload("../see_through/see_through.gd")


## 照脚本给输入。
class Scripted:
	extends "../../whitebox_room/pilot.gd"
	var make: Callable

	func drive(_s: Session, f: Fighter, t: int) -> InputFrame:
		return make.call(f.slot, t)


var kit: Kit


func _initialize() -> void:
	kit = Kit.new(self)
	await process_frame
	var parts := OS.get_cmdline_user_args()
	if parts.is_empty() or "align" in parts:
		await _align()
	if parts.is_empty() or "see" in parts:
		await _see()
	if parts.is_empty() or "same" in parts:
		await _same()
	kit.finish("抬升和虚化 " + " ".join(parts))


func _play(place: Node3D, make: Callable) -> void:
	place.pilots.assign(place.dungeon.battle.fighters.map(func(_f: Fighter) -> Scripted:
		var pilot := Scripted.new()
		pilot.make = make
		return pilot))


func _run(place: Node3D, steps: int, each := Callable()) -> void:
	for i in steps:
		await physics_frame
		place.advance()
		if each.is_valid():
			each.call()


func _align() -> void:
	print("抬升对齐")
	var place := await kit.room(4)
	var s: Kit.MallSession = place.dungeon
	var ground: Kit.Ground = place.ground
	var riser: Riser = ground.risers[0]
	var middle := (riser.lane().x + riser.lane().y) * 0.5
	var down := Vector3(riser.way.x, 0, riser.way.y)
	for i in 4:
		kit.put(s, i, [1.2, 2.8, 4.6, 7.0][i], middle if i != 2 else -middle)
		place.actors[i].snap()
	_play(place, func(_slot: int, _t: int) -> Kit.InputFrame: return Kit.InputFrame.new())
	place.camera.snap()
	await _run(place, 20)
	var worst := {"body": 0.0, "weapon": 0.0, "shuffle": 0.0, "hud": 0.0, "out": 0.0, "bar": -INF}
	var feet := {}
	var window: Vector2 = root.get_visible_rect().size
	await _run(place, 60, func() -> void:
		place.hud.follow_eye()
		for actor in place.actors:
			var f: Fighter = actor.fighter
			var tall := ground.footing(f.global_position)
			worst.body = maxf(worst.body, absf(actor.global_position.y - tall))
			worst.weapon = maxf(worst.weapon, absf(actor.weapon.model.global_position.y - actor.weapon.hub.y - tall))
			for foot in actor.performer._feet:
				worst.shuffle = maxf(worst.shuffle, 1.0 - foot.t)
			var shown: Vector2 = place.camera.unproject_position(f.global_position + Vector3.UP * (tall + 2.0))
			var said: Vector2 = place.hud.stand_in.unproject_position(f.global_position + Vector3.UP * 2.0) + place.hud.shift_at(f.global_position)
			worst.hud = maxf(worst.hud, shown.distance_to(said))
			var sole: Vector2 = place.camera.unproject_position(f.global_position + Vector3.UP * tall)
			worst.bar = maxf(worst.bar, sole.y - window.y * 0.865)
			var chest: Vector2 = place.camera.unproject_position(f.global_position + Vector3.UP * (tall + 0.9))
			if not Rect2(Vector2.ZERO, window).has_point(chest):
				worst.out += 1.0)
	kit.expect(worst.body < 0.001 and worst.weapon < 0.001, "四个人在扶梯上高低不同，身体和武器都正好在各自脚下的高度")
	kit.expect(worst.shuffle < 0.001, "站着乘梯时两脚不动，不会原地倒腾步子")
	kit.expect(worst.hud < 0.6, "头顶的编号、蓄力圈和救援圈与人对齐（最多差 %.2f 像素）" % worst.hud)
	kit.expect(worst.out == 0.0, "四个人始终都在画面里")
	kit.expect(worst.bar <= 0.0, "一高一低时，最低的人也不会被底部的状态栏压住")

	# 在扶梯上放箭、出手。
	for i in 4:
		kit.put(s, i, [2.0, 3.2, 4.4, 5.6][i], middle)
	_play(place, func(_slot: int, t: int) -> Kit.InputFrame:
		var frame := Kit.InputFrame.new()
		frame.aim = down
		frame.attack = t % 14 == 0
		return frame)
	var shots := [0, 0.0]
	await _run(place, 90, func() -> void:
		for shot in s.battle.shots:
			shots[0] += 1
			var node: Node3D = place.effects._shots[shot.id][0]
			shots[1] = maxf(shots[1], absf(node.global_position.y - 0.72 - ground.height(shot.at))))
	kit.expect(shots[0] > 20 and shots[1] < 0.001, "从扶梯上打出去的玉米粒顺着坡面飞，高度没有偏差（看了 %d 次）" % shots[0])

	# 上层木桩：火花、数字、血条都在楼上。
	var dummy: Node3D = s.battle.foes.filter(func(foe: Node3D) -> bool: return foe.def.practice)[0]
	for f in s.battle.fighters:
		f.relocate(dummy.global_position + Vector3(-1.1 - 0.3 * f.slot, 0, 0.3 * f.slot), 0)
	_play(place, func(_slot: int, t: int) -> Kit.InputFrame:
		var frame := Kit.InputFrame.new()
		frame.aim = Vector3.RIGHT
		frame.attack = t % 14 == 0
		return frame)
	var beside := func(at: Vector3) -> bool: return Kit.Ground.flat(at).distance_to(Kit.Ground.flat(dummy.global_position)) < 2.0
	var seen := {"spark": 0, "label": 0, "low": INF, "high": -INF, "bar": 0.0}
	await _run(place, 60, func() -> void:
		place.hud.follow_eye()
		var fx: Node3D = place.effects
		for i in fx._life.size():
			if fx._age[i] < fx._life[i] and beside.call(fx._at[i]):
				seen.spark += 1
				seen.low = minf(seen.low, fx._at[i].y)
				seen.high = maxf(seen.high, fx._at[i].y)
		for label in fx.numbers._labels:
			if label.visible and beside.call(label.global_position):
				seen.label += 1
				seen.low = minf(seen.low, label.global_position.y)
				seen.high = maxf(seen.high, label.global_position.y)
		var at := dummy.global_position
		seen.bar = maxf(seen.bar, place.hud.stand_in.unproject_position(at).distance_to(place.camera.unproject_position(ground.lifted(at)))))
	var tall: float = Kit.Sample.STOREY
	kit.expect(seen.spark > 0 and seen.label > 0 and seen.low > tall and seen.high < tall + 3.6, "楼上打木桩，火花和伤害数字都在楼上（离地 %.1f 到 %.1f 米）" % [seen.low - tall, seen.high - tall])
	kit.expect(seen.bar < 0.6 and absf(place.foe_views[dummy].global_position.y - tall) < 0.001, "木桩和它的血条也在楼上")

	# 鼠标瞄准：屏幕上指着哪里，瞄的就是哪里。
	var probe: Vector3 = s.battle.fighters[0].global_position + Vector3(2.0, 0.4, -1.0)
	var back: Vector3 = place.camera.ground_point(place.camera.unproject_position(ground.lifted(probe)))
	kit.expect(Kit.Ground.flat(back).distance_to(Kit.Ground.flat(probe)) < 0.01, "在楼上用鼠标瞄准，落点没有偏")
	place.free()


func _see() -> void:
	print("视角虚化")
	var place := await kit.room(4)
	var s: Kit.MallSession = place.dungeon
	var ground: Kit.Ground = place.ground
	var riser: Riser = ground.risers[0]
	var see: SeeThrough = place.scenery.see
	var middle := (riser.lane().x + riser.lane().y) * 0.5
	var near: float = place.scenery._risers[0].near
	var wall := near * (riser.link.width * 0.5 + 0.14)
	_play(place, func(_slot: int, _t: int) -> Kit.InputFrame: return Kit.InputFrame.new())
	for f in s.battle.fighters:
		f.relocate(s.start_points[f.slot], 0)
	place.camera.snap()
	await _run(place, 60)
	# 从人的胸口朝镜头走，穿过近侧墙面的那一点。
	var pierce := func(slot: int) -> Vector3:
		var chest: Vector3 = ground.lifted(s.battle.fighters[slot].global_position) + place.CHEST
		var eye: Vector3 = place.camera.global_basis.z
		var r := riser.local(Kit.Ground.flat(chest)).y
		var out := Vector3(riser.right.x, 0, riser.right.y)
		return chest + eye * (wall - r) / eye.dot(out)
	for i in 4:
		kit.put(s, i, [0.8, 2.6, 4.4, 6.2][i], middle * (1.0 if i % 2 == 0 else -1.0))
	var rows := []
	await _run(place, 40, func() -> void: rows.append(range(4).map(func(i: int) -> float: return see.amount_at(pierce.call(i), place.camera))))
	kit.expect(range(4).all(func(i: int) -> bool: return rows[-1][i] > 0.98), "四个人分别站在扶梯的四处，近侧墙上各自对着的那一块都完全虚化")
	var jump := 0.0
	for k in range(1, rows.size()):
		for i in 4:
			jump = maxf(jump, absf(rows[k][i] - rows[k - 1][i]))
	kit.expect(rows[0].max() < 0.2 and jump < 0.15, "虚化是渐渐出现的（一步最多变 %.0f%%）" % (jump * 100.0))
	# 近侧挑空走廊的楼板：只要盖在谁身上就得变淡；自己站的地面不变。
	var slab: float = place.scenery._risers[0].gallery_height()
	var clear := 1.0
	var covered := 0
	for f in s.battle.fighters:
		var feet: Vector3 = ground.lifted(f.global_position)
		for up: float in [0.4, 0.9, 1.4]:
			var eye: Vector3 = place.camera.global_basis.z
			var over: Vector3 = feet + Vector3.UP * up + eye * (slab - feet.y - up) / eye.y
			var at := Vector2(over.x, over.z)
			if place.scenery._risers[0].gallery().any(func(rect: Rect2) -> bool: return rect.has_point(at)):
				covered += 1
				clear = minf(clear, see.amount_at(over, place.camera, true))
	kit.expect(covered >= 2 and clear > 0.9, "挑空走廊的楼板盖住谁的身体，谁身前那一块就变淡（%d 处，最少变淡 %.0f%%）" % [covered, clear * 100.0])
	var sole := 0.0
	for along in 12:
		for across: float in [-0.9, -0.45, 0.0, 0.45, 0.9]:
			for end: Vector2 in [Vector2(-along * 0.4, ground.levels[0]), Vector2(riser.length + along * 0.4, ground.levels[1])]:
				var at := riser.place(end.x, across * riser.link.width * 0.5)
				sole = maxf(sole, see.amount_at(Vector3(at.x, end.y, at.y), place.camera, true))
	kit.expect(sole == 0.0, "扶梯上下两头的地面始终是实的，刚要上来的人脚下不会变淡")
	var behind := 0.0
	for s0 in 40:
		var far := riser.place(s0 * 0.25, -wall)
		for up: float in [0.5, 1.5, 2.5]:
			behind = maxf(behind, see.amount_at(Vector3(far.x, place.scenery._risers[0].floor_at(s0 * 0.25) + up, far.y), place.camera))
	kit.expect(behind == 0.0, "扶梯另一侧、人身后的整面墙都不虚化")
	var above := riser.place(-3.0, wall)
	kit.expect(see.amount_at(Vector3(above.x, ground.levels[0] + 2.8, above.y), place.camera) < 0.2, "离人远的墙保持原样")
	# 走开以后合上。
	var hole: Vector3 = pierce.call(1)
	for f in s.battle.fighters:
		f.relocate(s.start_points[f.slot], 0)
	var left := []
	await _run(place, 40, func() -> void: left.append(see.amount_at(hole, place.camera)))
	kit.expect(left[-1] == 0.0, "人走开以后墙恢复原样")

	kit.expect(see.spots.size() == 4 and SeeThrough.MOST >= 12, "没有多余的虚化残留")
	place.free()

	# 单独拿出来也能用：一台透视镜头、一面普通材质的墙。
	var alone := SeeThrough.new()
	var plain := StandardMaterial3D.new()
	plain.albedo_color = Color.RED
	var paint := alone.wrap(plain)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.look_at_from_position(Vector3(0, 2, 10), Vector3.ZERO)
	for i in 30:
		alone.follow(&"谁", Vector3.ZERO, Vector2.ONE, 1.0 / 60.0)
		alone.present(camera, 1.0 / 60.0)
	kit.expect(alone.amount_at(Vector3(0, 1, 5), camera) > 0.98 and alone.amount_at(Vector3(0, -1, -5), camera) == 0.0 and alone.amount_at(Vector3(4, 1, 5), camera) == 0.0, "换成透视镜头、单独使用时，挡在前面的虚化，后面和旁边的不变")
	kit.expect(paint.get_shader_parameter("base") == Color.RED and paint.next_pass.get_shader_parameter("see_count") == 1, "普通材质可以直接转成会虚化的材质")
	camera.free()


func _same() -> void:
	print("画面不影响规则")
	var script := func(slot: int, t: int) -> Kit.InputFrame:
		var frame := Kit.InputFrame.new()
		frame.move = Vector3(1.0, 0, 0.12 * (slot - 1.0)) if t % 200 < 150 else Vector3.ZERO
		frame.aim = Vector3.RIGHT
		frame.attack = t % 40 == slot
		frame.dodge = t % 170 == 100 + slot
		return frame
	var tracks := []
	for shown: bool in [true, false]:
		var track := []
		if shown:
			var place := await kit.room(3)
			var s: Kit.MallSession = place.dungeon
			place._dummy_wait = 100000
			s.battle.clear_foes()
			for f in s.battle.fighters:
				f.relocate(s.start_points[f.slot], 0)
			_play(place, script)
			place.ticks = 0
			await _run(place, 700, func() -> void: track.append(s.battle.fighters.map(func(f: Fighter) -> Vector3: return f.global_position)))
			place.free()
		else:
			var s := kit.mall(3)
			for t in range(1, 701):
				await physics_frame
				s.step(range(3).map(func(slot: int) -> Kit.InputFrame: return script.call(slot, t)))
				track.append(s.battle.fighters.map(func(f: Fighter) -> Vector3: return f.global_position))
			s.free()
		tracks.append(track)
	var gap := 0.0
	for t in 700:
		for i in 3:
			gap = maxf(gap, tracks[0][t][i].distance_to(tracks[1][t][i]))
	kit.expect(gap < 0.0001, "同样的输入走 700 步，有画面和没画面时三个人的位置完全相同")
