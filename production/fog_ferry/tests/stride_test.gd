extends SceneTree
## Exercise the preview's actual actor, not just the distance covered by the path.
const Crossing = preload("../crossing.gd")
const Moves = preload("res://players/look/muye_moves.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures := 0
	for fps: int in [30,60,144,300]:
		var scene := Crossing.new()
		root.add_child(scene)
		scene.eye=scene.stage.eye
		scene.add_child(scene.stage)
		scene.stage.add_child(scene.eye)
		scene.add_child(scene.sound)
		scene.add_child(scene.hud)
		var rider := Crossing.Take.new()
		scene.add_child(rider)
		rider.add_child(rider.eye)
		scene.people.append(rider)
		rider.setup_rider(0,false)
		var moves := rider.actor.performer as Moves
		var dt := 1./fps
		var p := Crossing.gate(false)
		rider.fighter.position=p
		var worst := 0.
		var double_drag := 0.
		var walked := 0
		var missing := 0
		var lead := [0.,0.]
		for frame in range(-fps/2,3*fps):
			var t := frame*dt
			var way := Vector3.LEFT if t<1. else (Vector3.RIGHT if t<1.75 else Vector3.FORWARD)
			var speed := 0. if t<0. or t>=2.5 else (2.6 if t<1.75 else 1.6)
			p+=way*speed*dt
			scene._ground(0,p,way,dt)
			if speed>0.:
				walked+=1
				missing+=int(moves._tread!=Moves.Tread.RUN)
				var front := -INF
				for i in 2:
					var step := (moves.pose.ankle[i]-moves.pose.hips.origin).dot(way)
					worst=maxf(worst,-step)
					front=maxf(step,front)
					lead[i]=maxf(lead[i],step)
				double_drag=maxf(double_drag,-front)
			elif t>2.9:
				failures+=int(moves._tread!=Moves.Tread.STEP)
		print("Stride ",fps,"Hz missed=",missing,"/",walked," rear=",worst," both behind=",double_drag," lead=",lead)
		failures+=int(missing>walked*.03 or double_drag>.22 or minf(lead[0],lead[1])<.12)
		scene.free()
	print("STRIDE failures=",failures)
	quit(int(failures!=0))
