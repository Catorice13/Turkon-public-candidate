extends "layout.gd"
## Local +Z faces the audience. All six sets leave the floor graph untouched.
const Dessert = preload("dessert.gd")
const WINDOW := 15
const TRAIN := 16
const NOOK := 17
const MOON := 18
const TEA := 19
const CINEMA := 20
const NAMES := ["花窗双席","回转长席","折角卡座","纸月首演","云端下午茶","橘光放映厅"]
const FIXTURES := [
	[[&"arbour",-.91,-2.86,0],[&"family",1.21,2.83,180]],
	[[&"sushi",0,-2.68,0],[&"booth",-2.71,2.37,180]],
	[[&"nook",-4.99,-.52,32],[&"nook",0,-4.74,-14],[&"nook",5.08,-.62,-39]],
	[[&"moon_stage",0,-3.04,0],[&"booth",3.84,2.63,160]],
	[[&"tea_stage",-2.46,-2.89,0],[&"tea_stage",2.46,2.89,180]],
	[[&"booth",-3.82,2.84,-158]]
]
const EXTRAS := [
	[[&"cafe",5.63,-2.47,76],[&"parcel",-5.49,2.98,-13]],
	[[&"cafe",2.73,2.77,22],[&"promotion",6.88,1.36,69]],
	[[&"cafe",1.57,3.68,-12],[&"parcel",-4.33,4.47,-41]],
	[[&"promotion",-4.36,2.33,18],[&"parcel",1.05,5.79,15]],
	[[&"parcel",4.58,-3.99,-17],[&"promotion",-4.89,3.38,32]],
	[[&"promotion",3.76,2.59,-14],[&"cafe",.92,5.91,16]]
]
const HUB := Vector2(0,-6.82)
const RADIUS := 5.16
const ARC := 1.04
const SLICES := 15
var edition: int
var balcony: Walls.Wall


static func with_halls(rules: Sheet.Rules,theme: Sheet.FloorTheme,seed_value: int) -> Sheet:
	var sheet := Dessert.with_sweets(rules,theme,seed_value)
	# Published tours are reference floors. A focus jump never changes the draft.
	if theme.id!=&"mall" or seed_value in [7,73]:
		return sheet
	var choices := [WINDOW,TRAIN,NOOK,MOON,TEA,CINEMA]
	var kept := {}
	for room in sheet.plan.rooms:
		if room.kind!=Plan.Kind.FIGHT:
			continue
		var old := sheet.fittings[room.index]
		# Keep the flagship and one patisserie. Rotate the other bays without replacement.
		if "variant" in old and not kept.has(old is Dessert):
			kept[old is Dessert] = true
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed_value,room.index,"concourse"])
		var first := rng.randi_range(0,choices.size()-1)
		for k in choices.size():
			var f := new()
			f.variant = choices[(first+k)%choices.size()]
			f.edition = rng.randi_range(0,7)
			f.center = old.origin if old is Dessert else old.center
			if not f._install(sheet,room,rng):
				continue
			f.encounter = old.encounter
			sheet.fittings[room.index] = f
			choices.erase(f.variant)
			break
		if choices.is_empty():
			break
	return sheet


func point(local: Vector2) -> Vector2:
	return center+local.rotated(-axis)


func local(at: Vector2) -> Vector2:
	return (at-center).rotated(axis)


func title() -> String:
	return ("用餐区" if variant<MOON else "中庭活动台")+" · "+NAMES[variant-WINDOW]


func _install(sheet: Sheet,room: Plan.Room,rng: RandomNumberGenerator) -> bool:
	var doors := PackedVector2Array()
	for k in room.links:
		doors.append(sheet.plan.links[k].door(room.index)[0])
	if variant>=MOON or variant==NOOK:
		var best := 0.0
		for wall: Walls.Wall in sheet.walls[room.index]:
			var length := wall.from.distance_to(wall.to)
			if wall.outward.dot(Vector2.ONE)>-.92 or length<7.2:
				continue
			var depth := float(Walls.FAR)
			for distance in wall.behind:
				depth = minf(depth,distance)
			var score := length+.4*depth-.3*center.distance_to((wall.from+wall.to)*.5)
			if score>best:
				best = score
				balcony = wall
		if balcony==null and variant>=MOON:
			return false
	var off: float = [-.41,.29,-.07,.08,-.51,-.22][variant-WINDOW]
	for offset: float in [off,-off,0,-.73,.84]:
		axis = Frame.YAW+offset
		normal = Vector2.DOWN.rotated(-axis)
		front = point(Vector2(0,-3))
		props.clear()
		var fixed: Array = FIXTURES[variant-WINDOW]
		for slot: Array in fixed:
			if not _place(room,doors,slot,rng,true):
				break
		if props.size()!=fixed.size():
			continue
		if variant==CINEMA and not _fan(room,doors):
			continue
		for slot: Array in EXTRAS[variant-WINDOW]:
			_place(room,doors,slot,rng,false)
		if props.any(func(p): return p is Fragile) and _routes_open(sheet.plan,room):
			return true
	return false


func legal(room: Plan.Room,doors: PackedVector2Array,p: Sheet.Prop) -> bool:
	if not super.legal(room,doors,p):
		return false
	if not p is Fragile:
		return true
	var hull := Footprint.new(p)
	match variant:
		WINDOW: return hull.gap(point(Vector2(-4.5,0)),point(Vector2(4.5,0)))>=1.54
		TRAIN: return hull.gap(point(Vector2(-5.5,-.13)),point(Vector2(5.5,-.13)))>=1.06
		NOOK: return hull.gap(point(Vector2(-2.6,-2.11)),point(Vector2(2.6,-2.11)))>=1.12
		TEA: return hull.gap(point(Vector2(-4.15,1.6)),point(Vector2(4.15,-1.6)))>=1.22
		_: return hull.distance_to(center)>=2.21


static func angle(k: int) -> float:
	return (2*k-SLICES)*ARC/SLICES


func _fan(room: Plan.Room,doors: PackedVector2Array) -> bool:
	# Each slice ends on a chord. The back of the projector masks the common pivot.
	var slices: Array[Sheet.Prop] = []
	var step := ARC/SLICES
	var run := RADIUS*cos(step)
	for k in SLICES:
		var a := angle(k)+step
		var p := Sheet.Prop.new()
		p.def = Sheet.PropDef.new()
		p.def.look = &"auditorium"
		p.def.size = Vector3(run,1,2*RADIUS*sin(step))
		p.turn = axis+a-PI*.5
		p.at = point(HUB+Vector2(sin(a),cos(a))*run*.5)
		if not legal(room,doors,p):
			return false
		slices.append(p)
	props.append_array(slices)
	return true
