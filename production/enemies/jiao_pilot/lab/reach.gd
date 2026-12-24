class_name MuyeReach
extends RefCounted
## Coordinates are measured from Muye to the target centre on the arena floor.
static func minimum(thrust:bool)->float:
	return .10 if thrust else .08
static func reach(thrust:bool,heavy:bool)->float:
	return 1.93 if thrust else (2.05 if heavy else 1.89)

# Near crust at contact height in the BOB edge fixture (world metres).
# The combat query above measures to its centre.
static func visible_reach(thrust:bool,heavy:bool)->float:
	return reach(thrust,heavy)-.473
static func width(forward:float,thrust:bool,heavy:bool)->float:
	if thrust:
		var radius:=.52 # .13 m thrust corridor plus the .39 m training target.
		var cap:=maxf(0.,forward-(reach(true,false)-radius))
		return sqrt(maxf(0.,radius*radius-cap*cap))
	var radius:=reach(false,heavy)
	var half_angle:=deg_to_rad(68. if heavy else 55.)
	return minf(forward*tan(half_angle),sqrt(maxf(0.,radius*radius-forward*forward)))
static func contains(delta:Vector3,axis:Vector3,thrust:bool,heavy:bool)->bool:
	var forward:=delta.dot(axis)
	return forward>=minimum(thrust) and forward<=reach(thrust,heavy) and absf(delta.dot(axis.cross(Vector3.UP)))<=width(forward,thrust,heavy)
