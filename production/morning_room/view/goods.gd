extends RefCounted
## 早市的器物：石栏、木栏、摊位、果筐、陶缸、泊在栏外的摊船、灶台、宝箱、签筒、灯笼。
## 同一种只拼一次，全场共用一份网格。原点都在落脚处的中心，正面朝 +Z。

const Shape = preload("shape.gd")
const S := Shape.STONE
const W := Shape.WOOD
const C := Shape.CLOTH
const B := Shape.BAMBOO
const G := Shape.GLAZE
const L := Shape.GLOW

static var _made := {}


static func mesh(key: StringName) -> ArrayMesh:
	if not _made.has(key):
		var s := Shape.new()
		new().call(key, s)
		_made[key] = s.mesh()
	return _made[key]


static func _c(hex: String, kind: float) -> Color:
	return Shape.of(hex, kind)


static func _at(x: float, y: float, z: float, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))


# --- 栏杆 ---------------------------------------------------------------

## 高的栏杆只用在后面没有人站的地方。
func post_tall(s: Shape) -> void:
	var stone := _c("a9aea8", S)
	s.block(_at(0, 0, 0), Vector3(0.30, 0.62, 0.30), 0.035, stone)
	s.block(_at(0, 0.62, 0), Vector3(0.36, 0.08, 0.36), 0.025, _c("b9bdb5", S))
	s.lathe(_at(0, 0.70, 0), PackedVector2Array([Vector2(0.07, 0), Vector2(0.055, 0.04), Vector2(0.115, 0.10), Vector2(0.13, 0.17), Vector2(0.10, 0.25), Vector2(0.03, 0.29), Vector2(0, 0.30)]), _c("b6b9b0", S), 12)


func post_low(s: Shape) -> void:
	s.block(_at(0, 0, 0), Vector3(0.32, 0.30, 0.32), 0.035, _c("a9aea8", S))
	s.lathe(_at(0, 0.30, 0), PackedVector2Array([Vector2(0.14, 0), Vector2(0.14, 0.05), Vector2(0.09, 0.10), Vector2(0, 0.125)]), _c("b6b9b0", S), 10)


## 一米长，用时沿 X 拉伸。
func rail_tall(s: Shape) -> void:
	s.block(_at(0, 0, 0), Vector3(1.0, 0.10, 0.36), 0.02, _c("979d98", S))
	s.block(_at(0, 0.10, 0), Vector3(1.0, 0.27, 0.10), 0.02, _c("9ca29d", S))
	s.block(_at(0, 0.52, 0), Vector3(1.0, 0.12, 0.19), 0.035, _c("b3b7af", S))


func rail_low(s: Shape) -> void:
	s.block(_at(0, 0, 0), Vector3(1.0, 0.09, 0.36), 0.02, _c("979d98", S))
	s.block(_at(0, 0.09, 0), Vector3(1.0, 0.19, 0.20), 0.04, _c("aeb3ac", S))


## 两根立柱之间的云头撑，挂在高栏杆的扶手下。
func rail_knob(s: Shape) -> void:
	s.lathe(_at(0, 0.36, 0), PackedVector2Array([Vector2(0.05, 0), Vector2(0.085, 0.05), Vector2(0.085, 0.10), Vector2(0.05, 0.17)]), _c("a9aea7", S), 8)


func pile_tall(s: Shape) -> void:
	s.lathe(_at(0, -0.95, 0), PackedVector2Array([Vector2(0.115, 0), Vector2(0.105, 1.78), Vector2(0.085, 1.82), Vector2(0, 1.84)]), _c("7a6450", W), 9)
	for y: float in [0.56, 0.60, 0.64]:
		s.lathe(_at(0, y - 0.02, 0), PackedVector2Array([Vector2(0.108, 0), Vector2(0.132, 0.02), Vector2(0.108, 0.04)]), _c("c9b58c", C), 9)


func pile_low(s: Shape) -> void:
	s.lathe(_at(0, -0.95, 0), PackedVector2Array([Vector2(0.12, 0), Vector2(0.11, 1.30), Vector2(0.09, 1.35), Vector2(0, 1.37)]), _c("7a6450", W), 9)


func beam_tall(s: Shape) -> void:
	s.box(_at(0, 0.02, 0), Vector3(1.0, 0.10, 0.22), _c("6f5a47", W))
	s.box(_at(0, 0.52, 0), Vector3(1.0, 0.075, 0.09), _c("8a7159", W))


func beam_low(s: Shape) -> void:
	s.box(_at(0, 0.02, 0), Vector3(1.0, 0.10, 0.22), _c("6f5a47", W))
	s.box(_at(0, 0.26, 0), Vector3(1.0, 0.07, 0.09), _c("8a7159", W))


# --- 小件 ---------------------------------------------------------------

func _steamer(s: Shape, at: Transform3D, radius: float, tiers: int, lid: bool) -> void:
	for k in tiers:
		var tier := at.translated_local(Vector3.UP * k * 0.165)
		s.lathe(tier, PackedVector2Array([Vector2(radius, 0), Vector2(radius, 0.135), Vector2(radius * 1.035, 0.14), Vector2(radius * 1.035, 0.165), Vector2(radius * 0.90, 0.165), Vector2(radius * 0.88, 0.12), Vector2(0, 0.12)]),
			_c("cda86a" if k % 2 == 0 else "c09a5c", B), 16)
	var top := at.translated_local(Vector3.UP * tiers * 0.165)
	if lid:
		s.lathe(top, PackedVector2Array([Vector2(radius * 1.02, 0), Vector2(radius * 0.96, 0.05), Vector2(radius * 0.55, 0.12), Vector2(radius * 0.12, 0.145), Vector2(radius * 0.12, 0.18), Vector2(0, 0.19)]), _c("d9bb80", B), 16)
	else:
		for i in 5:
			var way := Vector3(cos(TAU * i / 5.0), 0, sin(TAU * i / 5.0)) * radius * (0.52 if i > 0 else 0.0)
			s.lathe(top.translated_local(way + Vector3.DOWN * 0.05), PackedVector2Array([Vector2(radius * 0.28, 0), Vector2(radius * 0.29, 0.05), Vector2(radius * 0.18, 0.11), Vector2(radius * 0.05, 0.13), Vector2(0, 0.12)]), _c("f4ecdd", C), 9)


static func _lantern(s: Shape, at: Transform3D, size: float, hex := "f0512c") -> void:
	s.lathe(at, PackedVector2Array([Vector2(size * 0.42, 0), Vector2(size * 0.44, size * 0.10)]), _c("5c3a22", W), 10)
	s.lathe(at.translated_local(Vector3.UP * size * 0.10), PackedVector2Array([Vector2(size * 0.44, 0), Vector2(size * 0.80, size * 0.28), Vector2(size * 0.92, size * 0.62), Vector2(size * 0.80, size * 0.96), Vector2(size * 0.44, size * 1.24)]), _c(hex, L), 12)
	s.lathe(at.translated_local(Vector3.UP * size * 1.34), PackedVector2Array([Vector2(size * 0.44, 0), Vector2(size * 0.42, size * 0.10), Vector2(0, size * 0.14)]), _c("5c3a22", W), 10)
	s.stick(at * Vector3(0, 0, 0), at * Vector3(0, -size * 0.55, 0), size * 0.07, _c("d9a13c", C), 5)


func _bowl(s: Shape, at: Transform3D, radius: float, hex: String, soup := "") -> void:
	s.lathe(at, PackedVector2Array([Vector2(radius * 0.45, 0), Vector2(radius * 0.85, radius * 0.40), Vector2(radius, radius * 0.75), Vector2(radius * 0.90, radius * 0.75), Vector2(radius * 0.75, radius * 0.45)]), _c(hex, G), 12)
	s.lathe(at.translated_local(Vector3.UP * radius * 0.58), PackedVector2Array([Vector2(radius * 0.86, 0), Vector2(0, radius * 0.04)]), _c(soup if soup != "" else hex, G), 12)


func _basket(s: Shape, at: Transform3D, radius: float, tall: float, fruit: String, fill: int) -> void:
	s.lathe(at, PackedVector2Array([Vector2(radius * 0.78, 0), Vector2(radius, tall), Vector2(radius * 1.06, tall + 0.03), Vector2(radius * 0.92, tall + 0.03), Vector2(radius * 0.88, tall * 0.7), Vector2(0, tall * 0.7)]), _c("a98a58", B), 14)
	var size := radius * 0.29
	for i in fill:
		var turn := i * 2.39996
		var out := sqrt(float(i) / fill) * radius * 0.80
		var up := tall * 0.86 + (1.0 - out / radius) * radius * 0.42
		var tint := Color(fruit).lightened(0.10 * ((i * 7) % 3 - 1) if (i * 7) % 3 > 0 else 0.0)
		s.ball(at * Vector3(cos(turn) * out, up, sin(turn) * out), size, Color(tint, G), 8, 5)


func _greens(s: Shape, at: Transform3D, spread: Vector2, count: int) -> void:
	for i in count:
		var spot := at * _at((float((i * 37) % 100) / 100.0 - 0.5) * spread.x, 0.0, (float((i * 61) % 100) / 100.0 - 0.5) * spread.y, i * 2.4)
		var hex: String = ["5f8c43", "739c4d", "4c7a3d"][i % 3]
		for k in 3:
			var lean := spot * Transform3D(Basis(Vector3.UP, k * 2.1) * Basis(Vector3.RIGHT, 0.55), Vector3.ZERO)
			s.sheet(func(u: float, v: float) -> Vector3: return lean * Vector3((u - 0.5) * 0.17 * sin(PI * minf(v + 0.18, 1.0)), v * 0.26, -0.10 * v * v),
				func(_u: float, v: float) -> Color: return _c("dfe7c4", C).lerp(_c(hex, C), smoothstep(0.1, 0.5, v)), 2, 3)


## 四角支起的布棚，前沿垂一道花边。
func _awning(s: Shape, at: Transform3D, size: Vector3, one: String, two: String, stripes := 9) -> void:
	var half := size * 0.5
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var tall := size.y + (0.0 if z > 0.0 else 0.38)
			s.stick(at * Vector3(x * (half.x - 0.10), 0, z * (half.z - 0.12)), at * Vector3(x * (half.x - 0.10), tall, z * (half.z - 0.12)), 0.035, _c("8c7050", B), 6)
	var tint := func(u: float, _v: float) -> Color: return _c(one if int(u * stripes) % 2 == 0 else two, C)
	s.sheet(func(u: float, v: float) -> Vector3:
		var sag := 0.10 * sin(PI * v) * (0.6 + 0.4 * absf(sin(TAU * u)))
		return at * Vector3((u - 0.5) * (size.x + 0.25), size.y + 0.40 * (1.0 - v) + 0.02 - sag, (v - 0.5) * (size.z + 0.30)), tint, stripes * 2, 6)
	s.sheet(func(u: float, v: float) -> Vector3:
		var scallop := 0.16 + 0.07 * absf(sin(u * stripes * PI))
		return at * Vector3((u - 0.5) * (size.x + 0.25), size.y + 0.02 - v * scallop, half.z + 0.15 + 0.03 * sin(u * 23.0) * v), tint, stripes * 4, 2)


# --- 房间里的摆设 -------------------------------------------------------

func _counter(s: Shape, size: Vector3, one: String, two: String) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			s.box(_at(x * (size.x * 0.5 - 0.10), 0, z * (size.z * 0.5 - 0.10)), Vector3(0.11, size.y - 0.07, 0.11), _c("6d5139", W))
	for k in 5:
		s.block(_at(0, size.y - 0.07, (k - 2) * size.z / 5.0), Vector3(size.x + 0.10, 0.07, size.z / 5.0 - 0.012), 0.012, _c(["95734f", "8b6a48", "9c7a55"][k % 3], W))
	s.box(_at(0, 0.20, 0), Vector3(size.x - 0.2, 0.05, size.z - 0.2), _c("7a5c40", W))
	for z: float in [-1.0, 1.0]:
		s.sheet(func(u: float, v: float) -> Vector3:
			return Vector3((u - 0.5) * size.x, size.y - 0.05 - v * (0.44 + 0.03 * sin(u * 31.0)), z * (size.z * 0.5 + 0.02 + 0.035 * sin(u * 40.0) * v)),
			func(u: float, v: float) -> Color: return _c(two if v > 0.84 else (one if int(u * 11.0) % 2 == 0 else two), C), 44, 5)


func stall(s: Shape) -> void:
	_counter(s, Vector3(3.2, 0.95, 1.1), "2f6f74", "e9e1cd")
	_steamer(s, _at(-1.08, 0.95, 0.02), 0.33, 2, true)
	_steamer(s, _at(-0.36, 0.95, -0.10), 0.33, 1, false)
	_bowl(s, _at(0.22, 0.95, 0.26), 0.13, "e8ebe6", "d8a24a")
	_bowl(s, _at(0.52, 0.95, 0.20), 0.13, "e8ebe6", "d8a24a")
	_bowl(s, _at(0.36, 0.95, -0.12), 0.13, "3e6a86", "e9dcc0")
	s.lathe(_at(1.06, 0.95, -0.02), PackedVector2Array([Vector2(0.24, 0), Vector2(0.31, 0.12), Vector2(0.31, 0.26), Vector2(0.27, 0.30), Vector2(0.25, 0.26), Vector2(0, 0.25)]), _c("43525a", G), 14)
	s.stick(Vector3(1.10, 1.18, 0.0), Vector3(1.42, 1.42, 0.12), 0.018, _c("b08a58", W), 5)


func stall_b(s: Shape) -> void:
	_counter(s, Vector3(3.2, 0.95, 1.1), "b5442f", "ecdfc4")
	s.block(_at(-0.92, 0.95, 0), Vector3(1.10, 0.09, 0.86), 0.02, _c("8d6a45", W))
	for i in 12:
		s.sheet(func(u: float, v: float) -> Vector3:
			var a := v * PI
			return Vector3(-1.34 + (i % 6) * 0.17 + (u - 0.5) * 0.10, 1.05 + sin(a) * 0.05, (0.20 if i < 6 else -0.20) + cos(a) * 0.16),
			func(_u: float, _v: float) -> Color: return _c("c9d3d2" if i % 3 > 0 else "b2c0c4", G), 1, 6)
	_basket(s, _at(0.10, 0.95, 0.05), 0.30, 0.16, "e07b28", 14)
	_basket(s, _at(0.78, 0.95, -0.10), 0.27, 0.16, "c8402c", 12)
	_greens(s, _at(1.26, 0.96, 0.18), Vector2(0.35, 0.45), 7)


func crates(s: Shape) -> void:
	for item: Array in [[-0.38, 0.0, -0.36, 0.05, "e2822c"], [0.40, 0.0, -0.34, -0.06, "7f9c3f"], [-0.36, 0.0, 0.42, -0.04, "c8402c"], [0.42, 0.0, 0.40, 0.09, "e2a52c"], [-0.30, 0.43, -0.30, 0.22, "e2822c"]]:
		var at := _at(item[0], item[1], item[2], item[3])
		for z: float in [-1.0, 1.0]:
			for k in 3:
				s.box(at.translated_local(Vector3(0, 0.02 + k * 0.135, z * 0.335)), Vector3(0.72, 0.11, 0.035), _c(["a5835a", "98754e", "ad8c62"][k], W))
				s.box(at.translated_local(Vector3(z * 0.345, 0.02 + k * 0.135, 0)), Vector3(0.035, 0.11, 0.64), _c(["98754e", "a5835a", "8f6d48"][k], W))
			for x: float in [-1.0, 1.0]:
				s.box(at.translated_local(Vector3(x * 0.325, 0, z * 0.31)), Vector3(0.05, 0.43, 0.05), _c("7f6243", W))
		s.box(at.translated_local(Vector3(0, 0.20, 0)), Vector3(0.64, 0.06, 0.60), _c("6e5439", W))
		if item[0] < 0.0 and item[1] < 0.1 and item[2] < 0.0:
			continue
		for i in 16:
			s.ball(at * Vector3((i % 4 - 1.5) * 0.158, 0.35 + 0.035 * ((i * 5) % 3), (i / 4 - 1.5) * 0.150), 0.088, Color(Color(item[4]).darkened(0.07 * ((i * 3) % 4)), G), 7, 5)


func jars(s: Shape) -> void:
	var tints := ["4f6f62", "8a5a3c", "3d5f78"]
	for i in 3:
		var at := _at((i - 1) * 0.74, 0, 0.05 * (i % 2))
		var tall: float = 0.80 * [0.86, 1.0, 0.92][i]
		s.lathe(at, PackedVector2Array([Vector2(0.20, 0), Vector2(0.31, tall * 0.22), Vector2(0.355, tall * 0.50), Vector2(0.32, tall * 0.76), Vector2(0.22, tall * 0.90), Vector2(0.21, tall * 0.96), Vector2(0.25, tall)]), _c(tints[i], G), 18)
		if i == 1:
			s.lathe(at.translated_local(Vector3.UP * tall * 0.93), PackedVector2Array([Vector2(0.24, 0), Vector2(0, 0.01)]), _c("20302f", G), 16)
		else:
			s.lathe(at.translated_local(Vector3.UP * (tall - 0.06)), PackedVector2Array([Vector2(0.275, 0), Vector2(0.265, 0.07), Vector2(0.16, 0.13), Vector2(0, 0.14)]), _c("b5442f" if i == 0 else "d8c7a0", C), 14)
			s.lathe(at.translated_local(Vector3.UP * (tall - 0.03)), PackedVector2Array([Vector2(0.27, 0), Vector2(0.285, 0.015), Vector2(0.27, 0.03)]), _c("cdb683", C), 14)


# --- 栏外的摊船 ---------------------------------------------------------

## 船身长 4.4，吃水线在 y = 0。
func _hull(s: Shape, dark: String) -> void:
	var side := func(edge: float) -> Callable:
		return func(u: float, v: float) -> Vector3:
			var x := (u - 0.5) * 4.4
			var t := absf(u - 0.5) * 2.0
			var wide := 0.72 * (1.0 - 0.55 * pow(t, 3.0))
			return Vector3(x, lerpf(-0.30, 0.34 + 0.34 * pow(t, 2.6), v), edge * wide * lerpf(0.72, 1.0, v))
	for edge: float in [-1.0, 1.0]:
		s.sheet(side.call(edge), func(_u: float, v: float) -> Color: return _c("b08a5c" if v > 0.8 else dark, W), 22, 5)
	for u: float in [0.0, 1.0]:
		var end: Callable = side.call(1.0)
		var a: Vector3 = end.call(u, 0.0)
		var b: Vector3 = end.call(u, 1.0)
		var way := signf(u - 0.5)
		s.box(Transform3D(Basis.IDENTITY, Vector3(b.x, a.y, 0)), Vector3(0.07, b.y - a.y, b.z * 2.0), _c(dark, W))
		s.box(Transform3D(Basis.IDENTITY, Vector3(b.x - way * 0.35, 0.42, 0)), Vector3(0.75, 0.05, b.z * 2.05), _c("8d6d49", W))
	s.box(_at(0, 0.10, 0), Vector3(3.4, 0.05, 1.20), _c("7b5e40", W))


func boat_buns(s: Shape) -> void:
	_hull(s, "5e4835")
	s.box(_at(0.1, 0.12, 0.10), Vector3(2.5, 0.52, 0.86), _c("80623f", W))
	_steamer(s, _at(-0.75, 0.64, 0.12), 0.34, 3, true)
	_steamer(s, _at(0.02, 0.64, 0.05), 0.34, 2, false)
	_steamer(s, _at(0.78, 0.64, 0.12), 0.31, 4, true)
	_awning(s, _at(0.0, 0.34, -0.02), Vector3(3.2, 1.72, 1.45), "b5442f", "ece0c6")
	_lantern(s, _at(-1.72, 1.52, 0.66), 0.20)
	_lantern(s, _at(1.72, 1.52, 0.66), 0.20)


func boat_fruit(s: Shape) -> void:
	_hull(s, "4c5a55")
	for item: Array in [[-1.2, 0.18, "e2822c"], [-0.45, 0.14, "c8402c"], [0.30, 0.20, "e2b22c"], [1.05, 0.12, "7f9c3f"]]:
		_basket(s, _at(item[0], 0.15, item[1]), 0.36, 0.36, item[2], 18)
	_greens(s, _at(0.0, 0.42, -0.45), Vector2(2.6, 0.25), 12)
	_awning(s, _at(0.2, 0.34, -0.02), Vector3(2.7, 1.62, 1.35), "2f6f74", "e6e2d0")
	_lantern(s, _at(-1.20, 1.44, 0.62), 0.18, "f3a33a")


func boat_tea(s: Shape) -> void:
	_hull(s, "644a35")
	# 拱起的竹篾船篷。
	s.sheet(func(u: float, v: float) -> Vector3:
		var a := PI * v
		return Vector3((u - 0.5) * 2.3 - 0.35, 0.40 + sin(a) * 1.02, cos(a) * 0.74),
		func(u: float, _v: float) -> Color: return _c("a88b5a" if int(u * 12.0) % 2 == 0 else "93774a", B), 24, 14)
	for x: float in [-1.5, -0.35, 0.8]:
		s.sheet(func(u: float, v: float) -> Vector3:
			var a := PI * v
			return Vector3(x + (u - 0.5) * 0.07, 0.40 + sin(a) * 1.06, cos(a) * 0.77),
			func(_u: float, _v: float) -> Color: return _c("6c5234", B), 1, 14)
	s.box(_at(1.35, 0.12, 0.05), Vector3(0.62, 0.42, 0.66), _c("80623f", W))
	s.lathe(_at(1.28, 0.54, 0.05), PackedVector2Array([Vector2(0.14, 0), Vector2(0.20, 0.10), Vector2(0.17, 0.22), Vector2(0.08, 0.26), Vector2(0.03, 0.30), Vector2(0, 0.31)]), _c("8a4a30", G), 12)
	_bowl(s, _at(1.52, 0.54, 0.24), 0.08, "e8ebe6", "9a6a2c")
	_bowl(s, _at(1.52, 0.54, -0.08), 0.08, "e8ebe6", "9a6a2c")
	s.stick(Vector3(1.92, 0.5, -0.30), Vector3(2.02, 2.15, -0.34), 0.03, _c("8c7050", B), 6)
	_lantern(s, _at(2.02, 1.68, -0.18), 0.20)


## 栏杆边挑起的灯。
func lamp(s: Shape) -> void:
	s.stick(Vector3(0, 0.10, 0), Vector3(0.03, 2.75, 0), 0.036, _c("8c7050", B), 7)
	s.stick(Vector3(0.03, 2.66, 0), Vector3(0.52, 2.74, 0), 0.022, _c("8c7050", B), 6)
	_lantern(s, _at(0.46, 2.26, 0), 0.21)
	s.stick(Vector3(0.46, 2.55, 0), Vector3(0.46, 2.73, 0), 0.008, _c("4a3626", C), 4)


# --- 互动点 -------------------------------------------------------------

func stove(s: Shape) -> void:
	_stove(s)
	_steamer(s, _at(-0.22, 0.80, 0.0), 0.36, 3, true)


func stove_used(s: Shape) -> void:
	_stove(s)
	_steamer(s, _at(-0.22, 0.80, 0.0), 0.36, 1, false)


func _stove(s: Shape) -> void:
	s.block(_at(0, 0, 0), Vector3(1.30, 0.74, 1.0), 0.04, _c("9b8a7b", S))
	s.block(_at(0, 0.74, 0), Vector3(1.38, 0.06, 1.08), 0.02, _c("6b6f6e", S))
	s.box(_at(-0.22, 0.16, 0.50), Vector3(0.40, 0.30, 0.02), _c("ff8a34", L))
	s.box(_at(-0.22, 0.12, 0.50), Vector3(0.50, 0.05, 0.10), _c("5d5650", S))
	s.lathe(_at(0.42, 0.80, 0.05), PackedVector2Array([Vector2(0.14, 0), Vector2(0.20, 0.10), Vector2(0.16, 0.20), Vector2(0, 0.24)]), _c("43525a", G), 12)
	for k in 3:
		s.stick(Vector3(0.90, 0.06 + 0.10 * k, -0.30), Vector3(0.92, 0.06 + 0.10 * k, 0.34), 0.05, _c("7d5f41", W), 7)


func chest(s: Shape) -> void:
	_chest(s)
	s.block(_at(0, 0.50, 0), Vector3(1.20, 0.24, 0.84), 0.08, _c("a8612f", W))
	s.box(_at(0, 0.42, 0.42), Vector3(0.20, 0.24, 0.06), _c("f2c14b", G))
	for x: float in [-0.42, 0.42]:
		s.box(_at(x, 0.50, 0), Vector3(0.09, 0.255, 0.86), _c("d9a13c", G))


func chest_used(s: Shape) -> void:
	_chest(s)
	s.box(_at(0, 0.47, 0), Vector3(1.0, 0.03, 0.64), _c("2c1c12", W))
	s.block(Transform3D(Basis(Vector3.RIGHT, -1.25), Vector3(0, 0.60, -0.44)), Vector3(1.20, 0.24, 0.84), 0.08, _c("a8612f", W))


func _chest(s: Shape) -> void:
	s.block(_at(0, 0, 0), Vector3(1.15, 0.50, 0.80), 0.02, _c("8c4d25", W))
	s.box(_at(0, 0.06, 0), Vector3(1.19, 0.09, 0.84), _c("d9a13c", G))
	for x: float in [-0.42, 0.42]:
		s.box(_at(x, 0, 0), Vector3(0.09, 0.50, 0.835), _c("d9a13c", G))


func shrine(s: Shape) -> void:
	_shrine(s, 9)


func shrine_used(s: Shape) -> void:
	_shrine(s, 2)


func _shrine(s: Shape, sticks: int) -> void:
	s.block(_at(0, 0, 0), Vector3(1.2, 0.55, 0.9), 0.04, _c("6f5a96", W))
	s.block(_at(0, 0.55, 0), Vector3(1.3, 0.06, 1.0), 0.02, _c("cbbbe6", C))
	s.lathe(_at(0, 0.61, 0), PackedVector2Array([Vector2(0.17, 0), Vector2(0.23, 0.42), Vector2(0.19, 0.42), Vector2(0.17, 0.30), Vector2(0, 0.30)]), _c("b1522f", B), 16)
	for k in sticks:
		s.box(Transform3D(Basis(Vector3.UP, k * 2.4) * Basis(Vector3.RIGHT, 0.16 + 0.03 * k), Vector3(0, 0.80, 0)), Vector3(0.05, 0.55, 0.02), _c("ecd9a2", B))
