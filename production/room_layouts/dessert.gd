extends "layout.gd"
## Keep the existing floor and the first of every queue hall. The counter is not a spawn.
const RING := 6
const PAIR := 7
const MOON := 8
const NAMES := ["草莓旋台","双湾冰柜","月牙烘焙"]
const RADIUS := 3.05
const GAP := 1.78
const CAP := 1.15
const ARM := 2.42
const STAGGER := 1.38
const ARC := 4.35
const HALF := .92
const SWEEP := 1.92
const STEPS := 16
const PIVOT := Vector2(0,1.02)
var origin: Vector2
var counter: Array[Sheet.Prop] = []
var flavor: int


static func with_sweets(rules: Sheet.Rules,theme: Sheet.FloorTheme,seed_value: int) -> Sheet:
	var sheet := draft(rules,theme,seed_value)
	if theme.id != &"mall":
		return sheet
	var kept := {}
	var remaining := [RING,PAIR,MOON]
	for room in sheet.plan.rooms:
		if room.kind!=Plan.Kind.FIGHT:
			continue
		var old := sheet.fittings[room.index]
		if "variant" in old and not kept.has(old.variant):
			kept[old.variant] = true
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed_value,room.index,"dessert"])
		var first := rng.randi_range(0,remaining.size()-1)
		for k in remaining.size():
			var fit := new()
			fit.variant = remaining[(first+k)%remaining.size()]
			fit.origin = old.center
			fit.flavor = rng.randi_range(0,5)
			if fit._install(sheet.plan,room,rng):
				fit.encounter = old.encounter
				sheet.fittings[room.index] = fit
				remaining.erase(fit.variant)
				break
		if remaining.is_empty():
			break
	return sheet


func point(p: Vector2) -> Vector2:
	return origin+p.rotated(-axis)


static func arm_center(side: float) -> Vector2:
	return Vector2(GAP+CAP,STAGGER)*side


static func moon(angle: float,r := ARC) -> Vector2:
	return PIVOT+Vector2(sin(angle),-cos(angle))*r


func _install(plan: Plan,room: Plan.Room,rng: RandomNumberGenerator) -> bool:
	var doors := PackedVector2Array()
	for k in room.links:
		doors.append(plan.links[k].door(room.index)[0])
	var turns := [.48,0,-.36,-.73,1.04] if variant==PAIR else [0,-.36,.48,-.73,1.04]
	for offset: float in turns:
		axis = Frame.YAW+offset
		center = point(Vector2(0,RADIUS+1.68) if variant==RING else Vector2.ZERO)
		props.clear()
		counter.clear()
		var slots: Array
		match variant:
			RING:
				_disc(Vector2.ZERO,RADIUS,12)
				slots = [[&"cafe",-6.5,.9,75],[&"promotion",6.48,-.4,-24],
					[&"booth",1.92,-6.48,0],[&"parcel",-3.9,5.94,15]]
			PAIR:
				for hand: float in [-1,1]:
					var at := arm_center(hand)
					_box(at,Vector2(ARM,CAP)*2,PI*.5)
					for end: float in [-1,1]:
						_disc(at+Vector2(0,end*ARM),CAP,6)
				slots = [[&"promotion",4.19,-4.79,-28],[&"cafe",-4.55,4.8,26],
					[&"booth",7.35,1.2,-90],[&"parcel",-7.55,-1,65]]
			MOON:
				var half_angle := SWEEP/STEPS
				for k in STEPS:
					var a := (2*k+1-STEPS)*half_angle
					_box(moon(a),Vector2((ARC+HALF)*tan(half_angle),HALF)*2,-a)
				slots = [[&"cafe",-2.02,5.85,32],[&"promotion",2.42,5.81,-22],
					[&"booth",.33,-7.48,0],[&"parcel",7.94,-1.1,-72]]
		if not _fits(room,doors):
			continue
		# Furniture anchors use the counter origin, not the player's landing beside it.
		var shift := (center-origin).rotated(axis)
		for slot: Array in slots:
			_place(room,doors,[slot[0],slot[1]-shift.x,slot[2]-shift.y,slot[3]],rng,false)
		if props.size()<2 or not props.any(func(p): return p is Fragile):
			continue
		props.append_array(counter)
		if _routes_open(plan,room):
			return true
	return false


func _box(local: Vector2,size: Vector2,yaw: float) -> void:
	var p := Sheet.Prop.new()
	p.def = Sheet.PropDef.new()
	p.def.look = &"patisserie"
	p.def.size = Vector3(size.x,1.0,size.y)
	p.turn = axis+yaw
	p.at = point(local)
	counter.append(p)


func _disc(at: Vector2,r: float,n: int) -> void:
	# Inscribed diameters span neighbouring arc samples; no hollow or square corners.
	var a := PI/(2*n)
	for k in n:
		_box(at,Vector2(cos(a),sin(a))*2*r,k*PI/n)


func _fits(room: Plan.Room,doors: PackedVector2Array) -> bool:
	for p in counter:
		var hull := Footprint.new(p)
		if not Geometry2D.is_point_in_polygon(p.at,room.outline):
			return false
		for i in room.outline.size():
			if hull.gap(room.outline[i-1],room.outline[i])<Sheet.AISLE:
				return false
		for door in doors:
			if hull.distance_to(door)<Sheet.DOOR_CLEAR:
				return false
	return true


func legal(room: Plan.Room,doors: PackedVector2Array,prop: Sheet.Prop) -> bool:
	if not super.legal(room,doors,prop):
		return false
	var hull := Footprint.new(prop)
	# Keep the centre of the cove open even when the two loose stands shift inward.
	if variant==MOON and hull.gap(origin,point(Vector2(0,3.5)))<1.15:
		return false
	if variant==PAIR and hull.gap(point(Vector2(0,-5)),point(Vector2(0,5)))<GAP:
		return false
	for p in counter:
		var edge := Footprint.new(p)
		if hull.gap(edge.a,edge.b)<Sheet.AISLE+edge.radius:
			return false
	return true
