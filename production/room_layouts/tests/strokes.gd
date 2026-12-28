extends SceneTree
## Test retained geometry and lifetimes independently of the frame rate and random combat.
const Kit = preload("../../whitebox_room/tests/kit.gd")
const Trail = preload("../../whitebox_room/view/trail_view.gd")
const Actor = preload("../../whitebox_room/view/actor_view.gd")


func _initialize() -> void:
	await process_frame
	var kit := Kit.new(self)
	var battle := kit.field([Kit.BAGUETTE, Kit.BAGUETTE])
	var views: Array[Actor] = []
	for fighter in battle.fighters:
		var actor := Actor.new()
		root.add_child(actor)
		actor.setup(fighter, Actor.Look.MUYE if fighter.slot == 0 else Actor.Look.WEAVER)
		actor.present(1.0 / 60.0, Vector3.BACK)
		views.append(actor)
	kit.expect(views[0]._link.mesh.get_faces().size()==4*9*6 and views[1]._link.mesh.get_faces().size()==6*9*6,
		"Wind and silk retain all nine subdivisions")
	var trail := views[0]._trail
	var other := views[1]._trail
	var batch := trail._batches[0]
	kit.expect(batch.multimesh.mesh==other._batches[0].multimesh.mesh and
			batch.material_override!=other._batches[0].material_override,
			"Shared geometry, independent player materials")
	trail.show_off()
	trail.present(0.0)
	kit.expect(not batch.visible and trail.mesh.get_surface_count()==0, "No warm-up stroke survives")
	for i in 4:
		var s := Trail.Sample.new()
		s.stroke = 0 if i<2 else 1
		s.born = trail._age
		s.root = Vector3(i,1,1)
		s.tip = Vector3(i,1,3)
		if i>=2:
			s.life = Trail.SAUCE_LIFE
			s.paint = 1.0
			s.crest = 0.6
			s.tint = Color.RED
		trail._samples.append(s)
	trail.present(0.01)
	kit.expect(batch.visible and batch.multimesh.visible_instance_count==2, "No bridge across strikes")
	var data: PackedVector4Array = batch.material_override.get_shader_parameter("spans")
	kit.expect(data.size()==Trail.STRIDE*Trail.BATCH and data[Trail.STRIDE+4]==Vector4(1,0,0,1)
			and is_equal_approx(data[Trail.STRIDE+5].z,0.6), "Sauce colour and crest stay with the strike")
	other.show_off()
	kit.expect(batch.material_override.get_shader_parameter("spans")==data, "Second player cannot overwrite first")
	trail.weapon.fighter.global_position += Vector3.RIGHT * 12.0
	trail.present(Trail.LIFE)
	kit.expect(batch.multimesh.visible_instance_count==1 and batch.custom_aabb.has_point(Vector3(3,1,3)),
		"Water expires first; old sauce remains within culling bounds after moving")
	trail.present(Trail.SAUCE_LIFE-Trail.LIFE)
	kit.expect(not batch.visible and trail._samples.is_empty(), "Sauce expires on its original clock")
	for i in Trail.BATCH+3:
		var s := Trail.Sample.new()
		s.root = Vector3(i,0,1)
		s.tip = s.root + Vector3.UP
		s.born = trail._age
		trail._samples.append(s)
	trail.present(0.01)
	kit.expect(batch.multimesh.visible_instance_count==Trail.BATCH and trail._batches.size()==2
			and trail._batches[1].multimesh.visible_instance_count==2, "Overflow does not truncate strokes")
	trail.present(Trail.LIFE)
	kit.expect(trail._batches.all(func(b): return not b.visible), "All batches retire")
	for actor in views:
		actor.queue_free()
	battle.queue_free()
	await process_frame
	Actor.Models.forget()
	kit.finish("Weapon VFX")
