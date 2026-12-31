extends Node3D
## 泗寿司这一场里，不长在某一只身上的东西都在这里画：排队的餐罩、鱼籽、芒果片、果核、炸弹、影分身的假身、
## 三连怒涛、果汁、安可的圈，被打飞的寿司，以及它们各自炸开、打回、掉料的那一下。
## 传送带和店面在 ../../sushi_shop/，飞行物的模型在 ../../enemies/sushi_four/。各招的特效用 sushi_fx.gd 里的笔触。
## 只读规则和这一步的事件；东西循环使用，战斗中不新建材质。

const Battle = preload("res://combat/battle.gd")
const Morsel = preload("res://combat/foes/morsel.gd")
const Models = preload("models.gd")
const Ground = preload("ground.gd")
const Toss = preload("toss.gd")
const Strokes = preload("strokes.gd")
const NumbersView = preload("numbers_view.gd")
const Actor = preload("foes/sushi.gd")
const Look = preload("../../enemies/sushi_four/look.gd")
const Place = preload("../../sushi_shop/view/place.gd")
const Fx = preload("sushi_fx.gd")
const WARNING = preload("warning.gdshader")
const SURGE = preload("../../enemies/sushi_four/fx/surge.gdshader")
const SURGE_WARN = preload("surge_warn.gdshader")
const JUICE = preload("../../enemies/sushi_four/fx/puddle.gdshader")

const DT := 1.0 / 60.0
const ROE := Color("ff6a1f")
const MANGO := Color("ffb52e")
const GREEN := Color("a9d13e")
## 光弧的颜色，大于 1 的会泛光。从传送带边上飞出来的头几步带一点灯带的冷光。
const ARC := Color(2.3, 1.05, 0.10)
const ROE_ARC := Color(1.8, 0.48, 0.06)
const CORE := Color(1.0, 0.42, 0.12)
const BACK_ARC := Color(0.75, 1.9, 0.18)
const STRIP := Color(0.85, 1.35, 1.8)
## 掉料时顺带溅出来的汁。
const JUICE_OF := {&"mango_sushi": &"mango", &"roe_sushi": &"roe", &"eel_sushi": &"sauce", &"avocado_sushi": &"green"}
const LOOKS: Array[StringName] = [&"mango_slice", &"small_roe", &"big_roe", &"juice_bomb", &"bowl_pit", &"duel_pit"]
## 每种先备几个。
const STOCK := {&"mango_slice": 11, &"small_roe": 6, &"big_roe": 1, &"juice_bomb": 3, &"bowl_pit": 2, &"duel_pit": 1}
const PIECES := {&"mango_slice": &"MangoSlice", &"small_roe": &"SmallRoe", &"big_roe": &"BigRoe", &"juice_bomb": &"JuiceBomb", &"bowl_pit": &"Pit", &"duel_pit": &"Pit"}
## 果核按半径一米做的，用时缩到多大。
const SHRUNK := {&"bowl_pit": 0.45, &"duel_pit": 0.62}
## 排在带上的那几碟缩到多大，正好嵌在带子里。
const DISHED := 0.62
## 飞过台桌上空的东西抬高多少。
const CLEAR := 0.42
## 被打飞：先顿几步，再飞多少步；横着、往上每秒多少米，落得多快。
const PAUSE := 5
const FLIGHT := 74
const THROWN := Vector2(12.0, 10.5)
const FALL := 15.0
## 圈上排多少片护盾薄片。
const TILES := 60
## 浪散掉、果汁溅开要几步。
const SURGE_FALL := 18
const SPLASH_OUT := 10.0

var battle: Battle
var effects: Node3D
## 寿司店的地面和台桌，没有时就不画。
var place: Place

var _clock := 0.0
var _party: RefCounted
var _idle := {}
## 小东西 → 它的样子。
var _bits := {}
## 样子 → 它身上用着色器的部件。
var _parts := {}
## 影分身的假身：两个现成的，谁用着哪个。
var _fakes: Array[Actor] = []
## 上一步还在飞的扇形鱼籽。
var _sprayed := {}
var _faking := {}

## 寿司 id → [架子, 样子]。
var _queue := {}
## 谁在队伍里坐哪儿，写带子上的米数。空着就按次序从头排起；首领房开场亮过相以后，各自从合照的位置接着转。
var seats := {}
## 正在飞出场地的：寿司 id → 从哪里、往哪边、飞了几步、料掉没掉。
var _thrown := {}

var _surges := {}
var _spare_surges: Array[Array] = []
var _surge_warn: MeshInstance3D
var _warned := 0.0
var _pools := {}
var _spare_pools: Array[MeshInstance3D] = []
var _circles: Array[MeshInstance3D] = []
var _circled := 0

var _tiles := MultiMesh.new()
var _tile_node := MultiMeshInstance3D.new()
var fx := Fx.new()

var sauce: Toss
var pulp: Toss
var roe: Toss
var juice: Toss
var sparks: Toss


func _init() -> void:
	sauce = _drops("e07a26", "3a1406", 9.5, 0.9, 260)
	roe = _drops("ffc27a", "ff5310", 6.0, 0.5, 220)
	juice = _drops("e6f59a", "6f9a1e", 9.5, 0.8, 200)
	pulp = _drops("ffe08a", "ff9d12", 9.5, 0.8, 140)
	add_child(fx)
	var star := Look.piece(&"DizzyStar")
	sparks = Toss.new((star.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh, 90, {"pale": Color("fff0a0"), "dark": Color("ffb31a"), "gravity": 5.0, "stretch": 0.0, "spin": 7.0, "roughness": 0.2, "glow": 0.8})
	star.free()
	add_child(sparks)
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
	_surge_warn = Ground.plane(SURGE_WARN)
	add_child(_surge_warn)
	for i in 6:
		_spare_surges.append(_make_surge())
	for i in 6:
		_spare_pools.append(_make_pool())
	_tiles.transform_format = MultiMesh.TRANSFORM_3D
	var tile := Look.piece(&"GuardTile")
	_tiles.mesh = (tile.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	tile.free()
	_tiles.instance_count = TILES
	_tile_node.multimesh = _tiles
	_tile_node.material_override = Look.paint("Guard")
	_tile_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tile_node.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800))
	_tile_node.top_level = true
	_tile_node.hide()
	add_child(_tile_node)


func setup(target: Battle, with_effects: Node3D) -> void:
	battle = target
	effects = with_effects


func _exit_tree() -> void:
	Actor.stands.clear()
	Look.forget()
	Actor.Fire.forget()


## 飞到台桌上空的东西要抬高多少，才不会从石英里穿过去。
func lift(at: Vector3) -> float:
	return CLEAR * Actor.over(_party, at) if _party != null and not _party.shape.is_empty() else 0.0


func _drops(pale: String, dark: String, gravity: float, stretch: float, count: int) -> Toss:
	var ball := SphereMesh.new()
	ball.radius = 0.8
	ball.height = 1.6
	ball.radial_segments = 8
	ball.rings = 4
	var out := Toss.new(ball, count, {"pale": Color(pale), "dark": Color(dark), "gravity": gravity, "stretch": stretch, "roughness": 0.25, "glow": 0.18})
	add_child(out)
	return out


# --- 小东西的样子 -------------------------------------------------------

static func _make(look: StringName) -> Node3D:
	var root := Node3D.new()
	var piece := Look.piece(PIECES[look])
	piece.scale = Vector3.ONE * SHRUNK.get(look, 1.0)
	root.add_child(piece)
	return root


func _take(look: StringName) -> Node3D:
	var idle: Array = _idle[look]
	var node: Node3D = idle.pop_back() if not idle.is_empty() else null
	if node == null:
		node = _make(look)
		add_child(node)
	node.basis = Basis.IDENTITY
	_tell(node, "heat", 0.0)
	_tell(node, "back", 0.0)
	node.show()
	return node


## 给一件东西身上的着色器写一个数。
func _tell(node: Node3D, word: String, value: Variant) -> void:
	if not _parts.has(node):
		_parts[node] = node.find_children("*", "MeshInstance3D", true, false).filter(func(part: MeshInstance3D) -> bool: return part.material_override is ShaderMaterial)
	for part: MeshInstance3D in _parts[node]:
		part.set_instance_shader_parameter(word, value)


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
			fx.drop(foe)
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
	var shine := 0.0
	# 上一步的缩放先去掉，不然会一步步越乘越小。
	node.basis = node.basis.orthonormalized()
	match look:
		&"mango_slice":
			high = 0.62
			node.basis = Basis(Vector3.UP, _clock * -24.0)
			if foe.hovering():
				# 停在最远处认人：转得更快，轻轻一胀。
				node.basis = Basis(Vector3.UP, _clock * -44.0)
				size = 1.25
				shine = 0.35 + 0.35 * sin(foe.state_ticks * 0.9)
			fx.trail(foe, at + Vector3.UP * (high + lift(at)), _off_belt(foe, ARC), 0.34 if foe.returning else 0.22, 0.22)
		&"small_roe":
			high = 0.55 + 0.05 * sin(_clock * 9.0 + foe.get_index())
			size = smoothstep(0.0, 6.0, foe.state_ticks)
			fx.trail(foe, at + Vector3.UP * (high + lift(at)), _off_belt(foe, ROE_ARC), 0.26, clampf(1.5 / maxf(fast, 0.1), 0.13, 0.30))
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
				fx.trail(foe, at + Vector3.UP * (high + lift(at)), ROE_ARC * (0.45 + 0.55 * pull), 0.70, 0.12 + 0.16 * pull)
				for i in roundi(2.0 * pull):
					_trail(roe, at + Vector3.UP * high, foe.flight, 0.08)
			_peer(foe, node, at + Vector3.UP * high)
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
			var hot: float = foe.heat() if look == &"bowl_pit" else clampf(foe.returns / 4.0, 0.0, 1.0)
			var tint := BACK_ARC if back else Color(0.90, 0.40, 0.10).lerp(Color(2.0, 0.62, 0.08), hot)
			fx.trail(foe, at + Vector3.UP * high, tint, 0.62 if look == &"bowl_pit" else 0.90, (0.27 if look == &"bowl_pit" else 0.34) + 0.14 * maxf(hot, 1.0 if back else 0.0))
			if look == &"bowl_pit":
				_heat(foe, node, at + Vector3.UP * high, back)
				if foe.rest_left > 0:
					# 压在场边：沿着弹走的方向压扁，朝两边鼓。
					var way := foe.flight.normalized().abs()
					node.basis = node.basis.scaled(Vector3(1.18 - 0.5 * way.x, 1.14, 1.18 - 0.5 * way.z))
	if foe.flash > 0:
		size *= 1.0 + 0.05 * foe.flash
	_tell(node, "flash", maxf(clampf(foe.flash / 6.0, 0.0, 1.0), shine))
	high += lift(at)
	node.basis = node.basis.scaled(Vector3.ONE * maxf(size, 0.02)) if size != 1.0 else node.basis
	node.global_position = Vector3(at.x, high, at.z)


## 果核弹得越多越烫：皮从深褐烧到橙红，尾巴越拖越长。打回去以后变成亮绿的炮弹。
func _heat(foe: Morsel, node: Node3D, at: Vector3, back: bool) -> void:
	var hot: float = 0.0 if back else foe.heat()
	_tell(node, "heat", hot)
	_tell(node, "back", 1.0 if back else 0.0)
	for i in 2 if back else roundi(2.0 * hot):
		_trail(juice if back else roe, at, foe.flight, 0.06)


## 从传送带边上飞出来的头几步映着灯带，慢慢变回自己的颜色。
func _off_belt(foe: Morsel, tint: Color) -> Color:
	if foe.boss == null or not foe.boss.riding:
		return tint
	return STRIP.lerp(tint, smoothstep(2.0, 14.0, foe.state_ticks))


## 传送带上扇形洒出来的鱼籽是普通弹幕，身子由 effects_view 画，这里只给它们拖光弧。
func _trail_spray() -> void:
	var now := {}
	for shot in battle.shots:
		if shot.def.id != &"roe_spray" or not effects._shots.has(shot.id):
			continue
		now[shot.id] = true
		fx.trail(shot.id, effects._shots[shot.id][0].global_position, STRIP.lerp(ROE_ARC, smoothstep(6.0, 22.0, shot.def.life_ticks - shot.life)), 0.26, 0.20)
	for id: int in _sprayed:
		if not now.has(id):
			fx.drop(id)
	_sprayed = now


## 大鱼籽的芯一路盯着它追的人，飞得越快越亮。
func _peer(foe: Morsel, node: Node3D, at: Vector3) -> void:
	var way := Vector3.ZERO
	var urge: float = 0.25 * foe.grown()
	if not foe.on_head() and is_instance_valid(foe.prey):
		way = at.direction_to(foe.prey.global_position + Vector3.UP * 0.6)
		urge = clampf(foe.flight.length() / 20.0, 0.25, 1.0)
	_tell(node, "peer", way * 0.42)
	_tell(node, "urge", urge)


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


# --- 传送带和排队的 -----------------------------------------------------

## 台桌跟着规则走过的米数转。候补的罩着餐罩嵌在带子上跟着走，第一个就是下一碟；有寿司坐着的地方碟子先收掉。
func _show_belt() -> void:
	if _party == null:
		return
	var riders: Array[Vector3] = []
	for one: Node3D in _party.stage:
		if one.alive() and one.perched():
			riders.append(one.global_position)
	var busy: Array[float] = []
	for at in riders:
		busy.append(_party.belt_near(at))
	var line: Array = _party.waiting
	for id: StringName in _queue:
		if _thrown.has(id):
			continue
		var row: Array = _queue[id]
		var nth := line.find_custom(func(def: Resource) -> bool: return def.id == id)
		row[0].visible = nth >= 0
		if nth < 0:
			continue
		var s: float = _party.rolled + seats.get(id, 4.0 + 3.4 * nth)
		var at: Vector3 = _party.belt_at(s)
		busy.append(fposmod(s, _party.belt_long))
		# 骑在带上的转到跟前，它先缩起来让位。
		var room := 1.0
		for other in riders:
			room = minf(room, smoothstep(1.4, 2.6, at.distance_to(other)))
		var way: Vector3 = (_party.belt_at(s + 0.2) - at).normalized()
		var side := way.cross(Vector3.UP)
		side *= signf(side.dot(_party.centre() - at))
		row[0].global_transform = Transform3D(Basis(Vector3.UP.cross(side), Vector3.UP, side).scaled(Vector3.ONE * DISHED * maxf(room, 0.001)), at + Vector3.UP * (Actor.TABLE + 0.01))
		Actor.stands[id] = at
		row[1].idle(_clock + nth)
	if place != null:
		place.busy = busy
		place.roll(_party.rolled)


# --- 被打飞 -------------------------------------------------------------

## 打倒的那一下：顺着最后一击的方向翻着跟头飞出场地，头上冒金星。借排队用的那个身子演，战斗不停。
func _throw_out(foe: Node3D, at: Vector3) -> void:
	var by: Variant = foe.struck_by
	var way: Vector3 = at - by.global_position if is_instance_valid(by) else at - _party.centre()
	way.y = 0.0
	way = way.normalized() if way.length() > 0.1 else -foe.facing
	var high: float = Actor.TABLE * Actor.over(foe.counter, at)
	_thrown[foe.def.id] = {"at": at + Vector3.UP * (high + 0.75), "way": way, "face": -way, "age": 0, "bare": foe.bare}
	var row: Array = _queue[foe.def.id]
	row[0].get_node("Dome").hide()
	row[0].show()
	effects._burst(at + Vector3.UP * (high + 0.8), 1.8, Color(2.4, 2.0, 1.1), 0.18)
	sparks.ring(at + Vector3.UP * (high + 1.2), 0.4, 14, 4.2, 4.6, 0.9, 0.9)


func _show_thrown() -> void:
	for id: StringName in _thrown.keys():
		var row: Dictionary = _thrown[id]
		var stand: Node3D = _queue[id][0]
		row.age += 1
		var t: float = maxf(row.age - PAUSE, 0) * DT
		if row.age > PAUSE + FLIGHT:
			# 飞到看不见的地方，叮的一亮。
			effects._burst(stand.global_position, 0.9, Color("fff6d0"), 0.25)
			_land(id)
			continue
		var middle: Vector3 = row.at + row.way * THROWN.x * t + Vector3.UP * (THROWN.y * t - 0.5 * FALL * t * t)
		# 打中那几步先压扁顿住，再猛地抻长飞出去。
		var tall: float = 0.62 if row.age <= PAUSE else 1.0 + 0.28 * exp(-t * 7.0) * cos(t * 26.0)
		var spin := Basis(Vector3.UP.cross(row.way), t * 13.0) * Basis(row.way, 0.5 * sin(t * 5.0))
		var faces := Basis(Vector3.UP.cross(row.face), Vector3.UP, row.face)
		# 飞远了收小，像飞进了远处。
		var size: float = 1.0 - 0.85 * smoothstep(0.62, 1.0, float(row.age - PAUSE) / FLIGHT)
		var basis := (spin * faces).scaled(Vector3.ONE * size)
		stand.global_transform = Transform3D(basis, middle - basis * Vector3.UP * 0.75)
		_queue[id][1].tossed(_clock, row.bare, tall)
		if row.age > PAUSE and row.age % 3 == 0:
			var n := sparks._next
			sparks.throw(middle + Vector3(sparks.odd(n) - 0.5, sparks.odd(n + 1) - 0.2, sparks.odd(n + 2) - 0.5), row.way * 2.0 + Vector3.UP * 1.5, 0.6 + 0.5 * sparks.odd(n + 3), 0.55, sparks.odd(n + 4))


func _land(id: StringName) -> void:
	_thrown.erase(id)
	var row: Array = _queue[id]
	row[0].hide()
	row[0].get_node("Dome").show()
	row[1].settle()


func _seat_queue() -> void:
	for def: Resource in _party.waiting + _party.stage.map(func(one: Node3D) -> Resource: return one.def):
		if _queue.has(def.id):
			continue
		var stand := Node3D.new()
		var actor := Actor.new(def.look)
		stand.add_child(actor.build())
		var dome := Look.piece(&"ServingDome")
		dome.name = "Dome"
		stand.add_child(dome)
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
	# 从亮相那一步起灯就暗下去，圈还没放出来时只有聚光。
	var solo: Node3D
	for one in _party.stage if _party != null else []:
		if one.alive() and one.has_method("ringing") and one.acting(&"encore"):
			solo = one
	fx.encore(solo, _field(), place, DT)
	if mango == null:
		return
	_tile_node.set_instance_shader_parameter("flash", 0.5 * fx._beat)
	var radius: float = mango.ring_radius
	var middle: Vector3 = mango.global_position
	var wide := minf(TAU * radius / TILES * 0.94, 0.62)
	for i in TILES:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / TILES)
		if mango.in_gap(way):
			_tiles.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), middle - Vector3.UP * 3.0))
			continue
		# 一片接一片起伏，看得出在转、在跟着节拍走。
		# 经过台桌时从上面飞过去，不从石英里穿。
		var at := middle + way * radius
		var high := 0.42 + 0.10 * sin(_clock * 9.0 + i * 0.7) + lift(at)
		var turn := Basis(Vector3.UP.cross(way), Vector3.UP, way) * Basis(Vector3.RIGHT, 0.30)
		_tiles.set_instance_transform(i, Transform3D(turn.scaled_local(Vector3(wide, 1, 1)), at + Vector3.UP * high))


## 走得到的地方：[正中, 半长半宽, 圆角]。安可的光只铺在这里面。
func _field() -> Array:
	if _party == null or _party.shape.is_empty():
		return [Vector2.ZERO, Vector2(100, 100), 1.0]
	var x: Vector2 = _party.extent(Vector3.RIGHT)
	var z: Vector2 = _party.extent(Vector3.BACK)
	return [Vector2(x.x + x.y, z.x + z.y) * 0.5, Vector2(x.y - x.x, z.y - z.x) * 0.5, _party.def.corner]


# --- 每一步 -------------------------------------------------------------

func present(delta: float) -> void:
	_clock += delta
	if battle.encounter != null and battle.encounter != _party:
		_party = battle.encounter
		Actor.stands.clear()
		_seat_queue()
	for e: Dictionary in battle.events:
		_happen(e)
	if battle.encounter == null and _party != null:
		_party = null
		for id: StringName in _queue:
			if not _thrown.has(id):
				_queue[id][0].hide()
	_show_bits()
	_trail_spray()
	_show_belt()
	_show_thrown()
	_show_surge_warning()
	_show_surges()
	_show_pools()
	_show_ring()
	_wake()
	fx.present(delta)
	for one: Toss in [sauce, pulp, roe, juice, sparks]:
		one.present(delta)


func _word(foe: Node3D, text: String) -> void:
	effects.numbers.word(foe.global_position, text, NumbersView.Look.WORD)


func _happen(e: Dictionary) -> void:
	match e.kind:
		&"topping_off":
			_word(e.foe, "掉料")
			var kind: StringName = JUICE_OF[e.foe.def.look]
			effects._burst(e.at + Vector3.UP * 1.1, 1.5, Actor.COLORS[e.foe.def.look].lightened(0.2), 0.22)
			fx.shock(e.at, 2.2, Fx.JUICES[kind][0][1], 0.5)
			fx.crown(e.at, 1.25, 0.55, kind)
			_toss_of(kind).ring(e.at + Vector3.UP * 1.1, 0.4, 20, 2.6, 3.6, 0.07, 0.9)
		&"spent":
			if e.foe.has_method("dizzy"):
				_word(e.foe, "转晕")
		&"enraged":
			_word(e.foe, "狂暴")
			fx.shock(e.foe.global_position, 3.4, Color(1.0, 0.52, 0.06), 0.6, 1.2)
		&"sushi_down":
			_throw_out(e.foe, e.at)
		&"hit":
			# 真身挨打会飞出鱼籽，影分身的假身只碎海苔：这就是认真假的办法。
			if e.dealt and e.target is Battle.Foe and e.target.def.look == &"roe_sushi" and not e.target.bare:
				roe.ring(e.target.global_position + Vector3.UP * 1.0, 0.3, 14 if e.target.split() else 4, 2.2, 3.0, 0.075, 0.8)
		&"slam":
			_land_slam(e)
		&"slice_down":
			effects._burst(e.at + Vector3.UP * 0.6, 0.8, MANGO, 0.16)
			pulp.ring(e.at + Vector3.UP * 0.6, 0.1, 12, 2.0, 2.2, 0.055, 0.6)
		&"roe_pop":
			if e.big:
				_boom(e.at, e.radius, &"roe")
				fx.peel.ring(e.at + Vector3.UP * 0.7, 0.35, 7, 3.0, 3.4, 0.20, 0.8)
			else:
				roe.ring(e.at + Vector3.UP * 0.55, 0.08, 6, 1.4, 1.4, 0.04, 0.4)
		&"roe_burst":
			# 外皮破开，里面的汁溅一滩。
			_boom(e.at, e.radius, &"roe")
			fx.peel.ring(e.at + Vector3.UP * (1.8 if e.head else 0.7), 0.4, 12, 3.6, 4.2, 0.26, 0.9)
		&"juice_burst":
			_boom(e.at, e.radius, &"green", false)
		&"pit_burst":
			_boom(e.at, e.radius, &"sauce", false)
			fx.chips.ring(e.at + Vector3.UP * 0.5, 0.4, 26, 3.4, 4.2, 0.085, 1.1)
		&"pit_bounce":
			_chip(e.at, 8 + roundi(8.0 * e.heat), 0.9 + 0.8 * e.heat, Color(0.75, 0.36, 0.12).lerp(Color(1.0, 0.42, 0.05), e.heat))
		&"pit_break":
			_chip(e.at, 24, 1.6, Color(0.9, 0.5, 0.2))
			if e.has("target"):
				fx.crown(e.at, 1.6, 0.75, &"green")
				fx.shock(e.at, 2.8, GREEN, 0.5, 1.2)
				juice.ring(e.at + Vector3.UP * 0.6, 0.5, 26, 3.4, 3.4, 0.08, 0.8)
		&"pit_back":
			# 每个来回地面震得更开，打回去的一下换成亮绿。
			var nth: int = e.get("returns", 1)
			effects._burst(e.at + Vector3.UP * 0.6, 1.1 + 0.15 * nth, Color(1.6, 2.4, 0.7), 0.18)
			fx.shock(e.at, 1.6 + 0.55 * nth, Color(0.62, 1.0, 0.16), 0.45, 1.2)
			juice.ring(e.at + Vector3.UP * 0.6, 0.2, 10 + 3 * nth, 2.6, 2.4, 0.055, 0.6)
		&"parry":
			var nth: int = e.returns
			effects._burst(e.at + e.foe.facing * 0.9 + Vector3.UP * 0.8, 0.9 + 0.12 * nth, Color(2.2, 1.5, 0.7), 0.16)
			fx.shock(e.at + e.foe.facing * 0.5, 1.6 + 0.55 * nth, Color(1.0, 0.56, 0.18), 0.45, 1.1)
			_chip(e.at + e.foe.facing * 0.9, 6 + 3 * nth, 0.0, Color.WHITE)
		&"smoke":
			# 墨色海苔碎片代替烟：一圈往外旋开，一撮往上飘。
			fx.flakes.ring(e.at + Vector3.UP * 0.55, 0.45, 12, 2.0, 1.5, 0.19, 0.85)
			fx.flakes.ring(e.at + Vector3.UP * 1.0, 0.20, 8, 0.9, 2.6, 0.15, 0.95)
			fx.shock(e.at, 1.5, Color(0.42, 0.62, 0.40), 0.35, 0.7)
		&"crash":
			# 连人带板拍在台桌上，酱整片拍出去。
			var hit: Vector3 = e.at + e.foe.facing * 0.7
			var back := Vector2(-e.foe.facing.x, -e.foe.facing.z)
			effects._burst(hit + Vector3.UP * 0.6, 1.8, Color("ffe08a"), 0.24)
			fx.crown(e.at, 1.9, 1.10, &"sauce", back * 0.7, 0.55)
			fx.shock(e.at, 3.0, Color(1.0, 0.58, 0.16), 0.55, 1.2)
			fx.splat(e.at - e.foe.facing * 0.5, 1.5, &"sauce", 0.9)
			for i in 30:
				var out: Vector3 = (-e.foe.facing).rotated(Vector3.UP, (sauce.odd(i) - 0.5) * 2.6)
				sauce.throw(e.at + Vector3.UP * 0.5, out * (1.6 + 3.2 * sauce.odd(i + 3)) + Vector3.UP * (2.0 + 2.6 * sauce.odd(i + 7)), 0.05 + 0.06 * sauce.odd(i + 9), 1.0, sauce.odd(i + 11))
		&"slick":
			juice.ring(e.at + Vector3.UP * 0.1, 0.6, 20, 2.8, 2.2, 0.06, 0.7)
			fx.crown(e.at, 1.1, 0.35, &"green")
		&"surge":
			for surge: RefCounted in e.surges:
				for i in 14:
					var s := lerpf(surge.span.x, surge.span.y, (i + 0.5) / 14.0)
					sauce.throw(surge.way * surge.front + surge.side * s + Vector3.UP * 0.2, surge.way * 2.0 + Vector3.UP * (2.4 + 1.6 * sauce.odd(i)), 0.08, 0.8, sauce.odd(i + 1))
		&"encore_beat":
			fx.beat()
			fx.shock(e.foe.global_position, 2.4, Color(1.0, 0.66, 0.16), 0.5)
		&"restarted":
			rest()
		&"cast":
			if e.move == &"charge":
				fx.crown(e.at, 0.95, 0.50, &"sauce", Vector2(-e.foe.facing.x, -e.foe.facing.z) * 0.9)
				sauce.ring(e.at + Vector3.UP * 0.1, 0.5, 14, 2.2, 2.2, 0.06, 0.6)
			elif e.move == &"slices":
				pulp.ring(e.at + Vector3.UP * 1.1, 0.5, 10, 2.4, 1.6, 0.05, 0.5)


func _toss_of(kind: StringName) -> Toss:
	return {&"mango": pulp, &"sauce": sauce, &"roe": roe, &"green": juice}[kind]


## 从空中砸下来：震开一圈自己的汁，高低宽窄照伤人的范围。
func _land_slam(e: Dictionary) -> void:
	if not JUICE_OF.has(e.foe.def.look):
		return
	var kind: StringName = JUICE_OF[e.foe.def.look]
	var reach: float = e.strike.reach
	var tint: Color = Fx.JUICES[kind][0][1]
	fx.crown(e.at, reach, minf(0.42 * reach, 0.85), kind)
	fx.shock(e.at, reach * 1.5, tint, 0.45)
	_toss_of(kind).ring(e.at + Vector3.UP * 0.08, reach * 0.75, 18, 1.8, 2.8, 0.055, 0.75)


## 果核磕在什么上面：一圈木屑，地上一小圈震纹。
func _chip(at: Vector3, count: int, wide: float, tint: Color) -> void:
	fx.chips.ring(at + Vector3.UP * 0.45, 0.25, count, 2.4, 2.6, 0.07, 0.8)
	if wide > 0.0:
		fx.shock(at, wide, tint, 0.32)


## 炸开：汁冠冲到会打到人的范围为止，地上留一滩马上收掉（果昔本来就会留，不另画）。
func _boom(at: Vector3, radius: float, kind: StringName, puddle := true) -> void:
	var tints: Array = Fx.JUICES[kind][0]
	effects._burst(at + Vector3.UP * 0.5, radius * 0.6, tints[2] * 1.5, 0.12)
	fx.crown(at, radius, clampf(radius * 0.55, 0.6, 1.2), kind, Vector2.ZERO, 0.5)
	fx.shock(at, radius * 1.25, tints[1], 0.4)
	if puddle:
		fx.splat(at, radius * 0.85, kind, 0.7)
	_toss_of(kind).ring(at + Vector3.UP * 0.4, radius * 0.35, 26, radius * 1.5, 3.4, 0.09, 0.8)


## 鳗鱼冲锋时板子犁开一道酱浪；冲锋和站在浪上时两侧一路甩酱点，停下来横着甩一把。
func _wake() -> void:
	for one in _party.stage if _party != null else []:
		if not one.has_method("rushing"):
			continue
		if not one.alive() or not one.rushing():
			if fx._riding.has(one):
				fx.skim_end(one)
				if one.alive():
					_brake(one)
		var fast: float = one.last_motion.length() * 60.0
		if not one.alive() or not (one.rushing() or one.cresting() or one.acting(&"slam")) or fast < 3.0:
			continue
		var way: Vector3 = one.last_motion.normalized()
		if one.rushing():
			fx.skim(one, one.facing, fast)
		for side: float in [-1.0, 1.0]:
			for i in 1 + roundi(fast / 9.0):
				var out := way.cross(Vector3.UP) * side
				var n := sauce._next
				(juice if one.slick and one.rushing() else sauce).throw(one.global_position + out * 0.45 - way * 0.7 * sauce.odd(n) + Vector3.UP * 0.12, out * (1.0 + 1.4 * sauce.odd(n + 2)) - way * 0.8 + Vector3.UP * (1.2 + 1.6 * sauce.odd(n + 4)), 0.045 + 0.03 * sauce.odd(n + 6), 0.5, sauce.odd(n + 8))


## 刹车：板子一横，剩下的酱往一边甩出去。
func _brake(one: Node3D) -> void:
	var out: Vector3 = (one.facing.cross(Vector3.UP) * 0.8 + one.facing).normalized()
	fx.crown(one.global_position + out * 0.3, 1.25, 0.70, &"sauce", Vector2(out.x, out.z) * 0.95, 0.5)
	for i in 18:
		sauce.throw(one.global_position + out * 0.6 + Vector3.UP * 0.15, out.rotated(Vector3.UP, (sauce.odd(i) - 0.5) * 1.5) * (2.0 + 3.0 * sauce.odd(i + 3)) + Vector3.UP * (1.0 + 2.0 * sauce.odd(i + 5)), 0.045 + 0.05 * sauce.odd(i + 7), 0.7, sauce.odd(i + 9))


func rest() -> void:
	for id: StringName in _thrown.keys():
		_land(id)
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
	for node: MeshInstance3D in _circles:
		node.hide()
	_warned = 0.0
	_surge_warn.hide()
	_tile_node.hide()
	fx.rest()
	for one: Toss in [sauce, pulp, roe, juice, sparks]:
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
	for node: MeshInstance3D in _spare_surges[0] + [_spare_pools[0], _surge_warn]:
		node.show()
		node.global_position = at + Vector3.UP * 0.03
	fx.show_off(at)
	_circled = 0
	_circle(at, 1.0, 0.5)
	for i in TILES:
		_tiles.set_instance_transform(i, Transform3D(Basis.IDENTITY, at + Vector3.UP))
	_tile_node.show()
	for one: Toss in [sauce, pulp, roe, juice, sparks]:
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
