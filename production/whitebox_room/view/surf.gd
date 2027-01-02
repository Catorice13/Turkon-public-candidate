extends Node3D
## 冲击波的画面：一圈鼓起来往外走的水浪，后面跟着几条很淡的余波。
## 圆心、半径和环宽每步都直接读规则里的那一圈，墙后面打不到也不画。
## 规则那边一结束，墨线当步就没，剩下的水矮下去、散成水珠。

const Battle = preload("res://combat/battle.gd")
const Models = preload("models.gd")
const Toss = preload("toss.gd")
const Ground = preload("ground.gd")
const Pond = preload("pond.gd")
const SHADER = preload("surf.gdshader")
const RIPPLE = preload("ripple.gdshader")

const SLICES := 144
const ROWS := 12
## 散掉要几秒。
const FALL := 0.3
## 余波在浪后面多远开始。
const BEHIND := 0.45
## 不是清水的浪各自什么颜色：深处、薄处、浪沫，第四个是边上的墨线。没写到的照着色器里的水色。
const TINTS := {&"twin_sweet": [Color("8f5f2c"), Color("dfb87c"), Color("fcf4e2"), Color("4b2b12")], &"twin_salty": [Color("2e1d17"), Color("7e5a44"), Color("efe4d2"), Color("170d0a")],
	&"sauce": [Color("3a1204"), Color("a84d0c"), Color("ffab35")], &"pit_ripple": [Color("35531a"), Color("a9d13e"), Color("e6ff8a")]}
## 浪尖亮得像刀口的几种：[刚出来多亮, 几秒内变薄, 变到几成高]，水珠是什么颜色。没写到的不变。
const SHARP := {&"twin_sweet": [0.6, 0.7, 0.95], &"twin_salty": [0.6, 0.7, 0.95], &"sauce": [1.5, 0.45, 0.45], &"pit_ripple": [1.0, 0.8, 0.7]}
const DROPS := {&"twin_sweet": [Color("f3dfb6"), Color("a87236")], &"twin_salty": [Color("a88468"), Color("33201a")], &"sauce": [Color("e0a060"), Color("3a1406")], &"pit_ripple": [Color("e6f59a"), Color("6f9a1e")]}

## 冲击波编号 → {node, ripple, at, radius, band, speed, tall, open, left, live, age}。
var shown := {}
## 水珠。落地的水花、浪尖甩下来的、散掉时崩开的都用它。
var drops: Toss

var _idle: Array[Array] = []
## 不是清水的浪各用各的水珠。
var _tinted := {}
var _count := 0

static var _mesh: ArrayMesh


func _init() -> void:
	drops = Toss.new(_drop(), 420, {"pale": Color("eefafa"), "dark": Color("8fc3c9"), "gravity": 10.5, "stretch": 0.9, "roughness": 0.05, "glow": 0.12})
	add_child(drops)
	for id: StringName in DROPS:
		_tinted[id] = Toss.new(drops.multimesh.mesh, 160, {"pale": DROPS[id][0], "dark": DROPS[id][1], "gravity": 10.5, "stretch": 0.9, "roughness": 0.10, "glow": 0.16})
		add_child(_tinted[id])


static func _drop() -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	return mesh


## 一圈环形网格：绕一圈 SLICES 份，从里到外 ROWS 条。真正的大小由着色器按规则摆。
static func mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var points := PackedVector3Array()
	var ups := PackedVector3Array()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	for i in SLICES + 1:
		for j in ROWS + 1:
			var way := Vector3.RIGHT.rotated(Vector3.UP, -TAU * i / SLICES)
			points.append(way * (1.0 + 0.2 * j / ROWS))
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


static func make() -> Array:
	var paint := ShaderMaterial.new()
	paint.shader = SHADER
	paint.set_shader_parameter("open", Ground.all_open())
	Pond.dress(paint, &"surf")
	var body := Models.part(mesh(), paint)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.custom_aabb = AABB(Vector3(-40, -1, -40), Vector3(80, 4, 80))
	var ripple := Ground.plane(RIPPLE)
	ripple.material_override.render_priority = 0
	ripple.material_override.set_shader_parameter("open", Ground.all_open())
	return [body, ripple]


## 预热用：一圈浪、一片余波和几粒水珠。
func show_off(at: Vector3) -> void:
	var pair := make()
	_idle.append(pair)
	for node: MeshInstance3D in pair:
		add_child(node)
		node.show()
		node.global_position = at + Vector3.UP * 0.02
	for one: Toss in [drops] + _tinted.values():
		one.ring(at + Vector3.UP * 0.4, 0.2, 4, 0.2, 0.4, 0.05, 9.0)
		one.present(1.0 / 60.0)


func rest() -> void:
	for id: int in shown.keys():
		_put_back(id)
	for pair in _idle:
		for node: MeshInstance3D in pair:
			node.hide()
	for one: Toss in [drops] + _tinted.values():
		one.rest()


## low 把场地上一点换成那里的地面。
func present(battle: Battle, delta: float, low: Callable) -> void:
	for wave in battle.waves:
		if wave.wait > 0:
			continue
		if not shown.has(wave.id):
			_launch(battle, wave, low.call(wave.at))
		shown[wave.id].radius = wave.radius
		shown[wave.id].live = battle.ticks
	for id: int in shown.keys():
		var ring: Dictionary = shown[id]
		if ring.live != battle.ticks:
			if ring.left == FALL:
				_scatter(ring)
			ring.left -= delta
			ring.radius += ring.speed * 0.45 * delta
			if ring.left <= 0.0:
				_put_back(id)
				continue
		else:
			_spit(ring)
		ring.age += delta
		_draw(ring)
	for one: Toss in [drops] + _tinted.values():
		one.present(delta)


func _launch(battle: Battle, wave: RefCounted, at: Vector3) -> void:
	var pair: Array = _idle.pop_back() if not _idle.is_empty() else make()
	for node: MeshInstance3D in pair:
		if node.get_parent() == null:
			add_child(node)
		node.show()
	# 脚下就是水时，余波由水面自己荡，不再另画白线。
	pair[1].visible = not Pond.here()
	var open := Ground.all_open() if wave.def.through else Ground.open_ways(battle, wave.at, wave.def.reach + 1.0)
	if wave.def.arc_deg < 360.0:
		# 只有半边的浪：朝向之外打不到，也就不画。
		for i in Ground.RAYS:
			var turn := TAU * i / Ground.RAYS
			if Vector3(cos(turn), 0, sin(turn)).angle_to(wave.way) > deg_to_rad(wave.def.arc_deg) * 0.5:
				open[i] = 0.0
	var tints: Array = TINTS.get(wave.def.id, [null, null, null])
	# 豆花汁稠，不反光，自己透一点亮。
	pair[0].material_override.set_shader_parameter("milky", 1.0 if wave.def.through else 0.0)
	pair[0].material_override.set_shader_parameter("ink", tints[3] if tints.size() > 3 else null)
	for i in 3:
		pair[0].material_override.set_shader_parameter(["deep", "clear", "foam"][i], tints[i])
	pair[1].material_override.set_shader_parameter("pale", tints[2])
	pair[0].material_override.set_shader_parameter("gleam", 0.18)
	pair[0].material_override.set_shader_parameter("open", open)
	pair[1].material_override.set_shader_parameter("open", open)
	# 圈越大浪越高，但不高过膝盖，不挡住后面的人和地上的提示。
	shown[wave.id] = {"node": pair[0], "ripple": pair[1], "at": at, "radius": wave.radius, "reach": wave.def.reach, "band": wave.def.band, "speed": wave.def.speed, "tall": 0.14 + 0.012 * wave.def.reach, "open": open, "left": FALL, "live": battle.ticks, "age": 0.0, "drops": _tinted.get(wave.def.id, drops), "sharp": SHARP.get(wave.def.id, [])}
	# 砸进水里溅起来的一圈。
	var big := clampf(wave.def.reach / 9.0, 0.35, 1.0)
	shown[wave.id].drops.ring(at + Vector3.UP * 0.08, wave.radius, roundi(lerpf(10, 26, big)), 1.5, lerpf(2.0, 3.4, big), 0.045, 0.75, at.y)


## 浪尖一路往外甩几滴。
func _spit(ring: Dictionary) -> void:
	_count += 1
	if _count % 3 == 0:
		_drip(ring, _count * 2.39996, 0.8, 1.3, 0.032)


## 散掉：整圈浪碎成水珠。
func _scatter(ring: Dictionary) -> void:
	var many := clampi(roundi(TAU * ring.radius / 0.32), 14, 90)
	for i in many:
		_count += 1
		_drip(ring, TAU * (i + 0.7 * drops.odd(i)) / many, 0.9, 1.5, 0.042)


func _drip(ring: Dictionary, turn: float, out: float, up: float, size: float) -> void:
	var way := Vector3(cos(turn), 0, sin(turn))
	var ray := posmod(roundi(turn / TAU * Ground.RAYS), Ground.RAYS)
	if ring.open[ray] < ring.radius:
		return
	ring.drops.throw(ring.at + way * ring.radius + Vector3.UP * ring.tall * 0.8, way * (ring.speed * 0.35 + out * drops.odd(_count)) + Vector3.UP * up * (0.6 + 0.8 * drops.odd(_count + 5)), size * (0.6 + 0.8 * drops.odd(_count + 9)), 0.6, drops.odd(_count + 2), ring.at.y)


func _draw(ring: Dictionary) -> void:
	var gone := 1.0 - clampf(ring.left / FALL, 0.0, 1.0)
	# 刚出来时从地上拱起，快走到头时先矮下去，看得出力气用完了。
	var spent := smoothstep(ring.reach - minf(0.9, ring.reach * 0.25), ring.reach, ring.radius)
	var tall: float = ring.tall * lerpf(0.4, 1.0, smoothstep(0.0, 0.12, ring.age)) * (1.0 - 0.45 * spent) * (1.0 - 0.8 * gone)
	var paint: ShaderMaterial = ring.node.material_override
	if not ring.sharp.is_empty():
		# 刚砸下来高而亮，很快变薄。
		var thin := smoothstep(0.0, ring.sharp[1], ring.age)
		tall *= lerpf(1.7, ring.sharp[2], thin)
		paint.set_shader_parameter("gleam", lerpf(ring.sharp[0], 0.55, thin))
	ring.node.global_position = ring.at
	paint.set_shader_parameter("radius", ring.radius)
	paint.set_shader_parameter("band", ring.band)
	paint.set_shader_parameter("tall", tall)
	paint.set_shader_parameter("harm", 1.0 if gone == 0.0 else 0.0)
	paint.set_shader_parameter("broken", gone)
	paint.set_shader_parameter("clock", ring.age)
	var ripple: ShaderMaterial = ring.ripple.material_override
	var half: float = ring.radius + 0.1
	ring.ripple.global_transform = Transform3D(Basis.from_scale(Vector3(half * 2.0, 1, half * 2.0)), ring.at + Vector3.UP * 0.02)
	ripple.set_shader_parameter("half_size", half)
	ripple.set_shader_parameter("radius", ring.radius - ring.band * 0.5 - BEHIND)
	ripple.set_shader_parameter("strength", (1.0 - gone) * smoothstep(0.0, 0.25, ring.age))


func _put_back(id: int) -> void:
	shown[id].node.hide()
	shown[id].ripple.hide()
	_idle.append([shown[id].node, shown[id].ripple])
	shown.erase(id)
