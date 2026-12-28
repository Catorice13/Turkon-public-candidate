extends SceneTree

const Crossing = preload("../crossing.gd")


func _initialize() -> void:
	var scene := Crossing.new()
	scene.second=Node3D.new()
	scene.add_child(scene.second)
	scene.add_child(scene.hud)
	scene.hud.add_child(scene.hud.notice)
	scene.add_child(scene.sound)
	scene.add_child(scene.stage)
	scene.stage.add_child(scene.stage.eye)
	for i in 3:
		var rider := Crossing.Take.new()
		scene.add_child(rider)
		rider.add_child(rider.eye)
		scene.people.append(rider)
		scene.starts.append(Crossing.gate(false)+Vector3([-.58,2.1,1.14][i],0,-1.16*(i/2)))
	var start := scene.starts.duplicate()
	var failures := 0
	for first in 3:
		scene.starts=start.duplicate()
		scene.before=false
		failures+=_check(scene,first)
		var landing: Array[Vector3]=[]
		for i in 3:
			landing.append(scene.quay_spot(i))
		landing[0].x=minf(landing[0].x,Crossing.gate(true).x-.55)
		scene.before=true
		scene.starts=landing
		for next in 3:
			failures+=_check(scene,next)
	scene.free()
	print("BERTHS 3 starts and 9 returns failures=",failures)
	quit(int(failures!=0))


func _check(scene: Crossing,solo: int) -> int:
	scene.route.seats=[0,0,0]
	scene.route.seats[solo]=1
	scene._assign_boats()
	var gap := INF
	var at := Vector3.ZERO
	for frame in range(242):
		for i in 3:
			for j in i:
				var d := scene._departure(i,frame/60.).distance_to(scene._departure(j,frame/60.))
				if d<gap:
					gap=d
					at=Vector3(frame,i,j)
	if gap<.53:
		print("gap=",gap," at=",at," seats=",scene.route.seats," start=",scene.starts)
	return int(gap<.53 or scene.route.seats.count(scene.route.seats[solo])!=1)
