extends RefCounted
## Plot zero owns the one-way route; its geometry is independent of the return rooms.
const World = preload("res://floors/floor_world.gd")
const Riser = preload("../mall_room/rules/riser.gd")
const Sample = preload("../morning_room/sample_world.gd")
const Water = preload("../morning_room/session.gd")
var stairs:Riser
var pool:Vector3
var landing:Vector3
var wet := 0
var turning := false
var arrived := false
var carried := {}


class Ascending:
	extends "../mall_room/rules/riser.gd"

	func lane() -> Vector2:
		var half := link.width*.5-RAIL
		return Vector2(-half,half)

	func side_of(across:float) -> float:
		return 1. if absf(across)<lane().y+.1 else 0.

	func treads(side:float,clock:float) -> PackedVector3Array:
		return super.treads(side,clock) if side>0. else PackedVector3Array()


func _init(world:World,first_mall:bool) -> void:
	var link := world.plan.one_way()
	var mid := world.one_way_line()
	if first_mall:
		var run := minf(11.,link.length()-2.6)
		stairs=Ascending.new(link,mid-run*.5,run,0.,(run-2.6)*.44)
	else:
		pool=World.solid(link.along(mid-Sample.FROM_END)[0])
		landing=World.solid(link.along(mid+Sample.FROM_END)[0])


func enclose(world:World) -> void:
	var body := world._body()
	var link := world.plan.one_way()
	var line := link.along(world.one_way_line())
	var turn := atan2(-line[1].y,line[1].x)
	var up := Vector3.UP*World.TALL*.5
	if stairs:
		for side:float in [-1,1]:
			var x := side*(link.width-Riser.RAIL)*.5
			world._box(body,World.solid(stairs.place(stairs.length*.5,x))+up,Vector3(stairs.length,World.TALL,Riser.RAIL),turn)
	else:
		world._box(body,World.solid(line[0])+up,Vector3(.4,World.TALL,link.width),turn)


func reset() -> void:
	wet=0
	turning=false
	arrived=false
	carried.clear()
