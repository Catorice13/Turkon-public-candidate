extends Node3D
## 早市的天光、早雾和云水。全部只有镜头周围一片，跟着镜头走，场地多大都一样。
## 雾是真正有厚度的体积雾，阳光穿得过去；水和积水是真正的镜面反射，见 mirror.gd。

const PartyFrame = preload("res://combat/party_frame.gd")
const Plan = preload("res://floors/floor_plan.gd")
const Mirror = preload("mirror.gd")
const Far = preload("far.gd")
const FOG = preload("fog.gdshader")
const WATER = preload("water.gdshader")
## 水面比石埠低多少。
const DROP := 0.55
const MASK_SCALE := 3
const MASK_EDGE := 14
const HAZE := Color(0.87, 0.90, 0.89)

## 换层时沿用同一份，不用重新算。
static var _cloud: ImageTexture
static var _grain: Image
static var _sky: Environment
static var _mirror_sky: Environment

var mirror := Mirror.new()
var far := Far.new()
var sun := DirectionalLight3D.new()
var fog := FogVolume.new()
var fog_paint := ShaderMaterial.new()
var water := MeshInstance3D.new()
var water_paint := ShaderMaterial.new()
## 用到噪声和倒影的材质，加进来以后由这里统一更新。
var wet: Array[ShaderMaterial] = []

## 翻转时由 flip.gd 调整。都为默认值时就是平常的早晨。
var level := 1.0
var surge := 0.0
## 风停的程度：水面静下来，水上的雾也让开，倒影才看得清。
var still := 0.0
var veil := 0.0
## 倒挂的地块：x、z、离地多高、周围的雾多浓。
var aloft := Vector4(0.0, 0.0, 4.2, 0.0)
## 远景跟着转的角度，和绕着转的那一点。
var spin := 0.0
var hub := Vector3.ZERO
var roll := Transform3D.IDENTITY
## 翻转把人搬到了别处，花纹要跟着挪，看起来才没有换地方。
var shift := Vector2.ZERO
var ground_shift := Vector2.ZERO
## 石埠脚印：白的是陆地，和交给着色器的是同一张。
var _land: Image
var _land_box := Rect2()


static func noise_ready() -> bool:
	return _cloud != null


## 纯计算，可以放到别的线程。
static func make_noise() -> Image:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = 7
	noise.frequency = 0.014
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.52
	var image := noise.get_seamless_image(256, 256, false, false, 0.25, true)
	image.generate_mipmaps()
	return image


static func keep_noise(image: Image) -> void:
	_grain = image
	_cloud = ImageTexture.create_from_image(image)


static func cloud() -> Texture2D:
	return _cloud


## 和 wet.gdshaderinc 里的 mist 同一张图、同一种取法。
static func mist(p: Vector2) -> float:
	var at := p * Vector2(_grain.get_size()) - Vector2(0.5, 0.5)
	var low := at.floor()
	var part := at - low
	var read := func(x: float, y: float) -> float: return _grain.get_pixel(posmod(int(low.x + x), _grain.get_width()), posmod(int(low.y + y), _grain.get_height())).r
	return lerpf(lerpf(read.call(0, 0), read.call(1, 0), part.x), lerpf(read.call(0, 1), read.call(1, 1), part.x), part.y)


## 石板上这一点积没积水：正的是水洼，和 stone.gdshader 画出来的洼地对得上。
static func soaked(at: Vector2, soak := 0.47) -> float:
	return mist(at * 0.045) * 0.70 + mist(at * 0.19 + Vector2(0.37, 0.37)) * 0.30 - (1.0 - soak) - 0.012


## 这一点是不是石埠。脚印还没算好时都算不是水也不是地。
func on_land(at: Vector2) -> bool:
	var spot := Vector2i((at - _land_box.position) * MASK_SCALE)
	return Rect2i(Vector2i.ZERO, _land.get_size()).has_point(spot) and _land.get_pixelv(spot).r > 0.5


## 石埠上的一汪汪积水：离洼边多深，没有就是负的。
func puddle(at: Vector3) -> float:
	var spot := Vector2(at.x, at.z)
	return soaked(spot) if _land != null and _grain != null and on_land(spot) else -1.0


## 石埠四周和水道里的云水：离岸大约几米，在岸上就是负的。
func afloat(at: Vector3) -> float:
	var spot := Vector2(at.x, at.z)
	if _land == null or on_land(spot):
		return -1.0
	for i in 8:
		if on_land(spot + Vector2.RIGHT.rotated(TAU * i / 8.0) * 0.5):
			return 0.2
	return 1.0


func _init() -> void:
	name = "Weather"


func setup() -> void:
	_light()
	add_child(mirror)
	mirror.eye.environment = _mirror_sky
	add_child(far)
	far.setup(_cloud)
	_water()
	_fog()


func add_wet(paint: ShaderMaterial) -> void:
	paint.set_shader_parameter("cloud", _cloud)
	paint.set_shader_parameter("mirror", mirror.get_texture())
	paint.set_shader_parameter("mirror_zoom", Mirror.ZOOM)
	wet.append(paint)


func _light() -> void:
	# 太阳在右前方的雾后面，斜着照过来：湿石板有反光，人的轮廓有一道亮边。
	var way := (PartyFrame.right() * 0.86 + PartyFrame.ahead() * 0.52).normalized()
	var tilt := deg_to_rad(33.0)
	sun.basis = Basis.looking_at(-(way * cos(tilt) + Vector3.UP * sin(tilt)))
	sun.light_color = Color("ffe0ba")
	sun.light_energy = 2.8
	sun.light_volumetric_fog_energy = 2.6
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)
	# 镜头一侧的天光，把脸照亮，不投影。
	var fill := DirectionalLight3D.new()
	fill.basis = Basis.looking_at((PartyFrame.ahead() * 0.8 + PartyFrame.right() * 0.35 + Vector3.DOWN * 0.75).normalized())
	fill.light_color = Color("cfe2ee")
	fill.light_energy = 0.55
	fill.light_specular = 0.0
	fill.light_volumetric_fog_energy = 0.0
	add_child(fill)
	if _sky == null:
		_sky = _environment()
		_mirror_sky = _plain(_sky)
	var world := WorldEnvironment.new()
	world.environment = _sky
	add_child(world)


func _environment() -> Environment:
	var paint := ProceduralSkyMaterial.new()
	paint.sky_top_color = Color("7fa3bb")
	paint.sky_horizon_color = Color("f1dcc6")
	paint.ground_horizon_color = Color("dfdcd4")
	paint.ground_bottom_color = Color("8ea2a8")
	paint.sun_angle_max = 24.0
	var sky := Sky.new()
	sky.sky_material = paint
	var out := Environment.new()
	out.background_mode = Environment.BG_COLOR
	out.background_color = HAZE
	out.sky = sky
	out.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	out.ambient_light_energy = 0.55
	out.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	out.tonemap_mode = Environment.TONE_MAPPER_AGX
	out.tonemap_exposure = 1.12
	out.ssao_enabled = true
	out.ssao_radius = 0.9
	out.ssao_intensity = 2.0
	out.ssil_enabled = true
	out.glow_enabled = true
	out.glow_intensity = 0.40
	out.glow_bloom = 0.04
	# AgX 会把亮处的颜色洗淡，补回一点，天和水才有清晨的青。
	out.adjustment_enabled = true
	out.adjustment_saturation = 1.18
	out.adjustment_contrast = 1.06
	# 整体密度为零，雾只从 FogVolume 里来，才能贴着水面、绕开石埠。
	out.volumetric_fog_enabled = true
	out.volumetric_fog_density = 0.0
	out.volumetric_fog_albedo = Color.WHITE
	out.volumetric_fog_length = 90.0
	out.volumetric_fog_detail_spread = 1.0
	out.volumetric_fog_anisotropy = 0.35
	out.volumetric_fog_ambient_inject = 0.9
	out.volumetric_fog_sky_affect = 1.0
	RenderingServer.environment_set_volumetric_fog_volume_size(160, 128)
	return out


## 倒影里不再叠一层雾和后期，亮度保持线性，留给主画面一起处理。
static func _plain(from: Environment) -> Environment:
	var out: Environment = from.duplicate()
	out.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	out.tonemap_exposure = 1.0
	out.ssao_enabled = false
	out.ssil_enabled = false
	out.glow_enabled = false
	out.adjustment_enabled = false
	out.volumetric_fog_enabled = false
	return out


func _water() -> void:
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(170, 170)
	water_paint.shader = WATER
	water_paint.set_shader_parameter("haze", HAZE)
	add_wet(water_paint)
	water.name = "Water"
	water.mesh = sheet
	water.material_override = water_paint
	water.layers = Mirror.REAL
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


func _fog() -> void:
	fog_paint.shader = FOG
	fog_paint.set_shader_parameter("cloud", _cloud)
	fog_paint.set_shader_parameter("drop", DROP)
	var ahead := PartyFrame.ahead()
	fog_paint.set_shader_parameter("ahead", Vector2(ahead.x, ahead.z))
	fog.name = "MorningFog"
	fog.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog.size = Vector3(64, 9.0, 64)
	fog.material = fog_paint
	add_child(fog)


## 石埠的脚印：雾和水边的浪线据此避开陆地。
static func footprint(plan: Plan, waterways: Array[Rect2] = []) -> Array:
	var rects: Array[Rect2] = []
	for room in plan.rooms:
		for rect in Plan.rects_of(room.bounds, room.cuts):
			rects.append(Rect2(rect).grow(0.4))
	for link in plan.links:
		for i in link.points.size() - 1:
			rects.append(Rect2(Plan.lane_rect(link, i)).grow(0.4))
	var box := rects[0]
	for rect in rects:
		box = box.merge(rect)
	box = box.grow(MASK_EDGE)
	box = Rect2(box.position.floor(), box.size.ceil())
	var image := Image.create(int(box.size.x) * MASK_SCALE, int(box.size.y) * MASK_SCALE, false, Image.FORMAT_L8)
	for rect in rects:
		image.fill_rect(Rect2i((rect.position - box.position) * MASK_SCALE, rect.size * MASK_SCALE), Color.WHITE)
	# 斜切的角是水。
	for room in plan.rooms:
		var low := Vector2(room.bounds.position) - Vector2(0.4, 0.4)
		var high := Vector2(room.bounds.end) + Vector2(0.4, 0.4)
		for i in 4:
			var cut := room.cuts[i]
			if cut.z != Plan.CHAMFER:
				continue
			for k in cut.y * MASK_SCALE:
				var wide := cut.x * (1.0 - float(k) / (cut.y * MASK_SCALE))
				var y := low.y + float(k) / MASK_SCALE if i < 2 else high.y - float(k + 1) / MASK_SCALE
				var x := low.x if i == 0 or i == 3 else high.x - wide
				image.fill_rect(Rect2i((Vector2(x, y) - box.position) * MASK_SCALE, Vector2i(ceili(wide * MASK_SCALE), 1)), Color.BLACK)
	for channel in waterways:
		image.fill_rect(Rect2i(((channel.position - box.position) * MASK_SCALE).round(), (channel.size * MASK_SCALE).round()), Color.BLACK)
	var full := image.get_size()
	image.resize(maxi(full.x / 3, 1), maxi(full.y / 3, 1), Image.INTERPOLATE_BILINEAR)
	image.resize(full.x, full.y, Image.INTERPOLATE_CUBIC)
	return [image, box]


func set_ground(made: Array) -> void:
	var mask := ImageTexture.create_from_image(made[0])
	var box: Rect2 = made[1]
	_land = made[0]
	_land_box = box
	for paint: ShaderMaterial in [fog_paint, water_paint]:
		paint.set_shader_parameter("ground", mask)
		paint.set_shader_parameter("ground_box", Vector4(box.position.x, box.position.y, box.size.x, box.size.y))


## 画面实际有多高（米）。窗口比 16:9 窄时镜头改按宽度取景。
static func view_height(camera: Camera3D) -> float:
	if camera.keep_aspect == Camera3D.KEEP_HEIGHT:
		return camera.size
	var window := camera.get_viewport().get_visible_rect().size
	return camera.size * window.y / maxf(window.x, 1.0)


func follow(camera: Camera3D, mix: float) -> void:
	mix = smoothstep(0.0, 1.0, mix)
	mirror.follow(camera)
	var view := camera.get_camera_transform()
	var tall := view_height(camera)
	var back := view.basis.z
	var focus := view.origin - back * (view.origin.y / back.y)
	var flat := Vector2(focus.x, focus.z)
	var lift := 2.0 * DROP * view.basis.y.y / tall
	var across := PartyFrame.right().dot(focus + Vector3(shift.x, 0, shift.y))
	far.follow(view, mirror.eye.global_transform, tall, mix, lift, across)
	far.veil(veil)
	far.spin(view, hub, spin)

	water.global_transform = roll * Transform3D(Basis.IDENTITY, Vector3(focus.x, -DROP, focus.z))
	water_paint.set_shader_parameter("base", flat)
	water_paint.set_shader_parameter("lift", lift)
	water_paint.set_shader_parameter("dip", back.y)
	water_paint.set_shader_parameter("horizon", 0.5 + Far.horizon(mix))
	water_paint.set_shader_parameter("ground_shift", ground_shift)
	water_paint.set_shader_parameter("thin", smoothstep(0.75, 1.35, absf(spin)))
	for paint in wet:
		paint.set_shader_parameter("level", level)
		paint.set_shader_parameter("shift", shift)
		paint.set_shader_parameter("still", still)

	fog.global_transform = Transform3D(Basis(Vector3.UP, PartyFrame.YAW), Vector3(focus.x, 4.5 - DROP - 0.15, focus.z) + PartyFrame.ahead() * 8.0)
	fog_paint.set_shader_parameter("focus", flat)
	fog_paint.set_shader_parameter("shift", shift)
	fog_paint.set_shader_parameter("ground_shift", ground_shift)
	fog_paint.set_shader_parameter("surge", surge)
	fog_paint.set_shader_parameter("aloft", aloft)
	# 战斗时俯角大，视线穿过的雾更短，石埠上再收薄一点，招式和预警要看得清。
	fog_paint.set_shader_parameter("over_stone", lerpf(0.050, 0.022, mix))
	fog_paint.set_shader_parameter("over_water", lerpf(0.15, 0.30, mix) * (1.0 - 0.65 * still))
	fog_paint.set_shader_parameter("shoreline", 0.085 * (1.0 - mix) * (1.0 - still))
	var line := Far.horizon(mix) * tall / back.y
	fog_paint.set_shader_parameter("bank_from", Vector2(line - lerpf(6.0, 5.0, mix), line))
