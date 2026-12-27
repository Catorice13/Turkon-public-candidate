extends RefCounted
## 样板房的布局：上层休息处 → 普通连廊 → 自动扶梯 → 下层战斗房。
## 手工摆一张小地图，数据格式和整层生成器画出来的完全一样，外观脚本分不出区别。

const Plan = preload("res://floors/floor_plan.gd")
const Walls = preload("res://floors/floor_walls.gd")
const Blueprint = preload("res://floors/floor_blueprint.gd")
const FloorTheme = preload("res://floors/data/floor_theme.gd")
const Ground = preload("ground.gd")
const Riser = preload("riser.gd")
const Fragile = preload("../../room_props/fragile.gd")
## 一层楼高。
const STOREY := 3.6
const LOBBY := 0
const ARENA := 1
const LOBBY_BOUNDS := Rect2i(-24, -5, 11, 10)
const ARENA_BOUNDS := Rect2i(12, -11, 24, 20)
## 扶梯从走廊起点算起多远开始、有多长。
const RISER_FROM := 11.0
const RISER_LONG := 10.0
## 战斗房的摆设：样子、位置、转角。都不高过腰，四周留够走位的宽度。
const PROPS := [
	[&"tables", Vector2(18.6, -5.6), 0.0], [&"tables", Vector2(29.4, -5.2), 0.0, 2],
	[&"island", Vector2(24.2, -1.2), PI * 0.5], [&"planter", Vector2(17.8, 3.2), 0.0], [&"tables", Vector2(30.0, 3.8), PI * 0.5]]


static func draft(theme: FloorTheme, seed_value: int) -> Blueprint:
	var plan := Plan.new()
	plan.seed_used = seed_value
	plan.rooms = [_room(LOBBY, Plan.Kind.REST, LOBBY_BOUNDS), _room(ARENA, Plan.Kind.FIGHT, ARENA_BOUNDS)] as Array[Plan.Room]
	var link := Plan.Link.new()
	link.a = LOBBY
	link.b = ARENA
	link.points = PackedVector2Array([Vector2(LOBBY_BOUNDS.end.x, 0), Vector2(ARENA_BOUNDS.position.x, 0)])
	plan.links = [link] as Array[Plan.Link]
	for room in plan.rooms:
		room.links = [0] as Array[int]
	plan.start = LOBBY
	plan.boss = LOBBY
	var sheet := Blueprint.new()
	sheet.theme = theme
	sheet.plan = plan
	sheet.walls = Walls.of(plan)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "mall"])
	var lobby := Blueprint.Fitting.new()
	lobby.center = Vector2(-19.5, -1.6)
	lobby.dummy = Vector2(-15.6, 2.6)
	lobby.starts = [Vector2(-17.0, 0.4), Vector2(-17.9, 1.3), Vector2(-18.8, 0.6), Vector2(-19.4, 1.6)] as Array[Vector2]
	var arena := Blueprint.Fitting.new()
	arena.center = plan.rooms[ARENA].center()
	arena.encounter = sheet._pick(theme.encounters, rng)
	for row: Array in PROPS:
		for def in theme.props:
			if def.look == row[0]:
				var prop := Fragile.new(row[3]) if row.size() > 3 else Blueprint.Prop.new()
				prop.def = def
				prop.at = row[1]
				prop.turn = row[2]
				arena.props.append(prop)
	arena.props.append(Fragile.pair(&"promotion",Vector2(34.15,-0.86),-0.92,Vector3(1.88,0.81,0.73)))
	sheet.fittings = [lobby, arena] as Array[Blueprint.Fitting]
	return sheet


## 高低差和扶梯不属于地图，单独给出，画面和带人的规则共用一份。
static func ground_of(plan: Plan) -> Ground:
	var ground := Ground.new(plan, PackedFloat32Array([STOREY, 0.0]))
	ground.risers.append(Riser.new(plan.links[0], RISER_FROM, RISER_LONG, STOREY, 0.0))
	return ground


static func _room(index: int, kind: Plan.Kind, bounds: Rect2i) -> Plan.Room:
	var room := Plan.Room.new()
	room.index = index
	room.kind = kind
	room.bounds = bounds
	room.outline = Plan.outline_of(bounds, room.cuts)
	return room
