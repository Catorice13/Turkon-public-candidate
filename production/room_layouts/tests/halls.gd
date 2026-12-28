extends "layouts.gd"
const Hall = preload("../concourse.gd")


func _initialize() -> void:
	var runs := 100 if "batch" in OS.get_cmdline_user_args() else 18
	var search := "find" in OS.get_cmdline_user_args()
	for n in range(1,1+(600 if search else runs)):
		var sheet := Hall.with_halls(Rules,Queue,n)
		var base := Blueprint.draft(Rules,Queue,n) if not search else null
		var again := Hall.with_halls(Rules,Queue,n) if not search else null
		var prior := Hall.Dessert.with_sweets(Rules,Queue,n) if not search else null
		var kept := {}
		var found := {}
		var dining := 0
		var stage := 0
		if not search:
			check(base.plan.fingerprint()==sheet.plan.fingerprint(),"changed floor "+str(n))
		for room in sheet.plan.rooms:
			var i := room.index
			var f := sheet.fittings[i]
			var tag := "%d:%d " % [n,i+1]
			if not search:
				check(f.encounter==base.fittings[i].encounter,tag+"encounter")
				var old := prior.fittings[i]
				if "variant" in old and (n in [7,73] or not kept.has(old is Hall.Dessert)):
					check("variant" in f and signature(old)==signature(f),tag+"changed reference layout")
					kept[old is Hall.Dessert] = true
			if not f is Hall:
				continue
			check(not found.has(f.variant),tag+"duplicate")
			found[f.variant] = [i+1,room.links.size(),roundi(rad_to_deg(f.axis))]
			if f.variant>=Hall.MOON:
				stage += 1
			else:
				dining += 1
			if search:
				continue
			var replay := again.fittings[i]
			check(replay is Hall and signature(f)==signature(replay) and f.edition==replay.edition,tag+"replay")
			check(connected(sheet.plan,room,f),tag+"door paths")
			check(f.props.any(func(p): return p is Fragile),tag+"no breakable")
			if f.variant>=Hall.MOON:
				check(f.balcony in sheet.walls[i],tag+"missing atrium")
			for p in f.props:
				check(clearance(p,f.center)>=1.319,tag+"centre")
				for k in room.links:
					check(clearance(p,sheet.plan.links[k].door(i)[0])>=Blueprint.DOOR_CLEAR-.001,tag+"door")
				var half := Vector2(p.def.size.x,p.def.size.z)*.5
				for corner: Vector2 in [Vector2.ONE,-Vector2.ONE,Vector2(-1,1),Vector2(1,-1)]:
					var v := p.at+(corner*half).rotated(-p.turn)
					check(Blueprint.room_to_wall(room,v)>=Blueprint.AISLE-.001,tag+"wall")
					for q in f.props:
						if p==q or (p.def.look==&"auditorium" and q.def.look==p.def.look):
							continue
						check(clearance(q,v)>=Blueprint.AISLE-.001,tag+"aisle")
			counted[f.variant] = counted.get(f.variant,0)+1
			ports += room.links.size()
		if dining==3 or stage==3 or (not search and n<=10):
			print("Seed ",n," ",found)
	if not search:
		for v in range(Hall.WINDOW,Hall.CINEMA+1):
			check(counted.has(v),"missing "+str(v))
		print("HALLS floors=",runs," rooms=",counted," ports=",ports," failures=",fails)
	quit(int(fails>0))
