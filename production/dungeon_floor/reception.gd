extends RefCounted
## Local X runs along the old SECRET entrance. Local +Z always faces the camera.
const World = preload("res://floors/floor_world.gd")
const Plan = World.Plan
const HALF := 5.2
const THROAT := 2.4
const EDGE := HALF+THROAT
const BACK := -4.15
const FRONT := 3.85
const SHORE := Vector3(1.13,0,.10)
const LOBBY := Vector3(0,0,-.17)
const DOOR_Z := -2.38
const WELL_Z := -2.54
const BERTH := SHORE.z+.7985
const CAR := LOBBY.z+DOOR_Z
const WELL := Vector2(LOBBY.x,LOBBY.z+WELL_Z)
var gate := SHORE
var attendant := Vector3.ZERO
var room: int
var frame: Transform3D
var mouth: float
var half_door: float
var yard: Rect2
var hall: Rect2


func _init(plan:Plan,endpoint:int) -> void:
	room=endpoint
	var door := plan.secret().door(room)
	var inward := World.solid(door[1])
	var axes := Basis.IDENTITY if absf(inward.x)>.5 else Basis(Vector3.UP,PI*.5)
	frame=Transform3D(axes,World.solid(door[0])-inward*EDGE)
	mouth=signf(axes.x.dot(inward))
	half_door=plan.door_width*.5
	yard=rect(-HALF,BACK,HALF,FRONT)
	hall=rect(mouth*HALF,-half_door,mouth*EDGE,half_door)


func at(x:float,z:float) -> Vector3:
	return frame*Vector3(x,0,z)


func rect(x0:float,z0:float,x1:float,z1:float) -> Rect2:
	var a := at(x0,z0)
	var b := at(x1,z1)
	return Rect2(Vector2(a.x,a.z),Vector2(b.x-a.x,b.z-a.z)).abs()


func contains(point:Vector3) -> bool:
	var p := frame.inverse()*point
	var x := p.x*mouth
	return (absf(x)<=HALF and p.z>=BACK and p.z<=FRONT) or (x>=HALF and x<=EDGE and absf(p.z)<=half_door)


func clerk() -> Vector3:
	return frame*attendant


static func guide_offset(lift:bool,mall:bool) -> Vector3:
	return Vector3(-2.39 if mall else -2.03,0,-.59) if lift else Vector3(-1.78,0,-.95)


func locate(lift:bool,mall:bool) -> void:
	gate=LOBBY if lift else SHORE
	attendant=gate+guide_offset(lift,mall)


func from_stage(origin:Vector3) -> Transform3D:
	return frame*Transform3D(Basis.IDENTITY,gate-origin)


func arrival(i:int,count:int) -> Vector3:
	var column:int=[1,0,3,2][i] if count==4 else i
	return at(attendant.x+(column-(count-1)*.5)*.92,.14)


static func fits(plan:Plan) -> bool:
	# Both theme orders use one uninterrupted run for the outward crossing.
	var one := plan.one_way()
	if one.points.size()!=2 or one.length()<9.:
		return false
	var link := plan.secret()
	var docks := [new(plan,link.a),new(plan,link.b)]
	if docks[0].yard.grow(1.).intersects(docks[1].yard.grow(1.)):
		return false
	for dock in docks:
		var lot: Rect2 = dock.yard.grow(1.95)
		if lot.intersects(docks[1 if dock==docks[0] else 0].hall):
			return false
		for r in plan.rooms:
			if lot.intersects(Rect2(r.bounds)):
				return false
		for road in plan.links:
			if road!=link:
				for i in road.points.size()-1:
					if lot.intersects(Rect2(Plan.lane_rect(road,i))):
						return false
	return true


static func layout_seed(rules:World.Blueprint.Rules,seed_value:int) -> int:
	# Keep the regular generator and the same choice for both theme orders.
	for attempt in 256:
		var candidate := seed_value if not attempt else hash([seed_value,"receptions",attempt])
		if fits(World.Blueprint.Maker.make(rules,candidate)):
			return candidate
	# Never ship an unchecked map if a seed's first batch has no viable site.
	const VERIFIED_LAYOUT := 78824763
	assert(fits(World.Blueprint.Maker.make(rules,VERIFIED_LAYOUT)))
	return VERIFIED_LAYOUT


func enclose(world:World,lift:bool,mall:bool) -> void:
	var body := world._body()
	var last := FRONT if lift else BERTH
	var first := BACK
	if mall and lift:
		first=CAR+.49
	# A single physical opening, facing back into the original dungeon room.
	var wall := func(x:float,z:float,w:float,d:float) -> void:
		world._box(body,at(x,z)+Vector3.UP*World.TALL*.5,Vector3(w,World.TALL,d),frame.basis.get_euler().y)
	wall.call(0.,first-.16,2.*HALF+.64,.32)
	if lift:
		wall.call(0.,last+.16,2.*HALF+.64,.32)
	else:
		# Beside the waterfront the entrance widens out to the full door.
		wall.call(-mouth*.61,last+.16,2.*HALF-.58,.32)
		wall.call(mouth*4.14,(half_door+last)*.5,.32,half_door-last)
		wall.call(mouth*4.75,half_door+.16,1.22,.32)
	wall.call(-mouth*(HALF+.16),(first+last)*.5,.32,last-first)
	for sign_z:float in [-1.,1.]:
		var edge := first if sign_z<0 else last
		if absf(edge)>half_door:
			wall.call(mouth*(HALF+.16),(edge+half_door*sign_z)*.5,.32,absf(edge)-half_door)
		wall.call(mouth*(HALF+THROAT*.5),sign_z*(half_door+.16),THROAT,.32)
	wall.call(attendant.x,attendant.z,.63,.54)
	if not lift:
		wall.call(-2.64,-2.91,2.97,1.68)
		wall.call(2.48,-2.94,3.18,1.76)
	elif mall:
		for side:float in [-1,1]:
			wall.call(4.21*side,CAR+1.24,.82,.82)
	else:
		wall.call(WELL.x,WELL.y,2.47,2.32)
		wall.call(WELL.x+1.86,WELL.y,1.22,2.58)
		wall.call(-3.91,-1.49,1.15,.69)
