extends Node3D
## The market is above the mall. The edit runs both ways, water always runs forward.
const Scenery = preload("scenery.gd")
const Stop = preload("../dungeon_floor/reception.gd")
const DOOR := Stop.DOOR_Z
const WELL := Stop.WELL_Z
const CHANGE := 5.82
const RISE := 6.62
const LIP := .81
const LAND := 1.51
const OFFSETS := [0.,1.09,2.31,3.34]
const SPOTS := [Vector3(-1.02,0,.02),Vector3(1.92,0,-.74),Vector3(-.17,0,-.77),Vector3(.92,0,.05)]
const Landing = preload("landing.gd")
const Well = preload("well.gd")
var lobby: Landing
var court: Well


func build(river: Scenery,mall: Vector3,market: Vector3) -> void:
	lobby=Landing.new()
	court=Well.new()
	river.mall.add_child(lobby)
	river.market.add_child(court)
	lobby.position=mall+Vector3.BACK*DOOR
	court.position=market+Vector3.BACK*WELL
	lobby.build(river)
	court.build(river)


static func duration(count: int) -> float:
	return RISE+2.90+OFFSETS[count-1]


static func aperture(t: float) -> float:
	return 1.88*(smoothstep(.32,1.16,t)-smoothstep(3.44,4.15,t))


static func darkness(t: float) -> float:
	return smoothstep(5.24,5.68,t)*(1.-smoothstep(5.98,6.42,t))


static func emerge(t: float,i: int) -> float:
	return t-RISE-OFFSETS[i]


static func arrival(mall: bool,i: int) -> Vector3:
	# At the well the first two clear the centre; the lift has parallel lanes.
	return SPOTS[[0,2,3,1][i] if mall else i]


static func well_way(i: int,shore: Vector3,ascending: bool) -> Vector3:
	if not ascending:
		var angle := clampf(atan2(shore.x,shore.z-WELL),-.60,.60)
		return Vector3(sin(angle),0,cos(angle))
	return Vector3([-.48,.48,-.17,.41][i],0,1).normalized()


static func route_point(t: float,i: int,count: int,shore: Vector3,ascending := true) -> Vector3:
	if t<CHANGE:
		var lane := (i-(count-1)*.5)*.86
		# Resolve the lateral offset before the sill, without stopping at a waypoint.
		var local := t-i*.245
		var align := smoothstep(.04+i*.12,1.31+i*.18,t)
		# Meet the sill at a common speed even when starting in the back row.
		var z := bezier_interpolate(shore.z,shore.z,DOOR+.89,DOOR,clampf((local-.1)/1.5,0.,1.))
		if local>1.6:
			var end := DOOR-1.15-.27*(i%2)
			z=bezier_interpolate(DOOR,DOOR-.534,end,end,clampf((local-1.6)/.9,0.,1.))
		return Vector3(lerpf(shore.x,lane,align),0,z)
	var tick := emerge(t,i)
	# The last part of the descent is plumb, not an orbit or a reversed surfacing.
	if tick<LIP:
		var depth := clampf(1.-tick/LIP,0.,1.)
		var drop := depth*(2.42+1.28*depth) if ascending else depth*(2.35+2.04*depth)
		return Vector3(0,.865-drop,WELL)
	var hop := clampf((tick-LIP)/(LAND-LIP),0.,1.)
	var reach := hop*(1.-pow(1.-hop,4.))
	var p := Vector3(0,0,WELL)+well_way(i,shore,ascending)*1.94*reach
	p.y=(1.-hop)*(.865+2.92*hop)
	return p.lerp(shore,smoothstep(1.69,2.59,tick))


func pose(t: float,ascending: bool,count: int,age: float) -> void:
	if t<CHANGE:
		lobby.move(t,aperture(t),ascending)
	else:
		var phase := INF
		for i in count:
			var since := emerge(t,i)-.30 if ascending else .625-emerge(t,i)
			if since>=0.:
				phase=minf(phase,since)
		court.move(phase if phase<1.15 else -1.,age)


func camera(eye: Camera3D,t: float,count: int,wide: Transform3D) -> void:
	var aspect := eye.get_viewport().get_visible_rect().size.aspect()
	var aim: Vector3
	var pitch: float
	var height: float
	var blend: float
	if t<CHANGE:
		var zoom := smoothstep(3.02,4.84,t)
		aim=lobby.position+Vector3(0,lerpf(1.22,1.51,zoom),.23*(1.-zoom))
		pitch=lerpf(.115,0.,zoom)
		height=lerpf(4.48,minf(1.24,2.47/aspect),zoom)
		blend=smoothstep(0.,1.65,t)
	else:
		var pull := smoothstep(RISE-.27,RISE+1.16,t)
		aim=court.position+Vector3(0,lerpf(.23,1.26,pull),.81*pull)
		pitch=lerpf(1.405,.385,pull)
		height=lerpf(1.14,4.76,pull)
		blend=1.-smoothstep(RISE+1.49,duration(count),t)
	var orbit := Basis(Vector3.RIGHT,-pitch)
	eye.transform=wide.interpolate_with(Transform3D(orbit,aim+orbit.z*36.),blend)
	eye.size=lerpf(5.47,height,blend)
