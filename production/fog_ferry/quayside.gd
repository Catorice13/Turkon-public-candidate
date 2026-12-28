extends SceneTree

const Crossing = preload("crossing.gd")
const Host = preload("../pressure_host.gd")
const OUT := "res://../../production/reviews/fog_ferry_r6/"
var args := OS.get_cmdline_user_args()
var demo := Crossing.new()
var ready := false
var party := 1


func _initialize() -> void:
	call_deferred("_open")


func _open() -> void:
	var auto := "proof" in args or "check" in args or "film" in args
	if auto and not Host.allowed(true):
		demo.free()
		quit(2)
		return
	for arg in args:
		if arg.is_valid_int():
			party=clampi(int(arg),1,4)
	root.msaa_3d=Viewport.MSAA_4X
	root.add_child(demo)
	demo.setup("mall" in args,"lift" in args,party,"corn" in args)
	for i in 10:
		await RenderingServer.frame_post_draw
	if auto:
		await _check()
		return
	root.window_input.connect(demo.handle)
	ready=true


func _process(dt: float) -> bool:
	if ready:
		demo.step(dt)
	return false


func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode=key
	event.pressed=true
	demo.handle(event)


func _check() -> void:
	var r := demo.route
	var fail := 0
	var path := OUT+("lift" if r.lift else "boat")+str(party)+("_mall/" if r.mall else "/")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	if party>1:
		var pads := demo.pads
		demo.pads=[12,16]
		fail+=int(demo._pad_slot(12)!=party-2 or demo._pad_slot(16)!=party-1)
		demo.pads=pads
		_press(KEY_KP_0)
		fail+=int(r.state!=r.TALK)
		_press(KEY_ESCAPE)
	_press(KEY_F)
	fail+=int(r.state!=r.TALK)
	demo.step(.7)
	await RenderingServer.frame_post_draw
	fail+=int(demo.hud.confirm_box.intersects(demo.hud.cancel_box) or not demo.hud.confirm_box.has_area())
	_press(KEY_DOWN)
	fail+=int(not demo.hud.choice)
	_press(KEY_F)
	fail+=int(r.state!=r.WALK)
	_press(KEY_F)
	_press(KEY_ESCAPE)
	fail+=int(r.state!=r.WALK)
	_press(KEY_F)
	demo.step(.7)
	await RenderingServer.frame_post_draw
	var click := InputEventMouseButton.new()
	click.pressed=true
	click.button_index=MOUSE_BUTTON_LEFT
	click.position=demo.hud.cancel_box.get_center()
	demo.handle(click)
	fail+=int(r.state!=r.WALK)
	demo.step(.8)
	var fps := 30
	var record := "film" in args
	for trip in (1 if record else 2):
		var from := r.mall
		var sailing := not r.lift
		var closest := INF
		var crowded := Vector3.ZERO
		var max_rise := 0.
		var previous: Array[Vector3]=[]
		var jump := 0.
		var keyframes := [0,24,47,62,74,96,135,169,198,220,237,249,265,286,311,338,367,406,442,465,516,557,604,638,674] if sailing else [0,24,47,62,74,96,127,149,175,189,204,225,239,253,263,272,288,306,318,324,335,342,352,360,366,376,388,394,413,428,445,464,488,505,530]
		var frames := 740 if sailing else ceili((5.5+Crossing.Lift.duration(party))*fps)
		for frame in range(frames):
			if frame==30:
				_press(KEY_F)
				fail+=int(r.state!=r.TALK)
			if frame==90:
				_press(KEY_F)
				_press(KEY_F)
				fail+=int(r.state!=r.TRAVEL)
			demo.step(1./fps)
			if r.state==r.TRAVEL and demo.elapsed>Crossing.CALL:
				var points: Array[Vector3]=[]
				for rider in demo.people:
					var foot := rider.actor.transform*rider.fighter.position
					if rider.actor.visible and foot.y>-.73:
						for j in points.size():
							if points[j].y>-.73 and foot.distance_to(points[j])<closest:
								closest=foot.distance_to(points[j])
								crowded=Vector3(frame,points.size(),j)
						if sailing and previous.size()==party:
							jump=maxf(jump,foot.distance_to(previous[points.size()]))
						if sailing:
							max_rise=maxf(max_rise,foot.y-Crossing.Scenery.LAND)
					points.append(foot)
				previous=points
			if r.lift and r.state==r.TRAVEL:
				var time := demo.elapsed-Crossing.CALL
				var shaft := time if from else Crossing.Lift.duration(party)-time
				if absf(shaft-Crossing.Lift.CHANGE)<.105:
					fail+=int(demo.hud.veil<.999)
				for rider in demo.people:
					if rider.actor.visible:
						fail+=int(not rider.actor.global_transform.is_finite())
			if frame in keyframes:
				var guide := demo.guides[int(demo.river.mall.visible)]
				fail+=int(not guide.is_visible_in_tree() or demo.guides[int(not guide.mall)].is_visible_in_tree())
				var angle := absf(angle_difference(demo.eye.rotation.y,guide.rotation.y))
				if angle>.58 and demo.eye.is_position_in_frustum(guide.position+Vector3.UP):
					fail+=1
			if record or ("proof" in args and frame in keyframes):
				for j in (1 if record else 3):
					await RenderingServer.frame_post_draw
				var picture := root.get_texture().get_image()
				if record:
					picture.save_jpg(path+"film%04d.jpg"%frame,.959)
				else:
					picture.save_png(path+"%s%04d.png"%["back" if trip else "live",frame])
		if record and r.lift:
			var cues := FileAccess.open(path+"mix.json",FileAccess.WRITE)
			cues.store_string(JSON.stringify({"duration":float(frames)/fps,"origin":3.+Crossing.CALL,
				"events":demo.lift_audio.events}))
			cues.close()
		fail+=int(r.mall==from or r.state!=r.WALK)
		for i in party:
			var p := demo.positions[i]
			fail+=int(absf(p.y-Crossing.Scenery.LAND)>.01 or absf(p.x-Crossing.gate(r.mall).x)>2.)
			for j in i:
				fail+=int(p.distance_to(demo.positions[j])<.6)
				var across := demo.eye.basis.x.dot(p-demo.positions[j])
				fail+=int(absf(across)<.62)
		print("Quayside ",trip," ",r.seats," ",demo.positions,
			" min gap=",closest," at frame/slots ",crowded," boat rise=",max_rise," max step=",jump)
		fail+=int(closest<.53 or max_rise>.5 or jump>.245)
	print("QUAYSIDE ",args," failures=",fail)
	quit(int(fail>0))
