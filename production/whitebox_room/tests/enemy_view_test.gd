extends SceneTree

const Kit = preload("kit.gd")
const View = preload("../view/foe_view.gd")
const Edge = preload("../view/foe_edge.gd")
const Effects = preload("../view/effects_view.gd")
const Models = preload("../view/models.gd")
var kit := Kit.new(self)


func _initialize() -> void:
	await physics_frame
	_ice_batches()
	_edge_priority()
	_tea()
	await _blocked()
	for key in Kit.Stage.DUELS:
		var battle := kit.field([Kit.CORN])
		var def = Kit.Stage.DUELS[key]
		var foe := battle.add_foe(def, Vector3.FORWARD * minf(def.attack_range - 0.2, 4.0))
		foe.rest = 0
		var view := View.new()
		var effects := Effects.new()
		battle.add_child(view)
		battle.add_child(effects)
		effects.setup(battle)
		view.setup(foe)
		var commits := 0
		var near := false
		var red := false
		var released := false
		# 有开场的首领要先演完才出招；空场里没有墙，滚撞和冲锋要走满全程才收势。
		for i in maxi(275, def.attacks[0].total_ticks + 120) + def.opening_ticks:
			battle.step([])
			view.present(Kit.Battle.DT)
			var state := view.edge.current
			near = near or state == Edge.NEAR
			red = red or (foe.run != null and foe.run.clock < foe.run.def.first_open() and state == Edge.WARNING)
			released = released or (foe.run != null and foe.run.clock > foe.run.def.last_close() and state != Edge.WARNING)
			effects.present(Kit.Battle.DT)
			for e in battle.events:
				if e.kind == &"commit":
					commits += 1
		kit.expect(commits > 0 and view.body.transform.is_finite() and not view._meshes.is_empty(), key + " 有模型、出手且姿势有效")
		kit.expect(not view.edge.shells.is_empty() and near and red and released, key + " 有外壳，进入射程亮白、蓄力转红、收势退红")
		if key == "jiao":
			kit.expect(view._actor.rig.get_bone_count() == 4, "水饺使用四骨骼版")
		foe.hp = 0
		for i in 65:
			battle.step([])
			effects.present(Kit.Battle.DT)
			if i == 0:
				await physics_frame
		battle.free()
	Models.forget()
	kit.finish("敌人表现")


func _tea() -> void:
	var battle := kit.field([Kit.CORN])
	var foe := battle.add_foe(Kit.Stage.DUELS.tea, Vector3.FORWARD * 5.0)
	foe.state = foe.State.ROAM
	foe.rest = 0
	var view := View.new()
	var effects := Effects.new()
	battle.add_child(view)
	battle.add_child(effects)
	effects.setup(battle)
	var ammo := foe.def.attacks[0].strikes[0].shot
	var stock := effects.stock(ammo, 1)
	effects.put_back(ammo, stock)
	view.setup(foe)
	var tip := view.body.find_child("SOCKET_tip", true, false) as Node3D
	var loaded := view.body.find_child("Loaded", true, false) as MeshInstance3D
	var water := view.body.find_child("Meniscus", true, false) as MeshInstance3D
	var pearl := view.body.find_child("Pearl17", true, false) as MeshInstance3D
	var ready := tip != null and loaded != null and water != null and pearl != null
	kit.expect(ready, "奶茶 R2 有吸管、预装珠、液面和杯内珍珠，不能退回替身")
	if not ready:
		battle.free()
		return
	var syrup := water.material_override as ShaderMaterial
	var variant := ammo.duplicate()
	variant.id = &"test_pellet"
	var friendly := effects.stock(variant, 1)
	var painted: MeshInstance3D = friendly[0].get_child(0)
	kit.expect(painted.material_override.shader == preload("../view/true_pearl.gdshader")
			and stock[0].get_child(0).mesh == loaded.mesh, "先预热敌弹，玩家真珠仍使用独立外观")
	effects.put_back(variant, friendly)
	var fired := []
	var directions := []
	var max_error := 0.0
	var peak := 0.0
	var sizes := []
	var in_tube := 0.0
	var same_mesh := true
	var staged := true
	for tick in 225:
		var was_loaded := loaded.visible
		if was_loaded:
			in_tube = maxf(in_tube, loaded.get_aabb().size.x * loaded.scale.x)
		battle.step([kit.frame(Vector3.RIGHT if tick % 80 < 40 else Vector3.LEFT)])
		view.present(Kit.Battle.DT)
		effects.present(Kit.Battle.DT)
		peak = maxf(peak, syrup.get_shader_parameter("flow").z)
		for active in battle.shots:
			if active.def == ammo and active.life == ammo.life_ticks - 3:
				var ball: MeshInstance3D = effects._shots[active.id][0].get_child(0)
				sizes.append(ball.get_aabb().size.x * ball.global_basis.x.length())
		for e in battle.events:
			if e.kind != &"fire" or e.owner != foe:
				continue
			fired.append(foe.run.clock)
			directions.append(e.facing)
			max_error = maxf(max_error, tip.global_position.distance_to(e.at + Vector3.UP * .72))
			staged = staged and was_loaded and not loaded.visible and tip.global_basis.y.angle_to(e.facing) < .001
			var shot := battle.shots.back() as Kit.Battle.Shot
			var flying: MeshInstance3D = effects._shots[shot.id][0].get_child(0)
			same_mesh = same_mesh and flying.mesh == loaded.mesh and is_equal_approx(shot.def.radius, .06)
	kit.expect(fired == [44,80,116,152,188] and directions[0] != directions[1] and staged, "五发重新跟瞄、预装和出膛：" + str(fired))
	kit.expect(max_error < .015 and same_mesh, "飞弹沿用预装珠，碰撞不变，最大管口误差 %.5f m" % max_error)
	kit.expect(in_tube > .13 and in_tube < .16 and sizes.size() == 5
			and sizes.all(func(d): return absf(d - .36) < .01),
			"管内保留原径，五枚敌弹离管三步后均放大且复用不累乘：" + str(sizes))
	foe.rest = 100
	for tick in 90:
		battle.step([])
		view.present(Kit.Battle.DT)
	kit.expect(peak > .25 and syrup.get_shader_parameter("flow").length() < .01, "鞠躬时糖浆翻涌，收招后回稳")
	foe.rest = 0
	for tick in 60:
		battle.step([])
		view.present(Kit.Battle.DT)
		if loaded.visible:
			break
	var armed := loaded.visible and view.edge.current == Edge.WARNING
	foe.hurt(1, Vector3.RIGHT, 0, 10, {})
	view.present(Kit.Battle.DT)
	kit.expect(armed and not loaded.visible and view.edge.current != Edge.WARNING and water.material_overlay == null,
			"打断时撤下预装珠和红边，闪白不盖住液面")
	var other := View.new()
	battle.add_child(other)
	other.setup(battle.add_foe(Kit.Stage.DUELS.tea, Vector3.RIGHT * 5.0))
	var second := other.body.find_child("Meniscus", true, false) as MeshInstance3D
	kit.expect(water.material_override != second.material_override, "两杯的液面独立")
	foe.freeze()
	for tick in 6:
		battle.step([])
	view.present(Kit.Battle.DT)
	var wall := view.body.find_child("Wall", true, false) as MeshInstance3D
	kit.expect(wall.material_overlay != null and water.material_overlay == null and pearl.material_overlay == null,
			"冻结只覆盖外部，不露出整块液面或杯内珠子")
	foe.hp = 0
	view.present(Kit.Battle.DT)
	kit.expect(view.edge.current == Edge.NONE, "奶茶倒下退边")
	battle.free()


func _edge_priority() -> void:
	var battle := kit.field([Kit.BAGUETTE, Kit.BAGUETTE])
	var foe := battle.add_foe(Kit.Stage.DUELS.lasagna, Vector3.FORWARD * 1.6)
	var f := battle.fighters[0]
	var other := battle.fighters[1]
	var edge := Edge.new()
	edge.present(foe)
	kit.expect(edge.current == Edge.NONE, "入场不可打，不描边")
	foe.state = foe.State.ROAM
	f.aim = Vector3.BACK
	edge.present(foe)
	kit.expect(edge.current == Edge.FAR, "背向近敌不亮白")
	other.position = Vector3.RIGHT * .7
	edge.present(foe)
	kit.expect(edge.current == Edge.NEAR, "二号玩家能打到就亮白")
	other.state = other.State.DOWN
	f.aim = Vector3.FORWARD
	f.state = f.State.ATTACK
	f.run = Kit.Battle.AttackRun.new(f.weapon.recipe().combo[0], f)
	f.run.clock = 8
	f.run.struck[0][foe] = true
	edge.present(foe)
	kit.expect(edge.current == Edge.NONE, "该段已打中过，不提示二次命中")
	f.run = null
	f.state = f.State.DODGE
	edge.present(foe)
	kit.expect(edge.current == Edge.NONE, "闪避期间无白边")
	foe.state = foe.State.ATTACK
	foe.run = Kit.Battle.AttackRun.new(foe.def.attacks[0], foe)
	edge.present(foe)
	kit.expect(edge.current == Edge.WARNING, "闪避不隐藏敌人蓄力")
	f.state = f.State.FREE
	foe.hurt(1., Vector3.BACK, 0., 50., {})
	edge.present(foe)
	kit.expect(edge.current == Edge.NEAR, "打断退红，仍可达则回白")
	foe.hp = 0.
	edge.present(foe)
	kit.expect(edge.current == Edge.NONE, "死亡退边")
	var ice := battle.add_foe(Kit.Stage.DUELS.ice, Vector3.FORWARD * 1.6)
	ice.state = ice.State.ATTACK
	ice.run = Kit.Battle.AttackRun.new(ice.def.attacks[1], ice)
	ice.run.clock = ice.run.def.last_close()
	edge.present(ice)
	kit.expect(edge.current == Edge.WARNING, "陀螺接触伤害最后一步仍红")
	ice.run.clock += 1
	edge.present(ice)
	kit.expect(edge.current == Edge.NEAR, "陀螺停伤后可反击")
	battle.free()


func _blocked() -> void:
	var s := kit.open([Kit.CORN])
	await physics_frame
	var battle := s.battle
	var foe := battle.add_foe(Kit.Stage.DUELS.ice, Vector3(-6,0,-12))
	foe.state = foe.State.ROAM
	var f := battle.fighters[0]
	f.position = Vector3(-6,0,-15)
	f.aim = Vector3.BACK
	var edge := Edge.new()
	edge.present(foe)
	kit.expect(edge.current == Edge.FAR, "桌后敌人不亮白")
	s.free()


func _ice_batches() -> void:
	var battle := kit.field([Kit.CORN])
	var effects := Effects.new()
	battle.add_child(effects)
	effects.setup(battle)
	var batch := Effects.PATCH_BATCH
	for i in batch * 2 + 1:
		battle.stain(Vector3(i % 16, 0, i / 16), 0.792, 480, 1.3)
		if battle.patches.size() not in [63, 64, 65, batch - 1, batch, batch + 1, batch * 2, batch * 2 + 1]:
			continue
		effects.present(Kit.Battle.DT)
		var drawn: Array[Vector2] = []
		for mark in effects._marks:
			if not mark.visible:
				continue
			var material := mark.material_override as ShaderMaterial
			var spots: PackedVector4Array = material.get_shader_parameter("spots")
			for k in mini(spots.size(), material.get_shader_parameter("count")):
				drawn.append(Vector2(spots[k].x, spots[k].y))
		var expected := battle.patches.map(func(p): return Vector2(p.at.x, p.at.z))
		kit.expect(drawn == expected, "冰轨分批后位置完整：%d / %d" % [drawn.size(), expected.size()])
	battle.free()
