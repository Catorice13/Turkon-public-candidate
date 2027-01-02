extends Node3D
## 双生轮转的两道浪。规则里放出来的是 TINTS 里写着的冲击波，就由这里画，别的仍归 surf.gd。
## 圆心、半径、环宽每步直接读规则。浪尖的花瓣、甩出来的碎瓣、打中敌人崩开的花瓣都在这里；水上开的花交给 pond.gd。

const Battle = preload("res://combat/battle.gd")
const Models = preload("../models.gd")
const Ground = preload("../ground.gd")
const Pond = preload("../pond.gd")
const Petals = preload("petals.gd")
const Bits = preload("bits.gd")
const BODY = preload("tide.gdshader")
const CREST = preload("crest.gdshader")
const SHEEN = preload("../ripple.gdshader")

const PINK := Color("ff9dc0")
const BLUE := Color("8cc2ff")
const DYES: Array[Color] = [PINK, BLUE]
## 冲击波的名字 → 第几种颜色，也是并蒂花里的第几朵。
const TINTS := {&"twin_sweet": 0, &"twin_salty": 1}

const SLICES := 224
const ROWS := 27
const LEAVES := 300
const FALL := 0.45
## 最高多高，不过膝盖。
const TALL := 0.46

class Ring:
	var body: MeshInstance3D
	var crest: MultiMeshInstance3D
	var sheen: MeshInstance3D
	var paints: Array[ShaderMaterial] = []
	var at := Vector3.ZERO
	var side := 0
	var radius := 0.0
	var band := 1.5
	var speed := 0.0
	var reach := 0.0
	var age := 0.0
	var left := FALL
	var live := false
	var bed := 0

var shown := {}
## 站起来以前就种好的花，等浪来扫：谁 → 编号。
var beds := {}
var bits := Bits.new(420, DYES, 4.2)

var _idle: Array[Ring] = []
var _count := 0

static var _mesh: ArrayMesh


func _init() -> void:
	name = "TwinTide"
	add_child(bits)
	for i in 2:
		_idle.append(_make())


static func mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var points := PackedVector3Array()
	var ups := PackedVector3Array()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	for i in SLICES + 1:
		var turn := TAU * i / SLICES
		for j in ROWS + 1:
			points.append(Vector3(cos(turn), 0, sin(turn)) * (1.0 + 0.2 * j / ROWS))
			ups.append(Vector3.UP)
			uvs.append(Vector2(float(i) / SLICES, float(j) / ROWS))
			if i < SLICES and j < ROWS:
				var at := i * (ROWS + 1) + j
				var next := at + ROWS + 1
				index.append_array([at, at + 1, next, at + 1, next + 1, next])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = ups
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _mesh


func _make() -> Ring:
	var ring := Ring.new()
	for shader: Shader in [BODY, CREST]:
		var paint := ShaderMaterial.new()
		paint.shader = shader
		paint.render_priority = 2 if shader == BODY else 3
		ring.paints.append(paint)
	ring.body = Models.part(mesh(), ring.paints[0])
	ring.body.custom_aabb = AABB(Vector3(-40, -1, -40), Vector3(80, 4, 80))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = Petals.single()
	many.instance_count = LEAVES
	for i in LEAVES:
		many.set_instance_transform(i, Transform3D.IDENTITY)
	many.custom_aabb = ring.body.custom_aabb
	ring.crest = MultiMeshInstance3D.new()
	ring.crest.multimesh = many
	ring.crest.material_override = ring.paints[1]
	ring.paints[1].set_shader_parameter("count", float(LEAVES))
	ring.sheen = Ground.plane(SHEEN)
	ring.sheen.material_override.render_priority = 1
	ring.sheen.material_override.set_shader_parameter("open", Ground.all_open())
	# 浪和碎瓣在褪色的世界里也保住颜色。
	for node: GeometryInstance3D in [ring.body, ring.crest, ring.sheen]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.hide()
		add_child(node)
	return ring


func show_off(at: Vector3) -> void:
	for i in 2:
		var ring := _idle[i]
		ring.at = at
		ring.side = i
		ring.radius = 1.0 + 0.3 * i
		ring.age = 0.3
		_dress(ring)
		_draw(ring)
		for node: Node3D in [ring.body, ring.crest, ring.sheen]:
			node.show()
	bits.ring(at + Vector3.UP * 0.4, 0.2, 6, 0.2, 0.4, 0.1, 9.0)
	bits.present(1.0 / 60.0)


func rest() -> void:
	for id: int in shown.keys():
		_put_back(id)
	for ring in _idle:
		for node: Node3D in [ring.body, ring.crest, ring.sheen]:
			node.hide()
	beds.clear()
	bits.rest()


# --- 每步 ---------------------------------------------------------------

func present(battle: Battle, delta: float, low: Callable) -> void:
	for ring: Ring in shown.values():
		ring.live = false
	for wave in battle.waves:
		if not TINTS.has(wave.def.id) or wave.wait > 0:
			continue
		if not shown.has(wave.id):
			_launch(wave, low.call(wave.at))
		shown[wave.id].radius = wave.radius
		shown[wave.id].live = true
	for e: Dictionary in battle.events:
		if e.kind == &"hit" and e.dealt and shown.has(e.get("wave", 0)):
			_struck(shown[e.wave], e, low)
	for id: int in shown.keys():
		var ring: Ring = shown[id]
		ring.age += delta
		if ring.live:
			_spit(ring)
			Pond.sweep(ring.bed, ring.side, ring.radius)
		else:
			ring.left -= delta
			ring.radius += ring.speed * 0.4 * delta
			if ring.left <= 0.0:
				_put_back(id)
				continue
		_draw(ring)
	bits.present(delta)


func _launch(wave: RefCounted, at: Vector3) -> void:
	var ring: Ring = _idle.pop_back() if not _idle.is_empty() else _make()
	ring.at = at
	ring.side = TINTS[wave.def.id]
	ring.radius = wave.radius
	ring.band = wave.def.band
	ring.speed = wave.def.speed
	ring.reach = wave.def.reach
	ring.age = 0.0
	ring.left = FALL
	ring.bed = beds.get(wave.owner, 0)
	_dress(ring)
	shown[wave.id] = ring
	for node: Node3D in [ring.body, ring.crest]:
		node.show()
	# 脚下就是一整片水时，余波由水面自己荡。
	ring.sheen.visible = not Pond.here()
	# 起浪那一下，这一色的花瓣整圈崩出去。
	_throw(at + Vector3.UP * 0.25, 30, ring.radius, 5.0, 2.6, 0.30, 1.5, ring.side, at.y)


func _dress(ring: Ring) -> void:
	var glass := Pond.looking_glass()
	for paint in ring.paints:
		paint.set_shader_parameter("dye", DYES[ring.side])
		paint.set_shader_parameter("band", ring.band)
	ring.paints[0].set_shader_parameter("mirrored", 1.0 if glass != null else 0.0)
	ring.paints[0].set_shader_parameter("mirror", glass.get_texture() if glass != null else null)
	ring.paints[0].set_shader_parameter("mirror_zoom", Pond.Mirror.ZOOM)
	ring.sheen.material_override.set_shader_parameter("pale", DYES[ring.side].lerp(Color.WHITE, 0.55))


func _draw(ring: Ring) -> void:
	var gone := 1.0 - clampf(ring.left / FALL, 0.0, 1.0)
	# 一出来就鼓满，快走到头时先矮下去。
	var swell := 1.0 - pow(1.0 - clampf(ring.age / 0.20, 0.0, 1.0), 3.0)
	var spent := smoothstep(ring.reach - 3.0, ring.reach, ring.radius) if ring.reach > 0.0 else 0.0
	var tall := TALL * lerpf(0.35, 1.0, swell) * (1.0 - 0.4 * spent)
	for node: Node3D in [ring.body, ring.crest]:
		node.global_position = ring.at
	for paint in ring.paints:
		paint.set_shader_parameter("radius", ring.radius)
		paint.set_shader_parameter("tall", tall)
		paint.set_shader_parameter("clock", ring.age)
		paint.set_shader_parameter("gone", gone)
	var half := ring.radius + 0.1
	ring.sheen.global_transform = Transform3D(Basis.from_scale(Vector3(half * 2.0, 1, half * 2.0)), ring.at + Vector3.UP * 0.02)
	var sheen: ShaderMaterial = ring.sheen.material_override
	sheen.set_shader_parameter("half_size", half)
	sheen.set_shader_parameter("radius", ring.radius - ring.band * 0.5 - 0.3)
	sheen.set_shader_parameter("strength", (1.0 - gone) * smoothstep(0.0, 0.25, ring.age))


## 浪走过的地方落下几片。只在近处甩，走远了镜头里看不见。
func _spit(ring: Ring) -> void:
	if ring.radius > 15.0:
		return
	for i in 2:
		_count += 1
		var way := Vector3.RIGHT.rotated(Vector3.UP, _count * 2.39996)
		bits.throw(ring.at + way * (ring.radius + 0.3) + Vector3.UP * TALL, way * ring.speed * (0.10 + 0.12 * bits.odd(_count)) + Vector3.UP * (0.9 + 1.3 * bits.odd(_count + 5)), 0.10 + 0.12 * bits.odd(_count + 9), 1.3 + 0.5 * bits.odd(_count + 2), ring.side, ring.at.y)


## 扫到敌人：这一色的花瓣在他身上崩开，顺着浪往外飞。
func _struck(ring: Ring, e: Dictionary, low: Callable) -> void:
	var at: Vector3 = low.call(e.at)
	var out: Vector3 = (at - ring.at)
	out.y = 0.0
	out = out.normalized() if out.length() > 0.05 else Vector3.RIGHT
	for i in 16:
		_count += 1
		var spread := (bits.odd(_count) - 0.5) * 2.4
		var way := out.rotated(Vector3.UP, spread)
		bits.throw(at + Vector3.UP * (0.45 + 0.5 * bits.odd(_count + 3)) - out * 0.25, way * (2.2 + 3.4 * bits.odd(_count + 5)) + Vector3.UP * (1.6 + 2.2 * bits.odd(_count + 7)), 0.14 + 0.16 * bits.odd(_count + 9), 1.0 + 0.5 * bits.odd(_count + 2), ring.side, at.y)


## 一圈碎瓣往外抛。
func _throw(at: Vector3, count: int, wide: float, out: float, up: float, size: float, life: float, tone: float, ground: float) -> void:
	for i in count:
		_count += 1
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + bits.odd(_count)) / count)
		bits.throw(at + way * wide, way * out * (0.5 + 0.9 * bits.odd(_count + 7)) + Vector3.UP * up * (0.5 + 0.8 * bits.odd(_count + 3)), size * (0.5 + 0.7 * bits.odd(_count + 5)), life * (0.75 + 0.5 * bits.odd(_count + 1)), tone, ground)


func _put_back(id: int) -> void:
	var ring: Ring = shown[id]
	for node: Node3D in [ring.body, ring.crest, ring.sheen]:
		node.hide()
	_idle.append(ring)
	shown.erase(id)
