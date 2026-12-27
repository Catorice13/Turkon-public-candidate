extends "layouts.gd"
## Independent negative check: close the deck and no interior path may connect the banks.
const Tea = preload("../tea.gd")
var bridges := 0


func _initialize() -> void:
	var count := 100 if "batch" in OS.get_cmdline_user_args() else 12
	for n in range(1,count+1):
		var sheet := Tea.with_bridge(Rules,Dock,n)
		var before := Layout.draft(Rules,Dock,n)
		check(sheet.plan.fingerprint()==before.plan.fingerprint(),"changed floor")
		for room in sheet.plan.rooms:
			var f := sheet.fittings[room.index]
			var old := before.fittings[room.index]
			check(f.encounter==old.encounter,"changed encounter")
			if not f is Tea:
				if old is Layout:
					check(signature(f)==signature(old),"changed dock")
				continue
			bridges += 1
			ports += room.links.size()
			var id := "seed=%d room=%d" % [n,room.index+1]
			var again := Tea.with_bridge(Rules,Dock,n)
			check(signature(f)==signature(again.fittings[room.index]),id+" replay")
			check(connected(sheet.plan,room,f),id+" not connected")
			var public_banks := {}
			for k in room.links:
				var door := sheet.plan.links[k].door(room.index)
				if sheet.plan.links[k].way == Plan.Way.OPEN:
					public_banks[signf(f.local(door[0]).x)] = true
				for prop in f.props:
					check(clearance(prop,door[0]) >= Blueprint.DOOR_CLEAR-.001,id+" door")
			# Even without furniture or breakables, closing just the span must cut the room.
			f.props = f.props.filter(func(p): return p.def.look==&"channel")
			var landing: Vector2 = f.point(-Tea.LANDING,0)
			check(f.props.size()==2,id+" water boxes")
			var closed := Blueprint.Prop.new()
			closed.def = Blueprint.PropDef.new()
			closed.def.size = Vector3(Tea.HALF_RIVER*2,1,Tea.HALF_PATH*2)
			closed.turn = f.axis
			closed.at = f.center
			f.center = landing
			check(connected(sheet.plan,room,f),id+" bank already disconnected")
			f.props.append(closed)
			check(not connected(sheet.plan,room,f),id+" bypass")
			print(id," size=",room.bounds.size," ports=",room.links.size()," angle=",rad_to_deg(f.axis),
				" old=",old.variant if old is Layout else -1," public banks=",public_banks.size())
	check(bridges>0,"no eligible room")
	print("RIVER floors=",count," bridges=",bridges," ports=",ports," failures=",fails)
	quit(int(fails>0))
