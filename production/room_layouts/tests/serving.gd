extends "cover.gd"
## Probe the generated floor, including shots down the aisle and into the actual colliders.
const Dessert = preload("../dessert.gd")
var battle: Kit.Battle
var fit: Layout


func _start_preview() -> void:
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


func _initialize() -> void:
	await _start_preview()
	var tested := {}
	var streets := scene.theme==Preview.DockTheme
	var first := Preview.Village.ALLEY if streets else Dessert.RING
	var titles := Preview.Village.NAMES if streets else Dessert.NAMES
	for v in range(first,first+3):
		var index := scene.find_room(v)
		kit.expect(index>=0,"found "+titles[v-first])
		if index<0:
			continue
		fit = scene.world.sheet.fittings[index]
		await _arrivals(index)
		if streets:
			await _station_faces()
		for side: float in [-1,1]:
			match v:
				Preview.Village.ALLEY:
					await _probe(Vector2(0,3.22*side),Vector2(0,-3.22*side))
				Preview.Village.MILL:
					await _probe(Vector2.ZERO,Vector2(-5*side,-5),sqrt(2.0)*1.68,Vector2.DOWN)
				Preview.Village.FERRY:
					await _probe(Vector2(3.91*side,-4.52),Vector2(-3.91*side,-4.52))
					await _probe(Vector2(3.91*side,0),Vector2(-3.91*side,0))
				Dessert.RING:
					await _probe(Vector2(0,4.45*side),Vector2(0,-4.45*side),4.45-Dessert.RADIUS)
					await _probe(Vector2(3.95*side,2.22),Vector2(3.95*side,-2.22))
				Dessert.PAIR:
					await _probe(Vector2(0,side),Vector2(5*side,side),Dessert.GAP)
					await _probe(Vector2(0,5.1*side),Vector2(0,-5.1*side))
				Dessert.MOON:
					await _probe(Dessert.moon(side*.8,2),Dessert.moon(side*.8,6),Dessert.ARC-Dessert.HALF-2)
					await _probe(Vector2(0,3.4 if side>0 else -1.65),Vector2(0,-1.65 if side>0 else 3.4))
		for p in fit.props:
			if not p is Fragile:
				continue
			tested[p.def.look] = true
			for part in p.count:
				await _strike(p,part)
	for kind in ([&"baskets"] if streets else [&"parcel",&"cafe",&"promotion"]):
		kit.expect(tested.has(kind),"exercised "+String(kind))
	scene.queue_free()
	await process_frame
	await process_frame
	kit.finish("village stalls" if streets else "dessert counters")


func _arrivals(index: int) -> void:
	scene.dungeon.restart()
	await physics_frame
	var arena: Kit.Session.BattleRoom = scene.world.battle_rooms[index]
	for door in arena.doors:
		for hero in battle.fighters:
			hero.relocate(door.at-door.inward,0)
		arena.open_fight(battle)
		await physics_frame
		var clear := battle.fighters.all(func(h):
			return arena.contains(h.global_position) and arena.spot_is_clear(h.global_position,h.radius()))
		kit.expect(clear,"party clear of door and counter")
		arena.restore()
	var safe := true
	for i in 100:
		var spawn := arena._foe_spot(battle,.55)
		safe = safe and arena.contains(spawn) and arena.spot_is_clear(spawn,.55)
	kit.expect(safe,"100 clear enemy spawn points")


func _station_faces() -> void:
	for p in fit.props:
		if p is Fragile or p.def.look==&"load":
			continue
		var local := (p.at-fit.center).rotated(fit.axis)
		var dir := Vector2.DOWN.rotated(fit.axis-p.turn)
		var d := p.def.size.z*.5+1.17
		print("Checking ",p.def.look)
		await _probe(local-dir*d,local+dir*d,1.17)
	if fit.variant==Preview.Village.MILL:
		var wheel: MeshInstance3D = scene.scenery._wheel
		var before := wheel.transform
		scene.scenery.present(scene.dungeon,1.0)
		kit.expect(wheel.transform.origin.is_equal_approx(before.origin) and not wheel.basis.is_equal_approx(before.basis),
			"mill turns on fixed axle")
		await _probe(Vector2(0,3.42),Vector2(0,-.71))


func _probe(a: Vector2,b: Vector2,stop := -1.0,slide_normal := Vector2.ZERO) -> void:
	var origin: Vector2 = fit.origin if fit is Dessert else fit.center
	var start := World.solid(origin+a.rotated(-fit.axis))
	var end := World.solid(origin+b.rotated(-fit.axis))
	var dir := start.direction_to(end)
	var clear := stop<0
	var tag := str(a)+" to "+str(b)
	kit.expect(battle.clear_line(start,end)==clear,"melee line "+tag)
	for hero in battle.fighters:
		hero.relocate(start,0)
	var pellet := Kit.Battle.ShotDef.new()
	pellet.life_ticks = 90
	var shot := battle._launch(pellet,&"crew",start,dir)
	var move := kit.frame(dir)
	var hero := battle.fighters[0]
	var distance := 0.0
	var normal := World.solid(slide_normal.rotated(-fit.axis))
	var contact := INF
	var walk_ticks := ceili(start.distance_to(end)*60/hero.def.walk)+hero.def.walk_ramp_ticks
	for i in (maxi(220,walk_ticks) if clear else 65):
		await physics_frame
		move.dodge = not clear and i==3
		battle.step(battle.fighters.map(func(_h): return move))
		distance = (hero.global_position-start).dot(dir)
		# An oblique dash can slide past the end of the counter after first contact.
		if slide_normal!=Vector2.ZERO and is_inf(contact) and hero.get_slide_collision_count()>0:
			if hero.get_slide_collision(0).get_normal().dot(normal)>.99:
				contact = (hero.global_position-start-dir*stop).dot(normal)
		if clear and distance>a.distance_to(b)-.1:
			break
	var traveled := (shot.at-start).dot(dir)
	if clear:
		kit.expect(traveled>=a.distance_to(b)-.1,"clear shot "+tag)
		kit.expect(distance>=a.distance_to(b)-.1,"clear run "+tag+" moved %.3f" % distance)
	else:
		kit.expect(shot.over and absf(traveled+pellet.radius-stop)<.07,"stop shot "+tag)
		if slide_normal!=Vector2.ZERO:
			kit.expect(absf(contact-hero.radius())<.09,"dash meets face "+tag+" gap %.3f" % contact)
		else:
			kit.expect(absf(distance+hero.radius()-stop)<.09,"stop dash "+tag+" moved %.3f" % distance)


func _strike(prop: Fragile,part: int) -> void:
	var group: Array = scene.world.parts[prop]
	var piece: Preview.PropWorld.Piece = group[part]
	var item: Preview.BreakView.Item = scene.scenery._breaks._pieces[piece]
	var dir := Vector3.BACK.rotated(Vector3.UP,prop.turn)
	var at := piece.center-dir*1.57
	for hero in battle.fighters:
		hero.relocate(at,0)
	battle._launch(Kit.Battle.ShotDef.new(),&"crew",at,dir)
	for t in 23:
		await physics_frame
		battle.step([])
		scene.world.resolve_props(battle)
		scene.scenery._breaks.present(battle,1.0/60)
	var tag := "%s %d" % [prop.def.look,part]
	# The two hinged panels of the tasting sign separate at the top bar.
	var count := 2 if prop.def.look==&"promotion" and part==0 else 3
	var released := item.released and piece.shape.disabled and item.pieces.size()>=count
	kit.expect(released and item.pieces.all(func(shard): return shard.mesh.visible and not shard.body.freeze),
		tag+" released "+str(item.pieces.size())+" shards")
	kit.expect(group.all(func(other): return other==piece or (not other.shape.disabled and other.broken_at<0)),
		tag+" neighbours intact")
	scene.dungeon.restart()
	await physics_frame
	kit.expect(not piece.shape.disabled and not item.released and item.model.visible,tag+" restart restores model and collision")
