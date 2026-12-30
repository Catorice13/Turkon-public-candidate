extends RefCounted
## 镜水臼四周的大小摆件。每件只拼一次，由 place.gd 摆位置。原点都在落脚处的中心。
## 大件都在远侧和两边的水里，镜头一侧只有贴着石沿的艾草。暖光只有蒸笼灶口和石碓上那盏灯两处。

const Shape = preload("../../morning_room/view/shape.gd")
const Goods = preload("../../morning_room/view/goods.gd")
const S := Shape.STONE
const W := Shape.WOOD
const C := Shape.CLOTH
const B := Shape.BAMBOO
const L := Shape.GLOW


static func _c(hex: String, kind: float) -> Color:
	return Shape.of(hex, kind)


static func _at(x: float, y: float, z: float, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))


## 捣青团的踏碓：石臼在前（原点），长木杠往 -X 方向伸，杠头的碓头悬在臼口上面。
static func pestle(s: Shape) -> void:
	# 臼：外壁一圈圈凿痕，口沿磨圆，里面剩着一点灰绿的团底。
	s.lathe(_at(0, 0, 0), PackedVector2Array([Vector2(0.86, 0), Vector2(0.98, 0.10), Vector2(1.05, 0.34), Vector2(1.20, 0.62), Vector2(1.31, 0.92), Vector2(1.36, 1.10), Vector2(1.33, 1.20), Vector2(1.22, 1.25), Vector2(1.08, 1.22), Vector2(0.96, 1.08), Vector2(0.80, 0.90), Vector2(0.0, 0.80)]), _c("a3aaa4", S), 28, true)
	s.lathe(_at(0, 0.52, 0), PackedVector2Array([Vector2(1.155, 0), Vector2(1.22, 0.035), Vector2(1.225, 0.09), Vector2(1.195, 0.125)]), _c("8b9691", S), 28, true)
	s.lathe(_at(0, 0.86, 0), PackedVector2Array([Vector2(0.80, 0), Vector2(0.62, 0.14), Vector2(0.30, 0.22), Vector2(0, 0.17)]), _c("8f9b84", C), 18, true)
	# 两根立柱和横轴，杠子架在轴上。
	for z: float in [-0.46, 0.46]:
		s.stick(Vector3(-2.42, 0, z * 1.35), Vector3(-2.35, 1.66, z), 0.11, _c("7b644e", W), 9)
		s.stick(Vector3(-2.95, 0, z * 1.2), Vector3(-2.40, 1.10, z * 1.05), 0.065, _c("6e5946", W), 7)
	s.stick(Vector3(-2.36, 1.52, -0.66), Vector3(-2.36, 1.52, 0.66), 0.075, _c("93795d", W), 9)
	var tail := Vector3(-4.55, 0.62, 0)
	var head := Vector3(0.30, 2.52, 0)
	var beam := Transform3D(Basis(Vector3.FORWARD, -atan2(head.y - tail.y, head.x - tail.x)), Vector3.ZERO)
	var long := tail.distance_to(head)
	s.dressed(beam.translated((tail + head) * 0.5 - beam.basis.y * 0.14), Vector3(long, 0.29, 0.30), 0.07, _c("8d7358", W))
	# 碓头：一截粗木，头上箍着石锤。
	s.lathe(Transform3D(beam.basis, Vector3(0.06, 1.34, 0)), PackedVector2Array([Vector2(0.0, 0), Vector2(0.23, 0.02), Vector2(0.29, 0.10), Vector2(0.29, 0.34), Vector2(0.24, 0.40), Vector2(0.21, 0.42), Vector2(0.19, 1.24), Vector2(0.17, 1.30), Vector2(0, 1.32)]), _c("a98d6c", W), 14, true)
	s.lathe(Transform3D(beam.basis, Vector3(0.06, 1.34, 0)), PackedVector2Array([Vector2(0.0, -0.01), Vector2(0.25, 0.0), Vector2(0.315, 0.10), Vector2(0.315, 0.33), Vector2(0.25, 0.37)]), _c("8f9995", S), 14, true)
	# 杠子上缠的草绳。
	for k in 4:
		s.lathe(Transform3D(beam.basis * Basis(Vector3.FORWARD, PI * 0.5), beam * Vector3(long * 0.36 + k * 0.075, 0, 0) + (tail + head) * 0.5 - beam.basis.y * 0.0), PackedVector2Array([Vector2(0.20, -0.04), Vector2(0.235, 0), Vector2(0.20, 0.04)]), _c("c7b48e", C), 10)
	# 脚踏的那一头。
	s.dressed(Transform3D(beam.basis, tail + Vector3(0.28, 0.12, 0)), Vector3(0.62, 0.07, 0.56), 0.03, _c("6f5a47", W))
	# 横轴上挂一盏纸灯，光照在臼口。
	s.stick(Vector3(-2.36, 1.60, 0.62), Vector3(-2.36, 2.62, 0.62), 0.045, _c("7b644e", W), 7)
	s.stick(Vector3(-2.36, 2.56, 0.62), Vector3(-1.72, 2.66, 0.62), 0.032, _c("7b644e", W), 6)
	Goods._lantern(s, _at(-1.78, 2.16, 0.62), 0.22, "f3b566")


## 大蒸笼：石灶上一口锅，摞着三层比人还宽的竹屉。灶口朝 +Z。
static func steamer(s: Shape) -> void:
	s.dressed(_at(0, 0, 0), Vector3(3.5, 0.18, 3.1), 0.10, _c("7c8984", S))
	s.dressed(_at(0, 0.16, 0), Vector3(3.1, 0.94, 2.7), 0.16, _c("a19c92", S))
	s.dressed(_at(0, 1.08, 0), Vector3(3.3, 0.14, 2.9), 0.12, _c("8a918c", S))
	# 灶口：一圈拱石，里面是火光。
	for k in 9:
		var a := PI * (k + 0.5) / 9.0
		var way := Vector3(cos(a), sin(a), 0)
		s.dressed(Transform3D(Basis(Vector3.BACK, a - PI * 0.5), Vector3(0, 0.34, 1.33) + way * 0.40), Vector3(0.17, 0.16, 0.14), 0.03, _c("8b8379", S))
	s.quad(Vector3(-0.38, 0.20, 1.362), Vector3(-0.38, 0.46, 1.362), Vector3(0.38, 0.46, 1.362), Vector3(0.38, 0.20, 1.362), _c("ff9a48", L))
	s.quad(Vector3(-0.38, 0.46, 1.362), Vector3(-0.21, 0.67, 1.362), Vector3(0.21, 0.67, 1.362), Vector3(0.38, 0.46, 1.362), _c("ffb066", L))
	# 锅沿。
	s.lathe(_at(0, 1.20, 0), PackedVector2Array([Vector2(1.30, 0), Vector2(1.46, 0.04), Vector2(1.48, 0.12), Vector2(1.36, 0.14)]), _c("4c5a60", Shape.GLAZE), 28, true)
	# 三层竹屉。每层上下各箍一道宽篾，层与层之间留一条深缝，隔着雾也数得出来。
	var y := 1.24
	for k in 3:
		var hex: String = ["c69f63", "cfab70", "c39a5e"][k]
		s.lathe(_at(0, y, 0), PackedVector2Array([Vector2(1.20, 0), Vector2(1.20, 0.05)]), _c("5d4a30", B), 32, true)
		s.lathe(_at(0, y + 0.05, 0), PackedVector2Array([Vector2(1.24, 0), Vector2(1.34, 0.015), Vector2(1.34, 0.13), Vector2(1.27, 0.145), Vector2(1.27, 0.43), Vector2(1.34, 0.445), Vector2(1.34, 0.56), Vector2(1.22, 0.58)]), _c(hex, B), 32)
		s.dressed(_at(0, y + 0.16, 1.31), Vector3(0.20, 0.26, 0.05), 0.02, _c("8a6a3e", W))
		y += 0.62
	# 笼盖：一圈圈编上去的竹篾，顶上一个提钮。
	s.lathe(_at(0, y, 0), PackedVector2Array([Vector2(1.33, 0), Vector2(1.36, 0.03), Vector2(1.36, 0.14), Vector2(1.30, 0.16)]), _c("b08a52", B), 32)
	s.lathe(_at(0, y + 0.15, 0), PackedVector2Array([Vector2(1.29, 0), Vector2(1.16, 0.17), Vector2(0.92, 0.32), Vector2(0.58, 0.43), Vector2(0.20, 0.48), Vector2(0, 0.49)]), _c("d6ba84", B), 32, true)
	for ring: Vector2 in [Vector2(1.14, 0.19), Vector2(0.86, 0.35), Vector2(0.50, 0.45)]:
		s.lathe(_at(0, y + 0.13 + ring.y, 0), PackedVector2Array([Vector2(ring.x + 0.03, -0.02), Vector2(ring.x + 0.02, 0.025), Vector2(ring.x - 0.04, 0.03)]), _c("a27d48", B), 32)
	s.lathe(_at(0, y + 0.62, 0), PackedVector2Array([Vector2(0.10, 0), Vector2(0.16, 0.06), Vector2(0.16, 0.13), Vector2(0, 0.17)]), _c("8a6a3e", W), 12, true)
	# 灶边码着的柴。
	for k in 5:
		var high := 0.12 + 0.17 * (k / 3)
		var z := -0.5 + 0.34 * (k % 3) + 0.17 * (k / 3)
		s.stick(Vector3(1.76, high + 0.1, z), Vector3(2.62, high + 0.1, z + 0.05), 0.085, _c("7d6248" if k % 2 == 0 else "8d7255", W), 8)


## 大件脚下的石礅，at 是中心，沿局部 X 长。顶面比水面高一点，水下部分另算。
static func islet(s: Shape, at: Transform3D, size: Vector2, tall: float, rng: RandomNumberGenerator) -> void:
	# 石缝里垫一层深色的，免得从缝里漏出后面的亮水。
	s.box(at, Vector3(size.x - 0.14, tall * 0.6, size.y - 0.14), _c("4c5553", S))
	var x := -size.x * 0.5
	while x < size.x * 0.5 - 0.05:
		var long := minf(rng.randf_range(0.9, 1.5), size.x * 0.5 - x)
		if size.x * 0.5 - x - long < 0.5:
			long = size.x * 0.5 - x
		var z := -size.y * 0.5 - rng.randf_range(0.0, 0.22)
		while z < size.y * 0.5 - 0.05:
			var deep := minf(rng.randf_range(0.8, 1.3), size.y * 0.5 + 0.12 - z)
			if size.y * 0.5 - z - deep < 0.4:
				deep = size.y * 0.5 - z + rng.randf_range(0.0, 0.2)
			s.dressed(at * _at(x + long * 0.5, 0, z + deep * 0.5), Vector3(long - 0.03, tall * rng.randf_range(0.82, 1.12), deep - 0.03), 0.09, Color(Color("929c97").darkened(rng.randf() * 0.14), S))
			z += deep
		x += long


## 引水的竹笕：两根叉架托着一截剖开的粗竹，水从 +X 那头落下来。
static func spout(s: Shape) -> void:
	for x: float in [-1.9, -0.35]:
		var y := 0.62 if x < -1.0 else 0.50
		s.stick(Vector3(x, 0, -0.17), Vector3(x + 0.03, y + 0.12, 0.10), 0.032, _c("8c7050", B), 7)
		s.stick(Vector3(x, 0, 0.17), Vector3(x - 0.03, y + 0.12, -0.10), 0.032, _c("8c7050", B), 7)
	var tilt := Basis(Vector3.BACK, -0.085)
	s.sheet(func(u: float, v: float) -> Vector3:
		var a := PI * (0.02 + 0.96 * u)
		return tilt * Vector3(-2.6 + 2.95 * v, -sin(a) * 0.115, cos(a) * 0.115) + Vector3(0, 0.62, 0),
		func(_u: float, v: float) -> Color: return _c("8f8a5e" if absf(fposmod(v * 5.0, 1.0) - 0.5) < 0.44 else "c1b184", B), 10, 30)


## 一排矮竹桩，两道篾条扎着。沿 X 摆开，wide 是总宽。门闸和石台尽头的栏都用它，都不过膝。
static func palings(s: Shape, wide: float, tall: float, rng: RandomNumberGenerator) -> void:
	var count := roundi(wide / 0.135)
	for i in count:
		var x := ((i + 0.5) / count - 0.5) * wide
		var high := tall * (0.90 + 0.10 * cos(TAU * (float(i) / count - 0.5)) + rng.randf_range(-0.05, 0.05))
		var thick := rng.randf_range(0.050, 0.060)
		var tone := Color("a59f72").lerp(Color("8b8a62"), rng.randf())
		s.stick(Vector3(x, 0, 0), Vector3(x, high, 0), thick, Color(tone, B), 9)
		# 竹节一圈，竹口一圈浅色。
		var node := high * rng.randf_range(0.42, 0.62)
		s.stick(Vector3(x, node - 0.008, 0), Vector3(x, node + 0.008, 0), thick * 1.12, Color(tone.lightened(0.22), B), 9)
		s.stick(Vector3(x, high - 0.012, 0), Vector3(x, high + 0.004, 0), thick * 0.96, _c("d6cba0", B), 9)
	for y: float in [0.30, 0.74]:
		for z: float in [-0.066, 0.066]:
			s.stick(Vector3(-wide * 0.5 - 0.05, tall * y, z), Vector3(wide * 0.5 + 0.05, tall * y, z), 0.020, _c("7d6646", B), 6)


## 一丛艾草。
static func mugwort(seed_value: int) -> ArrayMesh:
	var s := Shape.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for k in 9:
		var turn := k * 2.4 + rng.randf()
		var root := Vector3(cos(turn), 0, sin(turn)) * rng.randf_range(0.02, 0.20)
		var tall := rng.randf_range(0.42, 0.88)
		var lean := Vector3(cos(turn), 0, sin(turn)) * tall * rng.randf_range(0.15, 0.42)
		var stem := func(t: float) -> Vector3: return root + lean * t * t + Vector3.UP * tall * t
		s.stick(root, stem.call(0.55), 0.010, Color("a3a898"), 4)
		s.stick(stem.call(0.55), stem.call(1.0), 0.007, Color("a3a898"), 4)
		for j in 8:
			var t := 0.16 + 0.84 * j / 7.0
			var from: Vector3 = stem.call(t)
			var way := Vector3(cos(turn + j * 2.4), 0.45 + 0.5 * t, sin(turn + j * 2.4)).normalized()
			var long := lerpf(0.23, 0.10, t) * rng.randf_range(0.8, 1.2)
			var color := Color("7f8d80").lerp(Color("a9b1a4"), t * 0.7 + rng.randf() * 0.3)
			# 艾叶分叉：正中一片，两边各一片短的。
			for f: Array in [[0.0, 1.0], [0.62, 0.72], [-0.62, 0.72]]:
				var tip: Vector3 = way.rotated(Vector3.UP, f[0]) * long * f[1]
				var side: Vector3 = tip.cross(Vector3.UP).normalized() * long * 0.15
				var mid: Vector3 = from + tip * 0.55 + Vector3.DOWN * long * 0.02
				s.quad(from, mid - side, from + tip + Vector3.DOWN * long * 0.16, mid + side, color)
	return s.mesh()


## 一片箬叶，长一米，叶柄在 -X。边上微微卷起。
static func frond(width: float, curl: float) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	const LONG := 22
	const WIDE := 6
	for i in LONG + 1:
		var u := float(i) / LONG
		var half := width * 0.5 * pow(sin(PI * pow(u, 0.72)), 0.75) + 0.004
		for j in WIDE + 1:
			var v := float(j) / WIDE
			var side := v * 2.0 - 1.0
			points.append(Vector3(u - 0.5, curl * (side * side * 0.5 + pow(absf(u - 0.5) * 2.0, 3.0)), side * half + 0.03 * sin(u * 5.0)))
			normals.append(Vector3(-curl * signf(u - 0.5) * pow(absf(u - 0.5) * 2.0, 2.0) * 3.0, 1.0, -curl * side / maxf(half, 0.02) * 0.6).normalized())
			uvs.append(Vector2(u, v))
	for i in LONG:
		for j in WIDE:
			var a := i * (WIDE + 1) + j
			indices.append_array([a, a + WIDE + 1, a + 1, a + 1, a + WIDE + 1, a + WIDE + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
