extends SceneTree
## The first take is a cleared room; the second uses its original encounter.
const Preview = preload("../preview.gd")
const Tea = preload("../tea.gd")
const Kit = preload("../../whitebox_room/tests/kit.gd")
const Driver = preload("lanes.gd").Driver
const Pilot = preload("../../dungeon_floor/pilot.gd")
const World = preload("res://floors/floor_world.gd")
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
	var index := scene.find_room(scene.dungeon.bridge.variant) if scene.dungeon.bridge else -1
	if index < 0:
		quit(1)
		return
	scene.hud.hide()
	var session := scene.dungeon
	var arena: Kit.Session.BattleRoom = scene.world.battle_rooms[index]
	var fit: Tea = scene.world.sheet.fittings[index]
	var frame := Transform3D(Basis(Vector3.UP,fit.axis),World.solid(fit.point(0,0)))
	var hero := session.battle.fighters[0]
	var driver := Driver.new()
	for combat: bool in [false,true]:
		session.restart()
		scene._react()
		scene.pilots.assign([driver])
		if not combat:
			arena.phase = arena.Phase.CLEARED
		if fit is Preview.Terrace:
			await waterfront(scene,driver,fit,frame,combat)
			continue
		var start := Vector3(-Tea.LANDING,0,0 if combat else 3.1)
		hero.relocate(frame*start,0)
		scene.actors[0].snap()
		scene.camera.fighting = false
		scene.camera.mix = 0
		scene.camera.snap()
		var hit := false
		var on_deck := false
		var crossed := false
		for t in range(-18,420):
			await physics_frame
			if t==0:
				print("TAKE ",int(combat)," ",Engine.get_frames_drawn())
			var where := frame.affine_inverse()*hero.global_position
			var goal := start
			if not combat:
				if t>=8:
					goal.x = -2.25
				if t>=57:
					goal = Vector3(-3.61,0,.12)
				if t>=141:
					goal = Vector3(4.72,0,.12)
				if t>=326:
					goal = Vector3(4.72,0,-2.9)
			elif t>=0:
				goal = Vector3(4.1,0,0)
			driver.command = kit.frame(frame.basis*(goal-where)*6)
			if combat and t==69:
				driver.command.dodge = true
			if combat and t==126:
				scene.pilots.assign([Pilot.new()])
			scene.advance()
			hit = hit or session.battle.events.any(func(e): return e.kind==&"hit")
			on_deck = on_deck or (absf(where.x)<.5 and absf(where.z)<Tea.HALF_PATH)
			crossed = crossed or where.x>Tea.HALF_RIVER
		kit.expect(on_deck,"reached bridge centre")
		kit.expect(crossed if not combat else hit,"crossing" if not combat else "combat contact")
	session.restart()
	scene._react()
	scene.queue_free()
	await process_frame
	await process_frame
	kit.finish("tea film")


func waterfront(scene: Preview,driver: Driver,fit: Preview.Terrace,frame: Transform3D,combat: bool) -> void:
	var hero := scene.dungeon.battle.fighters[0]
	var bend := fit.variant==Preview.Terrace.BEND
	var bank := fit.half_width()+1.25
	var lane := Preview.Terrace.LANE
	var far := Preview.Terrace.FAR_LANE
	var start := Vector3(-bank,0,-lane)
	var route := [Vector3(0,0,-lane),Vector3(0,0,lane),Vector3(bank,0,lane)] if bend else [
		Vector3(bank,0,-lane),Vector3(bank,0,far),Vector3(1.78,0,far),Vector3(1.78,0,2.87),
		Vector3(-bank,0,2.87),start]
	if combat:
		start = Vector3.ZERO if bend else Vector3(0,0,-lane)
	hero.relocate(frame*start,0)
	scene.actors[0].snap()
	scene.camera.fighting = false
	scene.camera.mix = 0
	scene.camera.snap()
	var hit := false
	var duration := 420 if bend or combat else 780
	for t in range(-20,duration):
		await physics_frame
		if t==0:
			print("TAKE ",int(combat)," ",Engine.get_frames_drawn()," frames=",duration)
		var where := frame.affine_inverse()*hero.global_position
		if not route.is_empty() and where.distance_to(route[0])<.23:
			route.pop_front()
		driver.command = kit.frame()
		if combat and t==0:
			scene.pilots.assign([Pilot.new()])
		elif not combat and t>=5 and not route.is_empty():
			driver.command = kit.frame(frame.basis*(route[0]-where)*6)
		scene.advance()
		hit = hit or scene.dungeon.battle.events.any(func(e): return e.kind==&"hit")
	kit.expect(hit if combat else route.is_empty(),"combat contact" if combat else "finished route, remaining="+str(route))
