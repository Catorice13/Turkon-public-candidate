extends "res://floors/floor_blueprint.gd".Fitting
## A fitting replacement, not a second floor generator. +Z runs from the display into the room.
const Plan = preload("res://floors/floor_plan.gd")
const Sheet = preload("res://floors/floor_blueprint.gd")
const Walls = preload("res://floors/floor_walls.gd")
const Frame = preload("res://combat/party_frame.gd")
const Fragile = preload("../room_props/fragile.gd")
const SIZES := {
	&"freight": Vector3(1.94,.76,.81), &"jars": Vector3(2.2,.82,.91),
	&"load": Vector3(1.65,.9,1.65), &"sled": Vector3(2.8,.98,1.15),
	&"belt": Vector3(3.18,.95,.42), &"promotion": Vector3(1.88,.97,.73),
	&"pickup": Vector3(3.16,1.0,1.08), &"order": Vector3(1.58,1.0,1.1),
	&"numbers": Vector3(1.5,1.0,.86),
	&"basin": Vector3(6.4,.95,1.72), &"rollers": Vector3(4.8,.92,1.3),
	&"winch": Vector3(4.15,.98,1.35), &"garden": Vector3(5.1,1.1,1.28),
	&"partition": Vector3(4.35,2.48,.9), &"janitor": Vector3(2.48,1.12,.94),
	&"buffet": Vector3(3.2,1.0,1.1), &"tea": Vector3(3.16,1.04,1.82),
	&"kettle": Vector3(2.96,1.15,1.32), &"parasol": Vector3(3.16,1.04,1.82),
	&"cafe": Vector3(2.52,.92,1.3), &"booth": Vector3(2.6,.96,1.3),
	&"parcel": Vector3(1.88,.92,.73),
	&"steam_row": Vector3(5.12,1.04,1.44), &"noodles": Vector3(4.58,1.02,1.36),
	&"soy_mill": Vector3(6.4,1.06,1.54), &"strainer": Vector3(4.46,1.02,1.54),
	&"handcart": Vector3(2.88,.96,1.32), &"fritter": Vector3(6.3,1.03,1.34),
	&"rice_wrap": Vector3(5.62,1.02,1.34), &"baskets": Vector3(1.94,.84,.92),
	&"draw_well": Vector3(2.72,.94,2.24), &"winnow": Vector3(4.36,1.01,1.42),
	&"tide_stone": Vector3(2.64,.96,1.12),
	&"arbour": Vector3(5.42,1.03,1.72), &"family": Vector3(4.76,.99,1.68),
	&"sushi": Vector3(8.64,1.03,2.24), &"nook": Vector3(3.12,1.06,1.85),
	&"moon_stage": Vector3(8.56,1.02,2.74), &"tea_stage": Vector3(4.55,1.02,2.4)
}
const PARTS := {&"jars":3, &"freight":2, &"promotion":2, &"belt":2, &"cafe":2, &"parcel":2, &"baskets":2}
const ARCH_HALF := 1.95
const ICE_RADIUS := 1.46
## Rigid groups preserve their gaps. The smaller props below can seek nearby anchors.
const FIXED := [
	[[&"basin",0,-2.55,0]],
	[[&"rollers",-2.55,-1.5,90],[&"rollers",2.55,1.5,90]],
	[[&"winch",-3.4,-2.35,-36],[&"winch",3.4,-2.35,36]],
	[[&"garden",-1.85,-2.22,0],[&"garden",1.85,2.22,0]],
	[[&"partition",-4.125,0,0],[&"partition",4.125,0,0]],
	[[&"janitor",4.1,-2.9,0],[&"buffet",1.7,2.65,0]]
]
const DOCK := [
	[[&"sled",.6,3.35,0],[&"freight",-5.45,1.45,45],[&"load",5.6,1.7,-40],[&"jars",0,-6.6,-8]],
	[[&"sled",2.75,-4.65,0],[&"freight",-2.6,4.6,0],[&"jars",6.85,.2,90],[&"load",-6.85,-1.8,0]],
	[[&"sled",-2.6,3.55,39],[&"freight",3.7,2.5,-28],[&"load",0,-5.7,0],[&"jars",.8,6.4,28]]
]
const QUEUE := [
	[[&"belt",-.75,-6,0],[&"order",4.8,-3.1,12],[&"belt",.95,6,0],[&"promotion",-5.4,3.3,12]],
	[[&"belt",-3.65,4.15,61],[&"order",2.8,-4.3,-16],[&"order",-2.8,-4.3,16],[&"belt",3.65,4.15,-61]],
	[[&"belt",-1.6,6.05,0],[&"pickup",-4.4,1.6,0],[&"numbers",6.65,2.5,25],[&"promotion",.8,-6.4,15]]
]
var variant := 0
var axis := 0.0
var ice := PackedVector2Array()
var front := Vector2.ZERO
var normal := Vector2.DOWN
var berth := Rect2()


static func draft(rules: Sheet.Rules, theme: Sheet.FloorTheme, seed_value: int) -> Sheet:
	var sheet: Sheet = Sheet.draft(rules, theme, seed_value)
	var dock := theme.id == &"morning"
	var occupied: Array[Rect2] = []
	var used := [0,0,0]
	for room in sheet.plan.rooms:
		if room.kind != Plan.Kind.FIGHT:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed_value,room.index,theme.id,"layout"])
		var weights := []
		for v in 3:
			var score: float = used[v] + rng.randf()
			if dock and v == 2 and room.cuts[0].z == Plan.CHAMFER and room.cuts[0].x >= 4:
				score -= 2.0
			for link in room.links:
				var other := sheet.plan.links[link].other(room.index)
				var adjacent := sheet.fittings[other]
				if "variant" in adjacent and adjacent.variant == v:
					score += 4
			weights.append(score)
		for attempt in 3:
			var layout := new()
			layout.variant = weights.find(weights.min())
			weights[layout.variant] = INF
			layout.center = sheet.fittings[room.index].center
			layout.encounter = sheet.fittings[room.index].encounter
			if dock and not layout._shore(sheet,room,occupied):
				continue
			var design: Array = (DOCK if dock else QUEUE)[layout.variant]
			if layout._arrange(sheet.plan,room,design,dock,rng):
				sheet.fittings[room.index] = layout
				used[layout.variant] += 1
				if dock:
					occupied.append(layout.berth)
				break
	return sheet


## Only use exposed banks. Reserve the entire outboard footprint, even beside hidden lanes.
func _shore(sheet: Sheet, room: Plan.Room, occupied: Array[Rect2]) -> bool:
	var best := -INF
	var span: Vector2 = [Vector2(7.4,3.9),Vector2(9.6,5.0),Vector2(5.0,4.2)][variant]
	for wall: Walls.Wall in sheet.walls[room.index]:
		var length := wall.from.distance_to(wall.to)
		if length < span.x+.65 or wall.outward.dot(Vector2.ONE) > -.5:
			continue
		var along := wall.from.direction_to(wall.to)
		for fraction: float in [.5,.25,.75]:
			var t := clampf(fraction*length,span.x*.5+.3,length-span.x*.5-.3)
			var index := mini(wall.behind.size()-1,int(t/length*wall.behind.size()))
			var origin := wall.from+along*t
			var angled := absf(wall.outward.x*wall.outward.y) > .1
			if angled:
				# The shared wall cache includes this room's own cut-off corner as land.
				# Only the far chamfer faces away from the orthographic camera.
				if variant != 2 or not _clear_view(sheet.plan,room,origin):
					continue
			elif wall.behind[index] < 7.0:
				continue
			var mid := origin+wall.outward*(span.y*.5+.3)
			var ext := (along.abs()*span.x+wall.outward.abs()*span.y)*.5
			var box := Rect2(mid-ext,ext*2)
			var score := length*.15 - origin.distance_to(center)
			if angled:
				score += 16
			if score <= best or not _vacant(sheet.plan,room,box,occupied):
				continue
			front = origin
			normal = -wall.outward
			berth = box
			best = score
	return best > -INF


static func _clear_view(plan: Plan, room: Plan.Room, origin: Vector2) -> bool:
	var line := Vector2(Frame.ahead().x,Frame.ahead().z)
	for other in plan.rooms:
		if other != room and Walls._enters(origin,line,Rect2(other.bounds).grow(2.5)) < Walls.FAR:
			return false
	for link in plan.links:
		for i in link.points.size()-1:
			if Walls._enters(origin,line,Rect2(Plan.lane_rect(link,i)).grow(2.5)) < Walls.FAR:
				return false
	return true


static func _vacant(plan: Plan, room: Plan.Room, box: Rect2, occupied: Array[Rect2]) -> bool:
	for other in plan.rooms:
		if other != room and Rect2(other.bounds).grow(.6).intersects(box):
			return false
	for link in plan.links:
		for i in link.points.size()-1:
			if Rect2(Plan.lane_rect(link,i)).grow(.6).intersects(box):
				return false
	for reserved in occupied:
		if reserved.grow(.6).intersects(box):
			return false
	return true


## Sweep a disc down the long axis. The end caps enclose even the four box corners,
## without reserving a 6.4 m diameter circle around a narrow counter.
class Footprint:
	var a: Vector2
	var b: Vector2
	var radius: float

	func _init(p: Sheet.Prop) -> void:
		var offset := Vector2.RIGHT.rotated(-p.turn)*maxf(0,p.def.size.x*.5-.3)
		a = p.at-offset
		b = p.at+offset
		radius = Vector2(.3,p.def.size.z*.5).length()

	func distance_to(point: Vector2) -> float:
		return point.distance_to(Geometry2D.get_closest_point_to_segment(point,a,b))-radius

	func gap(from: Vector2,to: Vector2) -> float:
		var ends := Geometry2D.get_closest_points_between_segments(a,b,from,to)
		return ends[0].distance_to(ends[1])-radius


func _arrange(plan: Plan, room: Plan.Room, design: Array, dock: bool, rng: RandomNumberGenerator) -> bool:
	var doors := PackedVector2Array()
	for k in room.links:
		doors.append(plan.links[k].door(room.index)[0])
	var base := atan2(normal.x,normal.y)
	var angles := [0,18,-18,90] if dock else [0,30,75,-30]
	if not dock and variant == 1:
		angles = [35,12,62,0]
	for angle: int in angles:
		axis = base+deg_to_rad(angle)
		props.clear()
		ice.clear()
		if not dock and variant == 2 and not _lay_ice(room,doors):
			continue
		var fixed: Array = FIXED[variant if dock else variant+3]
		for anchor: Array in fixed:
			if not _place(room,doors,anchor,rng,true):
				break
		if props.size() != fixed.size():
			continue
		for slot: Array in design:
			if not _place(room,doors,slot,rng,false) and slot[0] in [&"sled",&"pickup"]:
				break
		if props.size() < 4 or not props.any(func(p): return p is Fragile):
			continue
		if props.filter(func(p): return not p is Fragile).size() < 2:
			continue
		if not dock and not props.any(func(p): return p.def.look == &"belt"):
			continue
		if variant == 1 and not dock and props.filter(func(p): return p.def.look == &"order").size() != 2:
			continue
		return true
	return false


func _lay_ice(room: Plan.Room,doors: PackedVector2Array) -> bool:
	for k in 9:
		var point := center+Vector2(-4.4+.67*k,-2.85-.53*sin(k*PI/8)).rotated(-axis)
		if Sheet.room_to_wall(room,point) < ICE_RADIUS+Sheet.AISLE:
			return false
		for door in doors:
			if point.distance_to(door) < ICE_RADIUS+Sheet.DOOR_CLEAR:
				return false
		ice.append(point)
	return true


func _place(room: Plan.Room,doors: PackedVector2Array,slot: Array,rng: RandomNumberGenerator,fixed: bool) -> bool:
	var key: StringName = slot[0]
	if key == &"jars" and rng.randf() < .28:
		key = &"freight"
	var p := Fragile.new(PARTS[key]) if key in PARTS else Sheet.Prop.new()
	p.def = Sheet.PropDef.new()
	p.def.look = key
	p.def.size = SIZES[key]
	if key == &"belt" and variant == 0:
		p.count = 3
		p.def.size.x = 4.77
	p.turn = axis+deg_to_rad(slot[3])+(0.0 if fixed else rng.randf_range(-.055,.055))
	var aim := center+Vector2(slot[1],slot[2]).rotated(-axis)
	for i in (1 if fixed else 42):
		p.at = aim if fixed else aim+Vector2.from_angle(rng.randf()*TAU)*(.12+.079*i)
		if legal(room,doors,p):
			props.append(p)
			return true
	return false


func legal(room: Plan.Room, doors: PackedVector2Array, prop: Sheet.Prop) -> bool:
	var hull := Footprint.new(prop)
	if hull.distance_to(center) < 1.32 or not Geometry2D.is_point_in_polygon(prop.at,room.outline):
		return false
	for door in doors:
		if hull.distance_to(door) < Sheet.DOOR_CLEAR:
			return false
	for p in props:
		var other := Footprint.new(p)
		if hull.gap(other.a,other.b) < other.radius+Sheet.AISLE:
			return false
	for point in ice:
		if hull.distance_to(point) < ICE_RADIUS+.025:
			return false
	for i in room.outline.size():
		if hull.gap(room.outline[i-1],room.outline[i]) < Sheet.AISLE:
			return false
	return true


func _walk_grid(room: Plan.Room) -> AStarGrid2D:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(room.bounds.position*2,room.bounds.size*2)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for x in range(grid.region.position.x,grid.region.end.x):
		for y in range(grid.region.position.y,grid.region.end.y):
			var at := Vector2(x,y)*.5
			if Sheet.room_to_wall(room,at) < .72:
				grid.set_point_solid(Vector2i(x,y))
				continue
			for p in props:
				var gap := (at-p.at).rotated(p.turn).abs()-Vector2(p.def.size.x,p.def.size.z)*.5
				if gap.max(Vector2.ZERO).length() < .72:
					grid.set_point_solid(Vector2i(x,y))
					break
	return grid


func _routes_open(plan: Plan,room: Plan.Room) -> bool:
	var grid := _walk_grid(room)
	for k in room.links:
		var door := plan.links[k].door(room.index)
		var inside := Vector2i((door[0]+door[1]*1.5)*2)
		if grid.get_id_path(Vector2i(center*2),inside).is_empty():
			return false
	return true
