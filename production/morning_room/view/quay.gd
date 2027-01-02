extends "res://floors/scenery.gd"
## 早市的外观：浮在云水上的石埠。四周不砌墙，只有矮栏；栏外是雾、镜面一样的水和倒挂在天上的港城。
## 只读图纸，任何一层地图都能用。镜头一侧的栏杆更矮，不挡站在栏边的人。

const Blueprint = preload("res://floors/floor_blueprint.gd")
const BattleRoom = preload("res://rooms/battle_room.gd")
const Spot = preload("res://floors/floor_spot.gd")
const Terrain = preload("res://combat/terrain.gd")
const Crossing = preload("res://crossing/crossing.gd")
const Models = preload("../../whitebox_room/view/models.gd")
const Marks = preload("../../dungeon_floor/view/marks.gd")
const GATE = preload("../../whitebox_room/view/gate_mist.gdshader")
const ONE_WAY = preload("../../dungeon_floor/view/one_way.gdshader")
const EXIT = preload("../../dungeon_floor/view/exit.gdshader")
const Shape = preload("shape.gd")
const Goods = preload("goods.gd")
const Mirror = preload("mirror.gd")
const Pond = preload("../../whitebox_room/view/pond.gd")
const Weather = preload("weather.gd")
const STONE = preload("stone.gdshader")
const SOLID = preload("solid.gdshader")
const STEAM = preload("steam.gdshader")
## 岸壁往水里砌多深。
const DEPTH := 1.6
## 后面空出这么远才用高栏杆。
const CLEAR := 1.7
## 栏外停船的地方，后面至少空这么远。
const BERTH := 7.0
const EARLY_GOODS: Array[StringName] = [&"post_tall", &"post_low", &"rail_tall", &"rail_low", &"rail_knob", &"pile_tall", &"pile_low", &"beam_tall", &"beam_low",
	&"stall", &"stall_b", &"crates", &"jars", &"boat_buns", &"boat_fruit", &"boat_tea", &"lamp", &"stove", &"stove_used", &"chest", &"chest_used", &"shrine", &"shrine_used"]
const FACE := Color("8d948f")
const MIST_TINT := Color("f2f6f4")

var weather := Weather.new()
var waterways: Array[Rect2] = []

var _stone := ShaderMaterial.new()
var _solid := ShaderMaterial.new()
var _paint := StandardMaterial3D.new()
var _steam := ShaderMaterial.new()
var _floors: Array[Rect2] = []
## 战斗房的雾帘：[战斗房, 材质, 浓度, 节点, 是不是暗门]
var _curtains: Array[Array] = []
var _plugs: Array[Node3D] = []
## 互动点 → [没用过的样子, 用过的样子]
var _spots := {}
var _exit := Node3D.new()
var _exit_paint := ShaderMaterial.new()
## 停在栏外的船，随水轻轻起伏：[节点, 原位, 相位]
var _boats: Array[Array] = []
var _age := 0.0


func _init() -> void:
	_stone.shader = STONE
	_solid.shader = SOLID
	_steam.shader = STEAM
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_paint.roughness = 0.35


func jobs(from: World) -> Array[Array]:
	var out := super.jobs(from)
	if not Weather.noise_ready():
		out.append(Crossing.in_background("云纹", Weather.make_noise, func(image: Image) -> void: Weather.keep_noise(image)))
	out.append(["天光、雾和水", _surround])
	out.append(Crossing.in_background("石埠脚印", Weather.footprint.bind(world.plan, waterways), func(made: Array) -> void: weather.set_ground(made)))
	for key in EARLY_GOODS:
		out.append(["器物 %s" % key, func() -> void: Goods.mesh(key)])
	for i in world.sheet.walls.size():
		out.append(["外观 %d" % (i + 1), _raise.bind(i)])
	out.append(["暗门外观", _hide_secret])
	out.append(["单向门外观", _mark_one_way])
	# 互动点要等碰撞搭好才有，到时候再列。
	out.append(["互动点外观", func() -> void:
		for spot in world.spots:
			_place(spot)])
	out.append(["出口外观", _build_exit])
	return out


func _surround() -> void:
	add_child(weather)
	weather.setup()
	weather.add_wet(_stone)
	for paint: ShaderMaterial in [_solid, _steam]:
		paint.set_shader_parameter("cloud", Weather.cloud())
	_register_water()
	for room in world.plan.rooms:
		for rect in Plan.rects_of(room.bounds, room.cuts):
			_floors.append(Rect2(rect))
	for link in world.plan.links:
		for i in link.points.size() - 1:
			_floors.append(Rect2(Plan.lane_rect(link, i)))


## 两片水：石板上薄薄的积水，和低一截的云水、水道。换层时石埠离开场景，它们跟着注销。
func _register_water() -> void:
	var wet := Pond.Body.new(self)
	# 积水能走，规则和画面问的是同一份范围；云水和水道走不上去，只给画面用。
	wet.covers = Terrain.lay(self, Terrain.SHALLOWS, weather.puddle).covers
	wet.tint = Color("33454a")
	wet.deep = false
	var sea := Pond.Body.new(self)
	sea.covers = weather.afloat
	sea.level = -Weather.DROP
	sea.tint = Color("27505c")
	for body: Pond.Body in [wet, sea]:
		body.mirror = weather.mirror
		Pond.add(body)


# --- 地面、岸壁和栏杆 ---------------------------------------------------

func _raise(i: int) -> void:
	var plan := world.plan
	var root := Node3D.new()
	root.name = "Piece%d" % i
	add_child(root)
	var ground := Shape.new()
	var bank := Shape.new()
	var solid := Shape.new()
	var paint := Shape.new()
	## 器物名 → 摆放位置。
	var many := {}
	var box := AABB()
	if i < plan.rooms.size():
		var room := plan.rooms[i]
		var tint: Color = Marks.STONES[room.kind].lerp(Color.WHITE, 0.55)
		ground.slab(room.outline, 0.0, Color(tint, 1.0))
		_emblem(paint, World.solid(world.sheet.fittings[i].center), room.kind, 2.1)
		box = AABB(World.solid(Vector2(room.bounds.position)), World.solid(Vector2(room.bounds.size)))
		for prop in world.sheet.fittings[i].props:
			_prop(root, prop)
		_doors(root, solid, room)
		for wall: Walls.Wall in world.sheet.walls[i]:
			_rail(many, wall, false, _near_door(room, wall.from), _near_door(room, wall.to))
			_bank(bank, wall)
		_moor(root, i)
	else:
		var link := plan.links[i - plan.rooms.size()]
		var wood := wooden(link)
		box = AABB(World.solid(link.points[0]), Vector3.ZERO)
		for k in link.points.size() - 1:
			var lane := Rect2(Plan.lane_rect(link, k))
			# 拐角处两段会重叠，后一段让开前一段。
			if k > 0:
				lane = _beyond(lane, Rect2(Plan.lane_rect(link, k - 1)), link.points[k].direction_to(link.points[k + 1]))
			var along_x := absf(link.points[k].direction_to(link.points[k + 1]).x) > 0.5
			var laid := (0.5 if along_x else 0.25) if wood else (0.75 if along_x else 0.65)
			ground.slab(PackedVector2Array([lane.position, Vector2(lane.end.x, lane.position.y), lane.end, Vector2(lane.position.x, lane.end.y)]), 0.0, Color(0.95, 0.97, 1.0, laid))
			box = box.merge(AABB(World.solid(lane.position), World.solid(lane.size)))
		# 门前地上画着里面是哪类房间，不用进去就能挑路。
		for room: int in [link.a, link.b]:
			var door := link.door(room)
			if world.plan.room_at(door[0] + door[1]) == room:
				_emblem(paint, World.solid(door[0] - door[1] * 1.5), plan.rooms[room].kind, 0.62)
		for wall: Walls.Wall in world.sheet.walls[i]:
			_rail(many, wall, wood, _joins_room(link, wall.from), _joins_room(link, wall.to))
			if wood:
				_trestle(bank, wall)
			else:
				_arches(bank, wall)
	_put(root, ground, _stone, false, true)
	_put(root, bank, _solid, false, true)
	_put(root, solid, _solid, true, false)
	_put(root, paint, _paint, false, true)
	for key: StringName in many:
		_scatter(root, key, many[key])
	add_piece(root, AABB(box.position - Vector3(3, DEPTH, 3), box.size + Vector3(6, DEPTH + 3.0, 6)))


## 栈道和石桥交替出现。单向门那条通往石埠尽头，总是石头的。
func wooden(link: Plan.Link) -> bool:
	return link.way != Plan.Way.ONE_WAY and link.index % 2 == 1


## 地面和岸壁在镜面以下，不进镜子。
func _put(root: Node3D, sculpt: Shape, paint: Material, shadow: bool, below: bool) -> MeshInstance3D:
	if sculpt.empty():
		return null
	var node := Models.part(sculpt.mesh(), paint)
	# 名字会出现在预热日志里。
	node.name = "Stone" if paint == _stone else ("Solid" if paint == _solid else "Mark")
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if below:
		node.layers = Mirror.REAL
	root.add_child(node, true)
	return node


func _scatter(root: Node3D, key: StringName, places: Array) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = Goods.mesh(key)
	many.instance_count = places.size()
	for i in places.size():
		var at: Transform3D = places[i]
		many.set_instance_transform(i, at)
		many.set_instance_custom_data(i, Color(at.origin.x, 0.0, at.origin.z, 0.0))
	var node := MultiMeshInstance3D.new()
	node.name = String(key).to_pascal_case()
	node.multimesh = many
	node.material_override = _solid
	root.add_child(node)


func _good(root: Node3D, key: StringName, at: Transform3D) -> MeshInstance3D:
	var node := Models.part(Goods.mesh(key), _solid)
	node.name = String(key).to_pascal_case()
	node.transform = at
	root.add_child(node)
	return node


static func _beyond(lane: Rect2, last: Rect2, on: Vector2) -> Rect2:
	if on.x > 0.5:
		return Rect2(last.end.x, lane.position.y, lane.end.x - last.end.x, lane.size.y)
	if on.x < -0.5:
		return Rect2(lane.position, Vector2(last.position.x - lane.position.x, lane.size.y))
	if on.y > 0.5:
		return Rect2(lane.position.x, last.end.y, lane.size.x, lane.end.y - last.end.y)
	return Rect2(lane.position, Vector2(lane.size.x, last.position.y - lane.position.y))


func _near_door(room: Plan.Room, at: Vector2) -> bool:
	for i in room.links:
		if world.plan.links[i].door(room.index)[0].distance_to(at) < world.plan.door_width * 0.5 + 0.4:
			return true
	return false


## 走廊两端的栏杆接在房间的栏杆上，不另立柱。
func _joins_room(link: Plan.Link, at: Vector2) -> bool:
	for room: int in [link.a, link.b]:
		var door := link.door(room)
		if door[0].distance_to(at) < link.width * 0.5 + 0.5 and world.plan.room_at(door[0] + door[1]) == room:
			return true
	return false


static func _facing(from: Vector2, to: Vector2) -> Basis:
	var x := World.solid(from.direction_to(to))
	return Basis(x, Vector3.UP, x.cross(Vector3.UP))


## 沿一段墙摆栏杆：每隔两米一根望柱，中间一节栏板。bare 的一头不立柱，那里已有门柱或别的栏杆。
func _rail(many: Dictionary, wall: Walls.Wall, wood: bool, bare_from: bool, bare_to: bool) -> void:
	var n := wall.behind.size()
	var turn := _facing(wall.from, wall.to)
	var length := wall.from.distance_to(wall.to) / n
	for i in n + 1:
		var tall := (i > 0 and wall.behind[i - 1] >= CLEAR) or (i < n and wall.behind[i] >= CLEAR)
		if not ((i == 0 and bare_from) or (i == n and bare_to)):
			var post: StringName = (&"pile_tall" if tall else &"pile_low") if wood else (&"post_tall" if tall else &"post_low")
			var spot := World.solid(wall.from.lerp(wall.to, float(i) / n))
			# 转角处两段栏杆共用一根。
			if not many.get_or_add(post, []).any(func(at: Transform3D) -> bool: return at.origin.distance_to(spot) < 0.35):
				many[post].append(Transform3D(turn, spot))
		if i == n:
			break
		tall = wall.behind[i] >= CLEAR
		var middle := World.solid(wall.from.lerp(wall.to, (i + 0.5) / n))
		var bar: StringName = (&"beam_tall" if tall else &"beam_low") if wood else (&"rail_tall" if tall else &"rail_low")
		many.get_or_add(bar, []).append(Transform3D(turn.scaled_local(Vector3(length, 1, 1)), middle))
		if tall and not wood:
			for x: float in [-0.25, 0.25]:
				many.get_or_add(&"rail_knob", []).append(Transform3D(turn, middle + turn.x * x * length))


func _bank(bank: Shape, wall: Walls.Wall) -> void:
	var turn := _facing(wall.from, wall.to)
	bank.box(Transform3D(turn, World.solid((wall.from + wall.to) * 0.5) + Vector3.DOWN * DEPTH), Vector3(wall.from.distance_to(wall.to), DEPTH, Walls.THICK), Color(FACE, Shape.STONE))


## 石桥的侧面：一孔一孔的拱。
func _arches(bank: Shape, wall: Walls.Wall) -> void:
	var length := wall.from.distance_to(wall.to)
	var spans := maxi(1, roundi(length / 4.2))
	var steps := spans * 14
	var out := World.solid(wall.outward) * Walls.THICK * 0.5
	var color := Color(FACE, Shape.STONE)
	var under := func(t: float) -> float:
		var s := (fposmod(t * spans, 1.0) - 0.5) / 0.42
		return -DEPTH + (sqrt(1.0 - s * s) * (DEPTH - 0.30) if absf(s) < 1.0 else 0.0)
	for k in steps:
		var t := float(k) / steps
		var u := float(k + 1) / steps
		var a := World.solid(wall.from.lerp(wall.to, t))
		var b := World.solid(wall.from.lerp(wall.to, u))
		var low_a: Vector3 = a + Vector3.UP * under.call(t + 0.0001)
		var low_b: Vector3 = b + Vector3.UP * under.call(u - 0.0001)
		for side: float in [-1.0, 1.0]:
			var o := out * side
			if (b - a).cross(Vector3.UP).dot(o) > 0.0:
				bank.quad(low_a + o, a + o, b + o, low_b + o, color)
			else:
				bank.quad(low_b + o, b + o, a + o, low_a + o, color)
		var way := out.normalized() * 2.6
		if (b - a).cross(Vector3.UP).dot(out) > 0.0:
			bank.quad(low_b + out, low_b - way, low_a - way, low_a + out, color.darkened(0.35))
		else:
			bank.quad(low_a + out, low_a - way, low_b - way, low_b + out, color.darkened(0.35))


## 栈道的横梁，桩子由栏杆的木桩一直伸到水里。
func _trestle(bank: Shape, wall: Walls.Wall) -> void:
	var turn := _facing(wall.from, wall.to)
	bank.box(Transform3D(turn, World.solid((wall.from + wall.to) * 0.5) + Vector3.DOWN * 0.26), Vector3(wall.from.distance_to(wall.to), 0.24, 0.26), Shape.of("5d4a3a", Shape.WOOD))


# --- 栏外 ---------------------------------------------------------------

## 远离镜头的一侧停着摊船，栏杆上挑着灯。后面还有别的地面时不停，免得挡住那边的人。
func _moor(root: Node3D, i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world.plan.seed_used, i, "boats"])
	var kinds: Array[StringName] = [&"boat_buns", &"boat_fruit", &"boat_tea"]
	var next := rng.randi()
	var ahead := Vector2(PartyFrame.ahead().x, PartyFrame.ahead().z)
	var lit := 0
	for wall: Walls.Wall in world.sheet.walls[i]:
		var length := wall.from.distance_to(wall.to)
		if wall.outward.dot(ahead) < 0.3 or length < 3.0:
			continue
		var berths := int((length - 0.6) / 5.6)
		var along := wall.from.direction_to(wall.to)
		for k in berths:
			var at := wall.from + along * length * (k + 0.5) / berths + wall.outward * 1.32 + along * rng.randf_range(-0.35, 0.35)
			var piece := clampi(int((k + 0.5) / berths * wall.behind.size()), 0, wall.behind.size() - 1)
			if wall.behind[piece] < BERTH or not _afloat(at, along, Vector2(4.6, 1.7)):
				continue
			var front := World.solid(-wall.outward).rotated(Vector3.UP, rng.randf_range(-0.09, 0.09))
			var place := Transform3D(Basis(Vector3.UP.cross(front), Vector3.UP, front), World.solid(at) + Vector3.DOWN * Weather.DROP)
			var boat := Node3D.new()
			root.add_child(boat)
			boat.transform = place
			next += 1
			var kind := kinds[next % 3]
			_dress_boat(boat, kind, i, wall, k)
			_glow(boat, Vector3(0.0, 1.5, 1.0), 0.9)
			_boats.append([boat, place, rng.randf() * TAU])
		var pieces_long := wall.behind.size()
		for k in range(1, pieces_long, 4):
			if wall.behind[mini(k, pieces_long - 1)] < BERTH or lit >= 3:
				continue
			var at := wall.from.lerp(wall.to, float(k) / pieces_long) + wall.outward * 0.27
			var turn := Basis(Vector3.UP, atan2(wall.outward.y, -wall.outward.x))
			_good(root, &"lamp", Transform3D(turn, World.solid(at)))
			_glow(root, World.solid(at - wall.outward * 0.46) + Vector3.UP * 2.3, 1.25)
			lit += 1


func _dress_boat(boat: Node3D, kind: StringName, _room: int, _wall: Walls.Wall, _berth: int) -> void:
	_good(boat, kind, Transform3D.IDENTITY)
	if kind == &"boat_buns":
		_puff(boat, Vector3(-0.75, 1.75, 0.30), 1.5)
		_puff(boat, Vector3(0.80, 1.85, 0.30), 1.3)
	elif kind == &"boat_tea":
		_puff(boat, Vector3(1.30, 1.25, 0.10), 0.9)


func _afloat(at: Vector2, along: Vector2, size: Vector2) -> bool:
	var side := along.orthogonal()
	var box := Rect2(at, Vector2.ZERO)
	for x: float in [-0.5, 0.5]:
		for y: float in [-0.5, 0.5]:
			box = box.expand(at + along * x * size.x + side * y * size.y)
	return not _floors.any(func(rect: Rect2) -> bool: return rect.grow(0.35).intersects(box))


func _glow(root: Node3D, at: Vector3, energy: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = Color("ffad62")
	lamp.light_energy = energy
	lamp.omni_range = 4.6
	lamp.omni_attenuation = 1.4
	lamp.light_volumetric_fog_energy = 1.6
	root.add_child(lamp)


func _puff(root: Node3D, at: Vector3, size: float) -> void:
	var sheet := QuadMesh.new()
	sheet.size = Vector2(1.0, 1.35)
	var node := Models.part(sheet, _steam)
	node.name = "Steam"
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.transform = Transform3D(Basis.from_scale(Vector3.ONE * size), at + Vector3.UP * size * 0.55)
	root.add_child(node)


# --- 门和图案 -----------------------------------------------------------

func _emblem(paint: Shape, at: Vector3, kind: Plan.Kind, size: float) -> void:
	var sides: int = Marks.SIDES[kind]
	var color := Color(Marks.COLORS[kind], 0.62)
	at.y = 0.012
	# 朝着镜头摆正。
	var turn := atan2(-PartyFrame.ahead().z, -PartyFrame.ahead().x)
	if sides == 0:
		# 战斗房：两道交叉的刀痕。
		if size < 1.0:
			for s: float in [-1.0, 1.0]:
				var way := Vector3.RIGHT.rotated(Vector3.UP, -turn + s * 0.7) * size
				var side := way.cross(Vector3.UP).normalized() * 0.09
				paint.quad(at - way - side, at + way - side, at + way + side, at - way + side, color)
		return
	paint.ring(at, size * 0.88, size, sides, color, turn)
	if kind == Plan.Kind.BOSS:
		paint.ring(at, size * 0.52, size * 0.60, sides, color, turn + PI / 8.0)
	elif size < 1.0:
		paint.ring(at, 0.0, size * 0.38, sides, color, turn)


## 门口两根石柱，箍着这类房间的颜色，柱顶一盏同色的小灯。战斗时门口升起雾帘。
func _doors(root: Node3D, solid: Shape, room: Plan.Room) -> void:
	var arena: BattleRoom = world.battle_rooms.get(room.index)
	for i in room.links:
		var link := world.plan.links[i]
		var door := link.door(room.index)
		var at := World.door_at(door)
		var turn := Basis(Vector3.UP, atan2(door[1].x, door[1].y))
		if link.way != Plan.Way.SECRET:
			var tint: Color = Marks.COLORS[room.kind]
			for s: float in [-1.0, 1.0]:
				var post := Transform3D(turn, at + turn.x * s * (world.plan.door_width * 0.5 + 0.20))
				solid.dressed(post, Vector3(0.42, 0.92, 0.46), 0.065, Shape.of("a5aba5", Shape.STONE))
				solid.dressed(post, Vector3(0.50, 0.16, 0.54), 0.072, Shape.of("788780", Shape.STONE))
				solid.dressed(post.translated_local(Vector3.UP * 0.50), Vector3(0.46, 0.20, 0.50), 0.07, Color(tint, Shape.CLOTH))
				solid.dressed(post.translated_local(Vector3.UP * 0.92), Vector3(0.52, 0.08, 0.56), 0.065, Shape.of("b9bdb5", Shape.STONE))
				solid.lathe(post.translated_local(Vector3.UP), PackedVector2Array([Vector2(0.13, 0), Vector2(0.15, 0.08), Vector2(0.12, 0.16), Vector2(0.06, 0.20), Vector2(0, 0.24)]), Color(tint.lightened(0.25), Shape.GLOW), 20, true)
		if arena == null:
			continue
		var sheet := QuadMesh.new()
		sheet.size = Vector2(world.plan.door_width, 1.9)
		var mist := ShaderMaterial.new()
		mist.shader = GATE
		var curtain := Models.part(sheet, mist)
		curtain.name = "GateMist"
		curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		curtain.transform = Transform3D(turn, at + Vector3.UP * 0.95)
		root.add_child(curtain)
		# 没找到的暗门不能露出雾帘。
		_curtains.append([arena, mist, 0.0, curtain, link.way == Plan.Way.SECRET])


func _prop(root: Node3D, prop: Blueprint.Prop) -> void:
	var at := Transform3D(Basis(Vector3.UP, prop.turn), World.solid(prop.at))
	match prop.def.look:
		&"crates":
			_good(root, &"crates", at)
		&"jars":
			_good(root, &"jars", at)
		_:
			var second := posmod(int(prop.at.x) * 7 + int(prop.at.y) * 3, 2) == 1
			_good(root, &"stall_b" if second else &"stall", at)
			if not second:
				_puff(root, at * Vector3(-0.36, 1.12, -0.10), 0.95)


# --- 暗门和单向门 -------------------------------------------------------

## 没找到时是一截和两边一样的栏杆。线索：这一截错开一点、裂了缝，脚下落着碎石，缝里往外漏一丝热气。
func _hide_secret() -> void:
	var secret := world.plan.secret()
	if secret == null:
		return
	for room: int in [secret.a, secret.b]:
		var door := secret.door(room)
		var along := door[1].orthogonal()
		var middle := door[0] - door[1] * Walls.THICK * 0.5
		var tall := _beside(room, middle, world.plan.door_width * 0.5)
		var turn := _facing(middle, middle + along)
		var plug := Node3D.new()
		plug.name = "Plug%d" % room
		pieces[room].add_child(plug)
		var bank := Shape.new()
		bank.box(Transform3D(turn, World.solid(middle) + Vector3.DOWN * DEPTH), Vector3(world.plan.door_width, DEPTH, Walls.THICK), Color(FACE, Shape.STONE))
		_put(plug, bank, _solid, false, true)
		_plugs.append(plug)
		if room == secret.a:
			_good(plug, &"rail_tall" if tall else &"rail_low", Transform3D(turn.scaled_local(Vector3(world.plan.door_width, 1, 1)), World.solid(middle)))
			continue
		for s: float in [-1.0, 1.0]:
			var half := world.plan.door_width * 0.5
			var at := World.solid(middle + along * s * half * 0.5 + door[1] * (0.05 + 0.03 * s))
			_good(plug, &"rail_tall" if tall else &"rail_low", Transform3D(turn.scaled_local(Vector3(half - 0.04, 1, 1)), at + Vector3.DOWN * (0.03 if s > 0.0 else 0.0)))
		var solid := Shape.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([world.plan.seed_used, room, "crack"])
		var high := 0.64 if tall else 0.28
		var x := rng.randf_range(-0.3, 0.3)
		for k in 4:
			var lean := rng.randf_range(-0.6, 0.6)
			solid.box(Transform3D(turn, World.solid(middle + door[1] * 0.05)) * Transform3D(Basis(Vector3.BACK, lean), Vector3(x, high * k / 4.0, 0)), Vector3(0.05, high * 0.30, 0.24), Shape.of("3f4644", Shape.STONE))
			x -= sin(lean) * high / 4.0
		for k in 9:
			var size := rng.randf_range(0.07, 0.17)
			var at := middle + along * rng.randf_range(-1.1, 1.1) + door[1] * rng.randf_range(0.4, 1.25)
			solid.box(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), World.solid(at)), Vector3(size * 1.3, size * 0.7, size), Shape.of("9aa09a", Shape.STONE).darkened(rng.randf_range(0.0, 0.2)))
		_put(plug, solid, _solid, true, false)
		_puff(plug, World.solid(middle) + Vector3.UP * high * 0.7, 0.8)


## 门洞两边的栏杆是高是矮，取矮的一边。
func _beside(room: int, middle: Vector2, half: float) -> bool:
	for wall: Walls.Wall in world.sheet.walls[room]:
		for end: Array in [[wall.from, 0], [wall.to, wall.behind.size() - 1]]:
			if absf(end[0].distance_to(middle) - half) < 0.15 and wall.behind[end[1]] < CLEAR:
				return false
	return true


func _mark_one_way() -> void:
	var link := world.plan.one_way()
	if link == null:
		return
	var root := pieces[world.plan.rooms.size() + link.index]
	var on := link.points[0].direction_to(link.points[1])
	_arrows(root, link, link.points[0].distance_to(link.points[1]))
	# 界线上立两根石柱，中间一道薄薄的风帘。
	var line := World.solid(link.along(world.one_way_line())[0])
	var turn := Basis(Vector3.UP, atan2(on.x, on.y))
	var solid := Shape.new()
	for s: float in [-1.0, 1.0]:
		var post := Transform3D(turn, line + turn.x * s * (link.width * 0.5 - 0.16))
		solid.block(post, Vector3(0.32, 1.30, 0.32), 0.04, Shape.of("8fa5a5", Shape.STONE))
		solid.block(post.translated_local(Vector3.UP * 1.30), Vector3(0.24, 0.24, 0.24), 0.06, Shape.of("6fd6d8", Shape.GLOW))
	_put(root, solid, _solid, true, false)
	var wind := QuadMesh.new()
	wind.size = Vector2(link.width - 0.6, 1.5)
	var mist := ShaderMaterial.new()
	mist.shader = GATE
	mist.set_shader_parameter("tint", Color("8fd6d8"))
	mist.set_shader_parameter("amount", 0.55)
	var curtain := Models.part(wind, mist)
	curtain.name = "WindCurtain"
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	curtain.transform = Transform3D(turn, line + Vector3.UP * 0.75)
	root.add_child(curtain)


func _arrows(root: Node3D, link: Plan.Link, reach: float) -> void:
	var from := link.points[0]
	var on := from.direction_to(link.points[1])
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2.4, reach)
	sheet.orientation = PlaneMesh.FACE_Y
	var paint := ShaderMaterial.new()
	paint.shader = ONE_WAY
	paint.set_shader_parameter("reach", reach)
	var arrows := Models.part(sheet, paint, World.solid(from + on * reach * 0.5) + Vector3.UP * 0.016)
	arrows.name = "Arrows"
	arrows.layers = Mirror.REAL
	arrows.rotation.y = atan2(on.x, on.y)
	arrows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(arrows)


# --- 互动点和出口 -------------------------------------------------------

func _place(spot: Spot) -> void:
	if spot.kind == &"activity":
		return
	var name_of: Dictionary = {&"stove": &"stove", &"chest": &"chest"}
	var key: StringName = name_of.get(spot.kind, &"shrine")
	var looks: Array[Node3D] = []
	for used: bool in [false, true]:
		var look := Node3D.new()
		look.visible = not used
		pieces[spot.index].add_child(look)
		_good(look, StringName(String(key) + "_used") if used else key, Transform3D(Basis.IDENTITY, spot.at))
		if key == &"stove":
			_puff(look, spot.at + Vector3(-0.22, 1.0 if used else 1.35, 0.0), 1.0)
			_glow(look, spot.at + Vector3(-0.22, 0.45, 0.95), 0.8)
		looks.append(look)
	_spots[spot] = looks


func _build_exit() -> void:
	_exit.position = world.exit_at
	_exit.visible = false
	pieces[world.plan.boss].add_child(_exit)
	var disc := PlaneMesh.new()
	disc.size = Vector2.ONE * Session.EXIT_REACH * 2.0
	_exit_paint.shader = EXIT
	var mouth := Models.part(disc, _exit_paint, Vector3.UP * 0.03)
	mouth.name = "ExitMouth"
	mouth.layers = Mirror.REAL
	mouth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_exit.add_child(mouth)
	var tube := CylinderMesh.new()
	tube.top_radius = Session.EXIT_REACH * 1.05
	tube.bottom_radius = Session.EXIT_REACH
	tube.height = 2.6
	tube.cap_top = false
	tube.cap_bottom = false
	var steam := ShaderMaterial.new()
	steam.shader = GATE
	steam.set_shader_parameter("tint", Color("ffd890"))
	steam.set_shader_parameter("amount", 0.42)
	var column := Models.part(tube, steam, Vector3.UP * 1.3)
	column.name = "ExitSteam"
	column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_exit.add_child(column)


# --- 每步 ---------------------------------------------------------------

func present(session: Session, delta: float) -> void:
	_age += delta
	for item in _curtains:
		item[2] = move_toward(item[2], 1.0 if item[0].locked() and (world.secret_open or not item[4]) else 0.0, delta * 3.0)
		item[1].set_shader_parameter("amount", item[2])
		item[3].visible = item[2] > 0.01
	for plug in _plugs:
		# 找到以后沉进水里。
		plug.position.y = move_toward(plug.position.y, -3.0 if world.secret_open else 0.0, delta * 5.0)
		plug.visible = plug.position.y > -2.9
	for spot: Spot in _spots:
		_spots[spot][0].visible = not spot.used
		_spots[spot][1].visible = spot.used
	for item in _boats:
		var t: float = _age * 0.9 + item[2]
		item[0].transform = item[1] * Transform3D(Basis.from_euler(Vector3(sin(t * 0.8) * 0.018, 0, sin(t) * 0.014)), Vector3.UP * sin(t * 0.7) * 0.025)
	_exit.visible = session.exit_open
	_exit_paint.set_shader_parameter("gather", float(session.exit_ticks) / Session.EXIT_TICKS)


## 天、雾和水只有一小片，跟着镜头走。
func cull(camera: Camera3D, height: float) -> void:
	super.cull(camera, height)
	if weather.is_inside_tree():
		weather.follow(camera, camera.mix if "mix" in camera else 1.0)
