extends SceneTree
## Seed 21, real movement along the quay. Only the walk itself goes into the review clip.
const Preview = preload("../preview.gd")
const Kit = preload("../../whitebox_room/tests/kit.gd")
const Driver = preload("lanes.gd").Driver
const World = preload("res://floors/floor_world.gd")
const Foley = preload("../../room_props/foley.gd")
var kit := Kit.new(self)


func _initialize() -> void:
	await process_frame
	var buses := AudioServer.bus_count
	var scene: Preview = load("res://../production/room_layouts/preview.tscn").instantiate()
	scene.live = false
	scene.crossing.least_seconds = 0
	root.add_child(scene)
	scene.set_physics_process(false)
	while scene.crossing.busy or not scene.curtain.opened():
		await process_frame
	scene.hud.hide()
	var i := scene.find_room(Preview.Village.MILL)
	if i<0:
		quit(1)
		return
	var fit: Preview.Village = scene.world.sheet.fittings[i]
	var view: Preview.TeaView = scene.scenery
	var audio := view._brook
	var mix := view._breaks._foley
	var driver := Driver.new()
	var hero := scene.dungeon.battle.fighters[0]
	scene.pilots.assign([driver])
	var room: Kit.Session.BattleRoom = scene.world.battle_rooms[i]
	room.phase = room.Phase.CLEARED
	var far := World.solid(fit.point(8.86,-4.01))
	var steps := [Vector2(4.03,-4.13),Vector2(3.44,-5.48),Vector2(-4.39,-5.48)]
	hero.relocate(far,0)
	scene.actors[0].snap()
	scene.camera.snap()
	var live := DisplayServer.get_name()!="headless"
	if live:
		kit.expect(audio!=null and audio.stream!=null and audio.bus==mix._bus,"water on morning room bus")
		var wav := audio.stream as AudioStreamWAV
		kit.expect(wav.loop_mode==AudioStreamWAV.LOOP_FORWARD and wav.loop_end==24*48000,"full 24s loop")
	var best := -100.0
	var quiet := 0.0
	var pans := Vector2.ZERO
	var worst := 0.0
	var target := far
	for t in range(-30,1020):
		await physics_frame
		if t==0:
			print("TAKE brook ",Engine.get_frames_drawn())
		if t==428:
			kit.expect(steps.is_empty(),"cross the wheel on foot")
			steps.append(Vector2(-.48,-5.48))
		if t==732:
			kit.expect(steps.is_empty(),"pause beside the lamp")
			steps.assign([Vector2(3.44,-5.48),Vector2(4.03,-4.13),Vector2(8.86,-4.01)])
		if t>=24 and not steps.is_empty():
			target = World.solid(fit.point(steps[0].x,steps[0].y))
			if target.distance_to(hero.global_position)<.17:
				steps.pop_front()
		driver.command = kit.frame((target-hero.global_position)*6 if not steps.is_empty() else Vector3.ZERO)
		scene.advance()
		var angle: float = view._current.get_shader_parameter("turn")
		var expected := view._axle.rotated_local(Vector3.BACK,-angle)
		worst = maxf(worst,(view._wheel.transform*Vector3.UP).distance_to(expected*Vector3.UP))
		if live and audio.playing:
			best = maxf(best,audio.volume_db)
			quiet = minf(quiet,audio.volume_db)
			if audio.volume_db > -24:
				var pan := audio.position.x/(root.get_visible_rect().size.x*.5)-1.0
				pans = Vector2(minf(pans.x,pan),maxf(pans.y,pan))
		if t%60==0 and live:
			print(t/60,"s at ",hero.global_position," db=",audio.volume_db," x=",audio.position.x)
	print("END brook ",Engine.get_frames_drawn())
	kit.expect(steps.is_empty() and far.distance_to(hero.global_position)<.42,"return to far bank")
	kit.expect(worst<.0001,"water and axle agree to 0.1 mm")
	if live:
		kit.expect(not audio.playing and best>-15 and quiet<best-18,"attenuate and stop %.2f to %.2f dB" % [best,quiet])
		kit.expect(pans.x<-.19 and pans.y>.19,"passes both sides "+str(pans))
		hero.relocate(World.solid(fit.point(-.4,-5.48)),0)
		driver.command = kit.frame()
		for k in 32:
			await physics_frame
			scene.advance()
		var before := audio.volume_db
		kit.expect(audio.playing and mix.play("wound",hero.global_position,-2),"wound during running water")
		for k in 2:
			await physics_frame
			scene.advance()
		kit.expect(absf(audio.volume_db-before-Foley.DUCK_DB)<.17,"combat ducks water")
		for k in 32:
			await physics_frame
			scene.advance()
		kit.expect(mix._duck==0 and audio.playing,"returns without restarting")
		scene.dungeon.restart()
		kit.expect(not audio.playing,"restart silences water")
	scene.queue_free()
	await process_frame
	await process_frame
	kit.expect(AudioServer.bus_count==buses,"no leftover buses")
	kit.finish("mill race")
