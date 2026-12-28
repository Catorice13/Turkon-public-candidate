extends "layouts.gd"
const Strand = preload("../strand.gd")
const Village = preload("../village.gd")


func _initialize() -> void:
	var runs := 100 if "batch" in OS.get_cmdline_user_args() else 55
	for n in range(1,runs+1):
		var sheet := Strand.with_strands(Rules,Dock,n)
		var base := Village.with_streets(Rules,Dock,n)
		var replay := Strand.with_strands(Rules,Dock,n)
		var seen := {}
		var berths: Array[Rect2] = []
		var samples := []
		check(sheet.plan.fingerprint()==base.plan.fingerprint(),"floor changed")
		for room in sheet.plan.rooms:
			var i := room.index
			var f := sheet.fittings[i]
			var old := base.fittings[i]
			var tag := "%d:%d " % [n,i+1]
			check(f.encounter==old.encounter,tag+"encounter")
			if old is Layout and not seen.has(old.variant):
				seen[old.variant] = true
				check(f is Layout and signature(f)==signature(old),tag+"shortcut")
			if f is Layout and f.berth.has_area():
				check(not berths.any(func(b): return b.intersects(f.berth)),tag+"berth")
				berths.append(f.berth)
			if not f is Strand:
				continue
			check(not seen.has(f.variant),tag+"duplicate")
			seen[f.variant] = true
			var again := replay.fittings[i]
			check(again is Strand and signature(f)==signature(again) and f.season==again.season,tag+"replay")
			counted[f.variant] = counted.get(f.variant,0)+1
			ports += room.links.size()
			check(connected(sheet.plan,room,f),tag+"doors")
			check(f.props.any(func(p): return p is Fragile),tag+"breakable")
			for p in f.props:
				check(clearance(p,f.center)>=1.319,tag+"landing")
				for k in room.links:
					check(clearance(p,sheet.plan.links[k].door(i)[0])>=Blueprint.DOOR_CLEAR-.001,tag+"door")
			_check_land(f,room,tag)
			samples.append(["ABC"[f.variant-Strand.SKY],i+1,room.links.size(),room.bounds.size,roundi(rad_to_deg(f.axis))])
		if samples.size()>0:
			print(n," ",samples," prior=",seen.keys())
	for v in [Strand.SKY,Strand.SPINE,Strand.COVE]:
		check(counted.has(v),"missing "+str(v))
	print("STRANDS floors=",runs," rooms=",counted," doors=",ports," failures=",fails)
	quit(int(fails>0))


func _area(p: PackedVector2Array) -> float:
	var total := 0.0
	for i in p.size():
		total += (p[i-1]-p[0]).cross(p[i]-p[0])
	return absf(total)*.5


func _check_land(f: Strand,room: Plan.Room,tag: String) -> void:
	var area := 0.0
	for poly in f.paving:
		area += _area(poly)
		check(not Geometry2D.triangulate_polygon(poly).is_empty(),tag+"triangulation")
	for pool in f.pools:
		area += pool.get_area()
	check(absf(area-_area(room.outline))<.015,tag+"paving area "+str(area-_area(room.outline)))
	var water := f.props.filter(func(p): return p.def.look==&"channel")
	for x in room.bounds.size.x*2:
		for z in room.bounds.size.y*2:
			var at := Vector2(room.bounds.position)+Vector2(x+.47,z+.47)*.5
			if not Geometry2D.is_point_in_polygon(at,room.outline):
				continue
			var dry := f.paving.any(func(poly): return Geometry2D.is_point_in_polygon(at,poly))
			var blocked := water.any(func(p): return clearance(p,at)<.0001)
			check(dry!=blocked,tag+"land != collider "+str(f.local(at)))
