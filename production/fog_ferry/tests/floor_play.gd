extends SceneTree
## Designer PC only. Exercise the actual full-floor input loop and nested viewport.
const Floor = preload("../../room_layouts/connected.gd")
const Host = preload("../../pressure_host.gd")
const OUT := "res://../../production/reviews/fog_ferry_r9/"
var floor_scene: Floor
var path: String
var failed := 0
var reel := ""
var frame := 0


func _record() -> void:
	if reel.is_empty():
		return
	var image := root.get_texture().get_image()
	image.save_jpg(path+reel+"_%04d.jpg"%frame,.94)
	frame+=1


func _roll(label:String) -> void:
	reel=label
	frame=0

class Walk:
	extends "../../whitebox_room/pilot.gd"
	var goal:Vector3
	var dash:=false

	func drive(_s:Session,f:Fighter,_t:int) -> InputFrame:
		var input := InputFrame.new()
		if f.position.distance_to(goal)>.12:
			input.move=f.position.direction_to(goal)
		input.dodge=dash
		dash=false
		return input


func _walk(room:int,inside:bool) -> void:
	var s := floor_scene.stops
	var dock:Floor.Paired.Transfer.Reception=s.stops[room]
	var crew := s.battle.fighters
	for f in crew:
		var p := Walk.new()
		var offset := (f.slot%2-.5)*.91 if crew.size()>1 else 0.
		p.goal=dock.arrival(f.slot,crew.size()) if inside else dock.at(dock.mouth*(dock.EDGE+1.64+.84*(f.slot/2)),offset)
		floor_scene.pilots.append(p)
	for tick in 340:
		await physics_frame
		if crew.all(func(f): return f.position.distance_to(floor_scene.pilots[f.slot].goal)<.23):
			break
	floor_scene.pilots.clear()
	await _wait(12)
	_check(crew.all(func(f): return s.near_passage(f) if inside else s.room_of(f)==room),"walk "+str(room)+" inside="+str(inside))
	if not crew.all(func(f): return s.near_passage(f) if inside else s.room_of(f)==room):
		print("LOCAL ",crew.map(func(f): return dock.frame.inverse()*f.position))


func _fixed_corner() -> void:
	# Probe the presentation without ticking the belt, the spring or the one-way rule.
	var s:=floor_scene.stops
	var stairs:=s.outward.stairs
	var hero:=s.battle.fighters[0]
	var cam:=floor_scene.camera
	var view:Floor.Paired=floor_scene.scenery
	var start:=hero.position
	var pose:=cam.global_transform
	var before:=view.corner.progress
	var anchor:Vector2=view.corner.paint.get_shader_parameter("corner")
	hero.position=Floor.World.solid(stairs.place(stairs.length*.5+.72,0.))
	for i in 36:
		view.present(s,Floor.DT)
	_check(is_equal_approx(view.corner.progress,before),"fixed camera holds the corner even past the line")
	hero.position=Floor.World.solid(stairs.link.points[-1]+stairs.way*.35)
	s._track()
	view.present(s,Floor.DT)
	_check(s.room_of(hero)==stairs.link.b and is_equal_approx(view.corner.progress,before),"leaving the corridor cannot cut ahead of the camera")
	hero.position=start
	s._track()
	var shift:=Floor.World.solid(stairs.way)*.25
	cam.global_position=pose.origin+shift
	view.present(s,Floor.DT)
	view.cull(cam,cam.height)
	var forward:=view.corner.progress-before
	var moved:Vector2=view.corner.paint.get_shader_parameter("corner")
	_check((moved.x-anchor.x)*shift.dot(pose.basis.x)<0.,"projected masonry opposes camera travel")
	cam.global_position=pose.origin-shift
	view.present(s,Floor.DT)
	var back:=before-view.corner.progress
	cam.global_transform=pose
	view.present(s,Floor.DT)
	view.cull(cam,cam.height)
	var restored:Vector2=view.corner.paint.get_shader_parameter("corner")
	_check(forward>.01 and back>.01 and absf(forward-back)<.0001,"camera alone moves the edge equally in either direction")
	_check(is_equal_approx(before,view.corner.progress) and anchor.distance_to(restored)<.00001,"return to the same camera pose restores the same edge and sill")


func _reverse_and_dash() -> void:
	var s:=floor_scene.stops
	var stairs:=s.outward.stairs
	var view:Floor.Paired=floor_scene.scenery
	var hero:=s.battle.fighters[0]
	var pilot:=Walk.new()
	hero.relocate(Floor.World.solid(stairs.place(stairs.length*.5-1.52,0.)),0)
	floor_scene.camera.snap()
	pilot.goal=Floor.World.solid(stairs.place(stairs.length,0.))
	floor_scene.pilots.append(pilot)
	_roll("reverse")
	await _wait(12)
	_check(view.corner.progress>0. and view.corner.progress<.5,"approach before committing")
	_fixed_corner()
	pilot.goal=Floor.World.solid(stairs.place(-1.,0.))
	# On an 11 m flight the pilot has to walk back against the belt for >3 s.
	for k in 270:
		await physics_frame
		if view.corner.progress==0.:
			print("RETREAT ticks=",k+1," position=",s.past_line(hero))
			break
	_check(view.corner.progress==0. and s.past_line(hero)<0. and view._mall_on,"retreat restores atrium")
	pilot.goal=Floor.World.solid(stairs.place(stairs.length+1.,0.))
	for k in 120:
		await physics_frame
		if s.past_line(hero)>-1.35:
			break
	pilot.dash=true
	var delta:=0.
	var finished:=false
	for k in 140:
		var before:=view.corner.progress
		await physics_frame
		delta=maxf(delta,absf(before-view.corner.progress))
		if view.corner.progress==1. and s.past_line(hero)>.55:
			finished=true
		if finished and stairs.local(Floor.Dungeon.flat(hero.position)).x>=stairs.length+.5:
			break
	print("STAIRS way=",stairs.way," length=",stairs.length," max dash progress/tick=",delta)
	_check(finished and view.corner.progress==1. and delta<.03,"dash cannot skip the wipe")
	_roll("")
	floor_scene.pilots.clear()


func _outbound() -> void:
	var s := floor_scene.stops
	var w := s.world
	var gate := w.plan.one_way()
	var crew := s.battle.fighters
	var stairs := s.outward.stairs
	var flip:Floor.Paired.Flip=floor_scene.scenery.flip
	_check((flip!=null)==s.by_lift() and (stairs!=null)==not s.by_lift(),"outward theme belongs to first plot")
	if stairs:
		_check(floor_scene.scenery.mall._risers.size()==1 and floor_scene.scenery.mall._risers[0].riser==stairs,"one escalator")
	for room:int in [gate.a,gate.b]:
		if w.battle_rooms.has(room):
			w.battle_rooms[room].phase=Floor.Session.BattleRoom.Phase.CLEARED
	if stairs:
		await _wait(42)
	if stairs and crew.size()==1:
		await _reverse_and_dash()
	var way := Floor.World.solid(gate.along(0.)[1])
	var start := Floor.World.solid(gate.points[0])
	var side := way.cross(Vector3.UP)
	for f in crew:
		var line := side*(f.slot%2-.5)*.94
		f.relocate(start-way*(1.6+.82*(f.slot/2))+line,0)
		var pilot := Walk.new()
		pilot.goal=Floor.World.solid(stairs.place(.73+.85*(f.slot/2),0.))+line if stairs else s.outward.pool+line+way*.74*(f.slot/2)
		floor_scene.pilots.append(pilot)
	floor_scene.camera.snap()
	floor_scene.hud.say("")
	_roll("out")
	await _wait(18)
	await _still("outward")
	var view:Floor.Paired=floor_scene.scenery
	if stairs:
		_check(not view.pieces[gate.b].is_visible_in_tree(),"market hidden on lower apron")
	var carried := false
	var turning := false
	var snapped := false
	var progress := 0.
	var swept := 0
	var reversal := false
	var misaligned:=false
	var backdrop_gap:=0.
	for tick in 840:
		await physics_frame
		if stairs:
			if view.corner:
				var p:=view.corner.progress
				reversal=reversal or p<progress-.001
				progress=p
				if p>.02 and p<.98:
					swept+=1
					var step_height:=view.mall._risers[0].global_position.y
					misaligned=misaligned or absf(view.corner.stone.global_position.y-step_height)>.001
					if p>.49 and not turning:
						turning=true
						await _still("corner")
			if not carried and crew.all(func(f): return stairs.riding(Floor.Dungeon.flat(f.position))):
				carried=true
				floor_scene.pilots.clear()
			if not snapped and s.past_line(crew[0])>-.45:
				snapped=true
				await _still("steps")
			if crew.all(func(f): return stairs.local(Floor.Dungeon.flat(f.position)).x>=stairs.length):
				break
		else:
			if view._mall_on:
				var cam:=floor_scene.camera
				var screen:=view.mall._backdrop
				var center:=cam.get_camera_transform().inverse()*screen.global_position
				var half:Vector2=screen.mesh.size*.5
				var height:=Floor.Paired.Market.Weather.view_height(cam)
				var gap:=Vector2(center.x,center.y).abs()+Vector2(root.get_visible_rect().size.aspect(),1.)*height*.5-half
				backdrop_gap=maxf(backdrop_gap,maxf(gap.x,gap.y))
			if not turning and s.outward.turning:
				_check(not view.pieces[gate.b].is_visible_in_tree() and not floor_scene.camera.cull_mask&Floor.Mirror.TWIN,"reflection only until crest")
				turning=true
				floor_scene.pilots.clear()
				await _still("pool")
				await _wait(39)
				await _still("turn")
			if turning and flip.stage==Floor.Paired.Flip.Stage.REST:
				break
	floor_scene.pilots.clear()
	_check(carried if stairs else turning,"outward presentation triggered")
	if stairs:
		_check(swept>12 and progress==1. and not reversal,"continuous architectural wipe")
		_check(not misaligned,"stone and aluminium agree in world space")
		_check(view.corner.window.render_target_update_mode==SubViewport.UPDATE_DISABLED,"only one bank rendered after wipe")
		_check(not view.pieces[gate.a].is_visible_in_tree(),"mall hidden at the top")
	else:
		_check(backdrop_gap<.001,"atrium covers offset camera through landing")
	_check(crew.all(func(f): return s.past_line(f)>.55) and not w.secret_open,"party on second side, return still sealed")
	await _still("across")
	await _wait(24)
	_roll("")
	for f in crew:
		var pilot := Walk.new()
		pilot.goal=start-way
		floor_scene.pilots.append(pilot)
	await _wait(135)
	floor_scene.pilots.clear()
	_check(crew.all(func(f): return s.past_line(f)>0.) and not w.secret_open,"no reverse crossing")
func _initialize() -> void:
	call_deferred("_run")

func _key(key:Key, down:bool) -> void:
	var press := InputEventKey.new()
	press.keycode=key
	press.physical_keycode=key
	press.pressed=down
	Input.parse_input_event(press)
	Input.flush_buffered_events()

func _wait(n:int) -> void:
	for i in n:
		await physics_frame

func _still(label:String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_jpg(path+label+".jpg",.96)

func _check(ok:bool,label:String) -> void:
	if not ok:
		failed+=1
		printerr("FAIL ",label)
	else:
		print("PASS ",label)

func _run() -> void:
	if not Host.allowed(true):
		quit(2)
		return
	floor_scene=Floor.new()
	floor_scene.live=false
	root.add_child(floor_scene)
	while floor_scene.crossing.busy:
		await process_frame
	var s := floor_scene.stops
	var w := s.world
	var link := w.plan.secret()
	path=OUT+("shaft_" if s.by_lift() else "ferry_")+str(floor_scene.floor_seed)+"_"+str(s.battle.fighters.size())+"p/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	if "record" in OS.get_cmdline_user_args():
		RenderingServer.frame_post_draw.connect(_record)
	floor_scene.hud.help_shown=false
	if "outward_only" in OS.get_cmdline_user_args():
		await _outbound()
		await _finish()
		return
	# Fixtures move the party to the two endpoints and mark their battles cleared.
	# The test pilot sends motion input only. Dialogue uses the regular keyboard.
	for room: int in [link.a,link.b]:
		if room==link.b:
			await _outbound()
		if w.battle_rooms.has(room):
			w.battle_rooms[room].phase=Floor.Session.BattleRoom.Phase.CLEARED
		s.place_party(room)
		floor_scene.camera.snap()
		await _wait(20)
		await _still("gate"+str(w.plan.rooms[room].plot))
		var dock:Node3D=floor_scene.scenery.terminals[room]
		var expected_name := ("WellYard" if room==link.a else "ElevatorLobby") if s.by_lift() else ("FerryLounge" if room==link.a else "FogPier")
		_check(dock.name==expected_name and dock.visible==(room==link.b),"model and access "+expected_name)
		_key(KEY_F,true)
		await _wait(36)
		_key(KEY_F,false)
		await _wait(18)
		_check(not w.secret_open and floor_scene.movie==null,"no early boarding "+str(room))
		_check(link.a not in floor_scene.hud.map.drawn_stops and (link.b in floor_scene.hud.map.drawn_stops)==(room==link.b),"map "+str(room))
		await _still("after"+str(w.plan.rooms[room].plot))
	await _walk(link.b,true)
	await _still("board")
	var original := s.battle.fighters.duplicate()
	var gear := original.map(func(f): return [f.weapon,f.weapon.sauces.duplicate()])
	_key(KEY_F,true)
	await _wait(5)
	_key(KEY_F,false)
	_key(KEY_ESCAPE,true)
	_key(KEY_ESCAPE,false)
	await _wait(18)
	_check(floor_scene.movie==null and s.departure<0 and not w.secret_open and not root.disable_3d,"cancel during push-in")
	for trip in 3:
		var start_positions := original.map(func(f): return f.position)
		_roll("talk"+str(trip))
		await _wait(6)
		_key(KEY_F,true)
		await _wait(3)
		_key(KEY_F,false)
		_check(not root.disable_3d,"live camera leads portrait")
		await _wait(70)
		_check(floor_scene.movie!=null,"talk "+str(trip))
		if floor_scene.movie==null:
			break
		await _still("talk"+str(trip))
		var ticks := s.battle.ticks
		var key := KEY_ESCAPE if trip==0 else KEY_F
		_key(key,true)
		await _wait(2)
		_key(key,false)
		if trip>0:
			await _wait(188)
			_roll("")
			_check(s.battle.ticks==ticks,"simulation paused")
			_check(w.secret_open==(trip==2),"not unlocked en route")
			await _still("ride"+str(trip))
		var landed := []
		var projection_error:=0.
		var matched:=false
		var expected := link.a if trip==1 else link.b
		var destination:Floor.Paired.Transfer.Reception=s.stops[expected]
		for k in 1660:
			if floor_scene.movie==null:
				break
			var film:=floor_scene.movie
			if floor_scene._returning and floor_scene.screen.modulate.a>.03 and floor_scene.screen.modulate.a<.97:
				matched=true
				for f in original:
					var here:=floor_scene.camera.unproject_position(f.position)
					var there:=film.eye.unproject_position(film.positions[f.slot])
					projection_error=maxf(projection_error,here.distance_to(there))
			if trip>0 and film.route.state==Floor.Film.Route.TRAVEL:
				var remaining:float=(Floor.Film.Lift.duration(original.size()) if film.lift else film.sail_end())+Floor.Film.CALL-film.elapsed
				if remaining<1.7 and reel.is_empty():
					_roll("land"+str(trip))
			elif trip>0 and film.route.state==Floor.Film.Route.WALK and landed.is_empty():
				var guide:=film.guides[int(film.route.mall)].position
				for p in film.positions:
					landed.append(destination.clerk()+destination.frame.basis*(p-guide))
				await _still("touch"+str(trip))
			await physics_frame
		await _wait(12)
		_roll("")
		var goal:=start_positions if trip==0 else landed
		if trip>0:
			_check(matched and projection_error<.1,"handoff projection max px "+str(projection_error))
		_check(goal.size()==original.size() and original.all(func(f): return f.position.distance_to(goal[f.slot])<.04),"same feet relative to attendant "+str(trip))
		if trip>0:
			_check(original.all(func(f): return w.boss_room().spot_is_clear(f.position,f.radius())),"cinematic landing clear "+str(trip))
		_check(s.battle.fighters==original and original.all(func(f): return s.stop_of(f)==expected),"live actors "+str(trip))
		_check(w.secret_open==(trip>0),"unlock on arrival only")
		_check(original.all(func(f): return gear[f.slot]==[f.weapon,f.weapon.sauces]),"weapons and sauces "+str(trip))
		await _still("end"+str(trip))
		if trip==1:
			_check(floor_scene.hud.map.drawn_stops.size()==2,"both terminals mapped after arrival")
			await _walk(link.a,false)
			await _still("unblocked")
			await _walk(link.a,true)
	_check(not root.disable_3d and floor_scene.devices.is_processing_unhandled_input(),"control restored")
	var host := s.battle.fighters[0]
	var start := host.position
	var into := Floor.World.solid(link.door(link.b)[1])
	var key := KEY_W if into.dot(Floor.Paired.PartyFrame.ahead())>0 else KEY_S
	_key(key,true)
	await _wait(12)
	_key(key,false)
	_check(host.position.distance_to(start)>.1,"real movement")
	_key(KEY_N,true)
	_key(KEY_N,false)
	await _wait(2)
	while floor_scene.crossing.busy:
		await process_frame
	await _wait(10)
	_check(s.depth==2 and not s.world.secret_open and s.seen_links.is_empty(),"next floor rebuilt and sealed")
	await _still("next")
	await _finish()

func _finish() -> void:
	print("FLOOR PLAY failures=",failed)
	floor_scene.queue_free()
	await process_frame
	await process_frame
	quit(int(failed>0))
