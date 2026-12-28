extends SceneTree
## Isolate overlay transitions and compare expanded geometry independently of indexing.
const Kit = preload("../../whitebox_room/tests/kit.gd")
const View = preload("../../whitebox_room/view/foe_view.gd")
const Film = preload("../../whitebox_room/view/foes/cheese_film.gd")


func _initialize() -> void:
	await process_frame
	var kit := Kit.new(self)
	var battle := kit.field([Kit.BAGUETTE])
	var foe := battle.add_foe(preload("res://combat/content/lasagna.tres"),Vector3.FORWARD*2)
	var view := View.new()
	battle.add_child(view)
	view.setup(foe)
	view.show_off(true)
	for state: Vector2i in [Vector2i.ZERO,Vector2i(0,20),Vector2i(3,14),Vector2i(0,10),
			Vector2i(0,4),Vector2i.ZERO,Vector2i(2,0),Vector2i.ZERO]:
		foe.flash = state.x
		foe.frozen = state.y
		view.present(Kit.Battle.DT)
		var expected := view._flash if state.x>0 else (view._frost if state.y>0 else null)
		kit.expect(view._meshes.all(func(m): return m.material_overlay==expected), "flash/freeze "+str(state))
		if state.y>0:
			kit.expect(is_equal_approx(view._frost.albedo_color.a,0.56*smoothstep(0,14,state.y)), "Frost fades in place")
	kit.expect(view._actor is View.Lasagna and not view.edge.shells.is_empty()
		and view.edge.shells.all(func(m): return not m.get_parent() is Film), "Cheese film never emits its own warning edge")
	var film := Film.new()
	battle.add_child(film)
	film.setup(2,StandardMaterial3D.new())
	var trace := PackedInt32Array()
	for age: float in [-1.0,0.0,3.0,7.0,10.0]:
		film.stretch(Transform3D(Basis(Vector3.UP,age*0.12),Vector3(0,0.3,0.5)),0.8,age)
		var data := film.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		var indexed := data[Mesh.ARRAY_INDEX]!=null
		var count: int = data[Mesh.ARRAY_INDEX].size() if indexed else points.size()
		var valid := film.visible and count==1728
		for k in count:
			var id: int = data[Mesh.ARRAY_INDEX][k] if indexed else k
			valid = valid and points[id].is_finite() and normals[id].is_finite()
			trace.append(hash(points[id]))
			trace.append(hash(normals[id]))
		kit.expect(valid,"Film triangles and normals at age "+str(age))
	print("FILM expanded geometry hash=",hash(trace))
	film.stretch(Transform3D.IDENTITY,0,11)
	kit.expect(not film.visible,"Film retracts at tick 11")
	battle.queue_free()
	await process_frame
	View.Models.forget()
	kit.finish("Enemy feedback")
