extends "bridge.gd"
## Use actual inputs, wall hits, wave definitions and party gathering for every branch.
const Terrace = preload("../terrace.gd")
var river: Terrace


func _initialize() -> void:
	await process_frame
	scene = load("res://../production/room_layouts/preview.tscn").instantiate()
	scene.live = false
	scene.crossing.least_seconds = 0
	root.add_child(scene)
	scene.set_physics_process(false)
	while scene.crossing.busy or not scene.curtain.opened():
		await process_frame
	await physics_frame
	battle = scene.dungeon.battle
	river = scene.dungeon.bridge as Terrace
	if river==null or battle.fighters.size()!=4:
		printerr("Expected morning seed=14 or 33, crew=4")
		quit(1)
		return
	fit = river
	frame = Transform3D(Basis(Vector3.UP,fit.axis),World.solid(river.origin))
	var arena: Kit.Session.BattleRoom = scene.world.battle_rooms[scene.find_room(fit.variant)]
	await check_doors(arena)
	var w := river.half_width()
	for side: float in [-1,1]:
		var start := Vector3(side*(w+1.15),0,0)
		_gather(start)
		var move := kit.frame(-frame.basis.x*side)
		var shot := battle._launch(Kit.Battle.ShotDef.new(),&"crew",frame*start,move.move)
		var dodged := false
		for t in 60:
			await physics_frame
			move.dodge = t==3
			battle.step([move,move,move,move])
			dodged = dodged or battle.fighters[0].dodging()
		var hero := battle.fighters[0]
		kit.expect(dodged and absf(_local(hero.global_position).x*side-w-hero.radius())<.06,"dodge stops at quay")
		kit.expect(shot.over and absf(_local(shot.at).x*side-w-shot.def.radius)<.02,"shot stops at quay")
		var first := Vector3(-w-1.15,0,-Terrace.LANE)
		var last := Vector3(w+1.15,0,Terrace.LANE)
		if fit.variant==Terrace.BEND:
			await _cross([first,Vector3(0,0,first.z),Vector3(0,0,last.z),last],side)
			await _fire(first,side,Terrace.TURN)
		else:
			last.z = first.z
			await _cross([first,last],side)
			await _fire(first,side,w)
			first.z = 2.87
			last.z = Terrace.FAR_LANE
			await _cross([first,Vector3(1.78,0,first.z),Vector3(1.78,0,last.z),last],side)
			await _fire(Vector3(-2.44,0,5.6),side,0)
	var bun: Kit.FoeDef = arena.waves[0].filter(func(def): return def.id==Kit.BUN.id)[0]
	kit.expect(bun.behavior==Preview.Waterway and Kit.BUN.behavior==null,"only local brawlers guided")
	for side: float in [-1,1]:
		battle.clear_foes()
		_gather(Vector3(side*(w+1.25),0,0))
		var foe := battle.add_foe(bun,frame*Vector3(-side*(w+1.25),0,0))
		var safe := true
		for t in 1200:
			await physics_frame
			battle.step([])
			safe = safe and dry(foe.global_position)
			if _local(foe.global_position).x*side>w:
				break
		var end := _local(foe.global_position)
		kit.expect(safe and end.x*side>w,"pursuit to opposite bank: "+str(end))
	scene.dungeon.restart()
	scene.queue_free()
	await process_frame
	await process_frame
	kit.finish("tea waterway")


func _fire(start: Vector3,side: float,stop: float) -> void:
	start.x = side*absf(start.x)
	if fit.variant==Terrace.BEND:
		start.z = side*Terrace.LANE
	_gather(start)
	# A default test pellet expires after 9 m, before it could reach the far bank.
	var pellet := Kit.Battle.ShotDef.new()
	pellet.life_ticks = 90
	var shot := battle._launch(pellet,&"crew",frame*start,-frame.basis.x*side)
	for t in 150:
		await physics_frame
		battle.step([])
		if shot.over or -side*_local(shot.at).x>river.half_width():
			break
	var x := -side*_local(shot.at).x
	if stop==0:
		kit.expect(shot.over and x<0 and x>-1.45,"lengthwise tea bench stops shot")
	elif fit.variant==Terrace.BEND:
		kit.expect(shot.over and absf(x+shot.def.radius-stop)<.025,"elbow breaks firing line")
	else:
		kit.expect(x>stop,"unobstructed shot across the other island")


func _cross(points: Array,side: float) -> void:
	if side>0:
		points.reverse()
	_gather(points.pop_front())
	for hero in battle.fighters:
		hero.relocate(hero.global_position+frame.basis.z*(hero.slot-1.5)*.68,0)
	var safe := true
	for target: Vector3 in points:
		for t in 230:
			await physics_frame
			var commands := []
			var arrived := true
			for hero in battle.fighters:
				var delta := target+Vector3.BACK*(hero.slot-1.5)*.68-_local(hero.global_position)
				arrived = arrived and delta.length()<.15
				commands.append(kit.frame(frame.basis*delta*6))
			if arrived:
				break
			battle.step(commands)
			for hero in battle.fighters:
				safe = safe and dry(hero.global_position)
	kit.expect(safe and battle.fighters.all(func(h):
		return _local(h.global_position).distance_to(points[-1]+Vector3.BACK*(h.slot-1.5)*.68)<.25),
		"four reach "+str(points[-1])+" without entering water")


func _gather(where: Vector3) -> void:
	for hero in battle.fighters:
		hero.relocate(frame*where,0)


func _local(at: Vector3) -> Vector3:
	return frame.affine_inverse()*at


func dry(at: Vector3) -> bool:
	var p := _local(at)
	return not river.pools.any(func(rect): return rect.has_point(Vector2(p.x,p.z)))
