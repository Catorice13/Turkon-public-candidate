extends "res://floors/scenery.gd"
## Both builders use the same plan indices. Each builds only its own rooms and lanes.
const Guide = preload("../fog_ferry/attendant.gd")
const Scenery = preload("res://floors/scenery.gd")
const Transfer = preload("../dungeon_floor/transfer.gd")
const Terminal = preload("../fog_ferry/reception_view.gd")
const Flip = preload("../morning_room/view/flip.gd")
const GalleryCorner = preload("corner.gd")
var corner:GalleryCorner
var _glass_parts:Array[GeometryInstance3D]=[]
var flip:Flip
var elevation := 0.
var market := Market.new()
var mall := Mall.new()
var guides := {}
var terminals := {}
var _market_air: Environment
var _mall_air: Environment
var _air: WorldEnvironment
var _lights: Mall.Light
var _mall_on := false
var _age := 0.
var _unused := Node3D.new()
var _near_bridge := false


func belongs(view: Scenery, i: int, plot: int) -> bool:
	var plan := view.world.plan
	var room := i
	if i >= plan.rooms.size():
		var link := plan.links[i-plan.rooms.size()]
		room = -1 if link.way==Plan.Way.SECRET else link.a
	if room>=0 and plan.rooms[room].plot==plot:
		return true
	var empty := Node3D.new()
	_unused.add_child(empty)
	view.add_piece(empty,AABB())
	return false


class Market:
	extends "strand_view.gd"
	var plot := 0
	var pier:Node3D
	var balcony:Node3D

	func _raise(i: int) -> void:
		if not get_parent().belongs(self,i,plot):
			return
		if plot==0 and i==world.plan.rooms.size()+world.plan.one_way().index:
			var root := Node3D.new()
			add_child(root)
			pier=Node3D.new()
			balcony=Node3D.new()
			root.add_child(pier)
			root.add_child(balcony)
			var box := Rect2(Plan.lane_rect(world.plan.one_way(),0))
			add_piece(root,AABB(World.solid(box.position),World.solid(box.size)).grow(4.))
			return
		super._raise(i)

	func _mark_one_way() -> void:
		if plot!=0:
			return
		var link := world.plan.one_way()
		var span := world.one_way_line()
		var half := link.width*.5
		var dock := link.along(span)
		var pool:Vector3=world.get_parent().outward.pool
		_stone.set_shader_parameter("basin",Vector4(pool.x,pool.z,Transfer.Outward.Sample.POOL,.16))
		_arrows(pier,link,span-3.76)
		var s := Shape.new()
		var paving := Shape.new()
		var frame := Transform3D(Basis(Vector3.UP,atan2(dock[1].x,dock[1].y)),World.solid(dock[0]))
		var edge := dock[1].orthogonal()*half
		paving.slab(PackedVector2Array([link.points[0]-edge,link.points[0]+edge,dock[0]+edge,dock[0]-edge]),0.,Color.WHITE)
		s.block(frame*pos(0,-DEPTH,-span*.5),Vector3(link.width,DEPTH-.036,span),.026,RIM)
		for side:float in [-1.,1.]:
			var n := ceili(span/1.85)
			for i in n:
				var p := frame*pos(half*side,0,-span*i/n,PI*.5)
				_good(pier,&"post_tall" if i==0 else &"post_low",p)
				_good(pier,&"rail_low",(p*pos(.5*span/n,0,0)).scaled_local(Vector3(span/n-.14,1,1)))
			var lamp := frame*pos(half*side,.89,-.07)
			Goods._lantern(s,lamp,.213,"ffbd79")
			_glow(pier,lamp.origin,.91)
		_good(pier,&"rail_low",frame.scaled_local(Vector3(link.width-.18,1,1)))
		_put(pier,paving,_stone,false,true)
		_put(pier,s,_solid,true,false)
		get_parent().mall.balcony(balcony,frame,span,half)

	func _hide_secret() -> void:
		super._hide_secret()
		if plot!=0:
			return
		var link := world.plan.secret()
		var door := link.door(link.a)
		var at := Transform3D(Basis(Vector3.UP,atan2(door[1].x,door[1].y)),World.solid(door[0]))
		var counter := at*pos(0,0,-.53)
		var plinth := Shape.new()
		plinth.block(at*pos(0,-DEPTH,-.73),Vector3(link.width,DEPTH,1.09),.025,RIM)
		_put(_plugs[0],plinth,_solid,true,true)
		_good(_plugs[0],&"stall",counter.scaled_local(Vector3((link.width-.06)/3.2,1,1)))
		_puff(_plugs[0],counter*Vector3(-.3*link.width,1.48,0),.52)


class Mall:
	extends "stage_view.gd"
	var plot := 1

	func _flagship(from: World) -> int:
		# The docks share variant numbers 0-2 with the queues. Only count real
		# mall frontage; a balcony or a gap behind the wall breaks a shop row.
		var best := -1
		var longest := 0.0
		for room in from.plan.rooms:
			if room.plot != plot or room.kind != Plan.Kind.FIGHT:
				continue
			if best < 0:
				best = room.index
			var fit := from.sheet.fittings[room.index]
			for wall: Walls.Wall in from.sheet.walls[room.index]:
				if wall.outward.y >= -.95 or (fit is Hall and fit.balcony == wall):
					continue
				var width := wall.from.distance_to(wall.to) / wall.behind.size()
				var run := 0.0
				for depth in wall.behind:
					run = run + width if _step_of(depth) == TALLEST else 0.0
					if run > longest:
						longest = run
						best = room.index
		return best

	func _raise(i: int) -> void:
		if get_parent().belongs(self,i,plot):
			super._raise(i)

	func _mark_one_way() -> void:
		# The moving escalator replaces the old turnstiles.
		pass

	func _gallery(_under:Forge,_fore:Forge,_glass_mesh:Forge,_tiles:Forge,_stairs:RiserView) -> void:
		pass

	func balcony(root:Node3D,at:Transform3D,span:float,half:float) -> void:
		var f := Forge.new()
		f.box(at*pos(0,-.46,span*.5),Vector3(half*2.,.45,span),Coat.trim,.029)
		f.box(at*pos(0,-.31,span*.5),Vector3(half*2.+.018,.042,span+.013),Coat.warm)
		for side:float in [-1.,1.]:
			f.box(at*pos(half*side,0,span*.5),Vector3(.15,.19,span),Coat.stone)
			f.box(at*pos(half*side,.57,span*.5),Vector3(.09,.057,span),Coat.steel,.016)
			var count := ceili(span/1.45)
			for i in count:
				f.box(at*pos(half*side,.18,i*span/count),Vector3(.071,.399,.071),Coat.dark_steel)
		f.box(at*pos(0,0,.076),Vector3(half*2.,.42,.162),Coat.stone,.022)
		f.box(at*pos(0,.42,.076),Vector3(half*2.,.052,.171),Coat.cool)
		_put(root,"Arrival",f,_solid,true)
		var floor_mesh := Forge.new()
		var a := at*Vector3(-half,0,0)
		var b := at*Vector3(half,0,span)
		_plate(floor_mesh,_corners(Rect2(Vector2(a.x,a.z),Vector2(b.x-a.x,b.z-a.z)).abs()),Color.WHITE)
		_put(root,"Tiles",floor_mesh,_tile,false)

	func _hide_secret() -> void:
		super._hide_secret()
		var link := world.plan.secret()
		var room := link.a if plot==0 else link.b
		var port := link.door(room)
		var rim := Forge.new()
		var frame := _frame(port[0],-port[1])
		for side:float in [-1.,1.]:
			var pier := frame*pos((world.plan.door_width*.5+.119)*side,0,-Walls.THICK*.5)
			rim.box(pier,Vector3(.236,RAIL,.347),Coat.dark_steel,.025)
			rim.box(pier*pos(0,RAIL-.086,0),Vector3(.244,.034,.353),Coat.cool,.011)
			rim.box(pier*pos(0,RAIL-.03,0),Vector3(.248,.061,.357),Coat.steel,.014)
		_put(pieces[room],"PortalPosts",rim,_solid,true)
		if plot!=0:
			return
		_plugs[0].get_node("Panel").hide()
		var door := link.door(link.a)
		var at := _frame(door[0],-door[1])
		var solid := Forge.new()
		var span := world.plan.door_width+.06
		for side: float in [-1,1]:
			var foot := at*pos(span*.5*side,0,.055)
			solid.box(foot,Vector3(.27,.065,.29),Coat.black,.024)
			solid.box(foot*pos(0,.065,0),Vector3(.063,.94,.063),Coat.steel,.012)
			solid.box(foot*pos(0,.94,0),Vector3(.112,.15,.11),Coat.black,.018)
		var tape := Coat.new(Color("ffbd2c"),.43,0.,0.,.65)
		var ink_band := Coat.new(Color("211e1a"),.41,0.,0.,.65)
		for j in 2:
			var ribbon := at*pos(0,.48+.46*j,.065)
			solid.box(ribbon,Vector3(span,.121,.021),tape)
			for i in 13:
				var stripe := ribbon*pos(span*((i+.5)/13.-.5),.005,0)
				solid.box(stripe.rotated_local(Vector3.BACK,-.45),Vector3(.083,.119,.024),ink_band)
		_put(_plugs[0],"SafetyTape",solid,_solid,true)


func jobs(from: World) -> Array[Array]:
	var out := super.jobs(from)
	var s := world.get_parent() as Transfer
	s.prepare(world)
	mall.plot = s.plot_themes.find(&"mall")
	market.plot = s.plot_themes.find(&"morning")
	for dock:Transfer.Reception in s.stops.values():
		market._reserved.append(dock.yard.merge(dock.hall).grow(.6))
	add_child(_unused)
	_unused.hide()
	add_child(market)
	add_child(mall)
	out.append_array(market.jobs(from))
	out.append(["Market light",_store_market])
	out.append_array(mall.jobs(from))
	if s.outward.stairs:
		mall.ground.risers.append(s.outward.stairs)
	out.append(["Passage landings",_landings])
	return out


func _store_market() -> void:
	# Retain the theme resource without registering two environments in one world.
	var sky := market.weather.find_children("*","WorldEnvironment",false,false)[0] as WorldEnvironment
	_market_air = sky.environment
	sky.free()


func _landings() -> void:
	var session := world.get_parent() as Transfer
	_air = mall.find_children("*","WorldEnvironment",true,false)[0]
	_lights = _air.get_parent()
	_mall_air = _air.environment
	if mall.plot==1 and mall._exit==null:
		mall._build_exit()
	for i in world.sheet.walls.size():
		var room := i if i<world.plan.rooms.size() else world.plan.links[i-world.plan.rooms.size()].a
		var view: Scenery = market if world.plan.rooms[room].plot==market.plot else mall
		add_piece(view.pieces[i],view._boxes[i])
	var link := world.plan.secret()
	var inks := Guide.inks()
	# On the departure side this is an ordinary battle door from frame one.
	if mall.plot==1:
		for shutter in mall._shutters:
			shutter[1]=false
	else:
		for curtain in market._curtains:
			curtain[4]=false
	for room: int in [link.a,link.b]:
		var is_mall := world.plan.rooms[room].plot==mall.plot
		var dock := Terminal.new()
		add_child(dock)
		dock.build(session.stops[room],market,mall,session.by_lift(),is_mall,inks)
		terminals[room]=dock
		guides[room]=dock.guide
		dock.hide()
	if market.plot==0:
		flip=Flip.new()
		add_child(flip)
		flip.setup(market.weather)
		flip._lens.set_shader_parameter("two_banks",true)
		for node:GeometryInstance3D in market.balcony.find_children("*","GeometryInstance3D",true,false):
			_glass_parts.append(node)
	else:
		var stairs := session.outward.stairs
		corner=GalleryCorner.new()
		add_child(corner)
		corner.setup(market,mall,stairs,_market_air)
	_switch(mall.plot==0)


func _switch(to_mall: bool) -> void:
	_mall_on = to_mall
	_lights.visible = to_mall
	mall._backdrop.visible = to_mall
	market.weather.visible = not to_mall
	if to_mall:
		market.weather.mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if market._brook:
			market._brook.reset()
	_air.environment = _mall_air if to_mall else _market_air


func present(session: Session,delta: float) -> void:
	_age += delta
	var hero := session.battle.fighters[0]
	_near_bridge = false
	var bridge := world.plan.one_way().index
	for f in session.battle.fighters:
		if session.link_of(f)==bridge:
			_near_bridge=true
			break
	var on_mall_side := (session.past_line(hero)>0.) == (mall.plot==1)
	var one := world.plan.one_way()
	if flip:
		if flip.stage==Flip.Stage.TURN:
			on_mall_side=flip._age>=Flip.TURN_SECONDS*.50
		if flip.stage==Flip.Stage.REST:
			if not on_mall_side and flip.coming.is_empty():
				flip.aim([market.pier,pieces[one.a]],[market.balcony,pieces[one.b]],session.outward.pool,session.outward.landing)
			elif on_mall_side and not flip.coming.is_empty():
				flip.reset()
				flip.coming=[]
				flip.leaving=[]
	else:
		# Keep the physics plane at the party's feet. The two sets meet at the top.
		var stairs: Mall.Riser = session.outward.stairs
		if session.link_of(hero)==bridge:
			elevation=stairs.slope_at(Session.flat(hero.position))
		else:
			elevation=0. if on_mall_side else stairs.b_height
		# A dash can carry the last rider through the doorway before the camera.
		var trailing:=corner.progress>0. and corner.progress<1. and session.room_of(hero) in [one.a,one.b]
		corner.track(get_viewport().get_camera_3d(),_near_bridge or trailing,on_mall_side)
		on_mall_side=corner.progress<1.
		mall.position.y=-elevation
		market.position.y=stairs.b_height-elevation
	if on_mall_side!=_mall_on:
		_switch(on_mall_side)
	if corner:
		market.weather.visible=corner.progress>0.
		if corner.progress==0.:
			market.weather.mirror.render_target_update_mode=SubViewport.UPDATE_DISABLED
	mall.ground.clock = session.battle.ticks*delta
	# Only one local foley bank should consume this tick's events.
	var active: Scenery = mall if _mall_on else market
	active.present(session,delta)
	if not flip and not _mall_on and _near_bridge:
		for view in mall._risers:
			view.move(mall.ground.clock)
	for room: int in terminals:
		var dock:Terminal=terminals[room]
		dock.visible = dock.mall_side==_mall_on and session.accessible(room) and hero.position.distance_squared_to(dock.position)<1600.
		dock.position.y=-elevation if dock.mall_side else 0.
		if dock.visible:
			dock.present(_age)
	# The first-side blockade is removed off camera, not lowered through the floor.
	for view in [market,mall]:
		view._plugs[0].visible = not world.secret_open
		view._plugs[0].position.y = 0.
		view._plugs[1].hide()


func cull(camera: Camera3D,height: float) -> void:
	super.cull(camera,height)
	if _mall_on:
		mall.cull(camera,height)
		# The flip moves the optical centre independently of the camera rig.
		# Keep the backdrop quad (and its projection) on that centre.
		if flip:
			var view:=camera.get_camera_transform()
			mall._backdrop.global_position=view.origin-view.basis.z*150.
			mall._view.set_shader_parameter("eye",Vector2(view.origin.dot(view.basis.x),view.origin.y-view.basis.z.y*40.))
	else:
		market.cull(camera,height)
	var one:=world.plan.one_way()
	var bridge:=world.plan.rooms.size()+one.index
	var party:=world.get_parent() as Transfer
	var at_exit:=party.battle.fighters.any(func(f): return party.room_of(f)==one.b)
	var overlap:=corner!=null and corner.progress>0. and corner.progress<1.
	if not overlap:
		var offstage: Scenery = market if _mall_on else mall
		for i in offstage.pieces.size():
			if not flip or i!=bridge or not (at_exit or _near_bridge):
				offstage.pieces[i].hide()
	if corner:
		corner.compose(camera,market.weather,mall.ground.clock,at_exit or _near_bridge or overlap)
	if flip:
		market.pier.visible=not _mall_on
		market.balcony.visible=_mall_on
		flip.pose()
		var reflection:=not _mall_on and flip.stage!=Flip.Stage.SETTLE
		for part in _glass_parts:
			part.layers=Market.Mirror.TWIN if reflection else 1
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if reflection else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if reflection:
			# The mirror may contain the landing, never the underside of a
			# whole random battle room, its props, probes or ceiling.
			pieces[one.b].hide()
		if flip.busy():
			pieces[bridge].show()
			if flip.stage==Flip.Stage.TURN and flip._age>flip.TURN_SECONDS*.36 and flip._age<flip.TURN_SECONDS*.68:
				for i in pieces.size():
					if i!=bridge and i!=(one.b if _mall_on else one.a):
						pieces[i].hide()
		if flip.stage==Flip.Stage.SETTLE or _mall_on:
			market.pier.hide()
			pieces[one.a].hide()
	var see: RefCounted = mall.see if _mall_on else market.see
	if see!=null:
		for f in world.get_parent().battle.fighters:
			see.follow(f,f.global_position+Vector3.UP*.9,Vector2(1.15,1.35),1./60.)
		see.present(camera,1./60.)


func mirror_jobs() -> Array[Array]:
	var out: Array[Array] = [["Atrium light",func():
		_switch(true)
		for dock:Terminal in terminals.values():
			dock.visible=dock.mall_side]]
	out.append_array(mall.mirror_jobs())
	return out
