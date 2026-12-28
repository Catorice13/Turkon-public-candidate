extends SceneTree

func _initialize() -> void:
	var lift = load("res://../production/fog_ferry/lift.gd").new()
	if not lift.has_method("route_point"):
		printerr("Missing independent door and well paths")
		lift.free()
		quit(1)
		return
	var failures := 0
	for count in range(1,5):
		var closest := INF
		var pair := Vector3.ZERO
		var last_gate := -1.
		var last_head := -1.
		var rim := INF
		var peak := 0.
		for slot in count:
			var door := -1.
			var head := -1.
			for frame in range(1,ceili(lift.duration(count)*60.)):
				var t := frame/60.
				var p: Vector3 = lift.route_point(t,slot,count,lift.arrival(t<lift.CHANGE,slot))
				for other in slot:
					var q: Vector3 = lift.route_point(t,other,count,lift.arrival(t<lift.CHANGE,other))
					if minf(p.y,q.y)>-.7:
						if p.distance_to(q)<closest:
							closest=p.distance_to(q)
							pair=Vector3(slot,other,t)
						failures+=int(p.distance_to(q)<.53)
				if t<lift.CHANGE:
					if absf(p.z-lift.DOOR)<.22:
						if door<0.:
							door=t
						failures+=int(lift.aperture(t)<absf(p.x)+.23)
				else:
					if p.y>-.7 and head<0.:
						head=t
					var r := Vector2(p.x,p.z-lift.WELL).length()
					if r>.59 and r<1.23:
						rim=minf(rim,p.y)
						failures+=int(p.y<.94)
					peak=maxf(peak,p.y)
					var down: Vector3 = lift.route_point(t,slot,count,lift.arrival(false,slot),false)
					if down.y<.81 and lift.emerge(t,slot)<lift.LIP:
						failures+=int(Vector2(down.x,down.z-lift.WELL).length()>.001)
				failures+=int(not p.is_finite())
			print("slot ",slot," door ",door," delta ",door-last_gate," head ",head)
			failures+=int(door-last_gate<.12 or head-last_head<.85)
			last_gate=door
			last_head=head
		failures+=int(lift.darkness(lift.CHANGE)<.999)
		print("rim=",rim," peak=",peak)
		failures+=int(peak>1.26)
		if count>1:
			print("party=",count," closest=",closest," at (slots, t)=",pair)
	print("SHAFT 1-4: threshold, stagger, rim clearance and cover failures=",failures)
	lift.free()
	quit(int(failures!=0))
