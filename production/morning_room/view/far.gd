extends Node3D
## 远景：清晨的天，和倒挂在天上的港城。
## 正交镜头照不出真正的远方，所以天和城是跟着镜头走的布景，按“离水天线多高”摆放，单位是画面高度。
## 各有两份：一份给主镜头，一份给镜像镜头，后者颠倒过来，于是水里的城是正的。

const Mirror = preload("mirror.gd")
const City = preload("city.gd")
const SKY = preload("sky.gdshader")
const CITY = preload("city.gdshader")
## 水天线在画面中心上方多高：探索时、战斗时。战斗时它已经在画面外。
const HORIZON := Vector2(0.19, 0.85)
## 城的根部离水天线多高，最高的楼有多长。战斗时整幅画面的积水都要照得到城。
const ROOT := Vector2(0.58, 1.32)
const TOWER := Vector2(0.52, 0.92)
## 天幕要足够大，翻转时整块滚过去也不露边。
const SKY_SIZE := Vector2(8.0, 8.0)
const SKY_BASE := 1.0
const SKY_AWAY := 118.0
const CITY_AWAY := 98.0
## 稍稍侧过来、仰起来，看得出楼的厚度。
const POSE := Vector3(0.20, 0.32, 0.0)

var sky_paint := ShaderMaterial.new()
var city_paint := ShaderMaterial.new()

var _skies: Array[MeshInstance3D] = []
var _cities: Array[MultiMeshInstance3D] = []


func setup(cloud: Texture2D) -> void:
	sky_paint.shader = SKY
	sky_paint.set_shader_parameter("cloud", cloud)
	sky_paint.set_shader_parameter("base", SKY_BASE)
	sky_paint.set_shader_parameter("size", SKY_SIZE)
	city_paint.shader = CITY
	city_paint.set_shader_parameter("cloud", cloud)
	var sheet := QuadMesh.new()
	var row := MultiMesh.new()
	row.transform_format = MultiMesh.TRANSFORM_3D
	row.mesh = City.mesh()
	row.instance_count = 5
	for i in 5:
		row.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3((i - 2) * City.WIDTH, 0, 0)))
	for layer: int in [Mirror.REAL, Mirror.TWIN]:
		var sky := MeshInstance3D.new()
		sky.name = "Sky"
		sky.mesh = sheet
		sky.material_override = sky_paint
		var city := MultiMeshInstance3D.new()
		city.name = "City"
		city.multimesh = row
		city.material_override = city_paint
		for node: GeometryInstance3D in [sky, city]:
			node.layers = layer
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.extra_cull_margin = 200.0
			add_child(node)
		_skies.append(sky)
		_cities.append(city)


## 水天线在画面中心上方多少，单位是画面高度。
static func horizon(mix: float) -> float:
	return lerpf(HORIZON.x, HORIZON.y, mix)


## view 是主镜头，twin 是镜像镜头，tall 是画面高度（米），lift 见 water.gdshader，across 是镜头横向走了多远。
func follow(view: Transform3D, twin: Transform3D, tall: float, mix: float, lift: float, across: float) -> void:
	var line := horizon(mix)
	var length := lerpf(TOWER.x, TOWER.y, mix) * tall
	var slide := fposmod(-across * 0.05 / maxf(length, 0.1) + City.WIDTH * 0.5, City.WIDTH) - City.WIDTH * 0.5
	var pose := Basis.from_euler(POSE)
	for i in 2:
		var from := [view, twin][i] as Transform3D
		var zero := line if i == 0 else -line - lift
		var up := from.basis.y * tall
		_skies[i].global_transform = Transform3D(Basis(from.basis.x * SKY_SIZE.x * tall, up * SKY_SIZE.y, from.basis.z), from.origin - from.basis.z * SKY_AWAY + up * (zero + SKY_BASE))
		var root := from.origin - from.basis.z * CITY_AWAY + up * (zero + lerpf(ROOT.x, ROOT.y, mix))
		var turned := from.basis * pose
		_cities[i].global_transform = Transform3D(turned.scaled(Vector3.ONE * length), root + turned.x * slide * length)
	sky_paint.set_shader_parameter("drift", Vector2(across * 0.0016, 0.0))


## 翻转时天和城跟着世界一起滚。只转主镜头那一份，这时倒影已经收掉了。
func spin(view: Transform3D, hub: Vector3, angle: float) -> void:
	if angle == 0.0:
		return
	var turn := Transform3D(Basis.IDENTITY, hub) * Transform3D(Basis(-view.basis.z, angle), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -hub)
	_skies[0].global_transform = turn * _skies[0].global_transform
	_cities[0].global_transform = turn * _cities[0].global_transform


func veil(amount: float) -> void:
	sky_paint.set_shader_parameter("veil", amount)
	city_paint.set_shader_parameter("veil", amount)
