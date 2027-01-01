extends Node3D
## 回转寿司店：黑镜面石地、嵌着不锈钢传送带的石英台桌、远侧的吧台、冷白细灯带、暖色吊灯。以后的首领房接着它搭。
## build() 是出图用的一角；furnish() 按给定的一整圈传送带布置，对练房用。
## 白天光、调色、泛光和倒影的做法全部沿用百货美食广场（mall_room/view/light.gd），只把地面换成黑的。

const Forge = preload("../../mall_room/view/forge.gd")
const Coat = preload("../../mall_room/view/coat.gd")
const Light = preload("../../mall_room/view/light.gd")
const SeeThrough = preload("../../mall_room/see_through/see_through.gd")
const FLOOR = preload("floor.gdshader")
const Belt = preload("belt.gd")
## 与商场一致：反射探头只看固定的场景，和“只在倒影里出现”的吊顶灯。
const PLACE_LAYER := 1 << 9
const MIRROR_LAYER := 1 << 10

static var walnut := Coat.new(Color("8a5636"), 0.34)
static var ash := Coat.new(Color("d8b48a"), 0.30)
static var ink_stone := Coat.new(Color("1b1e24"), 0.10)
static var plaster := Coat.new(Color("dcdfe4"), 0.42)
const DISHES := Belt.DISHES

var belt := Belt.new()
## 近处的台桌挡住人时局部变淡，用法见 see_through.gd。
var see := SeeThrough.new()
var paint := safe(see.paint())
var stone := ShaderMaterial.new()
var _floor: MeshInstance3D


## 钢片前沿这样极窄的面，抗锯齿会采到面外，颜色变成负数，泛光把那一点烧成一团白。这家店的材质都先压住。
static func safe(skin: ShaderMaterial) -> ShaderMaterial:
	skin.set_shader_parameter("safe_tint", true)
	skin.next_pass.set_shader_parameter("safe_tint", true)
	return skin


## 场地是以原点为中心的一块，带子沿远离镜头的两条边走。
func build(half := Vector2(5.4, 5.0)) -> void:
	_ground()
	const R := 3.2
	var points := PackedVector2Array([Vector2(12.0, -half.y)])
	for i in 19:
		var a := PI * 0.5 * i / 18.0
		points.append(Vector2(-half.x + R - R * sin(a), -half.y + R - R * cos(a)))
	points.append(Vector2(-half.x, 12.0))
	_table(points, false, Vector2(-1.0, -1.0), 1.0)
	for s: float in [3.0, 7.0, 11.0, 15.0, 19.0]:
		_foot_light(s)
	_counter(Vector3.ZERO, half, 22.0, 1.5)
	_ceiling(Vector3.ZERO, Vector2(13, 13))


## 一整圈台桌，line 是带子中线；活板门在离 door 最近的地方，宽 wide 米。远侧两边接吧台。
func furnish(line: PackedVector2Array, door: Vector3, wide: float) -> void:
	_ground()
	var box := Rect2(line[0], Vector2.ZERO)
	for p in line:
		box = box.expand(p)
	var middle := Vector3(box.get_center().x, 0, box.get_center().y)
	var half := box.size * 0.5
	belt.line = line
	belt.closed = true
	belt._measure()
	var s := belt.near(door)
	_table(line, true, Vector2(s - wide * 0.5, s + wide * 0.5), 0.0)
	for i in 14:
		_foot_light(belt.long * (i + 0.5) / 14.0)
	_counter(middle, half, maxf(half.x, half.y) * 2.0 + 6.0, 0.0)
	_ceiling(middle, half + Vector2(5, 5))


func _ground() -> void:
	stone.shader = FLOOR
	stone.set_shader_parameter("tile", 1.2)
	add_child(Light.new())
	var ground := PlaneMesh.new()
	ground.size = Vector2(110, 110)
	_floor = _hang(ground, stone, false)
	_floor.name = "Floor"


func _table(line: PackedVector2Array, loop: bool, door: Vector2, outer: float) -> void:
	belt.name = "Belt"
	add_child(belt)
	belt.build(line, loop, paint, door, outer)
	for skin in belt.skins:
		see.adopt(skin)
	for node: GeometryInstance3D in belt.find_children("*", "GeometryInstance3D", true, false):
		# 会走的碟子不进反射探头：探头只拍一次，拍进去就成了不动的倒影。地上实时的倒影照常有。
		node.layers = 1 if node.has_meta(&"moving") else 1 | PLACE_LAYER


## 台下那道冷光照在镜面地上的一点亮。
func _foot_light(s: float) -> void:
	var here := belt._cross(s)
	_lamp(here.origin + Vector3.UP * 0.5 - here.basis.z * 1.25, Color("cfe6ff"), 0.5, 4.0)


## 拍近景用：收起地面，灯光和倒影照旧。
func hide_ground(off: bool) -> void:
	_floor.visible = not off


func _hang(mesh: Mesh, with: Material, shadow := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = with
	node.layers = 1 | PLACE_LAYER
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


## 带外的吧台：黑石台身、浅木台面、台下一道暖光；背后是胡桃木格栅墙，夹着一格格亮着的展示柜。
func _counter(middle: Vector3, half: Vector2, wide: float, shift: float) -> void:
	var f := Forge.new()
	for turn in 2:
		# turn 0 沿 x 那一边，1 沿 z 那一边。
		var spin := Basis.IDENTITY if turn == 0 else Basis(Vector3.UP, PI * 0.5)
		var off := (half.y if turn == 0 else half.x) + 1.25
		var frame := Transform3D(spin, middle + spin * Vector3(shift if turn == 0 else -shift, 0, -off))
		var put := func(x: float, y: float, z: float) -> Transform3D: return frame * Transform3D(Basis.IDENTITY, Vector3(x, y, z))
		f.box(put.call(0.0, 0.0, -0.85), Vector3(wide, 0.98, 0.62), ink_stone, 0.02)
		f.box(put.call(0.0, 0.98, -0.80), Vector3(wide, 0.07, 0.86), ash, 0.02)
		f.box(put.call(0.0, 0.93, -0.50), Vector3(wide, 0.03, 0.03), Coat.warm)
		f.box(put.call(0.0, 0.0, -0.52), Vector3(wide, 0.06, 0.03), Coat.cool)
		# 后墙
		f.box(put.call(0.0, 0.0, -3.0), Vector3(wide, 3.6, 0.2), plaster)
		var bars := floori(wide / 0.36)
		for i in bars:
			var x := -wide * 0.5 + (i + 0.5) * 0.36
			if posmod(i, 10) in [4, 5, 6, 7]:
				continue
			f.box(put.call(x, 0.0, -2.84), Vector3(0.16, 3.6, 0.12), walnut, 0.02)
		for k in floori(bars / 10.0):
			var x := -wide * 0.5 + (k * 10 + 6.0) * 0.36
			f.box(put.call(x, 1.10, -2.88), Vector3(1.34, 1.5, 0.05), Coat.lamp(Color("ffe2b8"), 1.5))
			for y: float in [1.06, 1.84, 2.60]:
				f.box(put.call(x, y, -2.72), Vector3(1.40, 0.05, 0.36), walnut, 0.01)
			for j in 5:
				f.tube(put.call(x - 0.48 + j * 0.24, 1.11 + (0.78 if j % 2 == 0 else 0.0), -2.70), 0.07, 0.085, 0.20 + 0.06 * (j % 3), Coat.new(DISHES[(j + k) % 5], 0.15), 14, 0.01)
		# 吊灯：黄铜罩，里面一颗暖灯。
		var lamps := floori(wide / 2.6)
		for i in lamps:
			var at: Transform3D = put.call((i - (lamps - 1) * 0.5) * 2.6, 2.15, -0.85)
			f.lathe(at, PackedVector2Array([Vector2(0.30, 0.0), Vector2(0.27, 0.10), Vector2(0.10, 0.26), Vector2(0.03, 0.30), Vector2(0.03, 0.36)]), Coat.new(Color("c98f4a"), 0.22, 0.9), 28)
			f.lathe(at, PackedVector2Array([Vector2(0.0, 0.02), Vector2(0.10, 0.03), Vector2(0.13, 0.10), Vector2(0.06, 0.16)]), Coat.lamp(Color("ffd9a0"), 5.0), 20)
			f.tube(at.translated_local(Vector3.UP * 0.36), 0.008, 0.008, 2.6, Coat.black, 6)
			if i % 2 == 0:
				_lamp(at.origin + Vector3.DOWN * 0.25, Color("ffc98a"), 1.5, 5.0)
	_hang(f.mesh(), paint).name = "Counter"


func _lamp(at: Vector3, tint: Color, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.omni_attenuation = 1.3
	lamp.light_specular = 0.0
	add_child(lamp)


## 镜头看不到的吊顶：一格格顶灯只映在地面、钢片和寿司的高光里。
func _ceiling(middle: Vector3, half: Vector2) -> void:
	var f := Forge.new()
	const TALL := 4.6
	f.face([middle + Vector3(-half.x, TALL + 0.1, -half.y), middle + Vector3(half.x, TALL + 0.1, -half.y), middle + Vector3(half.x, TALL + 0.1, half.y), middle + Vector3(-half.x, TALL + 0.1, half.y)], Vector3.DOWN, Coat.new(Color("2b323f"), 0.9))
	var across := floori(half.x * 2.0 / 3.6)
	var deep := floori(half.y * 2.0 / 2.9)
	for i in across:
		for k in deep:
			var at := middle + Vector3((i - (across - 1) * 0.5) * 3.4, TALL, (k - (deep - 1) * 0.5) * 2.6)
			f.face([at + Vector3(-1.15, 0, -0.09), at + Vector3(1.15, 0, -0.09), at + Vector3(1.15, 0, 0.09), at + Vector3(-1.15, 0, 0.09)], Vector3.DOWN, Coat.lamp(Color("fff3e0"), 2.6))
	var node := _hang(f.mesh(), paint, false)
	node.name = "CeilingMirror"
	node.layers = MIRROR_LAYER
	var probe := ReflectionProbe.new()
	probe.name = "Mirror"
	probe.position = middle + Vector3.UP * 1.5
	probe.size = Vector3(half.x * 2.0, 12, half.y * 2.0)
	probe.box_projection = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	probe.cull_mask = PLACE_LAYER | MIRROR_LAYER
	probe.reflection_mask = 1
	add_child(probe)
