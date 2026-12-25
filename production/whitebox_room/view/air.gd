extends Node3D
## 早市的清晨光线和贴地薄雾。雾只有一小片，场地大时由调用方带着它跟镜头走。

const Models = preload("models.gd")
const MIST = preload("mist.gdshader")

## 换层时天空沿用同一份，不用重新烘一遍反射。
static var _shared: Environment

var mist := Node3D.new()


func _init() -> void:
	_light()
	add_child(mist)
	for i in 3:
		_mist(0.18 + 0.28 * i, 0.11 - 0.025 * i, 0.22 + 0.11 * i)


func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-38.0), deg_to_rad(98.0), 0)
	sun.light_color = Color("ffe6c4")
	sun.light_energy = 1.9
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)
	if _shared == null:
		_shared = _weather()
	var world := WorldEnvironment.new()
	world.environment = _shared
	add_child(world)


func _weather() -> Environment:
	var sky_paint := ProceduralSkyMaterial.new()
	sky_paint.sky_top_color = Color("8fb4cf")
	sky_paint.sky_horizon_color = Color("f3dcc6")
	sky_paint.ground_horizon_color = Color("e4dcd2")
	sky_paint.ground_bottom_color = Color("9fb0b6")
	sky_paint.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_paint
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("dfe6e6")
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.6
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.15
	environment.ssao_enabled = true
	environment.ssao_radius = 0.9
	environment.ssao_intensity = 2.0
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		environment.ssil_enabled = true
		environment.ssr_enabled = true
		environment.ssr_max_steps = 48
	environment.glow_enabled = true
	environment.glow_intensity = 0.35
	return environment


func _mist(height: float, strength: float, scale_value: float) -> void:
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(70, 70)
	var paint := ShaderMaterial.new()
	paint.shader = MIST
	paint.set_shader_parameter("strength", strength)
	paint.set_shader_parameter("scale", scale_value)
	var node := Models.part(sheet, paint, Vector3.UP * height)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.add_child(node)
