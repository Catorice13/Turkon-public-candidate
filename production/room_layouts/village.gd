extends "layout.gd"
## A shore and its cooking stations form one street. Local +Z runs inland.
const Tea = preload("tea.gd")
const Terrace = preload("terrace.gd")
const ALLEY := 9
const MILL := 10
const FERRY := 11
const NAMES := ["蒸笼巷","水车磨坊","柳下早渡"]
const WIDTH := [14.7,10.8,12.6]
const DEPTH := [6.23,6.75,6.44]
const STATIONS := [
	[[&"steam_row",-2.61,-.37,90],[&"noodles",2.59,.39,-90]],
	[[&"soy_mill",-.7,-2.45,0],[&"strainer",-3.13,.55,90],[&"handcart",3.57,2.01,-29]],
	[[&"fritter",-1.36,-2.46,0],[&"rice_wrap",1.27,2.46,180]]
]
const LOOSE := [
	[[&"draw_well",-2.76,8.17,14],[&"baskets",.18,4.97,9],[&"jars",-6.77,1.3,83],[&"load",6.82,-1.48,17]],
	[[&"baskets",-2.31,6.28,4],[&"jars",5.82,-2.44,-36],[&"load",-7.18,-.1,-13]],
	[[&"winnow",-1.81,7.73,-14],[&"baskets",-5.62,2.99,11],[&"jars",5.74,-1.73,54],[&"load",4.82,8.41,8]]
]
var harvest: int


static func with_streets(rules: Sheet.Rules,theme: Sheet.FloorTheme,seed_value: int) -> Sheet:
	var sheet := Tea.with_bridge(rules,theme,seed_value,Terrace.try_fit)
	if theme.id!=&"morning":
		return sheet
	var keep := {}
	var occupied: Array[Rect2] = []
	for old in sheet.fittings:
		if "berth" in old and old.berth.has_area():
			occupied.append(old.berth)
	var choices := [ALLEY,MILL,FERRY]
	for room in sheet.plan.rooms:
		var old := sheet.fittings[room.index]
		if room.kind!=Plan.Kind.FIGHT or old is Tea:
			continue
		if "variant" in old and not keep.has(old.variant):
			keep[old.variant] = true
			continue
		var previous: Rect2 = old.berth if "berth" in old else Rect2()
		occupied.erase(previous)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed_value,room.index,"breakfast"])
		var start := rng.randi_range(0,choices.size()-1)
		for k in choices.size():
			var fit := new()
			fit.variant = choices[(start+k)%choices.size()]
			fit.harvest = rng.randi_range(0,5)
			if not fit._street(sheet,room,rng,occupied):
				continue
			fit.encounter = old.encounter
			sheet.fittings[room.index] = fit
			choices.erase(fit.variant)
			previous = fit.berth
			break
		if previous.has_area():
			occupied.append(previous)
		if choices.is_empty():
			break
	return sheet


func point(x: float,z: float) -> Vector2:
	return center+Vector2(x,z).rotated(-axis)


func _street(sheet: Sheet,room: Plan.Room,rng: RandomNumberGenerator,occupied: Array[Rect2]) -> bool:
	var doors := PackedVector2Array()
	for k in room.links:
		doors.append(sheet.plan.links[k].door(room.index)[0])
	var width: float = WIDTH[variant-ALLEY]
	for wall: Walls.Wall in sheet.walls[room.index]:
		var length := wall.from.distance_to(wall.to)
		if length<width+.4 or wall.outward.dot(Vector2.ONE)>-.95 or absf(wall.outward.x*wall.outward.y)>.01:
			continue
		normal = -wall.outward
		axis = atan2(normal.x,normal.y)
		var along := wall.from.direction_to(wall.to)
		var free := (length-width)*.5-.2
		for fraction: float in [0,-.94,.94]:
			front = (wall.from+wall.to)*.5+along*free*fraction
			var half := along.abs()*width*.5+normal.abs()*2.95
			berth = Rect2(front-normal*2.95-half,half*2)
			if not _vacant(sheet.plan,room,berth,occupied):
				continue
			center = front+normal*DEPTH[variant-ALLEY]
			if Sheet.room_to_wall(room,center)<2 or not Geometry2D.is_point_in_polygon(center,room.outline):
				continue
			props.clear()
			if not _stations(room,doors,rng):
				continue
			for slot: Array in LOOSE[variant-ALLEY]:
				_place(room,doors,slot,rng,false)
			if props.any(func(p): return p is Fragile) and _routes_open(sheet.plan,room):
				return true
	return false


func _stations(room: Plan.Room,doors: PackedVector2Array,rng: RandomNumberGenerator) -> bool:
	for slot: Array in STATIONS[variant-ALLEY]:
		# The two arms meet flush as a single L. Check each against doors and walls.
		if slot[0]==&"strainer":
			var mill := props[0]
			props.clear()
			if not _place(room,doors,slot,rng,true):
				return false
			props.push_front(mill)
		elif not _place(room,doors,slot,rng,true):
			return false
	return true


func legal(room: Plan.Room,doors: PackedVector2Array,p: Sheet.Prop) -> bool:
	if not super.legal(room,doors,p):
		return false
	if p.def.look not in [&"jars",&"freight",&"baskets",&"load"]:
		return true
	var hull := Footprint.new(p)
	match variant:
		ALLEY: return hull.gap(point(0,-4.55),point(0,3.56))>=1.28
		MILL: return hull.gap(point(0,-.5),point(0,4.62))>=1.15
		FERRY: return hull.gap(point(-5,-4.51),point(4,-4.51))>=1.15
	return true
