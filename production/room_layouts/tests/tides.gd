extends "serving.gd"
const Strand = preload("../strand.gd")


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
	kit.expect(battle.fighters.size()==4,"four players")
	var variants := [Strand.SKY,Strand.COVE] if "seed=21" in OS.get_cmdline_user_args() else [Strand.SPINE,Strand.COVE]
	for v: int in variants:
		var i := scene.find_room(v)
		kit.expect(i>=0,"found "+Strand.NAMES[v-Strand.SKY])
		if i<0:
			continue
		var shore: Strand = scene.world.sheet.fittings[i]
		fit = shore
		scene.dungeon.restart()
		await physics_frame
		var arena: Kit.Session.BattleRoom = scene.world.battle_rooms[i]
		for door in arena.doors:
			for hero in battle.fighters:
				hero.relocate(door.at-door.inward,0)
			arena.open_fight(battle)
			await physics_frame
			kit.expect(battle.fighters.all(func(h):
				return arena.contains(h.global_position) and arena.spot_is_clear(h.global_position,h.radius())),
				"party on paving after gathering")
			arena.restore()
		var safe := true
		for j in 100:
			var spawn := arena._foe_spot(battle,.55)
			safe = safe and arena.contains(spawn) and arena.spot_is_clear(spawn,.55)
		kit.expect(safe,"100 spawns outside the water and furniture")
		for p in shore.props:
			if p is Fragile:
				for part in p.count:
					await _strike(p,part)
		match v:
			Strand.SKY:
				await _station_faces()
				await _probe(Vector2(-4,0),Vector2(4,0))
				var view: Preview.TeaView = scene.scenery
				for x: float in [0,.85]:
					for hero in battle.fighters:
						hero.relocate(World.solid(shore.point(Vector2(x,hero.slot-1.5))),0)
					view.present(scene.dungeon,1.0/60)
				var active := 0
				for wake in view._steps:
					active += int(wake.w>0)
				kit.expect(active==4,"one ripple from each moving player")
				view.present(scene.dungeon,1.0)
				kit.expect(view._steps.count(Vector4.ZERO)==8,"still water after stopping")
			Strand.SPINE:
				for side: float in [-1,1]:
					await _probe(Vector2.ZERO,Vector2(side*5,0),Strand.HALF)
					await _probe(Vector2(0,-4*side),Vector2(0,4*side))
					await _pursuit(shore,arena,Vector2(0,0),Vector2(5.68*side,0))
			Strand.COVE:
				for side: float in [-1,1]:
					var hub := Vector2(0,-Strand.RADIUS-2)
					var d := Vector2.DOWN.rotated(side*PI*3.5/Strand.SEGMENTS)
					var r := Strand.RADIUS*cos(.5*PI/Strand.SEGMENTS)
					await _probe(hub+d*(r+1.33),hub+d*(r-2),1.33)
					await _pursuit(shore,arena,Vector2(-6.98*side,-6.31),Vector2(6.98*side,-6.31))
	scene.dungeon.restart()
	scene.queue_free()
	await process_frame
	await process_frame
	kit.finish("rain quay")


func _pursuit(shore: Strand,arena: Kit.Session.BattleRoom,start: Vector2,goal: Vector2) -> void:
	battle.clear_foes()
	for hero in battle.fighters:
		hero.relocate(World.solid(shore.point(goal)),0)
	var guided: Kit.FoeDef
	for wave in arena.waves:
		for enemy in wave:
			if enemy.behavior==Preview.Waterway:
				guided = enemy
				break
	kit.expect(guided!=null and Kit.BUN.behavior==null,"room-local pursuit")
	if not guided:
		return
	var foe := battle.add_foe(guided,World.solid(shore.point(start)))
	var safe := true
	var end := start
	for t in 1500:
		await physics_frame
		battle.step([])
		var at := Vector2(foe.global_position.x,foe.global_position.z)
		end = shore.local(at)
		safe = safe and shore.paving.any(func(poly): return Geometry2D.is_point_in_polygon(at,poly))
		if end.distance_to(goal)<1.95:
			break
	kit.expect(safe and end.distance_to(goal)<1.95,"pursuit "+str(start)+" -> "+str(goal)+" ended at "+str(end))
	battle.clear_foes()
