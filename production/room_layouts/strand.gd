extends "layout.gd"
## Rain on the paving is passable. A recessed pool is a cut in the paving.
const Village = preload("village.gd")
const SKY := 12
const SPINE := 13
const COVE := 14
const NAMES := ["照天坪","分潮脊","月牙汀"]
const MIRROR_RADIUS := 5.8
const HALF := 1.9
const WIDTH := 2.55
const RUN := 9.4
const OFFSET := .95
const RADIUS := 6.2
const THROAT := 2.4
const SEGMENTS := 16
const BRIDGE_CLEAR := Vector2(7.3,4.1)
var pools: Array[Rect2] = []
var rim := PackedVector2Array()
var paving: Array[PackedVector2Array] = []
var season: int


static func with_strands(rules: Sheet.Rules,theme: Sheet.FloorTheme,seed_value: int) -> Sheet:
	var sheet := Village.with_streets(rules,theme,seed_value)
	if theme.id!=&"morning":
		return sheet
	var reserved: Array[Rect2] = []
	for f in sheet.fittings:
		if "berth" in f and f.berth.has_area():
			reserved.append(f.berth)
	var keep := {}
	var choices := [SKY,SPINE,COVE]
	for room in sheet.plan.rooms:
		if room.kind!=Plan.Kind.FIGHT:
			continue
		var old := sheet.fittings[room.index]
		if "variant" in old and not keep.has(old.variant):
			keep[old.variant] = true
			continue
		var previous: Rect2 = old.berth if "berth" in old else Rect2()
		reserved.erase(previous)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed_value,room.index,"rain_quay"])
		var start := rng.randi_range(0,choices.size()-1)
		# Most exposed banks are already occupied. Try the rare inlet first,
		# then keep the seeded preference between the inland designs.
		var order := choices.slice(start)+choices.slice(0,start)
		if order.has(COVE):
			order.erase(COVE)
			order.push_front(COVE)
		for choice: int in order:
			var f := new()
			f.variant = choice
			f.season = rng.randi_range(0,5)
			f.center = old.center
			if not f._install(sheet,room,rng,reserved):
				continue
			f.encounter = old.encounter
			sheet.fittings[room.index] = f
			choices.erase(f.variant)
			previous = f.berth
			break
		if previous.has_area():
			reserved.append(previous)
		if choices.is_empty():
			break
	return sheet


func point(p: Vector2) -> Vector2:
	return center+p.rotated(-axis)


func local(at: Vector2) -> Vector2:
	return (at-center).rotated(axis)


func _install(sheet: Sheet,room: Plan.Room,rng: RandomNumberGenerator,reserved: Array[Rect2]) -> bool:
	var doors := PackedVector2Array()
	for k in room.links:
		doors.append(sheet.plan.links[k].door(room.index)[0])
	if variant==COVE:
		return _inlet(sheet,room,doors,rng,reserved)
	if variant==SKY and Sheet.room_to_wall(room,center)<MIRROR_RADIUS+.55:
		return false
	for yaw: float in [0,PI*.5]:
		axis = yaw
		normal = Vector2.DOWN.rotated(-axis)
		front = point(Vector2(0,-MIRROR_RADIUS))
		props.clear()
		pools.clear()
		paving.clear()
		if variant==SPINE:
			if not _split(room,doors):
				continue
		else:
			paving.append(room.outline)
			for hand: float in [-1,1]:
				_place(room,doors,[&"tide_stone",hand*5.18,-hand*3.37,hand*24],rng,false)
			if props.size()!=2:
				continue
		if _finish(sheet.plan,room,doors,rng):
			return true
	return false


func _finish(plan: Plan,room: Plan.Room,doors: PackedVector2Array,rng: RandomNumberGenerator) -> bool:
	var hand := -1 if season%2 else 1
	for slot: Vector2 in [Vector2(5.68,4.63),Vector2(-5.33,4.98),Vector2(6.88,-3.21),Vector2(-6.87,-2.41)]:
		if _place(room,doors,[&"jars",hand*slot.x,slot.y,hand*17],rng,false):
			return _routes_open(plan,room)
	return false


func legal(room: Plan.Room,doors: PackedVector2Array,p: Sheet.Prop) -> bool:
	if variant==SKY and Footprint.new(p).distance_to(center)<4.55:
		return false
	if variant==SPINE and absf(local(p.at).x)<HALF+1.35:
		return false
	return super.legal(room,doors,p)


func _channel(at: Vector2,size: Vector2,angle := 0.0) -> void:
	var p := Sheet.Prop.new()
	p.def = Sheet.PropDef.new()
	p.def.look = &"channel"
	p.def.size = Vector3(size.x,1,size.y)
	p.at = point(at)
	p.turn = axis+angle
	props.append(p)


func polygon(rect: Rect2) -> PackedVector2Array:
	var a := rect.position
	var b := rect.end
	return PackedVector2Array([point(a),point(Vector2(b.x,a.y)),point(b),point(Vector2(a.x,b.y))])


func _split(room: Plan.Room,doors: PackedVector2Array) -> bool:
	var end := RUN*.5+OFFSET
	var cut := Rect2(-HALF-WIDTH,-end,(HALF+WIDTH)*2,end*2)
	var reach := cut.grow(Sheet.AISLE)
	for v in polygon(reach):
		if Sheet.room_to_wall(room,v)<0:
			return false
	for v in room.outline:
		if reach.has_point(local(v)):
			return false
	for hand: float in [-1,1]:
		var at := Vector2(hand*(HALF+WIDTH*.5),hand*OFFSET)
		var size := Vector2(WIDTH,RUN)
		for door in doors:
			if ((local(door)-at).abs()-size*.5).max(Vector2.ZERO).length()<Sheet.DOOR_CLEAR:
				return false
		pools.append(Rect2(at-size*.5,size))
		_channel(at,size)
	# A band across the entire room leaves two outer slabs. Fill the band
	# above/below the cut, plus the spine and the two offset end caps.
	var band := Rect2(cut.position.x,-64,cut.size.x,128)
	paving = Geometry2D.clip_polygons(room.outline,polygon(band))
	for side: float in [-1,1]:
		var block := Rect2(band.position.x,end*side,band.size.x,64*side).abs()
		paving.append_array(Geometry2D.intersect_polygons(room.outline,polygon(block)))
		paving.append(polygon(Rect2(HALF*side,-end*side,WIDTH*side,OFFSET*2*side).abs()))
	paving.append(polygon(Rect2(-HALF,-end,HALF*2,end*2)))
	return true


func _inlet(sheet: Sheet,room: Plan.Room,doors: PackedVector2Array,rng: RandomNumberGenerator,reserved: Array[Rect2]) -> bool:
	for w: Walls.Wall in sheet.walls[room.index]:
		var length := w.from.distance_to(w.to)
		if w.outward.dot(Vector2.ONE)>-.98 or absf(w.outward.x*w.outward.y)>.01 or length<2*(RADIUS+Sheet.AISLE):
			continue
		normal = -w.outward
		axis = atan2(normal.x,normal.y)
		var along := w.from.direction_to(w.to)
		for t: float in [0,-1,1]:
			front = (w.from+w.to)*.5+normal*Walls.THICK*.5+along*t*(length*.5-RADIUS-Sheet.AISLE)
			center = front+normal*(THROAT+RADIUS+2)
			var ext := along.abs()*BRIDGE_CLEAR.x+normal.abs()*BRIDGE_CLEAR.y*.5
			berth = Rect2(front-normal*BRIDGE_CLEAR.y*.5-ext,ext*2)
			if not _vacant(sheet.plan,room,berth,reserved) or Sheet.room_to_wall(room,center)<3.8:
				continue
			if _curve(room,doors) and _finish(sheet.plan,room,doors,rng):
				return true
	return false


func _curve(room: Plan.Room,doors: PackedVector2Array) -> bool:
	props.clear()
	rim.clear()
	pools.clear()
	var mouth := local(front).y
	var hub := Vector2(0,mouth+THROAT)
	var half_step := PI/(2*SEGMENTS)
	var chord := Vector2(sin(half_step)*2,cos(half_step))*RADIUS
	_channel(Vector2(0,mouth+THROAT*.5),Vector2(2*RADIUS,THROAT))
	pools.append(Rect2(-RADIUS,mouth,RADIUS*2,THROAT))
	rim.append(Vector2(-RADIUS,mouth-.42))
	for k in SEGMENTS+1:
		var a := PI*(float(k)/SEGMENTS-.5)
		var v := hub+Vector2(sin(a),cos(a))*RADIUS
		if Sheet.room_to_wall(room,point(v))<Sheet.AISLE:
			return false
		if k:
			# Radial rectangles share their inner edge at the hub. The outer
			# edge is exactly the same chord as the stone coping above it.
			var prev := rim[-1]
			_channel(hub.lerp((prev+v)*.5,.5),chord,a-half_step)
			pools.append(Rect2(prev.x,hub.y,v.x-prev.x,(prev.y+v.y)*.5-hub.y))
		rim.append(v)
	rim.append(Vector2(RADIUS,mouth-.42))
	for door in doors:
		for p in props:
			var gap := (door-p.at).rotated(p.turn).abs()-Vector2(p.def.size.x,p.def.size.z)*.5
			if gap.max(Vector2.ZERO).length()<Sheet.DOOR_CLEAR:
				return false
	var cut := PackedVector2Array()
	for v in rim:
		cut.append(point(v))
	paving = Geometry2D.clip_polygons(room.outline,cut)
	return paving.size()==1
