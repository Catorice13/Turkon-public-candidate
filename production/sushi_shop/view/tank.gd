extends Node3D
## 门边的大鱼缸：黑石座、黄铜框，里面造景、水草、气泡，真鲷、竹荚鱼和两只河豚各游各的。
## 鱼走的路只由时间决定，不撞缸壁；全缸一种鱼一批画完。原点在缸底座正中的地上，正面朝 +z。

const Forge = preload("../../mall_room/view/forge.gd")
const Coat = preload("../../mall_room/view/coat.gd")
const Shop = preload("boss_shop.gd")
const SeeThrough = preload("../../mall_room/see_through/see_through.gd")
const FISH = preload("fish.gdshader")
const WEED = preload("weed.gdshader")
const WATER = preload("water.gdshader")
const CAUSTIC = preload("caustic.gdshader")

## 缸的外尺寸，和底座多高。
const SIZE := Vector3(4.4, 1.62, 0.92)
const BASE := 0.60
const LID := 0.13
const BUBBLES := 46
## 每种鱼：几条、多长（米）、游多快、摆多快、摆多大。
const SCHOOLS := {
	&"bream": [4, 0.44, 0.30, 5.0, 0.8],
	&"mackerel": [9, 0.25, 0.62, 10.0, 1.0],
	&"puffer": [2, 0.27, 0.16, 7.0, 0.45],
}

var water := ShaderMaterial.new()
var _clock := 0.0
var _rows := {}
var _bubbles := MultiMesh.new()
var _lamp := OmniLight3D.new()


func build(paint: Material, see: RefCounted) -> void:
	var f := Forge.new()
	var put := func(x: float, y: float, z: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(x, y, z))
	f.box(put.call(0, 0, 0), Vector3(SIZE.x + 0.02, 0.07, SIZE.z - 0.10), Coat.black)
	f.box(put.call(0, 0.03, SIZE.z * 0.5 - 0.055), Vector3(SIZE.x - 0.1, 0.03, 0.02), Coat.cool)
	f.box(put.call(0, 0.07, 0), Vector3(SIZE.x + 0.14, BASE - 0.13, SIZE.z + 0.10), Shop.ink_stone, 0.03)
	for i in 5:
		f.box(put.call(-SIZE.x * 0.5 + (i + 0.5) * SIZE.x / 5.0, 0.12, SIZE.z * 0.5 + 0.045), Vector3(SIZE.x / 5.0 - 0.05, BASE - 0.24, 0.02), Shop.walnut, 0.008)
	f.box(put.call(0, BASE - 0.06, 0), Vector3(SIZE.x + 0.18, 0.06, SIZE.z + 0.14), Shop.brass, 0.02)
	# 背板：由浅到深的蓝，靠上亮。
	var tints := [Color("0c3b55"), Color("11567a"), Color("1c7c9e"), Color("49b0c8")]
	for i in 4:
		f.box(put.call(0, BASE + i * SIZE.y / 4.0, -SIZE.z * 0.5 + 0.02), Vector3(SIZE.x - 0.05, SIZE.y / 4.0, 0.02), Coat.new(tints[i], 0.4, 0.0, 0.16 + 0.12 * i))
	# 四根细角柱和顶盖，盖底一条灯。人走到缸后面时这些会变淡，谁后画谁盖在上面：背板、水、再是前柱和顶盖，所以顶盖单独一份。
	var top := Forge.new()
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			(f if z < 0.0 else top).box(put.call(x * SIZE.x * 0.5, BASE, z * SIZE.z * 0.5), Vector3(0.035, SIZE.y, 0.035), Shop.brass, 0.008)
	f.box(put.call(0, BASE + SIZE.y - 0.03, 0.0), Vector3(SIZE.x - 0.16, 0.03, 0.10), Coat.lamp(Color("dff6ff"), 4.0))
	top.box(put.call(0, BASE + SIZE.y, 0), Vector3(SIZE.x + 0.12, LID, SIZE.z + 0.10), Shop.ink_stone, 0.025)
	top.box(put.call(0, BASE + SIZE.y + LID, 0), Vector3(SIZE.x + 0.16, 0.03, SIZE.z + 0.14), Shop.brass, 0.01)
	_node(top.mesh(), Shop.safe(see.paint(2)), "Lid")
	_scape(f, put)
	_node(f.mesh(), paint, "Tank")
	_plants()
	for kind: StringName in SCHOOLS:
		_school(kind)
	var drop := SphereMesh.new()
	drop.radius = 0.5
	drop.height = 1.0
	drop.radial_segments = 8
	drop.rings = 4
	var pearl := StandardMaterial3D.new()
	pearl.albedo_color = Color(0.80, 0.97, 1.0, 0.55)
	pearl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pearl.roughness = 0.05
	pearl.emission_enabled = true
	pearl.emission = Color("9fe6f5")
	pearl.emission_energy_multiplier = 0.5
	_bubbles.transform_format = MultiMesh.TRANSFORM_3D
	_bubbles.mesh = drop
	_bubbles.instance_count = BUBBLES
	_many(_bubbles, pearl, "Bubbles")
	for row: Array in [[Vector2(SIZE.x - 0.1, SIZE.z - 0.1), Transform3D(Basis.IDENTITY, Vector3(0, BASE + 0.16, 0)), 0.55], [Vector2(SIZE.x - 0.1, SIZE.y - 0.1), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, BASE + SIZE.y * 0.5, -SIZE.z * 0.5 + 0.045)), 0.20],
			[Vector2(6.4, 2.6), Transform3D(Basis.IDENTITY, Vector3(0, 0.012, 1.55)), 0.34]]:
		var sheet := PlaneMesh.new()
		sheet.size = row[0]
		var net := ShaderMaterial.new()
		net.shader = CAUSTIC
		net.set_shader_parameter("size", row[0])
		net.set_shader_parameter("strength", row[2])
		var node := _node(sheet, net, "Net")
		node.transform = row[1]
		node.layers = 1
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.shader = WATER
	water.render_priority = SeeThrough.FIRST + 1
	water.set_shader_parameter("tall", SIZE.y - 0.12)
	see.adopt(water)
	var volume := BoxMesh.new()
	volume.size = Vector3(SIZE.x - 0.01, SIZE.y - 0.12, SIZE.z - 0.01)
	var body := _node(volume, water, "Water")
	body.position.y = BASE + (SIZE.y - 0.12) * 0.5
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp.position = Vector3(0, BASE + SIZE.y * 0.62, 0.35)
	_lamp.light_color = Color("a6ecff")
	_lamp.light_energy = 1.5
	_lamp.omni_range = 4.6
	_lamp.omni_attenuation = 1.2
	_lamp.light_specular = 0.2
	add_child(_lamp)
	present(0.0)


func _node(mesh: Mesh, with: Material, word: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = word
	node.mesh = mesh
	node.material_override = with
	node.layers = 1 | Shop.PLACE_LAYER
	add_child(node)
	return node


func _many(what: MultiMesh, with: Material, word: String) -> void:
	var node := MultiMeshInstance3D.new()
	node.name = word
	node.multimesh = what
	node.material_override = with
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-SIZE.x * 0.5, 0, -SIZE.z * 0.5), Vector3(SIZE.x, BASE + SIZE.y, SIZE.z))
	add_child(node)


## 沙底、几块溪石叠成一高一低两座山，中间一根沉木。
func _scape(f: Forge, put: Callable) -> void:
	var sand := Coat.new(Color("e7d3ab"), 0.85)
	f.box(put.call(0, BASE, 0), Vector3(SIZE.x - 0.06, 0.13, SIZE.z - 0.06), sand, 0.03)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var stones := [[-1.35, 0.42, 0.46], [-1.75, 0.30, 0.28], [-0.95, 0.26, 0.24], [1.30, 0.34, 0.33], [1.68, 0.26, 0.24], [0.92, 0.20, 0.16]]
	for item: Array in stones:
		var spin := Basis(Vector3(rng.randf() - 0.5, 1, rng.randf() - 0.5).normalized(), rng.randf() * TAU)
		var tint := Color("5f6f78").lerp(Color("3a4650"), rng.randf())
		f.ball(Transform3D(spin, Vector3(item[0], BASE + 0.10 + item[2] * 0.6, -0.10 + 0.16 * rng.randf())), Vector3(item[1], item[2], item[1] * 0.62), Coat.new(tint, 0.7), 9)
	for k in 26:
		var at := Vector3((rng.randf() - 0.5) * (SIZE.x - 0.4), BASE + 0.135, (rng.randf() - 0.35) * (SIZE.z - 0.4))
		f.ball(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at), Vector3(0.05, 0.028, 0.038) * (0.6 + rng.randf()), Coat.new(Color("b9c2c4").lerp(Color("7d6a58"), rng.randf()), 0.5), 7)


func _plants() -> void:
	var f := Forge.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# 高的一丛丛带状水草在后，矮的红绿水草在前，都从沙里长出来（原点放在沙面）。
	for clump: Array in [[-1.95, 1.25, 9, Color("3f8f4a")], [-0.62, 0.85, 7, Color("6fae3f")], [0.55, 0.65, 6, Color("4f9f55")], [1.95, 1.30, 10, Color("3b8a4d")], [1.05, 0.95, 6, Color("8fbf4a")]]:
		for k in int(clump[2]):
			var root := Vector3(clump[0] + (rng.randf() - 0.5) * 0.42, 0, -0.22 + (rng.randf() - 0.5) * 0.22)
			var tall: float = clump[1] * rng.randf_range(0.65, 1.0)
			var coat := Coat.new((clump[3] as Color).lerp(Color("b5d96a"), rng.randf() * 0.4), 0.45)
			var side := Vector3(cos(rng.randf() * TAU), 0, 0.3).normalized() * 0.028
			for s in 7:
				var a := float(s) / 7.0
				var b := float(s + 1) / 7.0
				var bow := func(t: float) -> Vector3: return root + Vector3(0.10 * sin(t * 3.0 + k), tall * t, 0.05 * t)
				var wa := side * (1.0 - a * a * 0.85)
				var wb := side * (1.0 - b * b * 0.85)
				f.face([bow.call(a) - wa, bow.call(a) + wa, bow.call(b) + wb, bow.call(b) - wb], Vector3.BACK, coat)
	for clump: Array in [[-1.1, Color("c2503f")], [0.15, Color("63a848")], [1.5, Color("d0603f")], [-1.7, Color("7fbf55")]]:
		for k in 16:
			var out := Vector3.FORWARD.rotated(Vector3.UP, k * 2.4)
			f.leaf(Vector3(clump[0], 0.0, 0.24) + out * 0.03, out, 0.15 + 0.05 * (k % 3), 0.05, 0.7, Coat.new(clump[1], 0.5), Coat.new((clump[1] as Color).lightened(0.25), 0.5))
	var paint := ShaderMaterial.new()
	paint.shader = WEED
	_node(f.mesh(), paint, "Weed").position.y = BASE + 0.12


# --- 鱼 -----------------------------------------------------------------

func _school(kind: StringName) -> void:
	var row: Array = SCHOOLS[kind]
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = _fish(kind)
	many.instance_count = row[0]
	for i in int(row[0]):
		many.set_instance_custom_data(i, Color(i * 1.7, row[3] * (0.9 + 0.05 * (i % 4)), row[4], 0))
	var paint := ShaderMaterial.new()
	paint.shader = FISH
	_many(many, paint, String(kind))
	_rows[kind] = many


## 身长一米的鱼，头朝 +z，厚薄在 x 上。
static func _fish(kind: StringName) -> ArrayMesh:
	var f := Forge.new()
	var back: Color = {&"bream": Color("f0563f"), &"mackerel": Color("3f7f9f"), &"puffer": Color("e8b23a")}[kind]
	var belly: Color = {&"bream": Color("ffd9c8"), &"mackerel": Color("eef6fa"), &"puffer": Color("fff6e0")}[kind]
	var tall: float = {&"bream": 0.30, &"mackerel": 0.15, &"puffer": 0.31}[kind]
	var wide: float = {&"bream": 0.13, &"mackerel": 0.10, &"puffer": 0.29}[kind]
	var metal := 0.35 if kind == &"mackerel" else 0.1
	const N := 14
	const M := 14
	# 侧面轮廓：头圆，尾柄细。
	var girth := func(t: float) -> float:
		if kind == &"puffer":
			return pow(maxf(sin(PI * clampf(t * 0.92 + 0.04, 0.0, 1.0)), 0.0), 0.62) * lerpf(1.0, 0.55, smoothstep(0.55, 1.0, t))
		return pow(maxf(sin(PI * pow(clampf(t, 0.0, 1.0), 0.72)), 0.0), 0.75) * 0.94 + 0.11 * smoothstep(0.7, 1.0, t)
	var spot := func(i: int, k: int) -> Vector3:
		var t := float(i) / N
		var turn := TAU * k / M
		var g: float = girth.call(t)
		return Vector3(cos(turn) * wide * g, sin(turn) * tall * g, 0.48 - t * 0.80)
	for i in N:
		for k in M:
			var quad := [spot.call(i, k), spot.call(i, k + 1), spot.call(i + 1, k + 1), spot.call(i + 1, k)]
			var middle: Vector3 = (quad[0] + quad[2]) * 0.5
			var out := Vector3(middle.x / (wide * wide), middle.y / (tall * tall), 0.0).normalized()
			var high := sin(TAU * (k + 0.5) / M)
			var tint := belly.lerp(back, smoothstep(-0.35, 0.45, high))
			if kind == &"mackerel" and high > 0.25 and i % 3 == 0:
				tint = tint.darkened(0.4)
			elif kind == &"bream" and high > 0.0 and (i * 5 + k * 3) % 7 == 0:
				tint = Color("8fd8f0")
			elif kind == &"puffer" and high > 0.2 and (i * 3 + k * 2) % 5 == 0:
				tint = Color("8a5a1e")
			f.face(quad, out, Coat.new(tint, 0.25, metal))
	# 尾巴、背鳍、胸鳍，都是薄片。
	var fin := Coat.new(back.lerp(Color.WHITE, 0.15), 0.35)
	var end := -0.30
	var fan := tall * (0.95 if kind != &"puffer" else 0.55)
	for side: float in [-1.0, 1.0]:
		f.face([Vector3(0, 0.02 * side, end), Vector3(0, fan * side, end - 0.24), Vector3(0, fan * 0.25 * side, end - 0.15), Vector3(0, 0, end - 0.10)], Vector3.RIGHT, fin)
	for i in 7:
		var a := float(i) / 7.0
		var b := float(i + 1) / 7.0
		var crest := func(t: float) -> float: return tall * (girth.call(0.24 + t * 0.55) as float)
		var rise := func(t: float) -> float: return tall * (0.42 if kind == &"bream" else 0.30) * sin(PI * clampf(t * 0.9 + 0.1, 0.0, 1.0))
		f.face([Vector3(0, crest.call(a) * 0.96, 0.29 - a * 0.44), Vector3(0, crest.call(b) * 0.96, 0.29 - b * 0.44), Vector3(0, crest.call(b) + rise.call(b), 0.25 - b * 0.44), Vector3(0, crest.call(a) + rise.call(a), 0.25 - a * 0.44)], Vector3.RIGHT, fin)
	for side: float in [-1.0, 1.0]:
		f.face([Vector3(side * wide * 0.92, -0.02, 0.18), Vector3(side * (wide + 0.10), -0.08, 0.03), Vector3(side * (wide + 0.06), 0.03, 0.02)], Vector3(side, 0.3, 0), fin)
		var eye := Vector3(side * wide * 0.80, tall * 0.26, 0.345)
		f.ball(Transform3D(Basis.IDENTITY, eye), Vector3(0.030, 0.042, 0.042) * (1.35 if kind == &"puffer" else 1.0), Coat.new(Color("fbfbf5"), 0.1), 10)
		f.ball(Transform3D(Basis.IDENTITY, eye + Vector3(side * 0.014, 0, 0.008)), Vector3(0.022, 0.027, 0.027) * (1.35 if kind == &"puffer" else 1.0), Coat.new(Color("0c0d12"), 0.05), 10)
	return f.mesh()


## 第 i 条在 t 秒时的位置：绕着扁长的圈游，高低前后各有各的起伏；竹荚鱼成群，跟着同一条路线错开一点。
static func _swim(kind: StringName, i: int, t: float) -> Vector3:
	var speed: float = SCHOOLS[kind][2]
	var room := Vector3(SIZE.x * 0.5 - 0.36, SIZE.y * 0.5 - 0.30, SIZE.z * 0.5 - 0.17)
	match kind:
		&"mackerel":
			var s := t * speed * 0.62 - i * 0.17
			return Vector3(cos(s) * room.x * 0.92, 0.20 + 0.16 * sin(s * 1.7) + 0.075 * ((i * 2) % 5 - 2), sin(s) * room.z * 0.75 + 0.035 * (i % 3 - 1))
		&"puffer":
			var s := t * speed + i * 3.4
			return Vector3((0.55 if i == 0 else -0.75) + cos(s) * 0.7, -0.22 + 0.13 * sin(s * 2.3 + i) + 0.34 * i, 0.10 + sin(s) * room.z * 0.45)
	var s := t * speed * 0.8 + i * TAU / 4.0 + 0.6 * sin(t * 0.13 + i)
	return Vector3(cos(s) * room.x * (0.70 + 0.09 * i), -0.30 + 0.21 * i + 0.10 * sin(t * 0.31 + i * 2.0), sin(s) * room.z * 0.80)


func present(delta: float) -> void:
	_clock += delta
	var middle := Vector3(0, BASE + 0.13 + (SIZE.y - 0.30) * 0.5, 0.02)
	for kind: StringName in _rows:
		var many: MultiMesh = _rows[kind]
		var long: float = SCHOOLS[kind][1]
		for i in many.instance_count:
			var at := _swim(kind, i, _clock)
			var way := _swim(kind, i, _clock + 0.05) - at
			way = way.normalized() if way.length() > 0.0001 else Vector3.RIGHT
			# 掉头时不会原地翻面：竖着的俯仰压小，转弯时身子略侧。
			way.y *= 0.45
			var size := long * (0.90 + 0.07 * (i % 4))
			many.set_instance_transform(i, Transform3D(Basis.looking_at(-way.normalized(), Vector3.UP).scaled_local(Vector3.ONE * size), middle + at))
	for i in BUBBLES:
		var from: float = [-1.95, 0.3, 1.9][i % 3]
		var t := fposmod(_clock * (0.26 + 0.05 * (i % 4)) + i * 0.377, 1.0)
		var wobble := sin(_clock * 3.0 + i * 1.7) * 0.03 * t
		var size := (0.012 + 0.010 * (i % 3)) * (0.7 + 0.6 * t)
		_bubbles.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size * 2.0), Vector3(from + wobble + 0.05 * sin(i * 5.0), BASE + 0.16 + t * (SIZE.y - 0.32), -0.18 + 0.04 * cos(i * 3.0))))
