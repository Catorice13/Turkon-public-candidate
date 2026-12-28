extends "layouts.gd"
const Village = preload("../village.gd")
const Tea = preload("../tea.gd")
const Terrace = preload("../terrace.gd")


func _initialize() -> void:
	var runs := 100 if "batch" in OS.get_cmdline_user_args() else 20
	for n in range(1,runs+1):
		var sheet := Village.with_streets(Rules,Dock,n)
		var old := Tea.with_bridge(Rules,Dock,n,Terrace.try_fit)
		var replay := Village.with_streets(Rules,Dock,n)
		var seen := {}
		var samples := []
		var berths: Array[Rect2] = []
		check(sheet.plan.fingerprint()==old.plan.fingerprint(),"floor changed")
		for room in sheet.plan.rooms:
			var i := room.index
			var f := sheet.fittings[i]
			var base := old.fittings[i]
			var tag := "%d:%d " % [n,i+1]
			check(f.encounter==base.encounter,tag+"encounter")
			if base is Layout and not seen.has(base.variant):
				seen[base.variant] = true
				check(f is Layout and signature(f)==signature(base),tag+"lost prior shortcut")
			if f is Layout and f.berth.has_area():
				check(not berths.any(func(b): return b.intersects(f.berth)),tag+"overlapping berths")
				berths.append(f.berth)
			if not f is Village:
				continue
			check(not seen.has(f.variant),tag+"duplicate street")
			seen[f.variant] = true
			var second := replay.fittings[i]
			check(second is Village and signature(f)==signature(second) and f.harvest==second.harvest,tag+"replay")
			counted[f.variant] = counted.get(f.variant,0)+1
			ports += room.links.size()
			check(connected(sheet.plan,room,f),tag+"disconnected")
			check(f.props.any(func(p): return p is Fragile),tag+"no breakables")
			for p in f.props:
				check(clearance(p,f.center)>=1.319,tag+"spawn")
				for k in room.links:
					check(clearance(p,sheet.plan.links[k].door(i)[0])>=Blueprint.DOOR_CLEAR-.001,tag+"door")
				var half := Vector2(p.def.size.x,p.def.size.z)*.5
				for corner: Vector2 in [Vector2.ONE,-Vector2.ONE,Vector2(-1,1),Vector2(1,-1)]:
					var at := p.at+(corner*half).rotated(-p.turn)
					check(Blueprint.room_to_wall(room,at)>=Blueprint.AISLE-.001,tag+"wall")
					for q in f.props:
						if p==q or (p.def.look in [&"soy_mill",&"strainer"] and q.def.look in [&"soy_mill",&"strainer"]):
							continue
						check(clearance(q,at)>=Blueprint.AISLE-.001,tag+"aisle")
			samples.append([i+1,"ABC"[f.variant-Village.ALLEY],room.links.size(),roundi(rad_to_deg(f.axis)),f.props.size()])
		if samples.size()>=3 or n<18:
			print(n," ",samples)
	for v in [9,10,11]:
		check(counted.has(v),"missing street "+str(v))
	print("STREETS floors=",runs," samples=",counted," ports=",ports," failures=",fails)
	quit(int(fails>0))
