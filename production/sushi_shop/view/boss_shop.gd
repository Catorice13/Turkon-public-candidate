extends "shop.gd"
## 首领房的整间店面。台桌、黑镜面地、天光和倒影沿用 shop.gd，这里把店里店外补全：
## 北边一整排板前（吧台、高凳、冷柜、师傅操作台、冰箱、后墙），西边整面玻璃墙，墙外是商场走道和中庭，
## 西北角斜放一座四格展示柜，南边和东边只到腰高的无框玻璃，近镜头一侧不挡人。门口一座带卷帘的门框，门边大鱼缸（见 tank.gd）。
## 全店没有文字。灯分成几组，由 boss_place.gd 按组开关；每组的发光件各用一份材质，灯暗的时候灯罩也跟着暗。

const TILE = preload("../../mall_room/view/tile.gdshader")
const GLASS = preload("../../mall_room/view/glass.gdshader")
const SHUTTER = preload("../../mall_room/view/shutter.gdshader")
const ATRIUM = preload("../../mall_room/view/atrium.gdshader")
const PartyFrame = preload("res://combat/party_frame.gd")

## 店内地面的范围，和外面一圈商场走道的范围（x 从哪到哪、z 从哪到哪）。
const INSIDE := Rect2(-15.9, -32.2, 30.5, 28.9)
const MALL := Rect2(-19.0, -33.4, 39.2, 36.8)
## 玻璃：西墙的位置和高，矮玻璃的高。
const WEST := -15.8
const WEST_TALL := 3.3
const LOW := 1.32
const FRONT := -3.28
const EAST := 14.55
const RAIL := 1.02
## 门洞净宽、净高和正中。
const DOOR := Vector3(-3.0, 0.0, -3.2)
const DOOR_WIDE := 3.2
const DOOR_TALL := 2.25
## 板前：高凳、吧台、操作台、后墙各在哪条线上。
const STOOLS := -28.42
const BAR := -29.42
const BENCH := -31.35
const BACK := -32.0
const BAR_FROM := -10.9
const BAR_TO := 14.2
## 展示柜斜放在西北角，正对镜头。
const CASE_AT := Vector3(-14.15, 0.0, -27.75)
const CASE_WIDE := 5.7
const CASE_TALL := 3.05
const NICHE := Vector2(1.18, 1.16)
const NICHE_LOW := 1.18
## 四格从左到右各属于谁，亮起来是什么颜色。
const KINDS: Array[StringName] = [&"mango_sushi", &"roe_sushi", &"eel_sushi", &"avocado_sushi"]
const TINTS := {&"mango_sushi": Color("ffc04a"), &"roe_sushi": Color("ff7a42"), &"eel_sushi": Color("ff9a5c"), &"avocado_sushi": Color("b4e05a")}
## 灯分几组，从门口数到最里面。
const GROUPS := 5

static var brass := Coat.new(Color("c98f4a"), 0.22, 0.9, 0.0, 0.10)
static var hide := Coat.new(Color("a8643c"), 0.42)
static var linen := Coat.new(Color("f1ece2"), 0.5)
static var steel_top := Coat.new(Color("c4cad2"), 0.22, 0.75)
static var cream := Coat.new(Color("fbf6ea"), 0.14)

## 每组：[[灯, 原来多亮], …]。
var lamps: Array[Array] = []
## 每组发光件的材质。
var glows: Array[ShaderMaterial] = []
## 卷帘。
var shutter := ShaderMaterial.new()
var curtain: MeshInstance3D
## 展示柜每格：[底板材质, 小灯, 空碟]。
var niches := {}

var _backdrop := MeshInstance3D.new()
var _view := ShaderMaterial.new()
var _shine: Array[Forge] = []


func _init() -> void:
	for i in GROUPS:
		lamps.append([])
		_shine.append(Forge.new())
		glows.append(safe(see.paint(1)))


func furnish(line: PackedVector2Array, door: Vector3, wide: float) -> void:
	super(line, door, wide)
	_storefront()
	_west()
	_case()
	_outside()
	for i in GROUPS:
		if not _shine[i].empty():
			_hang(_shine[i].mesh(), glows[i], false).name = "Shine%d" % i
	var sheet := QuadMesh.new()
	sheet.size = Vector2(20, 12)
	_view.shader = ATRIUM
	_backdrop.name = "Atrium"
	_backdrop.mesh = sheet
	_backdrop.material_override = _view
	_backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_backdrop)


## 离门多远就算第几组：一开灯，从门口一路亮到最里面。
func _group(at: Vector3) -> int:
	return clampi(floori((Vector2(at.x, at.z).distance_to(Vector2(DOOR.x, DOOR.z)) - 2.0) / 25.0 * GROUPS), 0, GROUPS - 1)


func _lamp(at: Vector3, tint: Color, energy: float, reach: float) -> void:
	super(at, tint, energy, reach)
	var lamp: OmniLight3D = get_child(-1)
	lamps[_group(at)].append([lamp, energy])


func _put(at: Vector3, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), at)


# --- 地面 ---------------------------------------------------------------

func _ground() -> void:
	stone.shader = FLOOR
	stone.set_shader_parameter("tile", 1.2)
	add_child(Light.new())
	var ground := PlaneMesh.new()
	ground.size = INSIDE.size
	_floor = _hang(ground, stone, false)
	_floor.name = "Floor"
	_floor.position = Vector3(INSIDE.get_center().x, 0, INSIDE.get_center().y)
	# 店外是商场的白瓷砖，贴着店面镶一道深色石边。
	var white := Coat.new(Color.WHITE, 0.0)
	var dark := Coat.new(Color.WHITE, 1.0)
	var f := Forge.new()
	const EDGE := 0.34
	var inner := INSIDE
	var rim := INSIDE.grow(EDGE)
	for ring: Array in [[rim, inner, dark], [MALL, rim, white]]:
		var a: Rect2 = ring[0]
		var b: Rect2 = ring[1]
		for part: Rect2 in [Rect2(a.position.x, b.end.y, a.size.x, a.end.y - b.end.y), Rect2(a.position.x, a.position.y, a.size.x, b.position.y - a.position.y),
				Rect2(a.position.x, b.position.y, b.position.x - a.position.x, b.size.y), Rect2(b.end.x, b.position.y, a.end.x - b.end.x, b.size.y)]:
			f.face([Vector3(part.position.x, 0, part.position.y), Vector3(part.end.x, 0, part.position.y), Vector3(part.end.x, 0, part.end.y), Vector3(part.position.x, 0, part.end.y)], Vector3.UP, ring[2])
	var tiles := ShaderMaterial.new()
	tiles.shader = TILE
	_hang(f.mesh(), tiles, false).name = "Mall"


# --- 板前 ---------------------------------------------------------------

## 只做北边这一条。西边让给玻璃墙。
func _counter(_middle: Vector3, _half: Vector2, _wide: float, _shift: float) -> void:
	var f := Forge.new()
	var glass := Forge.new()
	var wide := BAR_TO - BAR_FROM
	var mid := (BAR_FROM + BAR_TO) * 0.5
	# 后墙：灰泥底，胡桃木格栅分成几段，中间留出三格暖光壁龛。
	f.box(_put(Vector3(mid - 1.0, 0, BACK - 0.1)), Vector3(wide + 4.0, 3.5, 0.2), plaster)
	f.box(_put(Vector3(mid - 1.0, 3.5, BACK - 0.06)), Vector3(wide + 4.0, 0.10, 0.34), walnut, 0.02)
	var x := BAR_FROM - 2.6
	while x < BAR_TO + 0.2:
		var niche := -1
		for i in 3:
			if absf(x - _shelf_at(i)) < 1.36:
				niche = i
		if niche < 0 and (x < 8.0 or x > 12.9):
			f.box(_put(Vector3(x, 1.0, BACK + 0.06)), Vector3(0.10, 2.5, 0.13), walnut, 0.02)
		x += 0.22
	for i in 3:
		_shelf(f, _shelf_at(i), i)
	_fridges(f, glass, Vector3(10.45, 0, BACK + 0.34))
	# 师傅的操作台：不锈钢台面，底下一排抽屉和冷藏门，台面上是砧板、饭桶、刀、叠好的碟子和茶壶。
	var bench := Vector3(mid - 3.3, 0, BENCH)
	f.box(_put(bench), Vector3(wide - 7.2, 0.86, 0.56), Coat.dark_steel, 0.01)
	f.box(_put(bench + Vector3.UP * 0.86), Vector3(wide - 7.1, 0.045, 0.66), steel_top, 0.012)
	f.box(_put(bench + Vector3(0, 0.90, -0.30)), Vector3(wide - 7.1, 0.16, 0.03), steel_top, 0.008)
	var doors := floori((wide - 7.4) / 1.15)
	for i in doors:
		var at := bench + Vector3((i - (doors - 1) * 0.5) * 1.15, 0, 0.285)
		f.box(_put(at + Vector3.UP * 0.10), Vector3(1.08, 0.70, 0.02), Coat.steel, 0.008)
		f.bar(at + Vector3(-0.30, 0.70, 0.045), at + Vector3(0.30, 0.70, 0.045), Vector2(0.022, 0.022), Coat.trim, 0.006)
	_bench_top(f, bench + Vector3.UP * 0.905)
	# 吧台：黑石台身，一根根胡桃木半圆条，厚木台面；台面下暖光，脚边冷光，前面一根黄铜脚踏。
	f.box(_put(Vector3(mid, 0, BAR)), Vector3(wide, 0.98, 0.52), ink_stone, 0.02)
	var ribs := floori((wide - 0.2) / 0.15)
	for i in ribs:
		f.tube(_put(Vector3(BAR_FROM + 0.1 + (i + 0.5) * 0.15, 0.10, BAR + 0.27)), 0.055, 0.055, 0.80, walnut, 8)
	f.box(_put(Vector3(mid, 0.98, BAR + 0.06)), Vector3(wide + 0.1, 0.075, 0.86), ash, 0.028)
	for i in ceili(wide / 5.0):
		var from := BAR_FROM + i * 5.0
		var to := minf(from + 5.0, BAR_TO)
		var here := Vector3((from + to) * 0.5, 0, BAR)
		_shine[_group(here)].box(_put(here + Vector3(0, 0.935, 0.42)), Vector3(to - from, 0.03, 0.03), Coat.warm)
		_shine[_group(here)].box(_put(here + Vector3(0, 0.02, 0.30)), Vector3(to - from, 0.045, 0.03), Coat.cool)
	f.bar(Vector3(BAR_FROM + 0.2, 0.21, BAR + 0.52), Vector3(BAR_TO - 0.2, 0.21, BAR + 0.52), Vector2(0.045, 0.045), brass, 0.02)
	for i in 11:
		f.bar(Vector3(BAR_FROM + 0.6 + i * 2.38, 0.19, BAR + 0.52), Vector3(BAR_FROM + 0.6 + i * 2.38, 0.19, BAR + 0.26), Vector2(0.03, 0.03), brass)
	# 两座冷柜嵌在台面靠里一侧，一人一套碗碟，一人一把高凳。
	for at: float in [-5.6, 4.4]:
		_ice_case(f, glass, Vector3(at, 1.055, BAR - 0.10))
	var seats := floori((wide - 0.8) / 1.32)
	for i in seats:
		var at := BAR_FROM + 0.8 + (i + 0.5) * (wide - 1.6) / seats
		_stool(f, Vector3(at, 0, STOOLS), PI + 0.35 * sin(i * 2.3))
		_setting(f, Vector3(at, 1.055, BAR + 0.26), i)
	# 吊灯跟着吧台走。
	var lights := floori(wide / 2.6)
	for i in lights:
		_pendant(f, Vector3(BAR_FROM + (i + 0.5) * wide / lights, 2.22, BAR + 0.05), i % 2 == 0)
	_hang(f.mesh(), paint).name = "Counter"
	_glaze(glass, "CounterGlass")


func _shelf_at(i: int) -> float:
	return -8.0 + 5.4 * i


## 后墙的壁龛：暖光底板，三层胡桃木隔板，上面是素净的瓷器和木盒。
func _shelf(f: Forge, x: float, seed: int) -> void:
	var at := Vector3(x, 0, BACK)
	_shine[_group(at)].box(_put(at + Vector3(0, 1.14, 0.02)), Vector3(2.46, 1.92, 0.04), Coat.lamp(Color("ffdcaa"), 1.35))
	for side: float in [-1.0, 1.0]:
		f.box(_put(at + Vector3(side * 1.27, 1.06, 0.18)), Vector3(0.08, 2.08, 0.38), walnut, 0.015)
	for k in 4:
		f.box(_put(at + Vector3(0, 1.06 + k * 0.66, 0.18)), Vector3(2.62, 0.06, 0.38), walnut, 0.012)
	var tints := [cream, Coat.new(Color("2d3a46"), 0.18), Coat.new(Color("9fb8b4"), 0.16), Coat.new(Color("c9683f"), 0.2), Coat.new(Color("35363b"), 0.3)]
	for k in 3:
		for j in 5:
			var n := (seed * 7 + k * 5 + j * 3) % 5
			var spot := _put(at + Vector3(-0.96 + j * 0.48, 1.12 + k * 0.66, 0.20))
			match (seed + k * 2 + j) % 4:
				0:
					f.lathe(spot, PackedVector2Array([Vector2(0.06, 0), Vector2(0.13, 0.08), Vector2(0.11, 0.22), Vector2(0.045, 0.30), Vector2(0.06, 0.36)]), tints[n], 20)
				1:
					for p in 4:
						f.lathe(spot.translated(Vector3.UP * p * 0.045), PackedVector2Array([Vector2(0.08, 0), Vector2(0.15, 0.05), Vector2(0.14, 0.055)]), tints[(n + p % 2) % 5], 20)
				2:
					f.box(spot, Vector3(0.30, 0.16, 0.22), walnut, 0.02)
					f.box(spot.translated(Vector3.UP * 0.16), Vector3(0.31, 0.03, 0.23), ash, 0.01)
				3:
					f.lathe(spot, PackedVector2Array([Vector2(0.05, 0), Vector2(0.10, 0.05), Vector2(0.105, 0.20), Vector2(0.095, 0.20), Vector2(0.09, 0.06), Vector2(0, 0.05)]), tints[n], 20)


func _bench_top(f: Forge, at: Vector3) -> void:
	for x: float in [-6.4, -1.2, 4.2]:
		f.box(_put(at + Vector3(x, 0, 0)), Vector3(0.95, 0.05, 0.40), ash, 0.012)
		f.box(_put(at + Vector3(x + 0.28, 0.052, 0.05), 0.2), Vector3(0.05, 0.006, 0.30), Coat.steel)
		f.box(_put(at + Vector3(x + 0.31, 0.052, -0.14), 0.2), Vector3(0.035, 0.025, 0.13), walnut, 0.008)
		f.ball(_put(at + Vector3(x - 0.18, 0.08, 0.02)), Vector3(0.20, 0.045, 0.08), Coat.new(Color("ff8d5e"), 0.22), 14)
		# 饭桶：浅木桶身，两道铜箍，盖布半掀。
		var tub := _put(at + Vector3(x + 1.25, 0, 0))
		f.tube(tub, 0.27, 0.29, 0.20, ash, 26, 0.012)
		for y: float in [0.045, 0.135]:
			f.tube(tub.translated(Vector3.UP * y), 0.284, 0.286, 0.016, brass, 26)
		f.ball(tub.translated(Vector3.UP * 0.19), Vector3(0.24, 0.07, 0.24), linen, 18)
		for k in 7:
			f.lathe(_put(at + Vector3(x + 1.95, k * 0.026, 0.02)), PackedVector2Array([Vector2(0.09, 0), Vector2(0.17, 0.03), Vector2(0.16, 0.036)]), cream if k % 3 else Coat.new(Color("2f5d73"), 0.15), 20)
	# 两把茶壶和一台带弯头的水龙头。
	for x: float in [-3.6, 1.9]:
		f.lathe(_put(at + Vector3(x, 0, 0)), PackedVector2Array([Vector2(0.09, 0), Vector2(0.15, 0.07), Vector2(0.12, 0.17), Vector2(0.03, 0.19), Vector2(0.03, 0.22), Vector2(0, 0.225)]), Coat.black, 22)
		f.bar(at + Vector3(x + 0.12, 0.09, 0), at + Vector3(x + 0.25, 0.17, 0), Vector2(0.03, 0.03), Coat.black, 0.01)
	f.tube(_put(at + Vector3(6.6, 0, -0.18)), 0.022, 0.022, 0.42, Coat.steel, 12)
	f.bar(at + Vector3(6.6, 0.41, -0.18), at + Vector3(6.6, 0.41, 0.10), Vector2(0.035, 0.035), Coat.steel, 0.012)
	f.bar(at + Vector3(6.6, 0.41, 0.09), at + Vector3(6.6, 0.30, 0.09), Vector2(0.035, 0.035), Coat.steel, 0.012)


## 台上的冷柜：不锈钢底座，弧面玻璃罩，冰面上一排鱼生。
func _ice_case(f: Forge, glass: Forge, at: Vector3) -> void:
	const LONG := 3.0
	const DEEP := 0.42
	f.box(_put(at), Vector3(LONG, 0.07, DEEP), Coat.steel, 0.012)
	_shine[_group(at)].box(_put(at + Vector3(0, 0.055, DEEP * 0.5 - 0.02)), Vector3(LONG - 0.06, 0.018, 0.02), Coat.cool)
	f.box(_put(at + Vector3(0, 0.07, 0)), Vector3(LONG - 0.06, 0.035, DEEP - 0.06), Coat.new(Color("eaf5fb"), 0.12), 0.01)
	var fish := [Color("ff8450"), Color("c9283a"), Color("ffd35a"), Color("f7ebe4"), Color("ffb09a"), Color("a7bccb"), Color("e8482f")]
	for i in 11:
		var spot := _put(at + Vector3(-LONG * 0.5 + 0.20 + i * 0.26, 0.105, 0.0))
		var coat := Coat.new(fish[i % 7], 0.18)
		f.box(spot, Vector3(0.19, 0.085, 0.27), coat, 0.03)
		for k in 3:
			if i % 7 in [0, 4, 6]:
				f.box(spot.translated(Vector3(-0.05 + k * 0.05, 0.081, 0)), Vector3(0.010, 0.006, 0.23), Coat.new(Color("ffe3d2"), 0.2))
		if i % 7 == 5:
			f.box(spot.translated(Vector3(0, 0.081, -0.05)), Vector3(0.18, 0.007, 0.10), Coat.new(Color("3f5a72"), 0.12, 0.4))
	# 玻璃罩：一段竖的、一段往里弯的。
	var front := DEEP * 0.5
	var row := [Vector2(front, 0.07), Vector2(front, 0.24), Vector2(front - 0.05, 0.32), Vector2(front - 0.14, 0.365), Vector2(-front, 0.375)]
	for i in row.size() - 1:
		var a: Vector2 = row[i]
		var b: Vector2 = row[i + 1]
		glass.face([at + Vector3(-LONG * 0.5, a.y, a.x), at + Vector3(LONG * 0.5, a.y, a.x), at + Vector3(LONG * 0.5, b.y, b.x), at + Vector3(-LONG * 0.5, b.y, b.x)], Vector3(0, 0.5, 1), Coat.white)
	for side: float in [-1.0, 1.0]:
		f.bar(at + Vector3(side * LONG * 0.5, 0.07, -front), at + Vector3(side * LONG * 0.5, 0.38, -front), Vector2(0.02, 0.02), Coat.steel)
	f.bar(at + Vector3(-LONG * 0.5, 0.38, -front), at + Vector3(LONG * 0.5, 0.38, -front), Vector2(0.02, 0.02), Coat.steel)


## 三开门的饮料冰箱，嵌在后墙里。
func _fridges(f: Forge, glass: Forge, at: Vector3) -> void:
	f.box(_put(at), Vector3(4.5, 2.62, 0.62), Coat.black, 0.03)
	var bottles := [Color("3d7a4a"), Color("e9e2cf"), Color("8c4a24"), Color("7fb7cf"), Color("d8b23c"), Color("b8434a")]
	for i in 3:
		var here := at + Vector3((i - 1) * 1.45, 0, 0.32)
		_shine[_group(here)].box(_put(here + Vector3(0, 0.26, -0.005)), Vector3(1.26, 2.14, 0.02), Coat.lamp(Color("e8f6ff"), 1.05))
		for k in 5:
			var y := 0.27 + k * 0.42
			f.box(_put(here + Vector3(0, y, 0.10)), Vector3(1.26, 0.018, 0.20), Coat.steel)
			for j in 8:
				var tint: Color = bottles[(i * 2 + k + j / 4) % 6]
				var tall := 0.17 if (i + k) % 3 else 0.23
				f.tube(_put(here + Vector3(-0.54 + j * 0.155, y + 0.018, 0.10)), 0.045, 0.045, tall, Coat.new(tint, 0.12), 10)
				f.tube(_put(here + Vector3(-0.54 + j * 0.155, y + 0.018 + tall, 0.10)), 0.028, 0.016, 0.07, Coat.new(tint.lightened(0.15), 0.12), 8)
		for side: float in [-1.0, 1.0]:
			f.box(_put(here + Vector3(side * 0.66, 0.20, 0.22)), Vector3(0.06, 2.24, 0.05), Coat.steel, 0.01)
		for y: float in [0.18, 2.40]:
			f.box(_put(here + Vector3(0, y, 0.22)), Vector3(1.38, 0.07, 0.05), Coat.steel, 0.01)
		f.bar(here + Vector3(0.52, 0.95, 0.29), here + Vector3(0.52, 1.65, 0.29), Vector2(0.03, 0.03), Coat.trim, 0.01)
		glass.face([here + Vector3(-0.63, 0.25, 0.225), here + Vector3(0.63, 0.25, 0.225), here + Vector3(0.63, 2.40, 0.225), here + Vector3(-0.63, 2.40, 0.225)], Vector3.BACK, Coat.white)


## 高凳：黄铜底盘和脚圈，皮座面，低低一道弧形靠背。turn 是坐着的人朝哪边。
func _stool(f: Forge, at: Vector3, turn: float) -> void:
	var here := _put(at, turn)
	f.lathe(here, PackedVector2Array([Vector2(0.21, 0), Vector2(0.21, 0.018), Vector2(0.05, 0.045), Vector2(0.028, 0.09)]), brass, 22)
	f.tube(here.translated(Vector3.UP * 0.05), 0.026, 0.026, 0.62, Coat.dark_steel, 12)
	for k in 12:
		var a := here * (Vector3(cos(TAU * k / 12.0), 0, sin(TAU * k / 12.0)) * 0.165 + Vector3.UP * 0.26)
		var b := here * (Vector3(cos(TAU * (k + 1) / 12.0), 0, sin(TAU * (k + 1) / 12.0)) * 0.165 + Vector3.UP * 0.26)
		f.bar(a, b, Vector2(0.02, 0.02), brass)
	f.lathe(here.translated(Vector3.UP * 0.66), PackedVector2Array([Vector2(0.13, 0), Vector2(0.205, 0.025), Vector2(0.215, 0.065), Vector2(0.19, 0.095), Vector2(0.0, 0.105)]), hide, 24)
	for k in 7:
		var turn_a := PI * (0.18 + 0.64 * k / 7.0)
		var turn_b := PI * (0.18 + 0.64 * (k + 1) / 7.0)
		var a := here * (Vector3(cos(turn_a), 0, sin(turn_a)) * 0.20 + Vector3.UP * 0.93)
		var b := here * (Vector3(cos(turn_b), 0, sin(turn_b)) * 0.20 + Vector3.UP * 0.93)
		f.bar(a, b, Vector2(0.035, 0.16), hide, 0.012)
	for side: float in [-1.0, 1.0]:
		f.bar(here * Vector3(side * 0.12, 0.74, 0.14), here * Vector3(side * 0.12, 0.88, 0.17), Vector2(0.018, 0.018), brass)


## 一人一套：长方石板、筷子和筷架、酱油碟、茶杯。
func _setting(f: Forge, at: Vector3, seed: int) -> void:
	f.box(_put(at + Vector3(-0.06, 0, -0.02)), Vector3(0.34, 0.018, 0.20), Coat.stone, 0.006)
	f.bar(at + Vector3(-0.22, 0.026, 0.14), at + Vector3(0.12, 0.026, 0.14), Vector2(0.010, 0.010), walnut)
	f.bar(at + Vector3(-0.22, 0.026, 0.16), at + Vector3(0.12, 0.026, 0.165), Vector2(0.010, 0.010), walnut)
	f.lathe(_put(at + Vector3(0.24, 0, 0.10)), PackedVector2Array([Vector2(0.03, 0), Vector2(0.055, 0.025), Vector2(0.048, 0.025), Vector2(0.0, 0.012)]), cream, 16)
	f.lathe(_put(at + Vector3(0.27, 0, -0.08)), PackedVector2Array([Vector2(0.035, 0), Vector2(0.045, 0.10), Vector2(0.037, 0.10), Vector2(0.035, 0.07), Vector2(0, 0.07)]), [Coat.new(Color("3f6a5a"), 0.14), Coat.new(Color("2f5d73"), 0.14), cream][seed % 3], 16)


## 吊灯：黄铜罩里一颗暖灯。
func _pendant(f: Forge, at: Vector3, real: bool) -> void:
	var here := _put(at)
	f.lathe(here, PackedVector2Array([Vector2(0.30, 0.0), Vector2(0.27, 0.10), Vector2(0.10, 0.26), Vector2(0.03, 0.30), Vector2(0.03, 0.36)]), brass, 28)
	_shine[_group(at)].lathe(here, PackedVector2Array([Vector2(0.0, 0.02), Vector2(0.10, 0.03), Vector2(0.13, 0.10), Vector2(0.06, 0.16)]), Coat.lamp(Color("ffd9a0"), 5.0), 20)
	f.tube(here.translated(Vector3.UP * 0.36), 0.008, 0.008, 2.6, Coat.black, 6)
	if real:
		_lamp(at + Vector3.DOWN * 0.25, Color("ffc98a"), 1.6, 5.4)


# --- 展示柜 -------------------------------------------------------------

## 四格嵌灯的展示柜。每打倒一只，它那一格亮起来，里面多一个吃空的碟子。
func _case() -> void:
	var f := Forge.new()
	var glass := Forge.new()
	var here := Transform3D(Basis(Vector3.UP, PI * 0.25), CASE_AT)
	var put := func(x: float, y: float, z: float) -> Transform3D: return here * Transform3D(Basis.IDENTITY, Vector3(x, y, z))
	f.box(put.call(0, 0, -0.42), Vector3(CASE_WIDE, CASE_TALL, 0.10), walnut, 0.01)
	f.box(put.call(0, 0, -0.06), Vector3(CASE_WIDE, NICHE_LOW - 0.10, 0.66), ink_stone, 0.03)
	f.box(put.call(0, NICHE_LOW - 0.10, -0.04), Vector3(CASE_WIDE + 0.10, 0.10, 0.76), ash, 0.03)
	f.box(put.call(0, NICHE_LOW + NICHE.y, -0.06), Vector3(CASE_WIDE, CASE_TALL - NICHE_LOW - NICHE.y, 0.66), walnut, 0.03)
	f.box(put.call(0, CASE_TALL, -0.04), Vector3(CASE_WIDE + 0.12, 0.07, 0.76), brass, 0.02)
	_shine[GROUPS - 1].box(put.call(0, NICHE_LOW - 0.16, 0.285), Vector3(CASE_WIDE, 0.03, 0.03), Coat.warm)
	_shine[GROUPS - 1].box(put.call(0, 0.03, 0.285), Vector3(CASE_WIDE, 0.04, 0.02), Coat.cool)
	var ribs := floori(CASE_WIDE / 0.17)
	for i in ribs:
		f.box(put.call(-CASE_WIDE * 0.5 + (i + 0.5) * CASE_WIDE / ribs, 0.12, 0.27), Vector3(0.09, NICHE_LOW - 0.34, 0.03), walnut, 0.012)
	var step := CASE_WIDE / 4.0
	for i in 5:
		f.box(put.call(-CASE_WIDE * 0.5 + i * step + (0.06 if i == 0 else (-0.06 if i == 4 else 0.0)), NICHE_LOW, -0.06), Vector3(0.13, NICHE.y, 0.66), walnut, 0.015)
	for i in 4:
		var x := -CASE_WIDE * 0.5 + (i + 0.5) * step
		var kind := KINDS[i]
		var tint: Color = TINTS[kind]
		# 底板和顶上的小射灯各用一份材质，单独点亮。
		var light := Forge.new()
		light.box(put.call(x, NICHE_LOW, -0.355), Vector3(NICHE.x + 0.1, NICHE.y, 0.02), Coat.lamp(tint, 1.0))
		light.box(put.call(x, NICHE_LOW + NICHE.y - 0.03, 0.10), Vector3(NICHE.x, 0.025, 0.05), Coat.lamp(tint.lerp(Color.WHITE, 0.5), 2.0))
		var skin := safe(see.paint(1))
		_hang(light.mesh(), skin, false).name = "Niche%d" % i
		f.tube(put.call(x, NICHE_LOW, -0.02), 0.25, 0.23, 0.12, ink_stone, 28, 0.012)
		f.tube(put.call(x, NICHE_LOW + 0.12, -0.02), 0.235, 0.235, 0.012, brass, 28)
		glass.face([put.call(x - NICHE.x * 0.5, NICHE_LOW, 0.24).origin, put.call(x + NICHE.x * 0.5, NICHE_LOW, 0.24).origin, put.call(x + NICHE.x * 0.5, NICHE_LOW + NICHE.y, 0.24).origin, put.call(x - NICHE.x * 0.5, NICHE_LOW + NICHE.y, 0.24).origin], here.basis.z, Coat.white)
		var dish := _hang(_eaten(tint), paint)
		dish.name = "Eaten%d" % i
		dish.transform = put.call(x, NICHE_LOW + 0.132, -0.02) * Transform3D(Basis(Vector3.RIGHT, 0.0).scaled(Vector3.ONE * 1.12), Vector3.ZERO)
		dish.hide()
		var lamp := OmniLight3D.new()
		lamp.position = put.call(x, NICHE_LOW + NICHE.y * 0.75, 0.42).origin
		lamp.light_color = tint
		lamp.light_energy = 0.0
		lamp.omni_range = 3.2
		lamp.light_specular = 0.0
		add_child(lamp)
		niches[kind] = [skin, lamp, dish]
	_hang(f.mesh(), paint).name = "Case"
	_glaze(glass, "CaseGlass")


## 吃空的碟子：一点酱汁、两粒饭、一双搁着的筷子。
static func _eaten(tint: Color) -> ArrayMesh:
	var f := Forge.new()
	var glaze := Coat.new(Color("f7f3ea"), 0.10)
	f.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.12, 0), Vector2(0.12, 0.02), Vector2(0.30, 0.075), Vector2(0.305, 0.09), Vector2(0.28, 0.088)]), glaze, 32)
	f.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.28, 0.088), Vector2(0.15, 0.04), Vector2(0.0, 0.04)]), glaze, 32)
	f.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.306, 0.080), Vector2(0.309, 0.090), Vector2(0.292, 0.0925)]), Coat.new(tint.darkened(0.15), 0.12), 32)
	f.ball(Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.03, 0.043, 0.02)), Vector3(0.10, 0.006, 0.05), Coat.new(Color("3a1406"), 0.05), 14)
	for at: Vector3 in [Vector3(-0.08, 0.05, 0.05), Vector3(0.10, 0.052, -0.06), Vector3(-0.02, 0.05, -0.09)]:
		f.ball(Transform3D(Basis(Vector3.UP, at.x * 20.0), at), Vector3(0.022, 0.011, 0.012), linen, 8)
	for off: float in [-0.012, 0.016]:
		f.bar(Vector3(-0.36, 0.105, 0.10 + off), Vector3(0.34, 0.098, -0.05 + off * 1.6), Vector2(0.013, 0.013), walnut)
	return f.mesh()


# --- 玻璃墙和门 ---------------------------------------------------------

func _glaze(f: Forge, word: String) -> void:
	if f.empty():
		return
	var pane := ShaderMaterial.new()
	pane.shader = GLASS
	pane.render_priority = 2
	see.adopt(pane)
	var node := _hang(f.mesh(), pane, false)
	node.name = word
	node.layers = 1


## 西边整面落地玻璃，黑钢细框，框顶一道暖灯；里侧靠墙几把高凳。
func _west() -> void:
	var f := Forge.new()
	var glass := Forge.new()
	const FROM := -25.3
	const TO := -3.4
	var long := TO - FROM
	var mid := (FROM + TO) * 0.5
	f.box(_put(Vector3(WEST, 0, mid)), Vector3(0.22, 0.14, long), Coat.stone, 0.015)
	f.box(_put(Vector3(WEST, WEST_TALL, mid)), Vector3(0.26, 0.20, long + 0.1), Coat.black, 0.02)
	_shine[2].box(_put(Vector3(WEST + 0.14, WEST_TALL + 0.03, mid)), Vector3(0.02, 0.035, long), Coat.warm)
	var bays := 9
	for i in bays + 1:
		var z := FROM + long * i / bays
		f.box(_put(Vector3(WEST, 0.14, z)), Vector3(0.12, WEST_TALL - 0.14, 0.055), Coat.black, 0.01)
	f.box(_put(Vector3(WEST, 2.42, mid)), Vector3(0.10, 0.045, long), Coat.black, 0.008)
	glass.face([Vector3(WEST, 0.14, FROM), Vector3(WEST, 0.14, TO), Vector3(WEST, WEST_TALL, TO), Vector3(WEST, WEST_TALL, FROM)], Vector3.RIGHT, Coat.white)
	for i in 8:
		_stool(f, Vector3(WEST + 0.72, 0, FROM + 2.2 + i * 2.45), PI * 0.5 + 0.3 * sin(i * 1.9))
	_hang(f.mesh(), paint).name = "West"
	_glaze(glass, "WestGlass")


## 门这一面：腰高的无框玻璃，正中偏西一座门框，框里藏着卷帘。东面同样只有矮玻璃。
func _storefront() -> void:
	var f := Forge.new()
	var glass := Forge.new()
	var gap := DOOR_WIDE * 0.5 + 0.30
	for span: Array in [[Vector3(WEST, 0, FRONT), Vector3(DOOR.x - gap, 0, FRONT)], [Vector3(DOOR.x + gap, 0, FRONT), Vector3(EAST, 0, FRONT)], [Vector3(EAST, 0, FRONT), Vector3(EAST, 0, INSIDE.position.y)]]:
		_low_glass(f, glass, span[0], span[1])
	for side: float in [-1.0, 1.0]:
		var at := DOOR + Vector3(side * (DOOR_WIDE * 0.5 + 0.14), 0, 0)
		f.box(_put(at), Vector3(0.26, DOOR_TALL, 0.42), ink_stone, 0.025)
		f.box(_put(at + Vector3(-side * 0.135, 0, 0)), Vector3(0.02, DOOR_TALL, 0.10), Coat.dark_steel)
		_shine[0].box(_put(at + Vector3(0, 0.12, 0.215)), Vector3(0.03, DOOR_TALL - 0.24, 0.015), Coat.warm)
	f.box(_put(DOOR + Vector3.UP * DOOR_TALL), Vector3(DOOR_WIDE + 0.60, 0.34, 0.50), ink_stone, 0.03)
	f.box(_put(DOOR + Vector3.UP * (DOOR_TALL + 0.34)), Vector3(DOOR_WIDE + 0.68, 0.045, 0.56), brass, 0.015)
	_shine[0].box(_put(DOOR + Vector3(0, DOOR_TALL + 0.04, 0.255)), Vector3(DOOR_WIDE + 0.5, 0.035, 0.015), Coat.warm)
	# 门槛一道拉丝钢，卷帘落到这里。
	f.box(_put(DOOR), Vector3(DOOR_WIDE, 0.012, 0.30), Coat.steel)
	_hang(f.mesh(), paint).name = "Front"
	_glaze(glass, "FrontGlass")
	var sheet := PlaneMesh.new()
	sheet.orientation = PlaneMesh.FACE_Z
	sheet.size = Vector2(DOOR_WIDE, DOOR_TALL)
	shutter.shader = SHUTTER
	shutter.set_shader_parameter("tall", DOOR_TALL)
	see.adopt(shutter)
	curtain = _hang(sheet, shutter)
	curtain.name = "Shutter"
	curtain.position = DOOR + Vector3.UP * DOOR_TALL * 0.5
	shut(0.0)


func shut(amount: float) -> void:
	curtain.visible = amount > 0.001
	shutter.set_shader_parameter("drop", amount * DOOR_TALL)


func _low_glass(f: Forge, glass: Forge, from: Vector3, to: Vector3) -> void:
	var up := Vector3.UP
	f.bar(from + up * 0.10, to + up * 0.10, Vector2(0.18, 0.10), Coat.stone, 0.015)
	glass.face([from + up * 0.10, to + up * 0.10, to + up * LOW, from + up * LOW], Vector3.BACK if absf(to.x - from.x) > 0.1 else Vector3.RIGHT, Coat.white)
	f.bar(from + up * LOW, to + up * LOW, Vector2(0.035, 0.022), Coat.steel, 0.006)
	var many := maxi(1, roundi(from.distance_to(to) / 1.9))
	for i in range(1, many):
		var at := from.lerp(to, float(i) / many)
		f.bar(at + up * 0.10, at + up * 0.32, Vector2(0.05, 0.05), Coat.steel, 0.01)


# --- 店外 ---------------------------------------------------------------

## 商场走道：靠中庭的玻璃扶手、花箱、两头的伸缩隔离带。再往外是中庭的大幕。
func _outside() -> void:
	var f := Forge.new()
	var glass := Forge.new()
	var a := MALL.position + Vector2(0.25, 0.25)
	var b := MALL.end - Vector2(0.25, 0.25)
	for span: Array in [[Vector3(a.x, 0, a.y), Vector3(a.x, 0, b.y)], [Vector3(a.x, 0, b.y), Vector3(b.x, 0, b.y)], [Vector3(b.x, 0, a.y), Vector3(b.x, 0, b.y)]]:
		_rail(f, glass, span[0], span[1])
	# 楼板的边。
	var white := Coat.edge
	f.box(_put(Vector3((a.x + b.x) * 0.5, -0.62, MALL.end.y - 0.06)), Vector3(MALL.size.x, 0.615, 0.12), white, 0.02)
	f.box(_put(Vector3(MALL.end.x - 0.06, -0.62, MALL.get_center().y)), Vector3(0.12, 0.615, MALL.size.y), white, 0.02)
	f.box(_put(Vector3(0.6, -0.30, MALL.end.y + 0.005)), Vector3(MALL.size.x, 0.04, 0.02), Coat.warm)
	for at: Vector3 in [Vector3(-17.4, 0, -21.0), Vector3(-17.4, 0, -13.2), Vector3(-17.4, 0, -5.6), Vector3(-10.6, 0, 0.4), Vector3(13.2, 0, 0.4), Vector3(17.4, 0, -12.0)]:
		_planter(f, at, at.z < -4.0)
	for x: float in [-9.6, 11.9]:
		for i in 4:
			var at := Vector3(x, 0, -2.6 + i * 1.85)
			f.lathe(_put(at), PackedVector2Array([Vector2(0.17, 0), Vector2(0.17, 0.02), Vector2(0.06, 0.05), Vector2(0.028, 0.07)]), Coat.dark_steel, 20)
			f.tube(_put(at), 0.028, 0.028, 0.93, Coat.steel, 14)
			f.tube(_put(at + Vector3.UP * 0.93), 0.045, 0.045, 0.05, Coat.black, 14, 0.01)
			if i > 0:
				f.bar(at + Vector3(0, 0.93, -1.82), at + Vector3(0, 0.93, -0.03), Vector2(0.008, 0.055), Coat.new(Color("9e2f2a"), 0.6))
	_hang(f.mesh(), paint).name = "Outside"
	_glaze(glass, "OutsideGlass")
	for at: Vector3 in [Vector3(-3.0, 2.9, 0.4), Vector3(6.4, 2.9, 0.4), Vector3(-17.4, 2.9, -9.0), Vector3(-17.4, 2.9, -18.0)]:
		_lamp(at, Color("fff0da"), 1.1, 7.0)


func _rail(f: Forge, glass: Forge, from: Vector3, to: Vector3) -> void:
	var up := Vector3.UP
	f.bar(from + up * 0.09, to + up * 0.09, Vector2(0.20, 0.12), Coat.stone, 0.015)
	glass.face([from + up * 0.14, to + up * 0.14, to + up * (RAIL - 0.04), from + up * (RAIL - 0.04)], (to - from).cross(up), Coat.white)
	f.bar(from + up * (RAIL - 0.02), to + up * (RAIL - 0.02), Vector2(0.075, 0.045), Coat.steel, 0.015)


func _planter(f: Forge, at: Vector3, long: bool) -> void:
	var size := Vector3(0.8, 0.52, 2.0) if long else Vector3(0.9, 0.52, 1.7)
	f.box(_put(at), size, Coat.white, 0.05)
	f.belt(_put(at), Vector3(size.x + 0.03, 0.09, size.z + 0.03), Vector2(size.x, size.z), Coat.stone)
	f.box(_put(at + Vector3.UP * 0.50), Vector3(size.x - 0.16, 0.04, size.z - 0.16), Coat.soil)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at)
	for k in 40:
		var out := Vector3.FORWARD.rotated(Vector3.UP, k * 2.39996 + rng.randf() * 0.3)
		var spread := sqrt(k / 40.0) * 0.44
		f.leaf(at + Vector3(out.x * spread * size.x, 0.52, out.z * spread * size.z), out, rng.randf_range(0.36, 0.62), rng.randf_range(0.09, 0.14), rng.randf_range(0.7, 1.15), Coat.leaf, Coat.leaf_tip)


## 中庭的大幕跟着镜头走，算法和商场一样，见 mall.gd 的 cull。
func follow(camera: Camera3D, height: float) -> void:
	var window := camera.get_viewport().get_visible_rect().size
	var span := Vector2(maxf(height * PartyFrame.ASPECT, height * window.x / maxf(window.y, 1.0)), 0.0)
	span.y = maxf(height, span.x * window.y / maxf(window.x, 1.0))
	span *= 1.06
	var view := camera.global_transform
	var tilt := asin(clampf(view.basis.z.y, 0.0, 1.0))
	(_backdrop.mesh as QuadMesh).size = span
	_backdrop.global_transform = Transform3D(view.basis, view.origin - view.basis.z * 150.0)
	_view.set_shader_parameter("span", span)
	_view.set_shader_parameter("eye", Vector2(view.origin.dot(view.basis.x), view.origin.y - view.basis.z.y * 40.0))
	_view.set_shader_parameter("tilt", tilt)
	_view.set_shader_parameter("ahead", view.origin.dot(PartyFrame.ahead()) + cos(tilt) * 40.0)
