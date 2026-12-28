extends SceneTree
## Interactive preview and fixed-step review camera share the same scene.
const Take = preload("take.gd")
const Host = preload("../pressure_host.gd")
var args := OS.get_cmdline_user_args()
var stage := Take.new()
var elapsed := 0.
var ready := false
var playing := false
var begun := false
var timings: Array[float] = []
var last_frame := 0
var clock := 0
var sampled := {}


func _initialize() -> void:
	call_deferred("_open")


func _open() -> void:
	if "measure" in args or "film" in args or "bake" in args or "stills" in args:
		if not Host.allowed(true):
			quit(2)
			return
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Take.OUT))
	root.msaa_3d=Viewport.MSAA_4X
	var background
	if "hybrid" in args:
		background=load("res://../production/fog_ferry/plate.gd").new()
		if not background.open():
			printerr("Missing or incomplete ferry plate. Run the host bake first.")
			stage.free()
			quit(2)
			return
		background.mount(root,stage)
	else:
		root.add_child(stage)
	stage.setup("bake" in args,"corn" in args,background)
	if "return" in args and stage.plate==null:
		stage.returning=true
		stage.pose(3.75,1./Take.RATE)
		elapsed=3.75
		begun=true
	for i in 12:
		await RenderingServer.frame_post_draw
	if "stills" in args or "film" in args or "bake" in args:
		await _capture()
		return
	stage.embark.connect(_embark)
	root.window_input.connect(stage.handle_key)
	ready=true
	if "check" in args:
		await _check()
		return
	if "manual" not in args:
		_start(stage.returning)


func _start(back: bool) -> void:
	stage.returning=back
	elapsed=3.75 if begun else 0.
	stage.actor.snap()
	stage.pose(elapsed,1./Take.RATE)
	begun=true
	playing=true
	clock=Time.get_ticks_usec()-roundi(elapsed*1e6)
	stage.sound.volume_db=-50. if elapsed>0 else 0.
	stage.sound.play(elapsed)
	if elapsed>0:
		stage.create_tween().tween_property(stage.sound,"volume_db",0.,.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _embark() -> void:
	if playing:
		return
	if stage.plate!=null:
		begun=false
	_start(begun and (stage.returning if elapsed<Take.LAND else not stage.returning))


func _check() -> void:
	var failures := 0
	for index in 3:
		var event := InputEventKey.new()
		event.keycode=KEY_F
		event.pressed=true
		Input.parse_input_event(event)
		await process_frame
		await process_frame
		failures+=int(not playing or not stage.sound.playing or stage.returning!=(index==1 and stage.plate==null))
		var before := clock
		Input.parse_input_event(event)
		await process_frame
		failures+=int(before!=clock)
		event.pressed=false
		Input.parse_input_event(event)
		if not stage.plate and index<2:
			failures+=_check_motion()
			stage.pose(11.,1./60)
			var rect := root.get_visible_rect()
			for side in [-1,1]:
				var edge := stage.eye.unproject_position(Vector3(side*Take.Scenery.PIER,0,8.91))
				failures+=int(edge.x>0 and edge.x<rect.size.x)
		clock=Time.get_ticks_usec()-18001000
		await process_frame
		await process_frame
		failures+=int(playing or elapsed<Take.LAND)
		stage.sound.stop()
		var at := (stage.actor.transform*stage.fighter.position).x
		failures+=int(absf(at-1.13-(-16. if stage.returning else 16.))>.02)
	await create_timer(.15).timeout
	print("FERRY input, direction, duplicate, cover, crossing, landing: failures=",failures)
	quit(int(failures>0))


func _check_motion() -> int:
	var failures := 0
	var clearance := INF
	var rail := INF
	var before := (Take.vessel(Take.TOUCH,stage.returning)*Vector3(1.13,Take.Scenery.Skiff.DECK,
		-.11 if stage.returning else .11)).y
	var low := INF
	var high := -INF
	var crossings := [false,false]
	for i in range(225,Take.FRAMES):
		var t := i/float(Take.RATE)
		stage.pose(t,1./Take.RATE)
		var hull := stage.river.ferry
		var actor := stage.actor
		var anchor := actor.to_global(stage.fighter.position)
		var local := hull.to_local(anchor)
		if t>=Take.TOUCH and t<=Take.PUSH:
			failures+=int(local.distance_to(Vector3(1.13,Take.Scenery.Skiff.DECK,-.11 if stage.returning else .11))>.001)
		if i>=315 and i<=330:
			low=minf(low,anchor.y)
		if i>=335 and i<=351:
			high=maxf(high,anchor.y)
		var pose := actor.performer.pose
		for ankle: Vector3 in pose.ankle:
			var shoe := hull.to_local(actor.to_global(ankle))-Vector3.UP*actor.performer.build.ankle
			if absf(absf(shoe.z)-Take.Scenery.Skiff.width(shoe.x))<.16:
				rail=minf(rail,shoe.y-Take.Scenery.Skiff.hull(shoe.x,1.,1.).y-.044)
				crossings[int(t>11.)]=true
		var w := actor.weapon
		var lamp := stage.river.bow_lamp.to_global(Vector3.DOWN*.65)
		var near := Geometry3D.get_closest_point_to_segment(lamp,w.to_global(w.hub),w.to_global(w.tip))
		clearance=minf(clearance,lamp.distance_to(near)-.344)
	print("FERRY back=",stage.returning," drop=",before-low," rebound=",high-low,
		" shoe-rail=",rail," weapon axis to lamp surface=",clearance)
	failures+=int(not crossings.all(func(yes):return yes) or rail<.15 or clearance<.1)
	failures+=int(before-low<.115 or high-low<.118)
	return failures


func _process(dt: float) -> bool:
	if not ready:
		return false
	if playing:
		var now := Time.get_ticks_usec()
		elapsed=minf((now-clock)*.000001,Take.DURATION)
		if "measure" in args and last_frame>0:
			timings.append((now-last_frame)*.001)
			sampled[mini(Take.FRAMES-1,floori(elapsed*Take.RATE))]=true
		last_frame=now
		if stage.plate!=null:
			elapsed=minf(floorf(elapsed*Take.RATE),Take.FRAMES-1)/Take.RATE
		if stage.plate==null or elapsed!=stage.shot_time:
			stage.pose(elapsed,minf(.05,absf(elapsed-stage.shot_time)) if stage.plate else dt)
		if now-clock>=18000000:
			playing=false
			if "measure" in args:
				timings.sort()
				print("FERRY ", args, " frames=", timings.size()," P95=",timings[int(.95*timings.size())],
					" max=",timings.back()," ticks=",sampled.size()," >16.67ms=",timings.filter(func(x):return x>16.67).size(),
					" plate_frames=",stage.plate.decoded if stage.plate else 0)
				quit()
	elif stage.actor:
		if not stage.plate and elapsed>=Take.DURATION:
			# Let the reflected wave travel back after the passenger has landed.
			elapsed+=dt
		stage.pose(elapsed,dt)
	return false


func _capture() -> void:
	var mode := "hybrid" if stage.plate!=null else ("return" if "return" in args else "live")
	var out := Take.OUT+mode+"/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var pack: FileAccess
	if "bake" in args:
		pack=FileAccess.open(Take.OUT+"canal.pack",FileAccess.WRITE)
		pack.store_32(Take.FRAMES)
	var photos := [0,102,215,232,263,278,292,306,314,323,341,375,450,517,550,564,580,596,
		603,618,630,640,649,660,674,684,694,711,750,786,879,952,986,1016,1039,1046,1079]
	for i in range(225 if stage.returning else 0,Take.FRAMES):
		stage.pose(float(i)/Take.RATE,1./Take.RATE)
		if "stills" in args and i not in photos:
			continue
		for j in (5 if "stills" in args else 1):
			await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		if pack:
			var buffer := picture.save_jpg_to_buffer(.95)
			pack.store_32(buffer.size())
			pack.store_buffer(buffer)
		elif "stills" in args:
			picture.save_png(out+"key%04d.png"%i)
		else:
			picture.save_jpg(out+"%04d.jpg"%i,.973)
	if pack:
		pack.close()
	print("Ferry review complete ",args)
	quit()
