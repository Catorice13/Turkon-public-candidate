extends RefCounted
## 样板房的图纸：休息处 → 石桥 → 战斗房 → 石埠尽头的积水 → 天上的另一块地。
## 手工排好，不走生成器；格式与生成的一层完全相同，外观、规则和自动玩家都分不出区别。

const Blueprint = preload("res://floors/floor_blueprint.gd")
const Plan = preload("res://floors/floor_plan.gd")
const Walls = preload("res://floors/floor_walls.gd")
const PropDef = preload("res://floors/data/prop_def.gd")
const PartyFrame = preload("res://combat/party_frame.gd")
const FloorTheme = preload("res://floors/data/floor_theme.gd")
const Fragile = preload("../room_props/fragile.gd")
const REST := 0
const FIGHT := 1
## 两块可以互换的目的地，见 view/sample_quay.gd。
const PLACES: Array[int] = [2, 3]
## 目的地的门楼立在房间中心的这个方向，外观见 view/sample_quay.gd。
const GATE := Vector2(-2.4, -2.6)
## 只有目的地才用的摆设。pillar 只有碰撞，样子随门楼一起搭。
const SIZES := {&"pillar": Vector3(0.44, 2.5, 0.44), &"bench": Vector3(2.2, 0.8, 0.9)}


static func draft(theme: FloorTheme, to: int, seed_value: int) -> Blueprint:
	var plan := Plan.new()
	plan.seed_used = seed_value
	_room(plan, Plan.Kind.REST, 0, Rect2i(-6, -5, 12, 10), {2: Vector3i(2, 2, Plan.CHAMFER)})
	_room(plan, Plan.Kind.FIGHT, 0, Rect2i(-14, -37, 24, 20), {0: Vector3i(4, 4, Plan.CHAMFER), 2: Vector3i(3, 3, Plan.CHAMFER)})
	_room(plan, Plan.Kind.REWARD, 1, Rect2i(-90, -40, 12, 12), {})
	_room(plan, Plan.Kind.EVENT, 1, Rect2i(-90, -90, 12, 12), {})
	_link(plan, Plan.Way.OPEN, REST, FIGHT, [Vector2(1, -5), Vector2(1, -17)])
	# 石埠伸进水里，尽头没有门。另一头在天上。
	_link(plan, Plan.Way.ONE_WAY, FIGHT, to, [Vector2(-14, -27), Vector2(-25, -27)])
	plan.boss = to

	var sheet := Blueprint.new()
	sheet.theme = theme
	sheet.plan = plan
	sheet.walls = Walls.of(plan)
	_close_end(sheet.walls[plan.rooms.size() + 1], plan.links[1])
	for room in plan.rooms:
		var fitting := Blueprint.Fitting.new()
		fitting.center = room.center()
		sheet.fittings.append(fitting)
	var rest: Blueprint.Fitting = sheet.fittings[REST]
	rest.center = Vector2(-1.5, -0.5)
	rest.dummy = Vector2(-4.2, 2.4)
	rest.starts.assign([Vector2(2.2, 1.0), Vector2(3.4, 0.2), Vector2(2.4, 2.4), Vector2(3.8, 1.6)])
	var fight: Blueprint.Fitting = sheet.fittings[FIGHT]
	fight.encounter = theme.encounters[0]
	_props(sheet, FIGHT, theme, [[&"stall", Vector2(-3.5, -4.6), 0.0], [&"crates", Vector2(7.6, -4.4), 0.25], [&"jars", Vector2(-6.8, 5.6), PI * 0.5], [&"stall", Vector2(7.4, 3.6), PI * 0.5]])
	fight.props.append(Fragile.pair(&"freight",Vector2(8.57,-26.6),1.46,Vector3(1.94,0.71,0.81)))
	_props(sheet, 2, theme, [[&"stall", Vector2(3.6, -2.6), 0.0], [&"crates", Vector2(-4.2, 2.8), 0.3], [&"jars", Vector2(-1.2, 4.8), 0.0], [&"pillar", GATE + _across(-1.7), 0.0], [&"pillar", GATE + _across(1.7), 0.0]])
	_props(sheet, 3, theme, [[&"bench", Vector2(-3.4, 3.8), 0.0], [&"bench", Vector2(3.8, -3.6), 0.0], [&"pillar", GATE + _across(-2.0), 0.0], [&"pillar", GATE, 0.0], [&"pillar", GATE + _across(2.0), 0.0]])
	return sheet


## 沿画面左右方向偏移 x 米。
static func _across(x: float) -> Vector2:
	return Vector2(PartyFrame.right().x, PartyFrame.right().z) * x


## 位置从房间中心量起。
static func _props(sheet: Blueprint, room: int, theme: FloorTheme, items: Array) -> void:
	for item: Array in items:
		var prop := Fragile.new(3) if room == FIGHT and item[0] == &"jars" else Blueprint.Prop.new()
		prop.at = sheet.plan.rooms[room].center() + item[1]
		prop.turn = item[2]
		for def in theme.props:
			if def.look == item[0]:
				prop.def = def
		if prop.def == null:
			prop.def = PropDef.new()
			prop.def.look = item[0]
			prop.def.size = SIZES[item[0]]
		sheet.fittings[room].props.append(prop)


static func _room(plan: Plan, kind: Plan.Kind, plot: int, bounds: Rect2i, cuts: Dictionary) -> void:
	var room := Plan.Room.new()
	room.index = plan.rooms.size()
	room.kind = kind
	room.plot = plot
	room.bounds = bounds
	for corner: int in cuts:
		room.cuts[corner] = cuts[corner]
	room.outline = Plan.outline_of(bounds, room.cuts)
	room.on_path = true
	plan.rooms.append(room)


static func _link(plan: Plan, way: Plan.Way, a: int, b: int, points: PackedVector2Array) -> void:
	var link := Plan.Link.new()
	link.index = plan.links.size()
	link.way = way
	link.a = a
	link.b = b
	link.points = points
	plan.links.append(link)
	plan.rooms[a].links.append(link.index)
	if way != Plan.Way.ONE_WAY:
		plan.rooms[b].links.append(link.index)


## 石埠尽头补一段栏杆，两侧的栏杆接过去。
static func _close_end(walls: Array, link: Plan.Link) -> void:
	var end := link.points[-1]
	var on := link.points[-2].direction_to(end)
	for wall: Walls.Wall in walls:
		wall.to = end + on * Walls.THICK * 0.5 + (wall.to - end).dot(on.orthogonal()) * on.orthogonal()
	var side := on.orthogonal() * (link.width + Walls.THICK) * 0.5
	var cap := Walls.Wall.new()
	cap.from = end + on * Walls.THICK * 0.5 - side
	cap.to = end + on * Walls.THICK * 0.5 + side
	cap.outward = on
	cap.behind = PackedFloat32Array([Walls.FAR, Walls.FAR])
	walls.append(cap)
