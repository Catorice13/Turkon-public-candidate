extends SceneTree
## Exercise real physics and gates using the existing tour pilot with extra health.
const Kit = preload("../../dungeon_floor/tests/kit.gd")
const Preview = preload("../preview.gd")
var kit := Kit.new(self)


func _initialize() -> void:
	await process_frame
	var scene: Preview = load("res://../production/room_layouts/preview.tscn").instantiate()
	scene.live = false
	scene.crossing.least_seconds = 0
	root.add_child(scene)
	scene.set_physics_process(false)
	while scene.crossing.busy or not scene.curtain.opened():
		await process_frame
	var session := scene.dungeon
	var world := scene.world
	if scene.scenery is Preview.Dock:
		check_cargo(scene.scenery)
	var fighters := session.battle.fighters
	var body := Kit.BODY.duplicate()
	body.max_hp = 100000
	for fighter in fighters:
		fighter.def = body
		fighter.hp = 100000
	var pilots := kit.pilots(fighters.size(),Kit.FloorPilot.Style.TOUR)
	var off := 0
	var wet := 0
	var terrace: Preview.Terrace = session.bridge as Preview.Terrace
	var shores := world.sheet.fittings.filter(func(f): return f is Preview.Strand and not f.pools.is_empty())
	var parts := 0
	for group in world.parts.values():
		parts += group.size()
	kit.expect(parts > 0 and parts == scene.scenery._breaks._pieces.size(),"one model per breakable collider")
	if "halls" in OS.get_cmdline_user_args():
		for v in range(Preview.Hall.WINDOW,Preview.Hall.CINEMA+1):
			kit.expect(scene.find_room(v)>=0,"seed includes "+Preview.Hall.NAMES[v-Preview.Hall.WINDOW])
	else:
		for i in 3:
			kit.expect(scene.find_room(i) >= 0,"seed includes "+"ABC"[i])
	for t in 60*600:
		await physics_frame
		session.step(fighters.map(func(f): return pilots[f.slot].drive(session,f,t)))
		if t%3600 == 0:
			print("t=",t/60," rooms=",session.seen_rooms.keys()," dest=",pilots[0].target,
				" fighting=",session.fighting()," team=",fighters.map(func(f): return f.global_position),
				" foes=",session.battle.foes.map(func(f): return [f.global_position,f.hp]))
		if not kit.grounded(session):
			if off<3:
				print("OFF t=",t," team=",fighters.map(func(f): return f.global_position)," seen=",session.seen_rooms.keys())
				for f in fighters:
					var at := Vector2(f.global_position.x,f.global_position.z)
					if world.plan.room_at(at)<0 and world.plan.link_at(at)<0:
						for room in world.plan.rooms:
							if Rect2(room.bounds).grow(.2).has_point(at):
								print("slot=",f.slot," at=",at," outline=",room.outline," nearby=",
									world.plan.room_at(at+Vector2(.0001,0)),"/",world.plan.room_at(at-Vector2(.0001,0)))
			off += 1
		if terrace:
			for f in fighters:
				var at := terrace.local(Vector2(f.global_position.x,f.global_position.z))
				if terrace.pools.any(func(r): return r.has_point(at)):
					wet += 1
		for shore: Preview.Strand in shores:
			for fighter in fighters:
				var at := Vector2(fighter.global_position.x,fighter.global_position.z)
				if at.distance_squared_to(shore.center)>144:
					continue
				for p in shore.props:
					if p.def.look==&"channel" and Rect2(-.5*Vector2(p.def.size.x,p.def.size.z),Vector2(p.def.size.x,p.def.size.z)).has_point((at-p.at).rotated(p.turn)):
						wet += 1
						break
		if session.left:
			break
	kit.expect(off == 0,"players on ground (%d frames outside)" % off)
	if terrace or not shores.is_empty():
		kit.expect(wet == 0,"never entered the water")
	kit.expect(session.seen_rooms.size() == world.plan.rooms.size(),"tour %d/%d" % [session.seen_rooms.size(),world.plan.rooms.size()])
	kit.expect(session.left,"cleared and exited")
	scene.queue_free()
	await process_frame
	await process_frame
	kit.finish("layout tour")


func check_cargo(dock: Preview.Dock) -> void:
	var size: Vector3 = Preview.Layout.SIZES[&"sled"]
	var bounds := AABB(Vector3(-size.x*.5,0,-size.z*.5),size)
	for v in 3:
		var shape := Preview.Dock.Shape.new()
		dock._sled(shape,v)
		var mesh := shape.mesh()
		var triangles := mesh.surface_get_array_len(0)/3
		print("Cargo ","ABC"[v]," ",mesh.get_aabb()," faces=",triangles)
		kit.expect(bounds.grow(.001).encloses(mesh.get_aabb()),"cargo fits sled "+"ABC"[v])
		kit.expect(triangles <= 5000,"cargo mesh budget "+"ABC"[v])
