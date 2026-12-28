extends SceneTree
## Production material and silhouette plate, not a playable scene.
const Stage = preload("../room.gd")


func _initialize() -> void:
	await process_frame
	var weather := Stage.Weather.new()
	root.add_child(weather)
	Stage.Weather.keep_noise(Stage.Weather.make_noise())
	weather.setup()
	weather.water.hide()
	weather.fog.hide()
	weather.far.hide()
	root.msaa_3d = Viewport.MSAA_4X
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 6.63
	root.add_child(cam)
	cam.position = Vector3(0,0.81,-1.04)+Vector3(0,sin(Stage.Room.PartyFrame.PITCH_FIGHT),cos(Stage.Room.PartyFrame.PITCH_FIGHT))*20
	cam.look_at(Vector3(0,0.81,-1.04))
	var paint := ShaderMaterial.new()
	paint.shader = Stage.Quay.SOLID
	paint.set_shader_parameter("cloud",Stage.Weather.cloud())
	var black := StandardMaterial3D.new()
	black.albedo_color = Color("111b23")
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var w := Stage.Room.new()
	root.add_child(w)
	w.setup(0)
	for side: float in [-1,1]:
		var model := Stage.Balance.new()
		root.add_child(model)
		model.build(w.layout,paint)
		model.rotation.y = 0
		model.position.x = side*2.84
		model.present(w)
		if side > 0:
			for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
				part.material_override = black
	for i in 5:
		await RenderingServer.frame_post_draw
	var output := OS.get_cmdline_user_args()[0]
	quit(root.get_texture().get_image().save_png(output))
