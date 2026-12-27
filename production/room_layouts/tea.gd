extends "layout.gd"
## Local X crosses the channel, local Z follows it. No extra rooms or graph edges.
const HALF_RIVER := 2.8
const HALF_PATH := 1.85
const LANDING := HALF_RIVER + 1.25
var half_length: float
var banks: Array[PackedVector2Array] = []


static func with_bridge(rules: Sheet.Rules, theme: Sheet.FloorTheme, seed_value: int) -> Sheet:
	var sheet := draft(rules,theme,seed_value)
	if theme.id != &"morning":
		return sheet
	# Keep the first A/B/C reachable by their original shortcuts.
	var seen := {}
	for room in sheet.plan.rooms:
		if room.kind != Plan.Kind.FIGHT:
			continue
		var old := sheet.fittings[room.index]
		if "variant" in old and not seen.has(old.variant):
			seen[old.variant] = true
			continue
		if room.links.size() < 2:
			continue
		var fit := new()
		fit.variant = 3
		fit.encounter = old.encounter
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed_value,room.index,"tea"])
		if fit._span(sheet.plan,room,rng):
			sheet.fittings[room.index] = fit
			break
	return sheet


func point(x: float,z: float) -> Vector2:
	return center+Vector2(x,z).rotated(-axis)


func local(at: Vector2) -> Vector2:
	return (at-center).rotated(axis)


func _span(plan: Plan, room: Plan.Room, rng: RandomNumberGenerator) -> bool:
	var doors := PackedVector2Array()
	for k in room.links:
		doors.append(plan.links[k].door(room.index)[0])
	for yaw: float in [0.0,PI*.5]:
		axis = yaw
		half_length = (room.bounds.size.y if yaw == 0 else room.bounds.size.x)*.5
		for shift: float in [0.0,-1.5,1.5]:
			center = room.center()+Vector2(shift,0).rotated(-axis)
			if not _open_mouths(room,doors):
				continue
			for side: float in [-1,1]:
				props.clear()
				for hand: float in [-1,1]:
					_place(room,doors,[&"tea",hand*6.55,side*hand*3.1,90],rng,false)
				if props.size() != 2:
					continue
				_place(room,doors,[&"freight",-6.9,side*3.8,6],rng,false)
				_place(room,doors,[&"jars",6.9,-side*3.8,-12],rng,false)
				if props.size() < 3:
					continue
				# Use the same two boxes for physics, foe spawning and the floor pilot.
				for end: float in [-1,1]:
					var water := Sheet.Prop.new()
					water.def = Sheet.PropDef.new()
					water.def.look = &"channel"
					water.def.size = Vector3(HALF_RIVER*2,1.0,half_length-HALF_PATH)
					water.turn = axis
					water.at = point(0,end*(half_length+HALF_PATH)*.5)
					props.append(water)
				if _routes_open(plan,room):
					return true
	return false


func _open_mouths(room: Plan.Room,doors: PackedVector2Array) -> bool:
	var sides := {}
	for door in doors:
		var x := local(door).x
		if absf(x) < HALF_RIVER+Sheet.DOOR_CLEAR:
			return false
		sides[signf(x)] = true
	if sides.size() != 2:
		return false
	# Reject notches and chamfers intersecting the strip, including short bank ends.
	for v in room.outline:
		if absf(local(v).x) < HALF_RIVER+.65:
			return false
	var cut := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		cut.append(point(corner.x*HALF_RIVER,corner.y*(half_length+1)))
	banks = Geometry2D.clip_polygons(room.outline,cut)
	if banks.size() != 2:
		return false
	for end: float in [-1,1]:
		for side: float in [-1,1]:
			if not Geometry2D.is_point_in_polygon(point(side*(HALF_RIVER+.55),end*(half_length-.1)),room.outline):
				return false
	return true


func legal(room: Plan.Room, doors: PackedVector2Array, prop: Sheet.Prop) -> bool:
	var hull := Footprint.new(prop)
	var x := minf(absf(local(hull.a).x),absf(local(hull.b).x))
	return x-hull.radius >= HALF_RIVER+Sheet.AISLE and super.legal(room,doors,prop)


func _routes_open(plan: Plan,room: Plan.Room) -> bool:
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
	for k in room.links:
		var door := plan.links[k].door(room.index)
		var inside := Vector2i((door[0]+door[1]*1.5)*2)
		if grid.get_id_path(Vector2i(center*2),inside).is_empty():
			return false
	return true
