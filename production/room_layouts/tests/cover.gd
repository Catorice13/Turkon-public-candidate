extends SceneTree
## Probe the actual battle world, not the fitted rectangles alone.
const Kit = preload("../../whitebox_room/tests/kit.gd")
const Preview = preload("../preview.gd")
const Layout = preload("../layout.gd")
const World = preload("res://floors/floor_world.gd")
const Fragile = preload("../../room_props/fragile.gd")
var kit := Kit.new(self)
var scene: Preview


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
	var session := scene.dungeon
	var battle := session.battle
	for v in 3:
		var at := scene.find_room(v)
		kit.expect(at >= 0,"room "+"ABC"[v])
		if at < 0:
			continue
		var layout: Layout = scene.world.sheet.fittings[at]
		session.restart()
		await physics_frame
		for prop in layout.props:
			if prop is Fragile:
				for piece in scene.world.parts[prop]:
					scene.world._break(piece,battle.ticks,Vector3.RIGHT,piece.center,1.0)
		await physics_frame
		for prop in layout.props:
			var centre := World.solid(prop.at)
			var across := Vector3.BACK.rotated(Vector3.UP,prop.turn)
			var edge := prop.def.size.z*.5
			var reach := across*(edge+1.15)
			if prop is Fragile:
				kit.expect(battle.clear_line(centre-reach,centre+reach),"broken lane opens")
				continue
			var label := str(prop.def.look)
			kit.expect(not battle.clear_line(centre-reach,centre+reach),label+" blocks melee line")
			var shots := []
			for side: int in [-1,1]:
				var team := &"crew" if side == 1 else &"foes"
				shots.append(battle._launch(Kit.Battle.ShotDef.new(),team,centre-reach*side,across*side))
			for i in 10:
				battle.step([])
				scene.world.resolve_props(battle)
			for shot in shots:
				kit.expect(shot.over and absf(shot.at.distance_to(centre)-edge-shot.def.radius)<.005,
					label+" stops "+str(shot.team)+" at face")
			var hero := battle.fighters[0]
			hero.relocate(centre-reach,0)
			for i in 60:
				await physics_frame
				battle.step([kit.frame(across)])
			var gap := (centre-hero.global_position).dot(across)-edge
			kit.expect(absf(gap-hero.radius())<.06,label+" stops movement at face")
		if layout.props[0].def.look == &"partition":
			kit.expect((scene.camera.cull_mask & Preview.QueueHall.SeeThrough.MIRROR_LAYER)==0,
				"player view enables wall cutaway")
			var dir := Vector3.BACK.rotated(Vector3.UP,layout.axis)
			var gate := World.solid(layout.center)
			var hero := battle.fighters[0]
			hero.relocate(gate-dir*1.25,0)
			var shot := battle._launch(Kit.Battle.ShotDef.new(),&"crew",gate-dir*1.25,dir)
			for i in 80:
				await physics_frame
				battle.step([kit.frame(dir)])
			kit.expect((shot.at-gate).dot(dir)>1.25,"shot through vault")
			var crossed := (hero.global_position-gate).dot(dir)
			kit.expect(crossed>1.25,"walk through vault: -1.25 to %.2f m" % crossed)
		if not layout.ice.is_empty():
			await _check_ice(layout)
	session.leave()
	kit.expect(battle.patches.is_empty(),"no ice after leaving")
	scene.queue_free()
	await process_frame
	await process_frame
	kit.finish("cover")


func _check_ice(layout: Layout) -> void:
	var session := scene.dungeon
	var battle := session.battle
	var count := battle.patches.size()
	var speed: float = Preview.PreviewSession.ICE.attacks[0].strikes[0].shot.slide_speed
	var ice := World.solid(layout.ice[1])
	var along := Vector3.RIGHT.rotated(Vector3.UP,layout.axis)
	var dry := World.solid(layout.center)
	kit.expect(battle.floor_speed(dry) == 0 and is_equal_approx(battle.floor_speed(ice),speed),"dry centre and icy side")
	var hero := battle.fighters[0]
	hero.relocate(ice,0)
	for i in 28:
		await physics_frame
		battle.step([kit.frame(along)])
	var stop := hero.global_position
	for i in 9:
		await physics_frame
		battle.step([kit.frame()])
	kit.expect((hero.global_position-stop).dot(along)>.21,"coast after releasing movement")
	battle.stain(dry,1.75,480,speed)
	for i in 481:
		battle.step([])
	kit.expect(battle.floor_speed(dry)==0 and battle.floor_speed(ice)>1,"snow expires independently")
	session.restart()
	kit.expect(battle.patches.size()==count and battle.floor_speed(ice)>1,"restart restores once")
