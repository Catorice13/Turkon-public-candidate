extends Node3D

const Metal = preload("metal.gd")
const STONE = preload("stone.gdshader")
const REVIEW = "res://../../production/reviews/mint/"
var mint := Metal.new()
var coin := mint.make()
var bar := mint.make(true)
var seconds := 0.
var paused := false


func _ready() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_4X
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = .72
	cam.position = Vector3(0,1.42,1.9)
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color("192e32")
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color("ffe7c6")
	cam.environment.ambient_light_energy = .32
	cam.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	cam.environment.tonemap_exposure = 1.
	cam.environment.ssao_enabled = true
	cam.environment.ssao_radius = .10
	cam.environment.ssao_intensity = 2.6
	add_child(cam)
	cam.look_at(Vector3(0,.19,0))
	var base := MeshInstance3D.new()
	base.mesh = PlaneMesh.new()
	var stone := ShaderMaterial.new()
	stone.shader = STONE
	base.material_override = stone
	add_child(base)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-51,-38,0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 5.
	sun.shadow_normal_bias = .25
	sun.light_angular_distance = 4
	sun.light_energy = .8
	add_child(sun)
	add_child(coin)
	add_child(bar)
	_pose(0.)
	var args := OS.get_cmdline_user_args()
	if "stills" in args or "film" in args:
		set_process(false)
		await _capture("film" in args, base,cam)
		get_tree().quit()


func _pose(t: float) -> void:
	coin.position = Vector3(-.35,.239+sin(t*2.9)*.014,0)
	coin.basis = Basis(Vector3.RIGHT,-.27)*Metal.orient(false, -.21+t*TAU/3.6)
	bar.position = Vector3(.199,.137+sin(t*2.9+.7)*.009,0)
	bar.basis = Metal.orient(true,.22+.34*sin(t*TAU/7.2))


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().quit()
	elif event.is_action_pressed("ui_accept"):
		paused = not paused
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		paused = true
		seconds += event.relative.x*.007
		_pose(seconds)


func _process(delta: float) -> void:
	if not paused:
		seconds += delta
		_pose(seconds)


func _capture(film: bool, base: Node3D, cam: Camera3D) -> void:
	var path := ProjectSettings.globalize_path(REVIEW).simplify_path()+"/"
	DirAccess.make_dir_recursive_absolute(path+"frames")
	for i in 6:
		await RenderingServer.frame_post_draw
	for i in (216 if film else 4):
		if i == 3 and not film:
			base.hide()
			var ink := StandardMaterial3D.new()
			ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			ink.albedo_color = Color.BLACK
			coin.material_override = ink
			bar.material_override = ink
			cam.environment.background_color = Color.WHITE
		_pose(i/30. if film else [0.,1.,1.92,0.][i])
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		var err := image.save_jpg(path+"frames/%03d.jpg"%i,.97) if film else image.save_png(path+"die%d.png"%i)
		if err != OK:
			push_error(error_string(err))
			return


func _exit_tree() -> void:
	Metal.Models.forget()
