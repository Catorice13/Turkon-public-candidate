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
		for i in 275:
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
