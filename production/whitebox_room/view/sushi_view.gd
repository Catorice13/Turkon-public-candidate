extends Node3D
## 泗寿司这一场里，不长在某一只身上的东西都在这里画：传送带和排队的餐罩、鱼籽、芒果片、果核、炸弹、影分身的假身、
## 三连怒涛、果汁、安可的圈，以及它们各自炸开、打回、掉料的那一下。占位用，正式的首领房和特效以后另做。
## 只读规则和这一步的事件；东西循环使用，战斗中不新建材质。

const Battle = preload("res://combat/battle.gd")
const Morsel = preload("res://combat/foes/morsel.gd")
const Models = preload("models.gd")
const Ground = preload("ground.gd")
const Toss = preload("toss.gd")
const Strokes = preload("strokes.gd")
const NumbersView = preload("numbers_view.gd")
const Marks = preload("foes/sushi_marks.gd")
const Actor = preload("foes/sushi.gd")
const WARNING = preload("warning.gdshader")
const WAVE = preload("wave.gdshader")
const SURGE = preload("surge.gdshader")
const SURGE_WARN = preload("surge_warn.gdshader")
const JUICE = preload("juice.gdshader")

const DT := 1.0 / 60.0
const ROE := Color("ff6a1f")
const MANGO := Color("ffb52e")
const GREEN := Color("a9d13e")
const PIT := Color("6a3b1c")
const LOOKS: Array[StringName] = [&"mango_slice", &"small_roe", &"big_roe", &"juice_bomb", &"bowl_pit", &"duel_pit"]
## 每种先备几个。
const STOCK := {&"mango_slice": 3, &"small_roe": 6, &"big_roe": 1, &"juice_bomb": 3, &"bowl_pit": 2, &"duel_pit": 1}
const PLATES := [Color("d94f45"), Color("f2c14e"), Color("4f9fc4"), Color("f7f3ea"), Color("7dbb6a")]
const PLATE_GAP := 1.7
## 圈上排多少片护盾薄片。
const TILES := 60
## 浪散掉、果汁溅开要几步。
const SURGE_FALL := 18
const SPLASH_OUT := 10.0

var battle: Battle
var effects: Node3D

var _clock := 0.0
var _party: RefCounted
var _idle := {}
## 小东西 → 它的样子。
var _bits := {}
var _flash := StandardMaterial3D.new()
## 影分身的假身：两个现成的，谁用着哪个。
var _fakes: Array[Actor] = []
var _faking := {}

var _belt := Node3D.new()
var _plates := MultiMesh.new()
var _plate_node := MultiMeshInstance3D.new()
## 寿司 id → [架子, 样子]。
var _queue := {}

var _surges := {}
var _spare_surges: Array[Array] = []
var _surge_warn: MeshInstance3D
var _warned := 0.0
var _pools := {}
var _spare_pools: Array[MeshInstance3D] = []
var _circles: Array[MeshInstance3D] = []
var _circled := 0
var _shadows: Array[MeshInstance3D] = []
var _shaded := 0

var _tiles := MultiMesh.new()
var _tile_node := MultiMeshInstance3D.new()
var _halo: MeshInstance3D
var _gaps := PackedFloat32Array()

var sauce: Toss
var roe: Toss
var juice: Toss
var smoke: Toss


func _init() -> void:
	_flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash.albedo_color = Color(1.35, 1.2, 1.0, 0.55)
	sauce = _drops("e0a060", "3a1406", 9.5, 0.9, 260)
	roe = _drops("ffc27a", "ff5310", 6.0, 0.5, 220)
	juice = _drops("e6f59a", "6f9a1e", 9.5, 0.8, 200)
	smoke = _drops("8b958f", "2a332e", 0.4, 0.0, 120)
	for i in 2:
		_fakes.append(Actor.new(&"roe_sushi", true))
		add_child(_fakes[i].build())
		_fakes[i].body.hide()
	for look: StringName in STOCK:
		_idle[look] = []
		for i: int in STOCK[look]:
			var node := _make(look)
			node.hide()
			add_child(node)
			_idle[look].append(node)
	add_child(_belt)
	_belt.hide()
	_plates.transform_format = MultiMesh.TRANSFORM_3D
	_plates.use_colors = true
	var dish := CylinderMesh.new()
	dish.top_radius = 0.27
	dish.bottom_radius = 0.15
	dish.height = 0.07
	dish.radial_segments = 20
	_plates.mesh = dish
	_plate_node.multimesh = _plates
	_plate_node.material_override = Models.paint(Color.WHITE, 0.25)
	_plate_node.material_override.vertex_color_use_as_albedo = true
	_belt.add_child(_plate_node)
	_surge_warn = Ground.plane(SURGE_WARN)
	add_child(_surge_warn)
	for i in 6:
		_spare_surges.append(_make_surge())
	for i in 6:
		_spare_pools.append(_make_pool())
	_tiles.transform_format = MultiMesh.TRANSFORM_3D
	var tile := BoxMesh.new()
	tile.size = Vector3(1, 0.62, 0.09)
	_tiles.mesh = tile
	_tiles.instance_count = TILES
	_tile_node.multimesh = _tiles
	_tile_node.material_override = Models.paint(Color("ffb52ed9"), 0.12, 0.45)
	_tile_node.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tile_node.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800))
	_tile_node.top_level = true
	_tile_node.hide()
	add_child(_tile_node)
	_halo = Ground.plane(WAVE)
	_halo.material_override.set_shader_parameter("tint", Color("e08a10"))
	add_child(_halo)
	_gaps.resize(Ground.RAYS)


func setup(target: Battle, with_effects: Node3D) -> void:
	battle = target
	effects = with_effects


func _drops(pale: String, dark: String, gravity: float, stretch: float, count: int) -> Toss:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 8
	ball.rings = 4
	var out := Toss.new(ball, count, {"pale": Color(pale), "dark": Color(dark), "gravity": gravity, "stretch": stretch, "roughness": 0.25, "glow": 0.18})
	add_child(out)
	return out


# --- 小东西的样子 -------------------------------------------------------

static func _make(look: StringName) -> Node3D:
	var root := Node3D.new()
	match look:
		&"mango_slice":
			# 两片搭成回旋镖。
			var paint := Models.paint(MANGO, 0.25, 0.25)
			for side: float in [-1.0, 1.0]:
				var arm := CapsuleMesh.new()
				arm.radius = 0.15
				arm.height = 0.62
				var node := Models.part(arm, paint, Vector3(side * 0.17, 0, 0.10))
				node.rotation = Vector3(PI * 0.5, side * 0.80, 0)
				node.scale = Vector3(1, 1, 0.45)
				root.add_child(node)
		&"small_roe":
			root.add_child(Models.part(Models.ball(0.17), Models.paint(Color("ff9440"), 0.12, 0.35)))
			root.add_child(Models.part(Models.ball(0.055), Models.paint(Color.WHITE, 0.2, 0.6), Vector3(-0.07, 0.10, 0.07)))
		&"big_roe":
			# 一眼就和小的分开：大三倍，透亮的红橙壳里有一颗深色的核。
			var shell := Models.paint(Color("ff5a14c8"), 0.05, 0.45)
			shell.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			shell.rim_enabled = true
			root.add_child(Models.part(Models.ball(0.30), Models.paint(Color("a01806"), 0.3, 0.6), Vector3(0.06, -0.05, 0)))
			root.add_child(Models.part(Models.ball(0.50), shell))
			root.add_child(Models.part(Models.ball(0.11), Models.paint(Color.WHITE, 0.2, 0.9), Vector3(-0.20, 0.32, 0.18)))
		&"juice_bomb":
			var skin := Models.paint(Color("3f6b1c"), 0.45, 0.1)
			var ball := Models.part(Models.ball(0.32), skin)
			ball.scale.y = 1.15
			root.add_child(ball)
			root.add_child(Models.part(Models.ball(0.08), Models.paint(Color("fff0a0"), 0.3, 2.0), Vector3(0, 0.50, 0)))
			var stem := CylinderMesh.new()
			stem.top_radius = 0.035
			stem.bottom_radius = 0.045
			stem.height = 0.20
			root.add_child(Models.part(stem, Models.paint(PIT, 0.6), Vector3(0, 0.40, 0)))
		&"bowl_pit", &"duel_pit":
			var wide := 0.45 if look == &"bowl_pit" else 0.62
			var wood := Models.part(Models.ball(wide), Models.paint(PIT, 0.28))
			wood.scale.y = 1.12
			root.add_child(wood)
			# 一圈浅色的筋，滚起来看得出在转。
			for turn: float in [0.0, 1.05, 2.1]:
				var band := TorusMesh.new()
				band.inner_radius = wide * 0.97
				band.outer_radius = wide * 1.05
				var line := Models.part(band, Models.paint(Color("c98f58"), 0.4))
				line.rotation = Vector3(PI * 0.5, turn, 0)
				root.add_child(line)
	return root


func _take(look: StringName) -> Node3D:
	var idle: Array = _idle[look]
	var node: Node3D = idle.pop_back() if not idle.is_empty() else null
	if node == null:
		node = _make(look)
		add_child(node)
	node.basis = Basis.IDENTITY
	node.show()
	return node


func _show_bits() -> void:
	_circled = 0
	var seen := {}
	for foe in battle.foes:
		if not foe is Morsel:
			continue
		var look: StringName = foe.def.look
		if look == &"roe_shade":
			_show_fake(foe)
			seen[foe] = true
			continue
		if not look in LOOKS:
			continue
		seen[foe] = true
		if not _bits.has(foe):
			_bits[foe] = [_take(look), look, 0.0]
		_place(foe, _bits[foe][0], look)
	for foe: Variant in _bits.keys():
		if not seen.has(foe):
			_bits[foe][0].hide()
			_idle[_bits[foe][1]].append(_bits[foe][0])
			_bits.erase(foe)
	for foe: Variant in _faking.keys():
		if not seen.has(foe):
			_faking[foe].body.hide()
			_faking.erase(foe)
	for i in range(_circled, _circles.size()):
		_circles[i].hide()


func _place(foe: Morsel, node: Node3D, look: StringName) -> void:
	var at := foe.global_position
	var fast := foe.flight.length()
	var size := 1.0
	var high := 0.6
	match look:
		&"mango_slice":
			high = 0.62
			node.basis = Basis(Vector3.UP, _clock * -24.0)
			if foe.returning and Engine.get_physics_frames() % 2 == 0:
				_trail(roe, at + Vector3.UP * high, foe.flight, 0.045)
		&"small_roe":
			high = 0.55 + 0.05 * sin(_clock * 9.0 + foe.get_index())
			size = smoothstep(0.0, 6.0, foe.state_ticks)
			_trail(roe, at + Vector3.UP * high, foe.flight, 0.032)
		&"big_roe":
			if foe.on_head():
				# 在两手之间越搓越大。
				size = lerpf(0.25, 1.0, foe.grown())
				high = 1.62 + 0.55 * size
				node.basis = Basis(Vector3.RIGHT, _clock * 9.0)
			else:
				high = 0.78
				# 飞得越快拉得越长，一胀一缩。
				var way := foe.flight.normalized() if fast > 0.1 else Vector3.FORWARD
				var pull := clampf(fast / 24.0, 0.0, 1.0)
				var beat := 0.05 * sin(_clock * (10.0 + 20.0 * pull))
				node.basis = Basis.looking_at(way) * Basis.from_scale(Vector3(1.0 - 0.18 * pull + beat, 1.0 - 0.18 * pull + beat, 1.0 + 0.55 * pull))
				for i in 1 + roundi(3.0 * pull):
					_trail(roe, at + Vector3.UP * high, foe.flight, 0.10 + 0.05 * pull)
		&"juice_bomb":
			high = foe.height
			var burnt: float = foe.burnt()
			node.basis = Basis(Vector3.RIGHT, 0.0 if burnt > 0.0 else foe.state_ticks * 0.22)
			# 落地压一下，引信越短抖得越急、胀得越大。
			size = 1.0 + 0.30 * burnt + 0.07 * burnt * sin(_clock * 45.0)
			_circle(foe.landing, foe.boss.def.bomb_radius, float(foe.state_ticks) / (foe.boss.def.bomb_fly_ticks + foe.boss.def.bomb_fuse_ticks))
		&"bowl_pit", &"duel_pit":
			high = 0.48 if look == &"bowl_pit" else 0.72
			if fast > 0.1:
				node.basis = Basis(Vector3.UP.cross(foe.flight.normalized()), fast * DT / 0.5) * node.basis.orthonormalized()
			var back: bool = foe.returned if look == &"bowl_pit" else foe.homeward
			_trail(juice if back else sauce, at + Vector3.UP * high, foe.flight, 0.05 if look == &"bowl_pit" else 0.08)
	if foe.flash > 0:
		size *= 1.0 + 0.05 * foe.flash
	for part: MeshInstance3D in node.get_children():
		part.material_overlay = _flash if foe.flash > 3 else null
	node.basis = node.basis.scaled(Vector3.ONE * size) if size != 1.0 else node.basis
	node.global_position = Vector3(at.x, high, at.z)


func _trail(from: Toss, at: Vector3, flight: Vector3, size: float) -> void:
	var i := from._next
	var side := Vector3(from.odd(i) - 0.5, from.odd(i + 3) - 0.4, from.odd(i + 5) - 0.5)
	from.throw(at + side * size * 4.0 - flight * DT, -flight * 0.10 + side * 1.2, size * (0.6 + 0.7 * from.odd(i + 7)), 0.32, from.odd(i + 9), 0.0)


func _show_fake(foe: Morsel) -> void:
	if not _faking.has(foe):
		for actor in _fakes:
			if not actor in _faking.values():
				_faking[foe] = actor
				actor.body.show()
				break
	if _faking.has(foe):
		_faking[foe].pose_shade(foe, _clock)


## 落点圈：炸弹爆开之前一直在，爆开就没。
func _circle(at: Vector3, radius: float, t: float) -> void:
	if _circled == _circles.size():
		_circles.append(Ground.plane(WARNING))
		add_child(_circles[-1])
	var mark := _circles[_circled]
	_circled += 1
	mark.show()
	mark.global_transform = Transform3D(Basis.from_scale(Vector3(radius * 2.0, 1, radius * 2.0)), Vector3(at.x, 0.037, at.z))
	mark.material_override.set_shader_parameter("progress", clampf(t, 0.0, 1.0))


## 盘子飞在半空时，落点上一块越来越实的淡影子。红圈在扔出手那一步已经收了。
func _show_shadows() -> void:
	_shaded = 0
	for shot in battle.shots:
		if shot.def.look != &"plate":
			continue
		if _shaded == _shadows.size():
			var disc := CylinderMesh.new()
			disc.top_radius = 1.0
			disc.bottom_radius = 1.0
			disc.height = 0.002
			var paint := StandardMaterial3D.new()
			paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			var node := Models.part(disc, paint)
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
			_shadows.append(node)
		var t: float = 1.0 - float(shot.life) / shot.def.life_ticks
		var dark := _shadows[_shaded]
		dark.show()
		dark.global_position = Vector3(shot.landing.x, 0.03, shot.landing.z)
		dark.scale = Vector3(1, 1, 1) * shot.def.blast_radius * lerpf(0.45, 1.0, t)
		dark.material_override.albedo_color = Color(0.05, 0.09, 0.10, 0.12 + 0.30 * t)
		_shaded += 1
	for i in range(_shaded, _shadows.size()):
		_shadows[i].hide()


# --- 传送带和排队的 -----------------------------------------------------

## 沿场边一圈不锈钢带子，带上一排彩碟。
func _lay_belt() -> void:
	for node in _belt.get_children():
		if node != _plate_node:
			node.free()
	var line: PackedVector2Array = _party.belt
	var steel := Models.paint(Color("aab4b8"), 0.28)
	steel.metallic = 0.55
	var glow := Models.paint(Color("c9f0ff"), 0.4, 0.9)
	for i in line.size():
		var a := Vector3(line[i].x, 0, line[i].y)
		var next := line[(i + 1) % line.size()]
		var b := Vector3(next.x, 0, next.y)
		var turn := atan2(-(b - a).z, (b - a).x)
		var bed := Models.part(Actor._box(Vector3(a.distance_to(b), 0.05, 0.84)), steel, (a + b) * 0.5 + Vector3.UP * 0.02)
		bed.rotation.y = turn
		_belt.add_child(bed)
		for side: float in [-1.0, 1.0]:
			var rail := Models.part(Actor._box(Vector3(a.distance_to(b), 0.03, 0.035)), glow, (a + b) * 0.5 + (b - a).normalized().cross(Vector3.UP) * side * 0.42 + Vector3.UP * 0.05)
			rail.rotation.y = turn
			rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_belt.add_child(rail)
		_belt.add_child(Models.part(Actor._drum(0.44, 0.052), steel, a + Vector3.UP * 0.02))
	_plates.instance_count = floori(_party.belt_long / PLATE_GAP)
	for i in _plates.instance_count:
		_plates.set_instance_color(i, PLATES[i % PLATES.size()])
	_plate_node.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800))
	_belt.show()


func _show_belt() -> void:
	if _party == null:
		return
	var step: float = _party.belt_long / maxi(_plates.instance_count, 1)
	for i in _plates.instance_count:
		_plates.set_instance_transform(i, Transform3D(Basis.IDENTITY, _party.belt_at(_party.rolled + i * step) + Vector3.UP * 0.08))
	# 候补的罩着餐罩，贴着带子外侧跟着走，第一个就是下一碟。
	var line: Array = _party.waiting
	for id: StringName in _queue:
		var row: Array = _queue[id]
		var nth := line.find_custom(func(def: Resource) -> bool: return def.id == id)
		row[0].visible = nth >= 0
		if nth < 0:
			continue
		var s: float = _party.rolled + 4.0 + 3.4 * nth
		var at: Vector3 = _party.belt_at(s)
		var out: Vector3 = at - _party.centre()
		var way: Vector3 = (_party.belt_at(s + 0.2) - at).normalized()
		var side := way.cross(Vector3.UP)
		side *= signf(side.dot(out)) if absf(side.dot(out)) > 0.01 else 1.0
		row[0].global_transform = Transform3D(Basis(side.cross(Vector3.UP), Vector3.UP, -side).scaled(Vector3.ONE * 0.52), at + side * 0.42 + Vector3.UP * 0.05)
		row[1].idle(_clock + nth)


func _seat_queue() -> void:
	for def: Resource in _party.waiting + _party.stage.map(func(one: Node3D) -> Resource: return one.def):
		if _queue.has(def.id):
			continue
		var stand := Node3D.new()
		var actor := Actor.new(def.look)
		stand.add_child(actor.build())
		Actor.dress_dome(stand)
		add_child(stand)
		stand.hide()
		_queue[def.id] = [stand, actor]


# --- 三连怒涛 -----------------------------------------------------------

## 一层浪是缺口两边的两段。
func _make_surge() -> Array:
	var out := []
	for i in 2:
		var paint := ShaderMaterial.new()
		paint.shader = SURGE
		var node := Models.part(Strokes.lane_mesh(), paint)
		node.custom_aabb = AABB(Vector3(-30, -1, -30), Vector3(60, 4, 60))
		node.hide()
		add_child(node)
		out.append(node)
	return out


func _show_surges() -> void:
	for surge in battle.surges:
		if not surge.out():
			continue
		if not _surges.has(surge.id):
			_surges[surge.id] = {"nodes": _spare_surges.pop_back() if not _spare_surges.is_empty() else _make_surge(), "live": 0, "age": 0, "left": SURGE_FALL}
		var row: Dictionary = _surges[surge.id]
		row.live = battle.ticks
		row.age += 1
		var half: float = surge.def.gap_width * 0.5
		var parts := [[surge.span.x, surge.gap - half, 1.0], [surge.gap + half, surge.span.y, -1.0]]
		for i in 2:
			var node: MeshInstance3D = row.nodes[i]
			node.show()
			node.global_transform = Transform3D(Basis(surge.side, Vector3.UP, surge.way), surge.way * surge.front)
			var paint: ShaderMaterial = node.material_override
			for pair: Array in [["from", parts[i][0]], ["to", parts[i][1]], ["open_end", parts[i][2]], ["band", surge.def.band], ["grown", smoothstep(0.0, 9.0, row.age)], ["broken", 0.0], ["clock", _clock]]:
				paint.set_shader_parameter(pair[0], pair[1])
		# 浪尖甩出来的酱点。
		for i in 3:
			var s := lerpf(surge.span.x, surge.span.y, sauce.odd(sauce._next + i))
			if absf(s - surge.gap) > half:
				sauce.throw(surge.way * (surge.front + 0.3) + surge.side * s + Vector3.UP * 0.9, surge.way * 3.0 + Vector3.UP * (0.8 + 1.4 * sauce.odd(i)), 0.05, 0.6, sauce.odd(i + 2))
	for id: int in _surges.keys():
		var row: Dictionary = _surges[id]
		if row.live == battle.ticks:
			continue
		row.left -= 1
		for node: MeshInstance3D in row.nodes:
			node.material_override.set_shader_parameter("broken", 1.0 - float(row.left) / SURGE_FALL)
			node.material_override.set_shader_parameter("grown", float(row.left) / SURGE_FALL)
		if row.left <= 0:
			for node: MeshInstance3D in row.nodes:
				node.hide()
			_spare_surges.append(row.nodes)
			_surges.erase(id)


func _show_surge_warning() -> void:
	var eel: Node3D
	for one in _party.stage if _party != null else []:
		if one.alive() and one.acting(&"surge") and not one.planned.is_empty():
			eel = one
	if eel != null:
		var own: Resource = eel.def.surge
		var first: RefCounted = eel.planned[0]
		var second: RefCounted = eel.planned[-1]
		var middle: float = (first.span.x + first.span.y) * 0.5
		var long: float = first.stop - first.front
		_surge_warn.global_transform = Transform3D(Basis(first.side * (first.span.y - first.span.x), Vector3.UP, first.way * long), first.side * middle + first.way * (first.front + long * 0.5) + Vector3.UP * 0.036)
		var paint: ShaderMaterial = _surge_warn.material_override
		for pair: Array in [["size", Vector2(first.span.y - first.span.x, long)], ["gaps", Vector2(first.gap - middle, second.gap - middle)], ["half_gap", own.gap_width * 0.5], ["clock", _clock],
				["progress", float((eel.run.clock - own.first_tick) % own.every_ticks) / own.warn_ticks]]:
			paint.set_shader_parameter(pair[0], pair[1])
	_warned = move_toward(_warned, 1.0 if eel != null else 0.0, 1.0 / 7.0 if eel != null else 0.2)
	_surge_warn.visible = _warned > 0.0
	_surge_warn.material_override.set_shader_parameter("presence", _warned)


# --- 果汁 ---------------------------------------------------------------

func _make_pool() -> MeshInstance3D:
	var node := Ground.plane(JUICE)
	node.material_override.render_priority = -1
	add_child(node)
	return node


func _show_pools() -> void:
	var seen := {}
	for pool in battle.pools:
		seen[pool.id] = true
		if not _pools.has(pool.id):
			_pools[pool.id] = _spare_pools.pop_back() if not _spare_pools.is_empty() else _make_pool()
			_pools[pool.id].show()
			_pools[pool.id].material_override.set_shader_parameter("seed", fposmod(pool.id * 2.4, TAU))
		var node: MeshInstance3D = _pools[pool.id]
		var half: float = pool.def.radius * 1.12
		node.global_transform = Transform3D(Basis.from_scale(Vector3(half * 2.0, 1, half * 2.0)), pool.at + Vector3.UP * (0.026 + 0.0004 * (pool.id % 8)))
		for pair: Array in [["radius", pool.def.radius], ["half_size", half], ["clock", _clock], ["grown", ease(clampf(pool.age / SPLASH_OUT, 0.05, 1.0), 0.35)], ["left", clampf((pool.def.last_ticks - pool.age) / 45.0, 0.0, 1.0)]]:
			node.material_override.set_shader_parameter(pair[0], pair[1])
	for id: int in _pools.keys():
		if not seen.has(id):
			_pools[id].hide()
			_spare_pools.append(_pools[id])
			_pools.erase(id)


# --- 安可的圈 -----------------------------------------------------------

func _show_ring() -> void:
	var mango: Node3D
	for one in _party.stage if _party != null else []:
		if one.alive() and one.has_method("ringing") and one.ringing():
			mango = one
	_tile_node.visible = mango != null
	_halo.visible = mango != null
	if mango == null:
		return
	var radius: float = mango.ring_radius
	var middle: Vector3 = mango.global_position
	var wide := minf(TAU * radius / TILES * 0.94, 0.62)
	for i in TILES:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / TILES)
		if mango.in_gap(way):
			_tiles.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), middle - Vector3.UP * 3.0))
			continue
		# 一片接一片起伏，看得出在转、在跟着节拍走。
		var lift := 0.42 + 0.10 * sin(_clock * 9.0 + i * 0.7)
		var turn := Basis(Vector3.UP.cross(way), Vector3.UP, way) * Basis(Vector3.RIGHT, 0.30)
		_tiles.set_instance_transform(i, Transform3D(turn.scaled_local(Vector3(wide, 1, 1)), middle + way * radius + Vector3.UP * lift))
	var half := radius + 0.8
	_halo.global_transform = Transform3D(Basis.from_scale(Vector3(half * 2.0, 1, half * 2.0)), middle + Vector3.UP * 0.034)
	var paint: ShaderMaterial = _halo.material_override
	for pair: Array in [["half_size", half], ["radius", radius], ["band", mango.def.ring_band], ["strength", 0.9], ["open", Marks.gap_mask(mango, _gaps)]]:
		paint.set_shader_parameter(pair[0], pair[1])


# --- 每一步 -------------------------------------------------------------

func present(delta: float) -> void:
	_clock += delta
	if battle.encounter != null and battle.encounter != _party:
		_party = battle.encounter
		_lay_belt()
		_seat_queue()
	for e: Dictionary in battle.events:
		_happen(e)
	if battle.encounter == null and _party != null:
		_party = null
		for row: Array in _queue.values():
			row[0].hide()
	_show_bits()
	_show_shadows()
	_show_belt()
	_show_surge_warning()
	_show_surges()
	_show_pools()
	_show_ring()
	_wake()
	for one: Toss in [sauce, roe, juice, smoke]:
		one.present(delta)


func _word(foe: Node3D, text: String) -> void:
	effects.numbers.word(foe.global_position, text, NumbersView.Look.WORD)


func _happen(e: Dictionary) -> void:
	match e.kind:
		&"topping_off":
			_word(e.foe, "掉料")
			effects._burst(e.at + Vector3.UP * 1.0, 2.0, Actor.COLORS[e.foe.def.look].lightened(0.2), 0.36)
			roe.ring(e.at + Vector3.UP * 0.9, 0.4, 16, 2.4, 3.2, 0.06, 0.8)
		&"spent":
			if e.foe.has_method("dizzy"):
				_word(e.foe, "转晕")
		&"enraged":
			_word(e.foe, "狂暴")
			effects._burst(e.foe.global_position + Vector3.UP, 2.6, Color("ff7a3a"), 0.40)
		&"sushi_down":
			effects._burst(e.at + Vector3.UP * 0.7, 2.2, Color("fbf6ea"), 0.40)
			sauce.ring(e.at + Vector3.UP * 0.5, 0.5, 22, 2.6, 3.4, 0.07, 0.9)
		&"slice_down":
			effects._burst(e.at + Vector3.UP * 0.6, 0.9, MANGO, 0.22)
			roe.ring(e.at + Vector3.UP * 0.6, 0.1, 8, 1.8, 1.8, 0.05, 0.5)
		&"roe_pop":
			if e.big:
				_boom(e.at, e.radius, ROE, roe)
			else:
				roe.ring(e.at + Vector3.UP * 0.55, 0.08, 6, 1.4, 1.4, 0.04, 0.4)
		&"roe_burst":
			_boom(e.at, e.radius, Color("ffb070"), roe)
		&"juice_burst":
			_boom(e.at, e.radius, GREEN, juice)
		&"pit_burst":
			_boom(e.at, e.radius, Color("c98f58"), sauce)
		&"pit_bounce", &"pit_break":
			effects._burst(e.at + Vector3.UP * 0.5, 0.8, Color("e2c39a"), 0.18)
			sauce.ring(e.at + Vector3.UP * 0.4, 0.2, 8, 1.6, 1.6, 0.05, 0.5)
		&"pit_back":
			effects._burst(e.at + Vector3.UP * 0.6, 1.3, Color("f4ffcf"), 0.22)
		&"parry":
			effects._burst(e.at + e.foe.facing * 0.9 + Vector3.UP * 0.8, 1.1, Color("ffe2b0"), 0.20)
		&"smoke":
			for i in 9:
				var turn := TAU * i / 9.0 + smoke._next
				smoke.throw(e.at + Vector3.UP * (0.3 + 0.8 * smoke.odd(i)), Vector3(cos(turn), 0.35, sin(turn)) * (0.5 + 0.7 * smoke.odd(i + 4)), 0.28 * (0.7 + 0.6 * smoke.odd(i + 8)), 0.55, smoke.odd(i + 2))
		&"crash":
			effects._burst(e.at + e.foe.facing * 0.8 + Vector3.UP * 0.6, 2.0, Color("ffe08a"), 0.32)
			sauce.ring(e.at + Vector3.UP * 0.3, 0.6, 22, 2.8, 3.0, 0.07, 0.8)
		&"slick":
			juice.ring(e.at + Vector3.UP * 0.1, 0.6, 14, 2.4, 1.8, 0.05, 0.6)
		&"surge":
			for surge: RefCounted in e.surges:
				for i in 14:
					var s := lerpf(surge.span.x, surge.span.y, (i + 0.5) / 14.0)
					sauce.throw(surge.way * surge.front + surge.side * s + Vector3.UP * 0.2, surge.way * 2.0 + Vector3.UP * (2.4 + 1.6 * sauce.odd(i)), 0.08, 0.8, sauce.odd(i + 1))
		&"restarted":
			rest()
		&"cast":
			if e.move == &"charge":
				sauce.ring(e.at + Vector3.UP * 0.1, 0.5, 14, 2.2, 2.2, 0.06, 0.6)


## 炸开：一朵水花、一圈往外溅的点子。大小就是会打到人的范围。
func _boom(at: Vector3, radius: float, tint: Color, from: Toss) -> void:
	effects._burst(at + Vector3.UP * 0.5, radius, tint, 0.28)
	from.ring(at + Vector3.UP * 0.4, radius * 0.35, 20, radius * 1.5, 3.0, 0.08, 0.7)


## 鳗鱼冲锋和站在浪上时，板子两侧一路甩酱。
func _wake() -> void:
	for one in _party.stage if _party != null else []:
		if not one.has_method("rushing") or not one.alive():
			continue
		var fast: float = one.last_motion.length() * 60.0
		if not (one.rushing() or one.cresting() or one.acting(&"slam")) or fast < 3.0:
			continue
		var way: Vector3 = one.last_motion.normalized()
		for side: float in [-1.0, 1.0]:
			for i in 1 + roundi(fast / 9.0):
				var out := way.cross(Vector3.UP) * side
				var n := sauce._next
				(juice if one.slick and one.rushing() else sauce).throw(one.global_position + out * 0.45 - way * 0.7 * sauce.odd(n) + Vector3.UP * 0.12, out * (1.0 + 1.4 * sauce.odd(n + 2)) - way * 0.8 + Vector3.UP * (1.2 + 1.6 * sauce.odd(n + 4)), 0.045 + 0.03 * sauce.odd(n + 6), 0.5, sauce.odd(n + 8))


func rest() -> void:
	for foe: Variant in _bits:
		_bits[foe][0].hide()
		_idle[_bits[foe][1]].append(_bits[foe][0])
	_bits.clear()
	for foe: Variant in _faking:
		_faking[foe].body.hide()
	_faking.clear()
	for row: Dictionary in _surges.values():
		for node: MeshInstance3D in row.nodes:
			node.hide()
		_spare_surges.append(row.nodes)
	_surges.clear()
	for node: MeshInstance3D in _pools.values():
		node.hide()
		_spare_pools.append(node)
	_pools.clear()
	for node: MeshInstance3D in _circles + _shadows:
		node.hide()
	_warned = 0.0
	_surge_warn.hide()
	_tile_node.hide()
	_halo.hide()
	for one: Toss in [sauce, roe, juice, smoke]:
		one.rest()


## 预热用：每种各亮一件。
func show_off(at: Vector3) -> void:
	for look in LOOKS:
		var node: Node3D = _idle[look][0]
		node.show()
		node.global_position = at + Vector3.UP * 0.6
	for actor in _fakes:
		actor.body.show()
		actor.body.global_position = at
	for node: MeshInstance3D in _spare_surges[0] + [_spare_pools[0], _surge_warn, _halo]:
		node.show()
		node.global_position = at + Vector3.UP * 0.03
	_halo.material_override.set_shader_parameter("open", Ground.all_open())
	_circled = 0
	_circle(at, 1.0, 0.5)
	for i in TILES:
		_tiles.set_instance_transform(i, Transform3D(Basis.IDENTITY, at + Vector3.UP))
	_tile_node.show()
	for one: Toss in [sauce, roe, juice, smoke]:
		one.ring(at + Vector3.UP * 0.4, 0.2, 4, 0.2, 0.4, 0.05, 9.0)
		one.present(DT)


## 预热完收起来。
func put_away() -> void:
	for look in LOOKS:
		_idle[look][0].hide()
	for actor in _fakes:
		actor.body.hide()
	for node: MeshInstance3D in _spare_surges[0] + [_spare_pools[0]]:
		node.hide()
	rest()
