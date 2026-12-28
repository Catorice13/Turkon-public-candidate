extends SceneTree

func _initialize() -> void:
	var script := load("res://../production/fog_ferry/route.gd") as GDScript
	if not script or not script.can_instantiate():
		printerr("Missing quayside route controller")
		quit(1)
		return
	var failures := 0
	var pairs := {}
	for count in range(1,5):
		for lift in [false,true]:
			for back in [false,true]:
				var r = script.new()
				r.setup(back,lift,count)
				for trip in 3:
					var before: bool = r.mall
					r.interact(false)
					failures+=int(r.state!=r.WALK)
					r.interact(true)
					failures+=int(r.state!=r.TALK)
					r.cancel()
					failures+=int(r.state!=r.WALK or r.mall!=before)
					r.interact(true)
					r.interact(true)
					failures+=int(r.state!=r.TRAVEL)
					r.cancel()
					r.interact(true)
					failures+=int(r.state!=r.TRAVEL or r.mall!=before)
					failures+=int(r.seats.size()!=count or r.lift!=lift)
					if not lift:
						failures+=int(r.seats.count(0)>2 or r.seats.count(1)>2)
						failures+=int(count>1 and not r.seats.has(1))
						if count==3:
							pairs[r.seats.find(1)]=true
					r.arrive()
					r.arrive()
					failures+=int(r.mall==before or r.state!=r.WALK)
	print("Quayside: 48 departures, cancellations and repeat arrivals, failures=",failures," solo seats sampled=",pairs.keys())
	quit(int(failures!=0))
