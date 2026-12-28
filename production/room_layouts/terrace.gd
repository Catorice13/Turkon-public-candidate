extends "tea.gd"
## The wet and dry parts of each strip partition the whole cut, including the bends.
const BEND := 4
const ISLES := 5
const TURN := 1.9
const LANE := 3.25
const HALF := 1.8
const ISLAND := 3.3
const BACK := 7.45
const FAR_LANE := BACK-HALF
var origin: Vector2
var decks: Array[Rect2] = []
var pools: Array[Rect2] = []


static func try_fit(plan: Plan,room: Plan.Room,seed_value: int):
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value,room.index,"waterfront"])
	var doors := PackedVector2Array()
	for k in room.links:
		doors.append(plan.links[k].door(room.index)[0])
	for v: int in ([BEND,ISLES] if rng.randi()%2 else [ISLES,BEND]):
		var fit := new()
		fit.variant = v
		for yaw: float in [0.0,PI*.5]:
			fit.axis = yaw
			fit.half_length = (room.bounds.size.y if yaw == 0 else room.bounds.size.x)*.5
			for shift: float in [0.0,-.5,.5,-1.0,1.0,-1.5,1.5]:
				fit.origin = room.center()+Vector2(shift,0).rotated(-yaw)
				fit.center = fit.origin
				if not fit._open_mouths(room,doors):
					continue
				if fit._furnish(plan,room,doors,rng):
					return fit
	return null


func half_width() -> float:
	return 4.6 if variant == BEND else 5.4


func point(x: float,z: float) -> Vector2:
	return origin+Vector2(x,z).rotated(-axis)


func local(at: Vector2) -> Vector2:
	return (at-origin).rotated(axis)


func landing(side: float) -> Vector2:
	return point(side*(half_width()+1.25),side*LANE if variant==BEND else -LANE)


func _furnish(plan: Plan,room: Plan.Room,doors: PackedVector2Array,rng: RandomNumberGenerator) -> bool:
	var w := half_width()
	props.clear()
	decks.clear()
	pools.clear()
	for hand: float in [-1,1]:
		if variant == BEND:
			var look := &"kettle" if hand < 0 else &"tea"
			if not _bank_slot(room,doors,look,hand,-hand,rng):
				return false
		_bank_slot(room,doors,&"jars" if hand>0 else &"freight",hand,hand,rng)
		if variant == ISLES:
			_bank_slot(room,doors,&"jars",hand,-hand,rng)
	if not props.any(func(p): return p is Fragile):
		return false
	if variant == BEND:
		_strip(-w,-TURN,[Vector2(-LANE-HALF,-LANE+HALF)])
		_strip(-TURN,TURN,[Vector2(-LANE-HALF,LANE+HALF)])
		_strip(TURN,w,[Vector2(LANE-HALF,LANE+HALF)])
	else:
		# The benches are fitted against the back parapet, never in the through lanes.
		var canopy := SIZES[&"parasol"] as Vector3
		var table := SIZES[&"tea"] as Vector3
		_fixed(&"parasol",Vector2(rng.randf_range(-.72,.72),-BACK+canopy.z*.5),canopy)
		# End-on bench: a sheltered pocket on either side, 2.84 m in front.
		_fixed(&"tea",Vector2(rng.randf_range(-.16,.16),BACK-table.x*.5),table)
		props[-1].turn -= PI*.5
		var short := [Vector2(-LANE-HALF,-LANE+HALF),Vector2(LANE-HALF,LANE+HALF)]
		_strip(-w,-ISLAND,short)
		_strip(-ISLAND,ISLAND,[Vector2(-BACK,-LANE+HALF),Vector2(LANE-HALF,BACK)])
		_strip(ISLAND,w,[short[0],Vector2(FAR_LANE-HALF,BACK)])
		# The floor pilot must aim for a dry meeting point, not the water between the two islands.
		center = point(0,-LANE)
	return _routes_open(plan,room)


func _bank_slot(room: Plan.Room,doors: PackedVector2Array,look: StringName,hand: float,end: float,rng: RandomNumberGenerator) -> bool:
	var x := hand*(half_width()+3.28)
	for z: float in [4.9,-4.9,0]:
		if _place(room,doors,[look,x,end*z,90],rng,false):
			return true
	return false


func _strip(left: float,right: float,paths: Array) -> void:
	var z := -half_length
	for span: Vector2 in paths:
		_pool(Rect2(left,z,right-left,span.x-z))
		decks.append(Rect2(left,span.x,right-left,span.y-span.x))
		z = span.y
	_pool(Rect2(left,z,right-left,half_length-z))


func _pool(rect: Rect2) -> void:
	pools.append(rect)
	_fixed(&"channel",rect.get_center(),Vector3(rect.size.x,1,rect.size.y))


func _fixed(look: StringName,at: Vector2,size: Vector3) -> void:
	var p := Sheet.Prop.new()
	p.def = Sheet.PropDef.new()
	p.def.look = look
	p.def.size = size
	p.at = point(at.x,at.y)
	p.turn = axis
	props.append(p)
