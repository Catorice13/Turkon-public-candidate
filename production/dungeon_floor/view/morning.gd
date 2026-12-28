extends "res://floors/scenery.gd"
## 早市（占位）的外观：每处地面拼成一个网格，墙高随墙后的距离变化，外面是白雾。

const Blueprint = preload("res://floors/floor_blueprint.gd")
const BattleRoom = preload("res://rooms/battle_room.gd")
const Spot = preload("res://floors/floor_spot.gd")
const Models = preload("../../whitebox_room/view/models.gd")
const Air = preload("../../whitebox_room/view/air.gd")
const STONE = preload("../../whitebox_room/view/wet_stone.gdshader")
const GATE = preload("../../whitebox_room/view/gate_mist.gdshader")
const MIST = preload("../../whitebox_room/view/mist.gdshader")
const ONE_WAY = preload("one_way.gdshader")
const EXIT = preload("exit.gdshader")
const Sculpt = preload("sculpt.gd")
const Marks = preload("marks.gd")
const TALLEST := 2.6
## 墙只有这几档高度，一段一段像裁好的纸边。
const STEPS := [0.42, 0.9, 1.5, 2.1, 2.6]
const WALL := Color("c9d2d2")
const CAP := Color("8ea3a5")
const POST := 0.85
const CRACK := Color("5d6b6e")
## 墙脚往下多砌一点，和外面的雾面接住。
const FOOT := 0.12

var _stone := ShaderMaterial.new()
var _solid := StandardMaterial3D.new()
var _paint := StandardMaterial3D.new()
## 战斗房的雾帘：[战斗房, 材质, 浓度, 节点]
var _curtains: Array[Array] = []
var _plugs: Array[Node3D] = []
## 互动点 → [没用过的样子, 用过的样子]
var _spots := {}
var _exit := Node3D.new()
var _exit_paint := ShaderMaterial.new()
var _air := Air.new()
var _outside := Node3D.new()


func _init() -> void:
	_stone.shader = STONE
	_solid.vertex_color_use_as_albedo = true
	_solid.vertex_color_is_srgb = true
	_solid.roughness = 0.75
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_paint.roughness = 0.6


func jobs(from: World) -> Array[Array]:
	var out := super.jobs(from)
	out.append(["天光和雾", _surround])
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


# --- 地面和墙 -----------------------------------------------------------

func _surround() -> void:
	add_child(_air)
	add_child(_outside)
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(150, 150)
	_outside.add_child(Models.part(sheet, Models.paint(Color("d3dcdc"), 0.95), Vector3.DOWN * 0.10))


func _raise(i: int) -> void:
	var plan := world.plan
	var root := Node3D.new()
	root.name = "Piece%d" % i
	add_child(root)
	var ground := Sculpt.new()
	var solid := Sculpt.new()
	var paint := Sculpt.new()
	var box := AABB()
	if i < plan.rooms.size():
		var room := plan.rooms[i]
		ground.slab(room.outline, 0.0, Marks.STONES[room.kind])
		_emblem(paint, World.solid(world.sheet.fittings[i].center), room.kind, 2.1)
		box = AABB(World.solid(Vector2(room.bounds.position)), World.solid(Vector2(room.bounds.size)))
		for prop in world.sheet.fittings[i].props:
			_prop(solid, prop)
		_doors(root, solid, room)
	else:
		var link := plan.links[i - plan.rooms.size()]
		box = AABB(World.solid(link.points[0]), Vector3.ZERO)
		for k in link.points.size() - 1:
			var lane := Rect2(Plan.lane_rect(link, k))
			# 拐角处两段会重叠，后一段让开前一段。
			if k > 0:
				lane = _beyond(lane, Rect2(Plan.lane_rect(link, k - 1)), link.points[k].direction_to(link.points[k + 1]))
			ground.slab(PackedVector2Array([lane.position, Vector2(lane.end.x, lane.position.y), lane.end, Vector2(lane.position.x, lane.end.y)]), 0.0, Marks.LANE_STONE)
			box = box.merge(AABB(World.solid(lane.position), World.solid(lane.size)))
		# 门前地上画着里面是哪类房间，不用进去就能挑路。
		for room: int in [link.a, link.b]:
			var door := link.door(room)
			_emblem(paint, World.solid(door[0] - door[1] * 1.5), plan.rooms[room].kind, 0.62)
	for wall: Walls.Wall in world.sheet.walls[i]:
		_wall(solid, wall)
	_put(root, ground, _stone, false)
	_put(root, solid, _solid, true)
	if not paint.empty():
		_put(root, paint, _paint, false)
	add_piece(root, AABB(box.position - Vector3(1, 0.2, 1), box.size + Vector3(2, TALLEST + 0.4, 2)))


func _put(root: Node3D, sculpt: Sculpt, paint: Material, shadow: bool) -> void:
	var node := Models.part(sculpt.mesh(), paint)
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)


static func _beyond(lane: Rect2, last: Rect2, on: Vector2) -> Rect2:
	if on.x > 0.5:
		return Rect2(last.end.x, lane.position.y, lane.end.x - last.end.x, lane.size.y)
	if on.x < -0.5:
		return Rect2(lane.position, Vector2(last.position.x - lane.position.x, lane.size.y))
	if on.y > 0.5:
		return Rect2(lane.position.x, last.end.y, lane.size.x, lane.end.y - last.end.y)
	return Rect2(lane.position, Vector2(lane.size.x, last.position.y - lane.position.y))


static func _step_of(behind: float) -> float:
	var most := wall_height(behind, TALLEST) + 0.001
	var out: float = STEPS[0]
	for tall: float in STEPS:
		if tall <= most:
			out = tall
	return out


## 高度相同的相邻几段并成一块。
func _wall(solid: Sculpt, wall: Walls.Wall) -> void:
	var n := wall.behind.size()
	var first := 0
	for i in n:
		var tall := _step_of(wall.behind[i])
		if i + 1 < n and _step_of(wall.behind[i + 1]) == tall:
			continue
		_slab(solid, wall.piece(first)[0], wall.piece(i)[1], tall, WALL, CAP)
		first = i + 1


func _slab(solid: Sculpt, from: Vector2, to: Vector2, tall: float, body: Color, cap: Color) -> void:
	var along := from.direction_to(to)
	var at := Transform3D(Basis(Vector3.UP, atan2(-along.y, along.x)), World.solid((from + to) * 0.5) + Vector3.DOWN * FOOT)
	var length := from.distance_to(to)
	solid.box(at, Vector3(length, tall + FOOT, Walls.THICK), body)
	solid.box(at.translated(Vector3.UP * (tall + FOOT)), Vector3(length + 0.06, 0.08, Walls.THICK + 0.10), cap)


func _emblem(paint: Sculpt, at: Vector3, kind: Plan.Kind, size: float) -> void:
	var sides: int = Marks.SIDES[kind]
	var color := Color(Marks.COLORS[kind], 0.75)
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
	paint.ring(at, size * 0.84, size, sides, color, turn)
	if kind == Plan.Kind.BOSS:
		paint.ring(at, size * 0.52, size * 0.60, sides, color, turn + PI / 8.0)
	elif size < 1.0:
		paint.ring(at, 0.0, size * 0.38, sides, color, turn)


func _doors(root: Node3D, solid: Sculpt, room: Plan.Room) -> void:
	var arena: BattleRoom = world.battle_rooms.get(room.index)
	for i in room.links:
		var link := world.plan.links[i]
		var door := link.door(room.index)
		var at := World.door_at(door)
		var turn := Basis(Vector3.UP, atan2(door[1].x, door[1].y))
		if link.way != Plan.Way.SECRET:
			for s: float in [-1.0, 1.0]:
				var post := Transform3D(turn, at + turn.x * s * (world.plan.door_width * 0.5 + 0.20) + Vector3.DOWN * FOOT)
				solid.box(post, Vector3(0.44, POST + FOOT, Walls.THICK + 0.24), Marks.COLORS[room.kind])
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


# --- 摆设 ---------------------------------------------------------------

func _prop(solid: Sculpt, prop: Blueprint.Prop) -> void:
	var size := prop.def.size
	var at := Transform3D(Basis(Vector3.UP, prop.turn), World.solid(prop.at))
	match prop.def.look:
		&"crates":
			solid.box(at, Vector3(size.x, size.y * 0.55, size.z), Color("a2825c"))
			solid.box(at * Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.12, size.y * 0.55, 0.08)), Vector3(size.x * 0.62, size.y * 0.45, size.z * 0.62), Color("b99768"))
		&"jars":
			for i in 3:
				var jar := at * Transform3D(Basis.IDENTITY, Vector3((i - 1) * size.x / 3.0, 0, 0))
				var tall := size.y * (0.78 + 0.11 * ((i + int(prop.at.x)) % 3))
				solid.tube(jar, size.z * 0.34, size.z * 0.42, tall, [Color("6d7f73"), Color("8a6a55"), Color("5f7484")][i])
				solid.tube(jar.translated(Vector3.UP * tall), size.z * 0.24, size.z * 0.20, 0.10, Color("d8cba9"))
		_:
			solid.box(at, size, Color("a98d6d"))
			solid.box(at.translated(Vector3.UP * size.y), Vector3(size.x + 0.16, 0.07, size.z + 0.16), Color("e6dccb"))
			var long_x := size.x > size.z
			for i in 3:
				var offset := (i - 1) * 0.95
				for level in 1 + i % 2:
					solid.tube(at * Transform3D(Basis.IDENTITY, Vector3(offset if long_x else 0.0, size.y + 0.07 + 0.2 * level, 0.0 if long_x else offset)),
						0.30, 0.30, 0.19, Color("d3b27c") if level == 0 else Color("c39f68"))


# --- 暗门和单向门 -------------------------------------------------------

## 没找到时是一截和两边一样高的墙。线索：墙头颜色略深、错开一点，墙上有裂缝，墙脚落着碎石，
## 裂缝里往外漏一丝热气。朝镜头一侧的矮墙会挡住墙脚，热气在哪一侧都看得见。
func _hide_secret() -> void:
	var secret := world.plan.secret()
	for room: int in [secret.a, secret.b]:
		var door := secret.door(room)
		var along := door[1].orthogonal()
		var middle := door[0] - door[1] * Walls.THICK * 0.5
		var half := along * world.plan.door_width * 0.5
		var tall := _beside(room, middle - half, middle + half)
		var solid := Sculpt.new()
		if room == secret.a:
			_slab(solid, middle - half, middle + half, tall, WALL, CAP)
			var plain := Node3D.new()
			plain.name = "Plug%d" % room
			pieces[room].add_child(plain)
			_put(plain, solid, _solid, true)
			_plugs.append(plain)
			continue
		_slab(solid, middle - half + door[1] * 0.03, middle + half + door[1] * 0.03, tall, WALL.darkened(0.05), CAP.darkened(0.16))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([world.plan.seed_used, room, "crack"])
		var turn := Basis(Vector3.UP, atan2(door[1].x, door[1].y))
		# 裂缝从墙头裂到墙脚，两面都有。
		var x := rng.randf_range(-0.5, 0.5)
		var pieces_down := maxi(2, roundi(tall / 0.3))
		for k in pieces_down:
			var lean := rng.randf_range(-0.55, 0.55)
			solid.box(Transform3D(turn, World.solid(middle)) * Transform3D(Basis(Vector3.BACK, lean), Vector3(x, tall * k / pieces_down, 0.03)),
				Vector3(0.05, tall / pieces_down * 1.12, Walls.THICK + 0.03), CRACK)
			x -= sin(lean) * tall / pieces_down
		solid.box(Transform3D(turn, World.solid(middle)) * Transform3D(Basis(Vector3.UP, 0.5), Vector3(x * 0.6, tall + 0.03, 0.03)), Vector3(0.06, 0.07, Walls.THICK + 0.16), CRACK)
		for k in 9:
			var size := rng.randf_range(0.07, 0.19)
			var at := middle + along * rng.randf_range(-1.1, 1.1) + door[1] * rng.randf_range(0.4, 1.25)
			solid.box(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), World.solid(at)), Vector3(size * 1.3, size * 0.7, size), WALL.darkened(rng.randf_range(0.05, 0.3)))
		var plug := Node3D.new()
		plug.name = "Plug%d" % room
		pieces[room].add_child(plug)
		_put(plug, solid, _solid, true)
		var wisp := QuadMesh.new()
		wisp.size = Vector2(1.3, 1.3)
		var steam := ShaderMaterial.new()
		steam.shader = MIST
		steam.set_shader_parameter("tint", Color("f4faf8"))
		steam.set_shader_parameter("strength", 0.8)
		steam.set_shader_parameter("scale", 2.6)
		steam.set_shader_parameter("round_edge", 1.0)
		var leak := Models.part(wisp, steam)
		leak.name = "Leak"
		leak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leak.transform = Transform3D(turn, World.solid(middle)) * Transform3D(Basis.IDENTITY, Vector3(x * 0.6, tall + 0.45, 0.03))
		plug.add_child(leak)
		_plugs.append(plug)


## 门洞两边的墙有多高，取矮的一边。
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
	var arrows := Models.part(sheet, paint, World.solid(from + on * length * 0.5) + Vector3.UP * 0.016)
	arrows.name = "Arrows"
	arrows.rotation.y = atan2(on.x, on.y)
	arrows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(arrows)
	# 界线上立两根带尖的柱子，尖头朝前进方向，中间一道薄薄的风帘。
	var line := World.solid(link.along(world.one_way_line())[0])
	var turn := Basis(Vector3.UP, atan2(on.x, on.y))
	var solid := Sculpt.new()
	for s: float in [-1.0, 1.0]:
		var post := Transform3D(turn, line + turn.x * s * (link.width * 0.5 - 0.16) + Vector3.DOWN * FOOT)
		solid.box(post, Vector3(0.32, 1.35 + FOOT, 0.32), Color("2f8288"))
		for k in 3:
			solid.box(post * Transform3D(Basis.IDENTITY, Vector3(0, 1.30 + FOOT - k * 0.36, 0.22 + 0.10)), Vector3(0.20, 0.12, 0.36), Color("8fd0cf"))
	_put(root, solid, _solid, true)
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


# --- 互动点和出口 -------------------------------------------------------

func _place(spot: Spot) -> void:
	var looks: Array[Node3D] = []
	for used: bool in [false, true]:
		var solid := Sculpt.new()
		var at := Transform3D(Basis.IDENTITY, spot.at)
		match spot.kind:
			&"stove":
				solid.box(at, Vector3(1.3, 0.72, 1.0), Color("8d9aa0"))
				solid.box(at.translated(Vector3.UP * 0.72), Vector3(1.36, 0.06, 1.06), Color("59676c"))
				for k in (1 if used else 3):
					solid.tube(at.translated(Vector3.UP * (0.78 + 0.17 * k)), 0.42, 0.42, 0.16, Color("d3b27c") if k % 2 == 0 else Color("c39f68"), 18)
				if not used:
					solid.tube(at.translated(Vector3.UP * 1.29), 0.40, 0.12, 0.18, Color("e2cb98"), 18)
			&"chest":
				solid.box(at, Vector3(1.15, 0.52, 0.80), Color("a4632e"))
				solid.box(at.translated(Vector3(0, 0.10, 0)), Vector3(1.19, 0.10, 0.84), Color("e0b23e"))
				var lid := at.translated(Vector3.UP * 0.52)
				if used:
					solid.box(at.translated(Vector3.UP * 0.50), Vector3(0.95, 0.04, 0.60), Color("3a2417"))
					lid = at * Transform3D(Basis(Vector3.RIGHT, -1.25), Vector3(0, 0.62, -0.42))
				else:
					solid.box(at.translated(Vector3(0, 0.40, 0.40)), Vector3(0.20, 0.24, 0.10), Color("f2cf5b"))
				solid.box(lid, Vector3(1.19, 0.26, 0.84), Color("bb7436"))
			_:
				solid.box(at, Vector3(1.2, 0.55, 0.9), Color("5e4a86"))
				solid.box(at.translated(Vector3.UP * 0.55), Vector3(1.3, 0.06, 1.0), Color("cbbbe6"))
				solid.tube(at.translated(Vector3.UP * 0.61), 0.20, 0.26, 0.42, Color("b1522f"), 16)
				for k in (2 if used else 9):
					var lean := Basis(Vector3.UP, k * 2.4) * Basis(Vector3.RIGHT, 0.18 + 0.03 * k)
					solid.box(at * Transform3D(lean, Vector3.UP * 0.85), Vector3(0.05, 0.55, 0.02), Color("ecd9a2"))
		var look := Node3D.new()
		look.visible = not used
		pieces[spot.index].add_child(look)
		_put(look, solid, _solid, true)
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
	for item in _curtains:
		item[2] = move_toward(item[2], 1.0 if item[0].locked() and (world.secret_open or not item[4]) else 0.0, delta * 3.0)
		item[1].set_shader_parameter("amount", item[2])
		item[3].visible = item[2] > 0.01
	for plug in _plugs:
		# 找到以后沉进地里。
		plug.position.y = move_toward(plug.position.y, -3.0 if world.secret_open else 0.0, delta * 5.0)
		plug.visible = plug.position.y > -2.9
	for spot: Spot in _spots:
		_spots[spot][0].visible = not spot.used
		_spots[spot][1].visible = spot.used
	_exit.visible = session.exit_open
	_exit_paint.set_shader_parameter("gather", float(session.exit_ticks) / Session.EXIT_TICKS)


## 雾和外面的底色只有一小片，跟着镜头走。
func cull(camera: Camera3D, height: float) -> void:
	super.cull(camera, height)
	var back := camera.global_basis.z
	var focus := camera.global_position - back * (camera.global_position.y / back.y)
	_air.mist.position = Vector3(focus.x, 0, focus.z)
	_outside.position = _air.mist.position
