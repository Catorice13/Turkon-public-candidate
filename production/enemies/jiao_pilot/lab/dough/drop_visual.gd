extends Node3D

const Bao = preload("res://dough/CR_Bao.glb")
const BunShader = preload("res://dough/bun.gdshader")
const FlourShader = preload("res://dough/flour.gdshader")
const POWDER_SECONDS := 0.58
const DROP_HEIGHT := 3.65
const BUN_SCALE := 1.42
const TUFT_COUNT := 15

var bun: Node3D
var bun_paint := ShaderMaterial.new()
var ground_paint := ShaderMaterial.new()
var tuft_paint := ShaderMaterial.new()
var tufts: Array[MeshInstance3D] = []
var headings: Array[Vector3] = []
var speed: Array[float] = []
var widths: Array[float] = []
var resting_yaw := 0.

func setup(radius: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	resting_yaw = rng.randf_range(.60, 1.03)
	bun = Bao.instantiate()
	add_child(bun)
	bun_paint.shader = BunShader
	for part: MeshInstance3D in bun.find_children("*", "MeshInstance3D"):
		part.visible = "PleatedDough" in part.name
		part.material_override = bun_paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var paper := PlaneMesh.new()
	paper.size = Vector2.ONE * radius * 2.
	ground_paint.shader = FlourShader
	ground_paint.set_shader_parameter("phase", rng.randf_range(0., TAU))
	var ground := make_mesh(paper, ground_paint)
	ground.position.y = .028

	var flake := QuadMesh.new()
	flake.size = Vector2(1., .66)
	tuft_paint.shader = FlourShader
	tuft_paint.render_priority = 1
	tuft_paint.set_shader_parameter("puff", true)
	for i in TUFT_COUNT:
		var angle := (i + rng.randf_range(-.32, .32)) * TAU / TUFT_COUNT
		headings.append(Vector3(cos(angle), 0., sin(angle)))
		speed.append(rng.randf_range(.65, 1.03) * radius)
		widths.append(rng.randf_range(.23, .49))
		var tuft := make_mesh(flake, tuft_paint)
		tuft.hide()
		tufts.append(tuft)
	fall(0.)

func make_mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part

func fall(t: float) -> void:
	var gravity := pow(t, 1.7)
	bun.position.y = DROP_HEIGHT * (1. - gravity)
	bun.rotation = Vector3(.27 * (1. - t), resting_yaw - .45 * (1. - t), -.21 * (1. - t))
	bun.scale = Vector3(1. - .075 * t, 1. + .13 * t, 1. - .075 * t) * BUN_SCALE
	bun_paint.set_shader_parameter("opacity", lerpf(.13, .81, smoothstep(0., .36, t)))
	ground_paint.set_shader_parameter("progress", t)
	ground_paint.set_shader_parameter("strength", lerpf(.35, .94, t))

func scatter(seconds: float, camera: Camera3D) -> void:
	var age := seconds / POWDER_SECONDS
	var press := 1. - smoothstep(0., .125, seconds)
	bun.visible = press > 0.
	bun.position.y = .018
	bun.rotation = Vector3(0., resting_yaw, 0.)
	bun.scale = Vector3(1. + .25 * (1. - press), .29 + .45 * press, 1. + .25 * (1. - press)) * BUN_SCALE
	bun_paint.set_shader_parameter("opacity", press * .67)
	var out := 1. - pow(1. - clampf(seconds / .18, 0., 1.), 2.)
	ground_paint.set_shader_parameter("falling", false)
	ground_paint.set_shader_parameter("progress", out)
	ground_paint.set_shader_parameter("strength", 1. - smoothstep(.15, .85, age))
	tuft_paint.set_shader_parameter("strength", .86 * smoothstep(0., .08, age) * (1. - smoothstep(.23, 1., age)))
	for i in TUFT_COUNT:
		var tuft := tufts[i]
		tuft.show()
		tuft.position = headings[i] * speed[i] * (.16 + .84 * (1. - exp(-3.5 * age)))
		tuft.position.y = .06 + (.19 + widths[i] * .40) * sin(PI * pow(clampf(age, 0., 1.), .63))
		tuft.scale = Vector3.ONE * widths[i] * lerpf(.72, 1.48, age)
		tuft.look_at(tuft.global_position + camera.global_basis.z, camera.global_basis.y)
