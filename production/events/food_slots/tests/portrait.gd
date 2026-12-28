extends SceneTree
## Side-by-side shape check from the normal room pitch, outside the playable scene.
const Bonbon = preload("../bonbon.gd")
const Light = preload("../../../mall_room/view/light.gd")


func _initialize() -> void:
	call_deferred("_stage")


func _stage() -> void:
	var rig := Light.new()
	root.add_child(rig)
	var env := rig.get_child(1) as WorldEnvironment
	env.environment = env.environment.duplicate()
	env.environment.background_color = Color("d9e2e7")
	root.msaa_3d = Viewport.MSAA_4X
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.65
	root.add_child(cam)
	cam.position = Vector3(0,2.31,10)
	cam.look_at(Vector3.ZERO)
	var flat := StandardMaterial3D.new()
	flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flat.albedo_color = Color("121824")
	for i in 3:
		var body := Bonbon.new()
		root.add_child(body)
		body.build()
		body.pose(16)
		body.position = Vector3((i-1)*1.56,-0.086,0)
		if i == 1:
			body.rotation.y = PI*0.43
		elif i == 2:
			for p in body.get_children():
				p.material_override = flat
