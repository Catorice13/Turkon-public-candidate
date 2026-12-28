extends "layouts.gd"
## Test the playable floor and independently close each crossing with a temporary blocker.
const Tea = preload("../tea.gd")
const Terrace = preload("../terrace.gd")


func _initialize() -> void:
	var runs := 100 if "batch" in OS.get_cmdline_user_args() else 32
	for n in range(1,runs+1):
		var sheet := Tea.with_bridge(Rules,Dock,n,Terrace.try_fit)
		var base := Layout.draft(Rules,Dock,n)
		check(sheet.plan.fingerprint()==base.plan.fingerprint(),"changed floor")
		var seen := {}
		var picked := 0
		for room in sheet.plan.rooms:
			var fit := sheet.fittings[room.index]
			var old := base.fittings[room.index]
			check(fit.encounter==old.encounter,"changed encounter")
			if old is Layout and not seen.has(old.variant):
				seen[old.variant] = true
				check(fit is Layout and signature(fit)==signature(old),"lost dock shortcut")
			if not fit is Tea:
				continue
			picked += 1
			var id := "seed=%d room=%d" % [n,room.index+1]
			counted[fit.variant] = counted.get(fit.variant,0)+1
			if n in [7,78]:
				check(fit.variant==3 and room.index==8,id+" bridge shortcut")
			if not fit is Terrace:
				continue
			ports += room.links.size()
			print(id," ",Tea.NAMES[fit.variant-3]," size=",room.bounds.size," ports=",room.links.size(),
				" yaw=",rad_to_deg(fit.axis)," covers=",fit.props.size()-fit.pools.size()," docks=",seen.keys())
			var again := Tea.with_bridge(Rules,Dock,n,Terrace.try_fit)
			check(signature(fit)==signature(again.fittings[room.index]),id+" replay")
			check(fit.props.any(func(p): return p is Fragile),id+" breakables")
			check(connected(sheet.plan,room,fit),id+" intact routes")
			for k in room.links:
				var door := sheet.plan.links[k].door(room.index)
				for p in fit.props:
					check(clearance(p,door[0])>=Blueprint.DOOR_CLEAR-.001,id+" door")
			check_partition(fit,id)
			check_paths(sheet.plan,room,fit,id)
		check(picked<=1,"multiple channels")
		if n in [7,78]:
			check(picked==1,"lost bridge")
	for v in [3,4,5]:
		check(counted.has(v),"missing "+str(v))
	print("TERRACES floors=",runs," variants=",counted," new ports=",ports," failures=",fails)
	quit(int(fails>0))


func check_partition(f: Terrace,id: String) -> void:
	var area := 0.0
	var rects := f.decks+f.pools
	for i in rects.size():
		var rect := rects[i]
		area += rect.get_area()
		for j in i:
			var other := rects[j]
			check(rect.intersection(other).get_area()<.001,id+" overlapping surfaces")
	check(absf(area-4*f.half_width()*f.half_length)<.01,id+" gaps")


func check_paths(plan: Plan,room: Plan.Room,f: Terrace,id: String) -> void:
	var intact := f.props.duplicate()
	if f.variant == Terrace.BEND:
		# No furniture is needed to force both turns. Seal the centre or either mouth.
		for x: float in [-3,0,3]:
			f.props = intact.filter(func(p): return p.def.look==&"channel")
			var z := signf(x)*Terrace.LANE
			var size := Vector3(.6,1,3.6) if x else Vector3(3.8,1,.6)
			f._fixed(&"cut",Vector2(x,z),size)
			f.center = f.landing(-1)
			check(not connected(plan,room,f),id+" bend bypass")
	else:
		for side: float in [-1,1]:
			f.props = intact.duplicate()
			f.center = f.landing(-1)
			f._fixed(&"cut",Vector2(0,side*4.45),Vector3(.6,1,6))
			check(connected(plan,room,f),id+" single island blocked")
		f.props = intact.filter(func(p): return p.def.look==&"channel")
		for side: float in [-1,1]:
			f._fixed(&"cut",Vector2(0,side*4.45),Vector3(.6,1,6))
		check(not connected(plan,room,f),id+" hidden third crossing")
