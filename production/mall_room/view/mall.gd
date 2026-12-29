extends "res://floors/scenery.gd"
## 百货美食广场的外观：一块块白瓷砖平台浮在无尽的中庭里，远处的墙是一排店面，近处只有玻璃栏板。
## 每处地面拼成几个网格，全场共用一种实体材质；挡在人前面的墙、柱子、楼板会虚化（see）。
## 有高低差时先设好 ground；不设就是整层平的，可以直接套在随机地图上。

const Blueprint = preload("res://floors/floor_blueprint.gd")
const BattleRoom = preload("res://rooms/battle_room.gd")
const Spot = preload("res://floors/floor_spot.gd")
const SeeThrough = preload("../see_through/see_through.gd")
const Ground = preload("../rules/ground.gd")
const Riser = preload("../rules/riser.gd")
const RiserView = preload("riser_view.gd")
const Forge = preload("forge.gd")
const Coat = preload("coat.gd")
const Shops = preload("shops.gd")
const Court = preload("food_court.gd")
const Dining = preload("dining.gd")
const Fragile = preload("../../room_props/fragile.gd")
const BreakView = preload("../../room_props/break_view.gd")
const Posters = preload("posters.gd")
const Light = preload("light.gd")
const Marks = preload("../../dungeon_floor/view/marks.gd")
const TILE = preload("tile.gdshader")
const TILE_FADED = preload("tile_faded.gdshader")
const GLASS = preload("glass.gdshader")
const SHUTTER = preload("shutter.gdshader")
const ATRIUM = preload("atrium.gdshader")
const ONE_WAY = preload("../../dungeon_floor/view/one_way.gdshader")
const EXIT = preload("../../dungeon_floor/view/exit.gdshader")
const GATE = preload("../../whitebox_room/view/gate_mist.gdshader")
## 场景自己的东西除了平常那层还在这一层上，反射探头只看这一层，不会把角色印进倒影里。
const PLACE_LAYER := 1 << 9
## 栏板的高度；墙后能砌到这么高以上才砌实墙，再高就开店。
const RAIL := 1.02
const PANELS := [1.5, 2.1, 2.7, 3.3]
const TALLEST := 4.15
## 店与店之间的方柱。
const PIER := 0.45
## 楼板边的厚度。
const DECK := 0.55
const DOOR_TALL := 2.7
## 朝镜头一侧的门只升起这么高的挡板。
const BARRIER := 0.95

var ground: Ground
var dining_room := -1
var _displays := {}
var _shop_lights: Array[ShopLight] = []
var _breaks := BreakView.new()


## 每家店的灯箱、虚化层和两盏投光共用同一条缓动曲线，邻店错峰。
class ShopLight:
	var paint: ShaderMaterial
	var lettering: ShaderMaterial
	var outside: OmniLight3D
	var inside: OmniLight3D
	var energy: Vector2
	var offset: float
	var half_cycle: float

	func _init(material: ShaderMaterial, front: OmniLight3D, back: OmniLight3D, index: int) -> void:
		paint = material
		outside = front
		inside = back
		energy = Vector2(front.light_energy, back.light_energy)
		offset = index * 0.7639
		half_cycle = 3.8 + fmod(index * 0.57, 1.6)

	func follow(clock: float) -> void:
		var phase := clock / half_cycle + offset
		var beat := floori(phase)
		var a := _peak(beat)
		var b := _peak(beat + 1)
		var pulse := lerpf(a, b, smoothstep(0, 1, phase - beat))
		var gain := 1.0 + 0.18 * pulse
		paint.set_shader_parameter("glow_power", gain)
		paint.next_pass.set_shader_parameter("glow_power", gain)
		if lettering != null:
			var glow := 1.55 + 1.44 * pulse
			lettering.set_shader_parameter("glow_power", glow)
			lettering.next_pass.set_shader_parameter("glow_power", glow)
		outside.light_energy = energy.x * (1.0 + 0.16 * pulse)
		inside.light_energy = energy.y * (1.0 + 0.16 * pulse)

	func _peak(beat: int) -> float:
		var scale := 0.70 + 0.30 * float(hash([beat, offset]) % 997) / 996.0
		return scale if beat % 2 == 0 else -scale
var see := SeeThrough.new()

var _solid := see.paint()
## 虚化时从远到近一层层画：连廊和扶梯里的玻璃、背对镜头的海报、墙和摆设、扶梯朝镜头那面墙、墙上的海报、
## 挑空走廊的梁柱、走廊的地砖、走廊的栏杆，最后是其余的玻璃。
var _pane := ShaderMaterial.new()
var _back := see.paint(-1)
var _near := see.paint(2)
var _hung := see.paint(3)
var _under := see.paint(4)
var _tile := ShaderMaterial.new()
var _fore := see.paint(6)
var _glass := ShaderMaterial.new()
var _plain := StandardMaterial3D.new()
var _risers: Array[RiserView] = []
## 战斗房的门：[战斗房, 是不是没找到的暗门, 落下了多少, 卷帘材质或空, 挡板节点或空]
var _shutters: Array[Array] = []
var _plugs: Array[Node3D] = []
var _spots := {}
var _exit: Node3D
var _exit_paint := ShaderMaterial.new()
var _backdrop := MeshInstance3D.new()
var _view := ShaderMaterial.new()
var _probes: Array[ReflectionProbe] = []


func _init() -> void:
	see.adopt(_breaks.rim)
	_tile.shader = TILE
	var veil := ShaderMaterial.new()
	veil.shader = TILE_FADED
	# 会变淡的地面只有人前面高处的楼板。
	veil.render_priority = SeeThrough.FIRST + 5
	_tile.next_pass = veil
	see.adopt(_tile)
	for sheet: Array in [[_pane, -2], [_glass, 7]]:
		sheet[0].shader = GLASS
		sheet[0].render_priority = SeeThrough.FIRST + sheet[1]
		see.adopt(sheet[0])
	_view.shader = ATRIUM


func _exit_tree() -> void:
	Shops.forget()
	Posters.forget()


func jobs(from: World) -> Array[Array]:
	var out := super.jobs(from)
	if dining_room >= 0:
		_breaks.setup(from,self,false)
	if ground == null:
		ground = Ground.new(world.plan)
	out.append(["灯光和中庭", _surround])
	for i in world.sheet.walls.size():
		out.append(["外观 %d" % (i + 1), _raise.bind(i)])
	if world.plan.secret() != null:
		out.append(["暗门外观", _hide_secret])
	if world.plan.one_way() != null:
		out.append(["单向门外观", _mark_one_way])
	out.append(["互动点外观", func() -> void:
		for spot in world.spots:
			_place(spot)])
	if world.boss_room() != null:
		out.append(["出口外观", _build_exit])
	return out


# --- 四周 ---------------------------------------------------------------

func _surround() -> void:
	add_child(Light.new())
	var sheet := QuadMesh.new()
	_backdrop.name = "Atrium"
	_backdrop.mesh = sheet
	_backdrop.material_override = _view
	_backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_backdrop)


# --- 一处地面 -----------------------------------------------------------

func _level(i: int) -> float:
	var rooms := world.plan.rooms.size()
	return ground.levels[i] if i < rooms else ground.levels[world.plan.links[i - rooms].a]


func _raise(i: int) -> void:
	var plan := world.plan
	var root := Node3D.new()
	root.name = "Piece%d" % i
	root.position.y = _level(i)
	add_child(root)
	var riser: Riser = null if i < plan.rooms.size() else ground.riser_on(plan.links[i - plan.rooms.size()])
	var solid := Forge.new()
	var glass := Forge.new()
	var tiles := Forge.new()
	var box: AABB
	if i < plan.rooms.size():
		var room := plan.rooms[i]
		_plate(tiles, room.outline, Color.WHITE.lerp(Marks.STONES[room.kind], 0.22))
		_emblem(solid, world.sheet.fittings[i].center, room.kind, 2.1)
		box = AABB(World.solid(Vector2(room.bounds.position)), World.solid(Vector2(room.bounds.size)))
		var seating := 0
		for prop in world.sheet.fittings[i].props:
			if i == dining_room and prop.def.look == &"promotion":
				var at := Transform3D(Basis(Vector3.UP,prop.turn),World.solid(prop.at))
				for part in prop.count:
					var display := Forge.new()
					var cuts: Array = []
					Dining.promotion(display,part,cuts)
					var model := _hang(root,display.mesh(),_solid,at.translated_local(Vector3((part-0.5)*0.94,0,0)))
					model.layers = 1
					_breaks.attach(model,world.parts[prop][part],1,"wood",cuts)
			elif i == dining_room and prop.def.look == &"tables":
				var at := Transform3D(Basis(Vector3.UP, prop.turn), World.solid(prop.at))
				if prop is Fragile:
					for part in prop.count:
						var table := Forge.new()
						var cuts: Array = []
						Dining.group(table, at, 1, plan.seed_used, part*2-1,cuts)
						var model := _hang(root,table.mesh(),_solid,Transform3D.IDENTITY)
						model.layers = 1
						model.sorting_offset = -PartyFrame.ahead().dot(model.mesh.get_aabb().get_center())
						var top := at * Vector3((part*2-1)*0.63,0.79,0) + Vector3.UP * root.position.y
						_breaks.attach(model,world.parts[prop][part],1,"furniture",cuts,top)
				else:
					Dining.group(solid, at, seating % 3, plan.seed_used)
				seating += 1
			elif i == dining_room and prop.def.look == &"island":
				Dining.buffet(solid, Transform3D(Basis(Vector3.UP, prop.turn), World.solid(prop.at)))
			elif i == dining_room and prop.def.look == &"planter":
				Dining.planter(solid, Transform3D(Basis(Vector3.UP, prop.turn), World.solid(prop.at)))
			else:
				_prop(solid, prop)
		_doors(root, room)
		_mirror(root, box)
	elif riser == null:
		box = _lanes(solid, tiles, plan.links[i - plan.rooms.size()])
		_mirror(root, box)
	else:
		# 有扶梯的走廊两头高低不同，全部按实际高度搭。
		root.position.y = 0.0
		box = _riser_lane(root, solid, glass, tiles, riser)
	if riser == null:
		for wall: Walls.Wall in world.sheet.walls[i]:
			_wall(root, solid, glass, wall)
	_put(root, "Tiles", tiles, _tile, false)
	_put(root, "Solid", solid, _solid, true)
	_put(root, "Glass", glass, _glass, false)
	# 店堂往外退两米多，楼板边在地面以下。
	add_piece(root, AABB(box.position + Vector3(-3.4, root.position.y - 2.0, -3.4), box.size + Vector3(6.8, TALLEST + 4.0, 6.8)))


func _put(root: Node3D, label: String, forge: Forge, paint: Material, shadow: bool) -> void:
	if forge.empty():
		return
	var mesh := forge.mesh()
	var node := _hang(root, mesh, paint, Transform3D.IDENTITY, shadow)
	node.name = label
	# 同一层里几份网格的先后按各自中心的远近定。它们的原点都不在自己身上，所以补上这段距离。
	node.sorting_offset = -PartyFrame.ahead().dot(mesh.get_aabb().get_center())


func _hang(root: Node3D, mesh: Mesh, paint: Material, at: Transform3D, shadow := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.transform = at
	node.layers = 1 | PLACE_LAYER
	# 正交镜头下默认按包围盒最远的一角排先后，大块的东西会排错，改按原点。
	node.sorting_use_aabb_center = false
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	return node


func _glow(root: Node3D, at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.omni_attenuation = 1.3
	# 灯本身的反光由灯牌的倒影负责，这里只照亮周围，不在瓷砖上留一个假的亮点。
	# 灯牌的倒影已经有了，点光源自己的高光在镜面地砖上只会变成刺眼的星点。
	lamp.light_specular = 0.0
	root.add_child(lamp)
	return lamp


## 地面：白砖，靠边一圈深色石材镶边。up 是相对这处地面的高度。
func _plate(tiles: Forge, shape: PackedVector2Array, tint: Color, up := 0.0, border := true) -> void:
	var paint := Coat.new(tint, 0.0)
	var order := Geometry2D.triangulate_polygon(shape)
	for k in range(0, order.size(), 3):
		tiles.face([_lift(shape[order[k]], up), _lift(shape[order[k + 1]], up), _lift(shape[order[k + 2]], up)], Vector3.UP, paint)
	if not border:
		return
	var dark := Coat.new(Color.WHITE, 1.0)
	for band: Vector2 in [Vector2(0.42, 0.74), Vector2(0.86, 0.92)]:
		var outer := _inset(shape, band.x)
		var inner := _inset(shape, band.y)
		if outer.size() != inner.size():
			continue
		for k in outer.size():
			var n := (k + 1) % outer.size()
			tiles.face([_lift(outer[k], up + 0.004), _lift(outer[n], up + 0.004), _lift(inner[n], up + 0.004), _lift(inner[k], up + 0.004)], Vector3.UP, dark)


## 多边形往里收 by 米，顶点一一对应。
static func _inset(shape: PackedVector2Array, by: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := shape.size()
	var turn := 1.0 if Geometry2D.is_polygon_clockwise(shape) else -1.0
	for i in n:
		var a := shape[(i + n - 1) % n].direction_to(shape[i])
		var b := shape[i].direction_to(shape[(i + 1) % n])
		var na := -a.orthogonal() * -turn
		var nb := -b.orthogonal() * -turn
		var middle := (na + nb).normalized()
		out.append(shape[i] + middle * by / maxf(middle.dot(na), 0.3))
	return out


static func _lift(at: Vector2, up: float) -> Vector3:
	return Vector3(at.x, up, at.y)


static func _corners(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])


func _lanes(solid: Forge, tiles: Forge, link: Plan.Link) -> AABB:
	var box := AABB(World.solid(link.points[0]), Vector3.ZERO)
	for k in link.points.size() - 1:
		var lane := Rect2(Plan.lane_rect(link, k))
		if k > 0:
			lane = _beyond(lane, Rect2(Plan.lane_rect(link, k - 1)), link.points[k].direction_to(link.points[k + 1]))
		_plate(tiles, _corners(lane), Color(0.93, 0.95, 0.98), 0.0, false)
		box = box.merge(AABB(World.solid(lane.position), World.solid(lane.size)))
	for room: int in [link.a, link.b]:
		var door := link.door(room)
		_emblem(solid, door[0] - door[1] * 1.7, world.plan.rooms[room].kind, 0.72)
	return box


static func _beyond(lane: Rect2, last: Rect2, on: Vector2) -> Rect2:
	if on.x > 0.5:
		return Rect2(last.end.x, lane.position.y, lane.end.x - last.end.x, lane.size.y)
	if on.x < -0.5:
		return Rect2(lane.position, Vector2(last.position.x - lane.position.x, lane.size.y))
	if on.y > 0.5:
		return Rect2(lane.position.x, last.end.y, lane.size.x, lane.end.y - last.end.y)
	return Rect2(lane.position, Vector2(lane.size.x, last.position.y - lane.position.y))


## 地上的圆牌：里面是哪类房间，不用进去就能挑路。颜色和小地图一致。
func _emblem(solid: Forge, at: Vector2, kind: Plan.Kind, size: float) -> void:
	if size > 1.0 and Marks.SIDES[kind] == 0:
		return
	var sides: int = maxi(Marks.SIDES[kind], 4)
	var ink := Coat.new(Marks.COLORS[kind], 0.22, 0.0, 0.0, 0.3)
	var middle := _lift(at, 0.006)
	var turn := Basis(PartyFrame.right(), Vector3.UP, -PartyFrame.ahead())
	var ring := func(inner: float, outer: float, coat: Coat, up: float) -> void:
		for k in sides:
			var a := turn * Vector3(sin(TAU * k / sides), 0, cos(TAU * k / sides))
			var b := turn * Vector3(sin(TAU * (k + 1) / sides), 0, cos(TAU * (k + 1) / sides))
			var lift := Vector3.UP * up
			if inner <= 0.0:
				solid.face([middle + lift, middle + a * outer + lift, middle + b * outer + lift], Vector3.UP, coat)
			else:
				solid.face([middle + a * inner + lift, middle + a * outer + lift, middle + b * outer + lift, middle + b * inner + lift], Vector3.UP, coat)
	if size > 1.0:
		ring.call(size * 0.90, size, ink, 0.0)
		return
	ring.call(0.0, size, ink, 0.0)
	ring.call(size * 0.84, size * 0.90, Coat.trim, 0.003)
	solid.words(Marks.WORDS[kind], size * 1.05, Transform3D(Basis(PartyFrame.right(), PartyFrame.ahead(), Vector3.UP), middle + Vector3.UP * 0.004), Coat.trim, Coat.trim, 0.004)


# --- 墙、店面和栏板 -----------------------------------------------------

## 墙后多远有人能站，决定这里是玻璃栏板、矮广告墙还是整间店面。
static func _step_of(behind: float) -> float:
	var most := wall_height(behind, TALLEST) + 0.001
	if behind >= Walls.FAR - 0.01:
		return TALLEST
	var out := RAIL
	for tall: float in PANELS:
		if tall <= most:
			out = tall
	return out


func _wall(root: Node3D, solid: Forge, glass: Forge, wall: Walls.Wall) -> void:
	var lane := root.get_index() >= 0 and pieces.size() >= world.plan.rooms.size()
	var n := wall.behind.size()
	var first := 0
	for i in n:
		var tall := _step_of(wall.behind[i])
		if i + 1 < n and _step_of(wall.behind[i + 1]) == tall:
			continue
		var from := wall.piece(first)[0]
		var to := wall.piece(i)[1]
		first = i + 1
		_edge(solid, from, to, wall.outward)
		if tall <= RAIL or lane:
			_rail(solid, glass, from, to)
			if tall >= PANELS[2]:
				_totems(root, solid, from, to, wall.outward)
		elif tall < TALLEST:
			_panel(root, solid, from, to, wall.outward, tall)
		else:
			_parade(root, solid, from, to, wall.outward)


## 沿墙的坐标：x 顺着墙，z 朝走道。
static func _frame(at: Vector2, outward: Vector2, up := 0.0) -> Transform3D:
	var z := Vector3(-outward.x, 0, -outward.y)
	return Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), _lift(at, up))


## 楼板边：从中庭看过来是一条白边和一道灯。
func _edge(solid: Forge, from: Vector2, to: Vector2, outward: Vector2) -> void:
	var at := _frame((from + to) * 0.5, outward)
	var long := from.distance_to(to)
	for side in Forge.far_first(-at.basis.z):
		if side > 0.0:
			solid.box(at * Transform3D(Basis.IDENTITY, Vector3(0, -DECK + 0.10, -Walls.THICK * 0.5)), Vector3(long, 0.07, 0.06), Coat.strip(Color("ffce8c"), 1.7))
		else:
			solid.box(at.translated(Vector3.DOWN * DECK), Vector3(long, DECK + 0.03, Walls.THICK), Coat.trim, 0.02)


func _rail(solid: Forge, glass: Forge, from: Vector2, to: Vector2) -> void:
	var along := from.direction_to(to)
	var a := _lift(from, 0.0)
	var b := _lift(to, 0.0)
	var up := Vector3.UP
	solid.bar(a + up * 0.09, b + up * 0.09, Vector2(0.20, 0.12), Coat.stone, 0.015)
	glass.face([a + up * 0.14, b + up * 0.14, b + up * (RAIL - 0.04), a + up * (RAIL - 0.04)], _lift(along.orthogonal(), 0), Coat.white)
	solid.bar(a + up * (RAIL - 0.02), b + up * (RAIL - 0.02), Vector2(0.075, 0.045), Coat.steel, 0.015)


## 走廊远侧栏板外的灯箱柱，每隔一段一座。
func _totems(root: Node3D, solid: Forge, from: Vector2, to: Vector2, outward: Vector2) -> void:
	var long := from.distance_to(to)
	var count := maxi(1, floori(long / 5.0))
	for i in count:
		var at := from.lerp(to, (i + 0.5) / count) + outward * 0.42
		var brand := _brand(at)
		var stand := _frame(at, outward)
		solid.box(stand.translated(Vector3.DOWN * DECK), Vector3(Posters.TALL.x + 0.16, DECK + 0.24, 0.40), Coat.stone, 0.02)
		_hang(root, Posters.mesh(brand, true), _hung, stand * Transform3D(Basis.IDENTITY, Vector3(0, 0.24, 0)))
		_glow(root, stand * Vector3(0, 1.5, 0.9), Shops.light_of(brand), 0.9, 3.6)


## 同一处总是同一家店，相邻的不重样。
func _brand(at: Vector2) -> int:
	return posmod(roundi((at.x * 1.0 - at.y * 1.0) / 4.3) + world.plan.seed_used, Shops.BRANDS.size())


func _panel(root: Node3D, solid: Forge, from: Vector2, to: Vector2, outward: Vector2, tall: float) -> void:
	var long := from.distance_to(to)
	var at := _frame((from + to) * 0.5, outward)
	# 朝走道的一面背对镜头时，灯条和海报要先画，墙后画。
	var seen := Forge.far_first(at.basis.z)[1] > 0.0
	var line := func() -> void: solid.box(at * Transform3D(Basis.IDENTITY, Vector3(0, tall - 0.14, Walls.THICK * 0.35 + 0.015)), Vector3(long, 0.05, 0.03), Coat.warm)
	if not seen:
		line.call()
	solid.box(at, Vector3(long, tall, Walls.THICK * 0.7), Coat.white, 0.02)
	solid.belt(at, Vector3(long, 0.16, Walls.THICK * 0.7 + 0.05), Vector2(long, Walls.THICK * 0.7), Coat.stone)
	solid.box(at.translated(Vector3.UP * tall), Vector3(long + 0.04, 0.07, Walls.THICK), Coat.trim, 0.015)
	if seen:
		line.call()
	# 够高才挂海报：两米多挂横版，三米以上挂竖版。
	var upright := tall >= PANELS[2]
	var size := Posters.TALL if upright else Posters.LONG
	if tall < PANELS[1] or long < size.x + 0.3:
		return
	var count := maxi(1, floori(long / (size.x + (1.1 if upright else 0.7))))
	for i in count:
		var x := long * ((i + 0.5) / count - 0.5)
		var brand := posmod(_brand(from) + i, 5)
		_hang(root, Posters.mesh(brand, upright), _hung if seen else _back, at * Transform3D(Basis.IDENTITY, Vector3(x, 0.30 if upright else tall - size.y - 0.32, Walls.THICK * 0.35)))
		if i % 2 == 0:
			_glow(root, at * Vector3(x, 1.4, 1.1), Shops.light_of(brand), 0.8, 3.6)


## 一排店面，店和店之间是带灯的方柱，两头不够一间的地方砌高墙挂海报。
func _parade(root: Node3D, solid: Forge, from: Vector2, to: Vector2, outward: Vector2) -> void:
	var long := from.distance_to(to)
	var count := floori((long - PIER) / (Shops.WIDE + PIER))
	var featured := pieces.size() == dining_room and outward.y < -0.95
	if featured:
		count = mini(count, Court.NAMES.size())
	while count > 0 and not _vacant(from, to, outward):
		count = 0
	var along := from.direction_to(to)
	var used := count * (Shops.WIDE + PIER) + PIER if count > 0 else 0.0
	var spare := (long - used) * 0.5
	if count == 0:
		_panel(root, solid, from, to, outward, 3.3)
		return
	# 余下的一头给一整面海报墙，另一头不留零碎。
	if spare > 1.1:
		_panel(root, solid, to - along * spare * 2.0, to, outward, 3.3)
		spare = 0.0
	elif spare > 0.02:
		for end: Vector2 in [from + along * spare * 0.5, to - along * spare * 0.5]:
			solid.box(_frame(end, outward), Vector3(spare, TALLEST, Walls.THICK), Coat.white, 0.02)
	# 一排店的两头从外面包一层墙板，从中庭那边看不到店堂的里子。
	for s: float in [-1.0, 1.0]:
		var end := _frame(from + along * (spare + used * 0.5 + s * (used * 0.5 - 0.06)), outward)
		solid.box(end * Transform3D(Basis.IDENTITY, Vector3(0, -DECK, -Shops.DEEP * 0.5 - 0.1)), Vector3(0.12, TALLEST + DECK + 0.05, Shops.DEEP + 0.1), Coat.white, 0.02)
		if (end.basis.x * s).dot(-PartyFrame.ahead()) > 0.0:
			_hang(root, Posters.mesh(posmod(_brand(from) + 2, 5), true), _hung, end * Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * 0.06, 0.9, -Shops.DEEP * 0.5 - 0.1)))
		for y: float in [0.06, TALLEST - 0.12]:
			solid.box(end * Transform3D(Basis.IDENTITY, Vector3(0, y, -Shops.DEEP * 0.5 - 0.1)), Vector3(0.16, 0.05, Shops.DEEP + 0.1), Coat.warm)
	for i in count + 1:
		var at := _frame(from + along * (spare + PIER * 0.5 + i * (Shops.WIDE + PIER)), outward)
		solid.box(at, Vector3(PIER, TALLEST + 0.12, 0.62), Coat.white, 0.04)
		solid.box(at, Vector3(PIER + 0.05, 0.20, 0.68), Coat.stone, 0.01)
		solid.box(at * Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0.31)), Vector3(0.05, TALLEST - 0.8, 0.03), Coat.cool)
	for i in count:
		var middle := from + along * (spare + PIER + Shops.WIDE * 0.5 + i * (Shops.WIDE + PIER))
		var at := _frame(middle, outward)
		var paint := see.paint() if dining_room >= 0 else _solid
		var front: OmniLight3D
		var back: OmniLight3D
		var lettering: ShaderMaterial
		if featured:
			var booth := Court.new()
			booth.build(i, posmod(world.plan.seed_used+i, 3))
			_hang(root, booth.f.mesh(), paint, at).name = Court.NAMES[i]
			if not booth.letters.empty():
				lettering = see.paint()
				_hang(root, booth.letters.mesh(), lettering, at, false)
			if not booth.motion.empty():
				var anchor := at.translated_local(booth.pivot)
				var moving := _hang(root, booth.motion.mesh(), _solid, anchor, false)
				_displays[i] = [moving, anchor]
			if not booth.glass.empty():
				_hang(root, booth.glass.mesh(), _glass, at, false)
			var power: float = Court.POWER[i]
			var tint: Color = Court.LIGHT[i]
			front = _glow(root, at * Vector3(0,1.95,1.17), tint, power, 5.5)
			back = _glow(root, at * Vector3(-0.42,1.68,-0.92), tint.lerp(Color.WHITE,0.26), power*0.9, 3.25)
		else:
			var brand := _brand(middle)
			_hang(root, Shops.mesh(brand), paint, at)
			front = _glow(root, at * Vector3(0, 2.1, 1.5), Shops.light_of(brand), 1.7, 5.5)
			back = _glow(root, at * Vector3(0, 1.9, -1.3), Shops.light_of(brand).lerp(Color.WHITE, 0.4), 1.3, 3.0)
		if dining_room >= 0:
			var lights := ShopLight.new(paint, front, back, _shop_lights.size())
			lights.lettering = lettering
			_shop_lights.append(lights)


## 店堂要占的地方没有压到别的房间和走廊。
func _vacant(from: Vector2, to: Vector2, outward: Vector2) -> bool:
	var inset := from.direction_to(to) * 0.3
	var yard := Rect2(from + inset + outward * 0.3, Vector2.ZERO).expand(to - inset + outward * 0.3)
	return _clear(yard.expand(from + inset + outward * (Shops.DEEP + 0.3)).expand(to - inset + outward * (Shops.DEEP + 0.3)))


func _clear(yard: Rect2, but: Plan.Link = null) -> bool:
	for room in world.plan.rooms:
		if Rect2(room.bounds).intersects(yard):
			return false
	for link in world.plan.links:
		if link == but:
			continue
		for k in link.points.size() - 1:
			if Rect2(Plan.lane_rect(link, k)).intersects(yard):
				return false
	return true


# --- 门 -----------------------------------------------------------------

func _doors(root: Node3D, room: Plan.Room) -> void:
	var arena: BattleRoom = world.battle_rooms.get(room.index)
	for i in room.links:
		var link := world.plan.links[i]
		var door := link.door(room.index)
		var at := _frame(Vector2(World.door_at(door).x, World.door_at(door).z), -door[1])
		var wide := world.plan.door_width
		var secret := link.way == Plan.Way.SECRET
		# 门开在画面远侧才有门楣；开在近侧的门楣会挡住屋里。
		var far := door[1].dot(Vector2(PartyFrame.ahead().x, PartyFrame.ahead().z)) < 0.0
		if not secret:
			# 每扇门单独一份：门外的走廊在它后面，屋里的东西在它前面。
			var solid := Forge.new()
			for s in Forge.far_first(at.basis.x):
				var post := at * Transform3D(Basis.IDENTITY, Vector3(s * (wide * 0.5 + 0.20), 0, 0))
				for side in Forge.far_first(-s * at.basis.x):
					if side > 0.0:
						solid.box(post * Transform3D(Basis.IDENTITY, Vector3(-s * 0.215, 0.12, 0)), Vector3(0.03, (DOOR_TALL if far else RAIL) - 0.2, 0.06), Coat.strip(Marks.COLORS[room.kind].lerp(Color.WHITE, 0.15), 2.2))
					else:
						solid.box(post, Vector3(0.44, DOOR_TALL if far else RAIL + 0.10, 0.62), Coat.stone, 0.03)
			if far:
				_lintel(solid, at, wide, room.kind)
			_put(root, "Door%d" % i, solid, _solid, true)
		if arena == null:
			continue
		if far:
			var sheet := QuadMesh.new()
			sheet.size = Vector2(wide, DOOR_TALL)
			var slats := ShaderMaterial.new()
			slats.shader = SHUTTER
			slats.set_shader_parameter("tall", DOOR_TALL)
			see.adopt(slats)
			var curtain := _hang(root, sheet, slats, at.translated_local(Vector3(0, DOOR_TALL * 0.5, 0)))
			curtain.name = "Shutter"
			_shutters.append([arena, secret, 0.0, slats, curtain])
		else:
			var bar := Forge.new()
			bar.box(Transform3D.IDENTITY, Vector3(wide, BARRIER, 0.10), Coat.dark_steel, 0.02)
			for k in 7:
				bar.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.10 + k * 0.115, 0)), Vector3(wide - 0.1, 0.02, 0.125), Coat.black)
			bar.box(Transform3D(Basis.IDENTITY, Vector3(0, BARRIER - 0.06, 0)), Vector3(wide, 0.05, 0.13), Coat.lamp(Color("ff3a22"), 3.2))
			var gate := _hang(root, bar.mesh(), _solid, at)
			gate.name = "Barrier"
			_shutters.append([arena, secret, 0.0, null, gate])


func _lintel(solid: Forge, at: Transform3D, wide: float, kind: Plan.Kind) -> void:
	var over := at * Transform3D(Basis.IDENTITY, Vector3(0, DOOR_TALL, 0))
	var tint: Color = Marks.COLORS[kind]
	var name: String = "美食广场" if kind == Plan.Kind.FIGHT else Marks.NAMES[kind]
	var sides := Forge.far_first(at.basis.z)
	for side in sides:
		if side == sides[1]:
			solid.box(over, Vector3(wide + 0.84, 0.86, 0.66), Coat.stone, 0.04)
		var face := over * Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3(0, 0.43, side * 0.34))
		solid.words(name, 0.52, face, Coat.lamp(Color("fff1d8"), 1.35), Coat.steel, 0.07)
		solid.box(face * Transform3D(Basis.IDENTITY, Vector3(0, -0.39, 0)), Vector3(wide + 0.6, 0.045, 0.04), Coat.lamp(tint.lerp(Color.WHITE, 0.25), 2.4))


# --- 带扶梯的走廊 -------------------------------------------------------

func _riser_lane(root: Node3D, solid: Forge, glass: Forge, tiles: Forge, riser: Riser) -> AABB:
	var link := riser.link
	var half := link.width * 0.5
	var view := RiserView.new()
	root.add_child(view)
	view.setup(riser)
	view.lay_treads()
	var pane := Forge.new()
	var wall_near := Forge.new()
	view.build(solid, pane, wall_near)
	_put(root, "Balustrade", pane, _pane, false)
	_put(root, "NearWall", wall_near, _near, true)
	view.hang(root, _hung, func(under: Node3D, mesh: Mesh, paint: Material, at: Transform3D) -> void: _hang(under, mesh, paint, at))
	_risers.append(view)
	var total := link.length()
	var box := AABB(view.at(-riser.from, 0, minf(riser.a_height, riser.b_height)), Vector3.ZERO)
	box = box.merge(AABB(view.at(total - riser.from, 0, maxf(riser.a_height, riser.b_height)), Vector3.ZERO)).grow(half)
	var ends := [[-riser.from, 0.0, riser.a_height, link.a], [riser.length, total - riser.from, riser.b_height, link.b]]
	for end: Array in ends:
		var level: float = end[2]
		var lane := Rect2(riser.place(end[0], -half), Vector2.ZERO).expand(riser.place(end[1], half))
		_plate(tiles, _corners(lane), Color(0.93, 0.95, 0.98), level, false)
		var local := Forge.new()
		var clear := Forge.new()
		var holder := Node3D.new()
		holder.position.y = level
		root.add_child(holder)
		# 走廊的墙段按这一头截取。
		for wall: Walls.Wall in world.sheet.walls[world.plan.rooms.size() + link.index]:
			_part(holder, local, clear, wall, riser, end[0], end[1])
		var door := link.door(end[3])
		_emblem(local, door[0] - door[1] * 1.7, world.plan.rooms[end[3]].kind, 0.72)
		_put(holder, "Solid", local, _solid, true)
		_mirror(holder, AABB(World.solid(lane.position), World.solid(lane.size)))
		_put(holder, "Glass", clear, _pane, false)
	var under := Forge.new()
	var fore := Forge.new()
	_gallery(under, fore, glass, tiles, view)
	_put(root, "Gallery", under, _under, true)
	_put(root, "GalleryRail", fore, _fore, true)
	return box


## 只砌墙段落在 s0 到 s1 之间的一截。
func _part(root: Node3D, solid: Forge, glass: Forge, wall: Walls.Wall, riser: Riser, s0: float, s1: float) -> void:
	var a := riser.local(wall.from).x
	var b := riser.local(wall.to).x
	var low := clampf(s0, minf(a, b), maxf(a, b))
	var high := clampf(s1, minf(a, b), maxf(a, b))
	if high - low < 0.3:
		return
	var from := wall.from.lerp(wall.to, inverse_lerp(a, b, low))
	var to := wall.from.lerp(wall.to, inverse_lerp(a, b, high))
	var least := Walls.FAR
	for i in wall.behind.size():
		var middle := riser.local((wall.piece(i)[0] + wall.piece(i)[1]) * 0.5).x
		if middle > low and middle < high:
			least = minf(least, wall.behind[i])
	_edge(solid, from, to, wall.outward)
	_rail(solid, glass, from, to)
	if _step_of(least) >= PANELS[2]:
		_totems(root, solid, from, to, wall.outward)


func _gallery(under: Forge, fore: Forge, glass: Forge, tiles: Forge, view: RiserView) -> void:
	var spans := view.gallery()
	if not spans.all(func(rect: Rect2) -> bool: return _clear(rect, view.riser.link)):
		return
	var up := view.gallery_height()
	var toward := -Vector2(PartyFrame.ahead().x, PartyFrame.ahead().z)
	# 楼板的侧面和底边的灯：[起点, 终点, 朝外的方向]
	var rims: Array[Array] = []
	for rect in spans:
		_plate(tiles, _corners(rect), Color(0.95, 0.96, 0.98), up, false)
		var corners := _corners(rect)
		for k in 4:
			var a := corners[k]
			var b := corners[(k + 1) % 4]
			var out := a.direction_to(b).orthogonal()
			var inside := (a + b) * 0.5 + out * 0.1
			if spans.any(func(other: Rect2) -> bool: return other != rect and other.grow(0.02).has_point(inside)):
				continue
			rims.append([a, b, out])
	rims.sort_custom(func(one: Array, two: Array) -> bool: return toward.dot(one[0] + one[1]) < toward.dot(two[0] + two[1]))
	for rim in rims:
		_rail_at(fore, glass, rim[0], rim[1], up)
	# 远侧的梁、柱子、近侧的梁，最后由地砖盖住它们的顶面。
	for rim in rims:
		if toward.dot(rim[2]) < 0.0:
			_edge_at(under, rim[0], rim[1], rim[2], up)
	var foot := minf(view.riser.a_height, view.riser.b_height) - 9.0
	for at in view.columns():
		var base := Transform3D(Basis.IDENTITY, _lift(at, foot))
		under.tube(base, 0.36, 0.36, up - DECK - foot, Coat.white, 24)
		for y: float in [up - DECK - 0.55, up - 2.9]:
			# 只做外圈，不封顶：盖子藏在柱身里，虚化时会透出来。
			under.lathe(Transform3D(Basis.IDENTITY, _lift(at, y)), PackedVector2Array([Vector2(0.375, 0), Vector2(0.375, 0.07)]), Coat.strip(Color("6fc4ff"), 2.2), 24)
		under.tube(Transform3D(Basis.IDENTITY, _lift(at, up - DECK - 0.22)), 0.38, 0.62, 0.22, Coat.trim, 24)
	for rim in rims:
		if toward.dot(rim[2]) >= 0.0:
			_edge_at(under, rim[0], rim[1], rim[2], up)


func _edge_at(solid: Forge, from: Vector2, to: Vector2, outward: Vector2, up: float) -> void:
	var at := _frame((from + to) * 0.5 - outward * 0.1, outward, up)
	var long := from.distance_to(to)
	for side in Forge.far_first(-at.basis.z):
		if side > 0.0:
			solid.box(at * Transform3D(Basis.IDENTITY, Vector3(0, -DECK + 0.10, -0.12)), Vector3(long, 0.07, 0.05), Coat.strip(Color("ffce8c"), 1.7))
		else:
			solid.box(at.translated(Vector3.DOWN * DECK), Vector3(long, DECK - 0.004, 0.24), Coat.edge, 0.02)


func _rail_at(solid: Forge, glass: Forge, from: Vector2, to: Vector2, up: float) -> void:
	var one := Forge.new()
	var two := Forge.new()
	_rail(one, two, from, to)
	solid.join(one, Vector3.UP * up)
	glass.join(two, Vector3.UP * up)


# --- 摆设 ---------------------------------------------------------------

func _prop(solid: Forge, prop: Blueprint.Prop) -> void:
	var size := prop.def.size
	var at := Transform3D(Basis(Vector3.UP, prop.turn), World.solid(prop.at))
	var put := func(x: float, y: float, z: float, turn := 0.0) -> Transform3D: return at * Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))
	match prop.def.look:
		&"tables":
			# 两张四人桌拼在一起，凳子收在桌下，桌上留着没收的托盘。
			var ends := Forge.far_first(at.basis.z)
			for s in Forge.far_first(at.basis.x):
				var x := s * size.x * 0.25
				for z in ends:
					if z == ends[1]:
						solid.tube(put.call(x, 0.0, 0.0), 0.26, 0.22, 0.04, Coat.dark_steel, 20)
						solid.tube(put.call(x, 0.04, 0.0), 0.05, 0.05, size.y - 0.10, Coat.steel, 12)
						solid.box(put.call(x, size.y - 0.06, 0.0), Vector3(size.x * 0.5 - 0.06, 0.06, 0.78), Coat.wood, 0.025)
					var stool: Transform3D = put.call(x, 0.0, z * 0.50)
					var seat := Coat.new(Color("ff7a3d") if s * z > 0.0 else Color("1fb5a8"), 0.35)
					solid.tube(stool, 0.17, 0.15, 0.03, Coat.steel, 16)
					solid.tube(stool, 0.035, 0.035, 0.42, Coat.steel, 10)
					solid.tube(stool.translated_local(Vector3.UP * 0.40), 0.17, 0.19, 0.07, seat, 20, 0.02)
				var tray: Transform3D = put.call(x + 0.10 * s, size.y, -0.08 * s, 0.25 * s)
				solid.box(tray, Vector3(0.46, 0.025, 0.32), Coat.new(Color("d8452f"), 0.4), 0.01)
				Shops._sample(solid, 0 if s > 0.0 else 3, tray.translated_local(Vector3(-0.09, 0.025, 0.02)), 0.16)
				Shops._sample(solid, 1, tray.translated_local(Vector3(0.13, 0.025, -0.04)), 0.20)
		&"planter":
			solid.box(at, Vector3(size.x, 0.52, size.z), Coat.white, 0.05)
			solid.belt(at, Vector3(size.x + 0.03, 0.09, size.z + 0.03), Vector2(size.x, size.z), Coat.stone)
			solid.belt(put.call(0.0, 0.40, 0.0), Vector3(size.x + 0.02, 0.05, size.z + 0.02), Vector2(size.x, size.z), Coat.lamp(Color("ffe2b8"), 1.8))
			solid.box(put.call(0.0, 0.50, 0.0), Vector3(size.x - 0.22, 0.04, size.z - 0.22), Coat.soil)
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(prop.at)
			var leaves: Array[Array] = []
			for k in 34:
				var out := Vector3.FORWARD.rotated(Vector3.UP, k * 2.39996 + rng.randf() * 0.3)
				var spread := sqrt(k / 34.0) * size.x * 0.32
				leaves.append([at * (out * spread + Vector3.UP * 0.52), at.basis * out, rng.randf_range(0.30, 0.46), rng.randf_range(0.7, 1.15)])
			leaves.sort_custom(func(one: Array, two: Array) -> bool: return PartyFrame.ahead().dot(one[0]) > PartyFrame.ahead().dot(two[0]))
			for leaf in leaves:
				solid.leaf(leaf[0], leaf[1], leaf[2], 0.12, leaf[3], Coat.leaf, Coat.leaf_tip)
		_:
			# 自取台：石材台面，两头是调料，中间一排保温餐盒。
			var faces := Forge.far_first(at.basis.z)
			for z in faces:
				if z == faces[1]:
					solid.box(at, Vector3(size.x - 0.10, size.y - 0.07, size.z - 0.12), Coat.white, 0.04)
					solid.belt(at, Vector3(size.x - 0.06, 0.12, size.z - 0.08), Vector2(size.x - 0.10, size.z - 0.12), Coat.stone)
					solid.box(put.call(0.0, size.y - 0.07, 0.0), Vector3(size.x, 0.07, size.z), Coat.stone, 0.02)
				solid.box(put.call(0.0, 0.22, z * (size.z * 0.5 - 0.055)), Vector3(size.x - 0.5, 0.50, 0.03), Coat.lamp(Color("ff8a3c"), 1.0), 0.01)
				solid.box(put.call(0.0, size.y - 0.13, z * (size.z * 0.5 - 0.05)), Vector3(size.x - 0.14, 0.035, 0.03), Coat.warm)
			for s in Forge.far_first(at.basis.x):
				for k in ([0, 1] if s < 0.0 else [3, 2]):
					var pan: Transform3D = put.call(-0.90 + k * 0.60, size.y, 0.0)
					solid.box(pan, Vector3(0.52, 0.05, 0.62), Coat.steel, 0.015)
					solid.box(pan.translated_local(Vector3.UP * 0.035), Vector3(0.43, 0.03, 0.53), Coat.new([Color("d9932f"), Color("b5422a"), Color("7fae3f"), Color("ecd9a8")][k], 0.55), 0.01)
				for k in 3:
					solid.tube(put.call(s * (size.x * 0.5 - 0.20), size.y, (k - 1) * 0.22), 0.055, 0.045, 0.17, Coat.new([Color("d92b20"), Color("f2b51f"), Color("6a3a20")][k], 0.3), 12, 0.02)


# --- 倒影 ---------------------------------------------------------------

## 每间房一个反射探头，外加一片只有探头看得见的吊顶灯：瓷砖上会映出整齐的顶灯，画面里却没有挡镜头的天花板。
func _mirror(root: Node3D, box: AABB) -> void:
	var lamps := Forge.new()
	var size := box.size
	var middle := box.get_center()
	var tall := TALLEST + 0.8
	var dark := Coat.new(Color("3a4252"), 0.9)
	lamps.face([Vector3(box.position.x, tall + 0.1, box.position.z), Vector3(box.end.x, tall + 0.1, box.position.z), Vector3(box.end.x, tall + 0.1, box.end.z), Vector3(box.position.x, tall + 0.1, box.end.z)], Vector3.DOWN, dark)
	var across := maxi(1, floori(size.x / 3.4))
	var deep := maxi(1, floori(size.z / 2.6))
	for i in across:
		for k in deep:
			var at := Vector3(box.position.x + size.x * (i + 0.5) / across, tall, box.position.z + size.z * (k + 0.5) / deep)
			lamps.face([at + Vector3(-1.1, 0, -0.16), at + Vector3(1.1, 0, -0.16), at + Vector3(1.1, 0, 0.16), at + Vector3(-1.1, 0, 0.16)], Vector3.DOWN, Coat.lamp(Color("fff3e0"), 2.6))
	var node := _hang(root, lamps.mesh(), _solid, Transform3D.IDENTITY, false)
	node.name = "CeilingMirror"
	node.layers = SeeThrough.MIRROR_LAYER
	var probe := ReflectionProbe.new()
	probe.name = "Mirror"
	probe.position = Vector3(middle.x, 1.5, middle.z)
	probe.size = Vector3(size.x + 2.0, 12.0, size.z + 2.0)
	probe.box_projection = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	probe.cull_mask = PLACE_LAYER | SeeThrough.MIRROR_LAYER
	probe.reflection_mask = 1
	probe.blend_distance = 1.0
	root.add_child(probe)
	_probes.append(probe)


# --- 暗门、单向门 -------------------------------------------------------

## 暗门藏在装修围挡后面：和两边一样高，板缝里漏出一线灯光。
func _hide_secret() -> void:
	var secret := world.plan.secret()
	for room: int in [secret.a, secret.b]:
		var door := secret.door(room)
		var along := door[1].orthogonal()
		var middle := door[0] - door[1] * Walls.THICK * 0.5
		var wide := world.plan.door_width
		var tall := minf(_beside(room, middle - along * wide * 0.5, middle + along * wide * 0.5), 2.7)
		var solid := Forge.new()
		var at := _frame(middle, -door[1])
		if room == secret.a:
			solid.box(at, Vector3(wide, tall, 0.16), Coat.stone)
			var plain := Node3D.new()
			plain.name = "Plug%d" % room
			pieces[room].add_child(plain)
			_put(plain, "Panel", solid, _solid, true)
			_plugs.append(plain)
			continue
		var boards := 4
		var sides := Forge.far_first(at.basis.z)
		for side in sides:
			if side == sides[1]:
				solid.box(at, Vector3(wide, tall - 0.06, 0.04), Coat.lamp(Color("ffcf8a"), 2.6))
				for k in boards:
					var x := wide * ((k + 0.5) / boards - 0.5)
					var lean := 0.03 if k == 2 else 0.0
					solid.box(at * Transform3D(Basis(Vector3.BACK, lean), Vector3(x, 0, 0)), Vector3(wide / boards - 0.03, tall, 0.12), Coat.new(Color("dfe2e6").darkened(0.03 * (k % 2)), 0.6), 0.01)
			for k in 12:
				solid.box(at * Transform3D(Basis(Vector3.BACK, 0.6), Vector3(wide * ((k + 0.5) / 12.0 - 0.5), 0.22, side * 0.062)), Vector3(0.15, 0.13, 0.01), Coat.new(Color("f2b51f") if k % 2 == 0 else Color("1c1d22"), 0.5))
			if tall > 1.4:
				solid.words("装修中", 0.30, at * Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3(-0.5 * side, tall * 0.62, side * 0.075)), Coat.black, Coat.black, 0.01)
		var plug := Node3D.new()
		plug.name = "Plug%d" % room
		pieces[room].add_child(plug)
		_put(plug, "Hoarding", solid, _solid, true)
		_plugs.append(plug)


func _beside(room: int, a: Vector2, b: Vector2) -> float:
	var out := TALLEST
	for wall: Walls.Wall in world.sheet.walls[room]:
		for end: Array in [[wall.from, 0], [wall.to, wall.behind.size() - 1]]:
			if end[0].distance_to(a) < 0.1 or end[0].distance_to(b) < 0.1:
				out = minf(out, _step_of(wall.behind[end[1]]))
	return out


func _mark_one_way() -> void:
	var link := world.plan.one_way()
	var root := pieces[world.plan.rooms.size() + link.index]
	var from := link.points[0]
	var length := from.distance_to(link.points[1])
	var on := from.direction_to(link.points[1])
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2.4, length)
	sheet.orientation = PlaneMesh.FACE_Y
	var paint := ShaderMaterial.new()
	paint.shader = ONE_WAY
	paint.set_shader_parameter("reach", length)
	var arrows := _hang(root, sheet, paint, Transform3D(Basis(Vector3.UP, atan2(on.x, on.y)), World.solid(from + on * length * 0.5) + Vector3.UP * 0.016), false)
	arrows.name = "Arrows"
	# 闸机：三座机身夹着两道玻璃翼门。
	var solid := Forge.new()
	var glass := Forge.new()
	var line := _frame(link.along(world.one_way_line())[0], -on)
	var ends := Forge.far_first(line.basis.z)
	for x: float in [Forge.far_first(line.basis.x)[0], 0.0, Forge.far_first(line.basis.x)[1]]:
		var body := line * Transform3D(Basis.IDENTITY, Vector3(x * (link.width * 0.5 - 0.16), 0, 0))
		for z in ends:
			if z == ends[1]:
				solid.box(body, Vector3(0.24, 0.92, 1.1), Coat.steel, 0.04)
				solid.box(body.translated(Vector3.UP * 0.92), Vector3(0.26, 0.04, 1.14), Coat.black, 0.01)
			solid.box(body * Transform3D(Basis.IDENTITY, Vector3(0, 0.55, z * 0.55)), Vector3(0.12, 0.12, 0.03), Coat.lamp(Color("39e08a") if z < 0.0 else Color("ff3b2e"), 3.0))
	_put(root, "Turnstile", solid, _solid, true)
	var wind := QuadMesh.new()
	wind.size = Vector2(link.width - 0.6, 1.5)
	var mist := ShaderMaterial.new()
	mist.shader = GATE
	mist.set_shader_parameter("tint", Color("8fd6d8"))
	mist.set_shader_parameter("amount", 0.55)
	_hang(root, wind, mist, line.translated(Vector3.UP * 0.75), false).name = "WindCurtain"


# --- 互动点和出口 -------------------------------------------------------

func _place(spot: Spot) -> void:
	if spot.kind == &"activity":
		return
	var looks: Array[Node3D] = []
	for used: bool in [false, true]:
		var solid := Forge.new()
		var at := Transform3D(Basis.IDENTITY, spot.at)
		var put := func(x: float, y: float, z: float) -> Transform3D: return at.translated(Vector3(x, y, z))
		match spot.kind:
			&"stove":
				solid.box(at, Vector3(1.3, 0.84, 0.92), Coat.white, 0.04)
				solid.belt(at, Vector3(1.33, 0.10, 0.95), Vector2(1.3, 0.92), Coat.stone)
				solid.box(put.call(0.0, 0.26, 0.46), Vector3(1.0, 0.36, 0.03), Coat.lamp(Color("52d48a"), 0.5 if used else 1.6), 0.01)
				solid.box(put.call(0.0, 0.84, 0.0), Vector3(1.38, 0.06, 1.0), Coat.stone, 0.02)
				solid.tube(put.call(-0.24, 0.90, 0.0), 0.31, 0.34, 0.36, Coat.steel, 24)
				solid.tube(put.call(-0.24, 1.20, 0.0), 0.30, 0.30, 0.02, Coat.new(Color("e8a24a") if not used else Color("59524a"), 0.12), 24)
				if not used:
					solid.tube(put.call(-0.24, 1.22, 0.0), 0.35, 0.12, 0.10, Coat.steel, 24)
				for k in (1 if used else 3):
					solid.tube(put.call(0.38, 0.90 + 0.07 * k, 0.05), 0.11, 0.19, 0.10, Coat.white, 18)
			&"chest":
				solid.box(at, Vector3(1.2, 1.0, 0.7), Coat.new(Color("e0951c"), 0.25), 0.04)
				for x in 3:
					for y in 2:
						var open := used and x == 1 and y == 1
						solid.box(put.call((x - 1) * 0.37, 0.08 + y * 0.45, 0.345), Vector3(0.33, 0.40, 0.04), Coat.black if open else Coat.new(Color("fff0cc"), 0.3), 0.012)
						if not open:
							solid.box(put.call((x - 1) * 0.37 + 0.11, 0.26 + y * 0.45, 0.375), Vector3(0.035, 0.09, 0.02), Coat.lamp(Color("ffb52e"), 0.4 if used else 2.8))
				solid.box(put.call(0.0, 1.0, 0.0), Vector3(1.24, 0.06, 0.74), Coat.trim, 0.02)
			_:
				solid.box(at, Vector3(1.1, 0.62, 0.8), Coat.new(Color("6b46c9"), 0.22), 0.06)
				solid.box(put.call(0.0, 0.10, 0.40), Vector3(0.34, 0.26, 0.04), Coat.black, 0.01)
				solid.ball(put.call(0.34, 0.36, 0.42), Vector3(0.09, 0.09, 0.05), Coat.steel, 14)
				var legs := func(z: float) -> void:
					for x: float in [-1.0, 1.0]:
						solid.box(put.call(x * 0.46, 0.62, z * 0.32), Vector3(0.04, 0.54, 0.04), Coat.steel)
				var ends := Forge.far_first(Vector3.BACK)
				legs.call(ends[0])
				for k in (3 if used else 11):
					solid.ball(put.call(sin(k * 2.4) * 0.27, 0.72 + 0.14 * (k / 4), cos(k * 2.4) * 0.20), Vector3.ONE * 0.105, Coat.new([Color("ff5fa8"), Color("ffc52e"), Color("27d3c2"), Color("f4f1ff")][k % 4], 0.2), 12)
				legs.call(ends[1])
				solid.box(put.call(0.0, 1.14, 0.0), Vector3(1.0, 0.07, 0.72), Coat.lamp(Color("b48cff"), 0.4 if used else 2.4), 0.02)
		var look := Node3D.new()
		look.visible = not used
		pieces[spot.index].add_child(look)
		_put(look, "Spot", solid, _solid, true)
		looks.append(look)
	_spots[spot] = looks


func _build_exit() -> void:
	_exit = Node3D.new()
	_exit.position = world.exit_at
	_exit.visible = false
	pieces[world.plan.boss].add_child(_exit)
	var disc := PlaneMesh.new()
	disc.size = Vector2.ONE * Session.EXIT_REACH * 2.0
	_exit_paint.shader = EXIT
	_hang(_exit, disc, _exit_paint, Transform3D(Basis.IDENTITY, Vector3.UP * 0.03), false).name = "ExitMouth"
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
	_hang(_exit, tube, steam, Transform3D(Basis.IDENTITY, Vector3.UP * 1.3), false).name = "ExitSteam"


# --- 每步 ---------------------------------------------------------------

func present(session: Session, delta: float) -> void:
	_breaks.present(session.battle, delta)
	# 只用样板房已有的表现时钟，和自动扶梯一起暂停。
	var t := ground.clock
	for shop_light in _shop_lights:
		shop_light.follow(t)
	for shop: int in _displays:
		var node: MeshInstance3D = _displays[shop][0]
		var anchor: Transform3D = _displays[shop][1]
		match shop:
			Court.TEA:
				node.transform = anchor.rotated_local(Vector3.UP, t*0.87).translated_local(Vector3.UP*0.04*sin(2.2*t))
			Court.SODA:
				node.transform = anchor.translated_local(Vector3.UP*(0.038*sin(4.0*t)+0.014*sin(7.3*t)))
			Court.OVEN:
				node.transform = anchor.scaled_local(Vector3(1, 0.97+0.13*sin(11.0*t)+0.09*sin(18.4*t), 1))
	for view in _risers:
		view.move(ground.clock)
	for item in _shutters:
		var shut: bool = item[0].locked() and (world.secret_open or not item[1])
		item[2] = move_toward(item[2], 1.0 if shut else 0.0, delta * (2.6 if shut else 1.5))
		var node: Node3D = item[4]
		node.visible = item[2] > 0.001
		if item[3] != null:
			item[3].set_shader_parameter("drop", item[2] * DOOR_TALL)
		else:
			node.position.y = (item[2] - 1.0) * (BARRIER + 0.05)
	for plug in _plugs:
		plug.position.y = move_toward(plug.position.y, -4.4 if world.secret_open else 0.0, delta * 6.0)
		plug.visible = plug.position.y > -4.3
	for spot: Spot in _spots:
		_spots[spot][0].visible = not spot.used
		_spots[spot][1].visible = spot.used
	if _exit != null:
		_exit.visible = session.exit_open
		_exit_paint.set_shader_parameter("gather", float(session.exit_ticks) / Session.EXIT_TICKS)


## 中庭只是镜头后方的一张大幕，跟着镜头走，里面的景深由着色器按镜头位置算。
func cull(camera: Camera3D, height: float) -> void:
	super.cull(camera, height)
	var window := camera.get_viewport().get_visible_rect().size
	var span := Vector2(maxf(height * PartyFrame.ASPECT, height * window.x / maxf(window.y, 1.0)), 0.0)
	span.y = maxf(height, span.x * window.y / maxf(window.x, 1.0))
	span *= 1.06
	var view := camera.global_transform
	(_backdrop.mesh as QuadMesh).size = span
	_backdrop.global_transform = Transform3D(view.basis, view.origin - view.basis.z * 150.0)
	_view.set_shader_parameter("span", span)
	_view.set_shader_parameter("eye", Vector2(view.origin.dot(view.basis.x), view.origin.y - view.basis.z.y * 40.0))
	_view.set_shader_parameter("tilt", asin(clampf(view.basis.z.y, 0.0, 1.0)))
	_view.set_shader_parameter("ahead", view.origin.dot(PartyFrame.ahead()) + cos(asin(clampf(view.basis.z.y, 0.0, 1.0))) * 40.0)


## 全部搭好、都看得见的时候把倒影烤好。房间先全部露出来，探头每帧画一面，画完再交给 cull。
func mirror_jobs() -> Array[Array]:
	return [["倒影", func() -> void:
		for piece in pieces:
			piece.visible = true
		for probe in _probes:
			probe.visible = false
			probe.visible = true]]
