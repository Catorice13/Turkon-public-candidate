extends Node3D
## 商场的光：中庭天窗落下的一束主光管影子和体积，天空盒只给冷色的底光；店铺和灯带的光在各处自己的节点上。
## 另外铺一片“只在倒影里看得见”的吊顶灯：镜头看不到它，反射探头看得到，所以瓷砖上会映出一格格顶灯。

const SeeThrough = preload("../see_through/see_through.gd")

## 换层时沿用同一份，不用重新烘一遍反射。
static var _shared: Environment


func _init() -> void:
	# 软影默认的取样太少，大片白墙上会看到网点。这是运行时的全局设置，不改工程文件。
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	var sun := DirectionalLight3D.new()
	sun.name = "Skylight"
	sun.basis = Basis.looking_at(Vector3(0.30, -1.0, -0.42).normalized(), Vector3.FORWARD)
	sun.light_color = Color("fff1dc")
	sun.light_energy = 1.05
	sun.light_specular = 0.3
	# 用普通的柔边：按光源大小算的软影在这个镜头距离上会露出网点。
	sun.light_angular_distance = 0.0
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.shadow_normal_bias = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)
	if _shared == null:
		_shared = _air()
	var world := WorldEnvironment.new()
	world.environment = _shared
	add_child(world)


func _air() -> Environment:
	var dome := ProceduralSkyMaterial.new()
	dome.sky_top_color = Color("9fb6d6")
	dome.sky_horizon_color = Color("3d4d68")
	dome.ground_horizon_color = Color("232c3d")
	dome.ground_bottom_color = Color("171d29")
	dome.sun_angle_max = 1.0
	var sky := Sky.new()
	sky.sky_material = dome
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color("121a2b")
	air.sky = sky
	air.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	air.ambient_light_energy = 0.30
	air.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	air.tonemap_mode = Environment.TONE_MAPPER_ACES
	air.tonemap_exposure = 1.0
	air.tonemap_white = 6.0
	air.ssao_enabled = true
	air.ssao_radius = 0.8
	air.ssao_intensity = 2.6
	air.ssil_enabled = true
	air.ssil_radius = 4.0
	air.ssil_intensity = 1.1
	air.ssr_enabled = true
	air.ssr_max_steps = 128
	air.ssr_fade_in = 0.05
	air.ssr_fade_out = 0.3
	air.ssr_depth_tolerance = 0.35
	air.glow_enabled = true
	air.glow_intensity = 0.7
	air.glow_strength = 0.95
	air.glow_bloom = 0.02
	air.glow_hdr_threshold = 1.0
	air.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	return air
