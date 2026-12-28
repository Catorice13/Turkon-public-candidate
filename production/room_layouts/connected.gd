extends "preview.gd"
## The floor owns playable frames. An isolated, prebuilt film world renders
## only the close-up and transfer, with a shared camera during handoff.
const Paired = preload("paired_view.gd")
const Film = preload("../fog_ferry/crossing.gd")
var stops: PreviewSession
var movie: Film
var screen: TextureRect
var stage_view:SubViewport
var _prepared:Film
var _cast:Array=[]
var _returning := false
var _normal := Transform3D.IDENTITY
var _normal_size := 0.
var _normal_near := .1
var _normal_aspect := Camera3D.KEEP_HEIGHT
var _dock:Paired.Transfer.Reception
var hint := Film.Caption.new()
var _hold := 0.
var _departed := false


class PassengerPilot:
	extends "../dungeon_floor/pilot.gd"

	func _settle_in(s:Session,f:Fighter,frame:InputFrame) -> void:
		if style==Style.SECRET and target==s.world.plan.secret().b and not s.world.secret_open:
			var arena: BattleRoom = s.world.battle_rooms.get(target)
			if (not arena or arena.phase!=BattleRoom.Phase.IDLE) and not s.world.spots.any(func(p): return p.index==target and not p.used):
				var door: Array[Vector2] = s.world.plan.secret().door(target)
				if _go(f,frame,door[0]+door[1]*1.3,.35):
					frame.move=-World.solid(door[1])
				return
		super._settle_in(s,f,frame)

	func _walk(s: Session, f: Fighter, frame: InputFrame) -> void:
		if not s.outward.stairs and s.link_of(f)==s.world.plan.one_way().index and s.past_line(f)<0.:
			if f.position.distance_to(s.outward.pool)>.42:
				frame.move=f.position.direction_to(s.outward.pool)
			return
		var stop: int = s.stop_of(f)
		if stop>=0:
			var dock: Paired.Transfer.Reception = s.stops[stop]
			var path_to_target: Array = s.world.plan.route(stop,target,true) if target>=0 else []
			var board: bool = not path_to_target.is_empty() and path_to_target[0].way==Plan.Way.SECRET
			if not s.world.secret_open:
				board=style==Style.SECRET and target==stop
			elif style==Style.SECRET and stop==s.world.plan.secret().a and not _went_back:
				target=stop
				board=false
			if board and s.near_passage(f):
				frame.interact_held=not f.input.interact_held
			else:
				var to := dock.arrival(0,1) if board else dock.at(dock.mouth*(dock.EDGE+1.7),0.)
				frame.move=f.position.direction_to(to)
			return
		super._walk(s,f,frame)
		if not s.world.secret_open or target<0 or s.room_of(f)<0 or target==s.room_of(f):
			return
		var path: Array = s.world.plan.route(s.room_of(f),target,true)
		if not path.is_empty() and path[0].way==Plan.Way.SECRET and s.near_gate(f):
			frame.move=f.position.direction_to(s.stops[s.room_of(f)].at(0,0))


func _make_pilots(count: int) -> Array[Pilot]:
	var style: FloorPilot.Style = super._make_pilots(1)[0].style
	var result: Array[Pilot]=[]
	for i in count:
		result.append(PassengerPilot.new(style,result[0] if i>0 else null))
	return result


func _make_parts() -> void:
	super._make_parts()
	stops = dungeon
	stops.plot_themes.assign([HallTheme.id,DockTheme.id] if theme==HallTheme else [DockTheme.id,HallTheme.id])
	camera.cull_mask &= ~QueueHall.SeeThrough.MIRROR_LAYER
	hud.title = "整层地牢 · "+("百货 / 早市" if theme==HallTheme else "早市 / 百货")
	hud.help_shown=false
	play_log.title = hud.title
	hud.add_child(hint)


func _theme_of(room: Plan.Room) -> FloorTheme:
	return HallTheme if stops.plot_themes[room.plot]==HallTheme.id else DockTheme


static func paired(seed_value:int,first_mall:bool) -> Blueprint:
	var layout_seed := Paired.Transfer.Reception.layout_seed(RULES,seed_value)
	var market := Strand.with_strands(RULES,DockTheme,layout_seed)
	var mall := Hall.with_halls(RULES,HallTheme,layout_seed)
	var sheet := mall if first_mall else market
	var other := market if first_mall else mall
	for room in sheet.plan.rooms:
		if room.plot==1:
			sheet.fittings[room.index] = other.fittings[room.index]
	# The two halls supply walls; there is no continuous physical lane here.
	sheet.walls[sheet.plan.rooms.size()+sheet.plan.secret().index].clear()
	return sheet


func _draft(seed_value:int) -> Callable:
	return paired.bind(seed_value,theme==HallTheme)


func _make_scenery() -> Scenery:
	var made := Paired.new()
	made.market._breaks._foley.actors = actors
	made.mall._breaks._foley.actors = actors
	return made


func _last_jobs() -> Array[Array]:
	for label: Label3D in effects.find_children("*","Label3D",true,false):
		label.layers = Mirror.REAL
	var jobs: Array[Array] = scenery.mirror_jobs()
	jobs.append(["Transport",_prepare_film])
	for k in 10:
		jobs.append(["Mirror",func(): return Crossing.NEXT_FRAME])
	return jobs


func _enter() -> void:
	super._enter()
	if scenery.flip:
		scenery.flip.landed=_arrive
	var link := world.plan.secret()
	print("TRANSFER ",stops.plot_themes," rooms=",link.a,"/",link.b," seed=",floor_seed)
	if dungeon.depth==1:
		var args := OS.get_cmdline_user_args()
		if "focus=first" in args or "focus=second" in args:
			stops.place_party(link.a if "focus=first" in args else link.b)
		elif "focus=outward" in args:
			var gate := world.plan.one_way()
			var door := gate.door(gate.a)
			for f in session.battle.fighters:
				var side := (f.slot%2-.5)*.96 if actors.size()>1 else 0.
				f.relocate(World.solid(door[0]+door[1]*(1.64+.86*(f.slot/2))+door[1].orthogonal()*side),0)


func _arrive(spots:Array[Vector3]) -> void:
	stops.arrive(spots)
	for actor in actors:
		actor.snap()
		actor.present(DT,camera.global_basis.z)
	for seat in devices.seats:
		seat.tapped.clear()
	devices.set_process_unhandled_input(true)


func _present_place() -> void:
	scenery.present(dungeon,DT)
	var flip:Paired.Flip=scenery.flip
	if flip:
		flip.advance(DT,session.battle.fighters,camera)
		flip.widen(camera)
		if not movie:
			match flip.stage:
				Paired.Flip.Stage.GATHER: hud.modulate.a=1.-smoothstep(0.,.22,flip._age)
				Paired.Flip.Stage.TURN: hud.modulate.a=0.
				Paired.Flip.Stage.SETTLE: hud.modulate.a=smoothstep(.22,.79,flip._age)
				_: hud.modulate.a=1.
	elif scenery._near_bridge:
		var stairs := stops.outward.stairs
		for actor in actors:
			var f: Fighter=actor.fighter
			var h := stairs.step_at(Dungeon.flat(f.position),scenery.mall.ground.clock) if dungeon.link_of(f)==stairs.link.index else (stairs.b_height if dungeon.past_line(f)>0. else 0.)
			actor.position.y=h-scenery.elevation
	_frame_terminal()
	if scenery.corner:
		scenery.corner.frame(camera,DT,session.battle.fighters[0].position,scenery._near_bridge)
	scenery.cull(camera,camera.size if flip else camera.height)
	hint.hint=Vector2.ZERO
	if not dungeon.fighting():
		for f in session.battle.living():
			if stops.near_passage(f) and f.rescue_target==null:
				var npc: Node3D = scenery.guides[stops.stop_of(f)]
				var seat := devices.seats[f.slot]
				hint.prompt = ["F","Num 0","X"][seat.source]
				hint.hint = camera.unproject_position(npc.global_position+Vector3.UP*1.91)
				break
	hint.queue_redraw()


func _react() -> void:
	super._react()
	if stops.outward.stairs:
		for actor in actors:
			actor.position.y=0.
			var push:Vector3=stops.outward.carried.get(actor.fighter.slot,Vector3.ZERO)
			if push!=Vector3.ZERO:
				for foot in actor.performer._feet:
					foot.at+=push
					foot.from+=push
					foot.to+=push
	for event in dungeon.battle.events:
		if event.kind==&"flip":
			devices.set_process_unhandled_input(false)
			scenery.flip.start(session.battle.fighters)
			camera.shake(.08)
		elif event.kind==&"restarted" and scenery.flip:
			scenery.flip.reset()
			scenery.flip.coming=[]
			scenery.flip.leaving=[]
		elif event.kind==&"passage_closed":
			hud.say("前面的区域以后再来探索吧！")
		elif event.kind==&"passage_talk":
			_start_dialogue()


func _frame_terminal() -> void:
	# Foreground islands are outside the court. Keep the entire party on
	# the camera side of the near plane, including a straggler in the hall.
	camera.near=.1
	var margin:=INF
	var depth:=0.
	for f in session.battle.fighters:
		var room:=stops.stop_of(f)
		if room>=0:
			var stop:Paired.Transfer.Reception=stops.stops[room]
			var local:=stop.frame.inverse()*f.position
			depth=maxf(depth,stop.EDGE-local.x*stop.mouth)
		margin=minf(margin,camera.to_local(f.position).z*-1.)
	if depth>0.:
		camera.near=lerpf(.1,maxf(.1,margin-6.25),smoothstep(.2,3.4,depth))


func _prepare_film() -> void:
	# Build behind the loading curtain, never on the first F of a normal run.
	_cast=actors.map(func(a): return [a.look,a.fighter.weapon.base])
	var overlay:=CanvasLayer.new()
	overlay.layer=15
	scenery.add_child(overlay)
	screen=TextureRect.new()
	screen.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	screen.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_view=SubViewport.new()
	stage_view.own_world_3d=true
	stage_view.msaa_3d=get_viewport().msaa_3d
	stage_view.size=Vector2i(get_viewport().get_visible_rect().size)
	screen.add_child(stage_view)
	screen.texture=stage_view.get_texture()
	screen.hide()
	_prepared=Film.new()
	stage_view.add_child(_prepared)
	_prepared.setup(stops.by_lift(),stops.by_lift(),actors.size(),false,actors)
	stage_view.render_target_update_mode=SubViewport.UPDATE_ONCE
	_prepared.river.weather.mirror.render_target_update_mode=SubViewport.UPDATE_ONCE


func _start_dialogue() -> void:
	_departed=false
	_returning=false
	_hold=0.
	hud.say("")
	devices.set_process_unhandled_input(false)
	if _cast!=actors.map(func(a): return [a.look,a.fighter.weapon.base]):
		screen.get_parent().queue_free()
		_prepare_film()
	_dock=stops.stops[stops.departure]
	movie=_prepared
	movie.route.setup(stops.at_mall(_dock.room),stops.by_lift(),actors.size())
	movie.leaving=-1.
	movie.close=0.
	movie.age=scenery._age
	var local:=_dock.from_stage(Film.gate(movie.route.mall)).inverse()
	for i in actors.size():
		var rider:=movie.people[i]
		var p:=local*actors[i].fighter.position
		# Distant co-op members join out of frame while the portrait fills the view.
		if stops.stop_of(actors[i].fighter)!=_dock.room or absf(p.x-Film.gate(movie.route.mall).x)>3.8:
			p=local*_dock.arrival(i,actors.size())
		movie.positions[i]=p
		rider.fighter.position=p
		rider.actor.snap()
	movie.pads.clear()
	for seat in devices.seats:
		if seat.source==DeviceInput.Source.PAD:
			movie.pads.append(seat.device)
	movie.interact()
	screen.modulate.a=0.
	screen.show()
	stage_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS


func _input(event: InputEvent) -> void:
	if stops and stops.outward and stops.outward.turning:
		get_viewport().set_input_as_handled()
		return
	if movie==null:
		return
	get_viewport().set_input_as_handled()
	if _returning or movie.route.state==Film.Route.WALK:
		return
	if event is InputEventJoypadButton and devices._pad_seat(event.device)==null:
		return
	movie.handle(event)


func advance() -> void:
	if movie==null:
		super.advance()
		if movie:
			_save_camera()
		return
	stage_view.size=Vector2i(get_viewport().get_visible_rect().size)
	if movie.route.state==Film.Route.TRAVEL:
		_departed=true
	elif not pilots.is_empty() and movie.route.state==Film.Route.TALK and movie.talk>1.:
		movie.interact()
	movie.step(DT)
	if movie.route.state==Film.Route.TALK:
		_match_shot(movie.close,false)
		return
	if movie.route.state==Film.Route.TRAVEL:
		_cover(1.)
		return
	if not _departed:
		_match_shot(movie.close,false)
		if movie.close<=0.:
			stops.finish_passage(false)
			_resume()
		return
	_hold+=DT
	# The boat must clear the quay before the playable bank is uncovered.
	var linger:=.26 if movie.lift else 2.38
	if _hold<linger:
		return
	if not _returning:
		_returning=true
		_dock=stops.stops[world.plan.secret().other(stops.departure)]
		var to_floor:=_dock.from_stage(Film.gate(movie.route.mall))
		var points:Array[Vector3]=[]
		for p in movie.positions:
			points.append(to_floor*p)
		if not stops.finish_passage(true,points):
			push_error("Rejected passage landing")
			_resume()
			return
		for actor in actors:
			actor.snap()
			actor.present(DT,camera.global_basis.z)
		camera.snap()
		camera.advance(DT)
		_present_place()
		_save_camera()
	var pull:=clampf((_hold-linger)/1.31,0.,1.)
	_match_shot(1.-pull,true)
	if pull>=1.:
		_resume()


func _save_camera() -> void:
	_normal=camera.global_transform
	_normal_size=camera.size
	_normal_aspect=camera.keep_aspect
	_normal_near=camera.near


func _cover(amount:float) -> void:
	screen.modulate.a=amount
	get_viewport().disable_3d=amount>=1.
	if amount>=1.:
		scenery.market.weather.mirror.render_target_update_mode=SubViewport.UPDATE_DISABLED


func _match_shot(weight:float,arrival:bool) -> void:
	# Interpolate focal points, not camera origins: an orbit about a 36 m
	# boom would otherwise swing the quay several metres out of frame.
	var basis_map:=_dock.from_stage(Film.gate(movie.route.mall))
	var bank:=basis_map*movie._bank_camera(movie.route.mall,0. if arrival else 1.)
	var u:=smoothstep(0.,1.,weight)
	var axes:=_normal.basis.slerp(bank.basis,u)
	var focus:=(_normal.origin-_normal.basis.z*camera.DISTANCE).lerp(bank.origin-bank.basis.z*36.,u)
	var distance:=lerpf(camera.DISTANCE,36.,u)
	camera.global_transform=Transform3D(axes,focus+axes.z*distance)
	camera.keep_aspect=Camera3D.KEEP_HEIGHT
	var tall:=_normal_size if _normal_aspect==Camera3D.KEEP_HEIGHT else _normal_size/get_viewport().get_visible_rect().size.aspect()
	camera.size=lerpf(tall,5.47 if arrival else 1.2,u)
	camera.near=lerpf(_normal_near,30. if arrival else 35.5,u)
	hud.modulate.a=1.-smoothstep(.0,.25,weight)
	if hud.modulate.a>0. and hint.hint!=Vector2.ZERO:
		hint.hint=camera.unproject_position(_dock.clerk()+Vector3.UP*1.91)
		hint.queue_redraw()
	var opacity:=smoothstep(.33,.93,weight) if arrival else smoothstep(.46,.86,weight)
	_cover(opacity)
	if opacity<1.:
		var guide:Node3D=scenery.guides[_dock.room]
		guide.act(movie.age,movie.talk if not arrival else -1.,-1.,0.)
		guide.rotation.y=lerp_angle(Paired.PartyFrame.YAW-_dock.frame.basis.get_euler().y+.105,movie.guides[int(movie.route.mall)].rotation.y,u)
		scenery.cull(camera,camera.size)
	if opacity>0. and weight<1.:
		movie.eye.transform=basis_map.inverse()*camera.global_transform
		movie.eye.size=camera.size
		movie.eye.near=camera.near
		if not movie.lift or not movie.route.mall:
			movie.river.weather.follow(movie.eye,0.)
		else:
			movie.river.weather.mirror.follow(movie.eye)
			movie.river.weather.mirror.eye.position.y+=2.*Film.Scenery.LAND


func _resume() -> void:
	_cover(0.)
	screen.hide()
	stage_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	movie.river.weather.mirror.render_target_update_mode=SubViewport.UPDATE_DISABLED
	scenery._age=movie.age
	camera.global_transform=_normal
	camera.size=_normal_size
	camera.keep_aspect=_normal_aspect
	camera.near=_normal_near
	stops.release_inputs()
	movie=null
	for seat in devices.seats:
		seat.tapped.clear()
	devices.set_process_unhandled_input(true)
	hud.modulate.a=1.
