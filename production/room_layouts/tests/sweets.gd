extends "layouts.gd"
const Dessert = preload("../dessert.gd")


func _initialize() -> void:
	var runs := 100 if "batch" in OS.get_cmdline_user_args() else 16
	for seed_value in range(1,runs+1):
		var sheet := Dessert.with_sweets(Rules,Queue,seed_value)
		var old := Layout.draft(Rules,Queue,seed_value)
		var replay := Dessert.with_sweets(Rules,Queue,seed_value)
		check(sheet.plan.fingerprint()==old.plan.fingerprint(),"changed graph")
		var seen := {}
		var samples := []
		for room in sheet.plan.rooms:
			var f := sheet.fittings[room.index]
			var base := old.fittings[room.index]
			check(f.encounter==base.encounter,"changed encounter")
			if base is Layout and not seen.has(base.variant):
				seen[base.variant] = true
				check(f is Layout and signature(f)==signature(base),"lost queue shortcut")
			if not f is Dessert:
				continue
			var id := "%d:%d %s" % [seed_value,room.index+1,Dessert.NAMES[f.variant-6]]
			check(signature(f)==signature(replay.fittings[room.index]),id+" repeat")
			check(not seen.has(f.variant),id+" duplicate variant")
			seen[f.variant] = true
			counted[f.variant] = counted.get(f.variant,0)+1
			ports += room.links.size()
			check(connected(sheet.plan,room,f),id+" disconnected")
			check(f.props.any(func(p): return p is Fragile),id+" missing breakable")
			for p in f.props:
				for k in room.links:
					check(clearance(p,sheet.plan.links[k].door(room.index)[0])>=Blueprint.DOOR_CLEAR-.001,id+" blocked door")
				check(clearance(p,f.center)>1.31,id+" blocked focus")
			var path: AStarGrid2D = f._walk_grid(room)
			var markers: Array
			match f.variant:
				Dessert.RING: markers = [Vector2(0,-4.5),Vector2(-4.5,0),Vector2(4.5,0)]
				Dessert.PAIR: markers = [Vector2(0,-5),Vector2(0,5),Vector2(-5.35,-1),Vector2(5.35,1)]
				Dessert.MOON: markers = [Vector2(0,3.2),Vector2(0,-5.7),Vector2(-6.52,1),Vector2(6.52,1)]
			for m: Vector2 in markers:
				var goal := Vector2i((f.point(m)*2).round())
				check(not path.get_id_path(Vector2i((f.center*2).round()),goal).is_empty(),id+" flank "+str(m))
			samples.append([room.index+1,f.variant,room.links.size(),roundi(rad_to_deg(f.axis)),f.props.size()-f.counter.size()])
		if samples.size()==3 or seed_value==7:
			print("Seed ",seed_value," ",samples)
	for v in [6,7,8]:
		check(counted.has(v),"missing variant "+str(v))
	print("SWEETS floors=",runs," variants=",counted," ports=",ports," failures=",fails)
	quit(int(fails>0))
