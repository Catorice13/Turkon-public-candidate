extends "../water_gates/harbour.gd"
## Only the masonry, boats and pooled water drops come from the former test dock.
const T = preload("tide.gd")
const Mark = preload("../seat_mark.gd")
const MIRROR = preload("mirror.gdshader")
const RAY = preload("ray.gdshader")
const Thief = preload("thief.gd")
const SUNKEN := 8
var thief: Thief
var wake := PackedVector2Array()
var bridge: Node3D
var silhouette: MeshInstance3D
var prompt_keys: Array[String] = []
var prompts: Array[Label3D] = []
var fractured := -200
var under: SubViewport
var eye: Camera3D
var fans: Array[Array] = []
var plate: MeshInstance3D
var finish: MeshInstance3D
var marks: Array[MeshInstance3D] = []
var lamps: Array[MeshInstance3D] = []
var tokens: Array[MeshInstance3D] = []
var ripples := PackedVector4Array()
var ring_index := 0
var lanterns: Array[MeshInstance3D] = []
var jewels: Array[MeshInstance3D] = []
var screens: Array[MeshInstance3D] = []
var swimmers := PackedVector2Array([Vector2.INF,Vector2.INF,Vector2.INF,Vector2.INF])


func setup(t: T,weather: Weather) -> void:
	rotation.y = T.PartyFrame.YAW
	solid.shader = SOLID
	solid.set_shader_parameter("cloud",Weather.cloud())
	stone.shader = MIRROR
	weather.add_wet(stone)
	stone.set_shader_parameter("twin",t.mode==T.SHADE)
	stone.set_shader_parameter("chase",t.mode==T.CATCH)
	stone.set_shader_parameter("extent",T.HALF)
	ripples.resize(10)
	under = SubViewport.new()
	under.transparent_bg = true
	under.use_hdr_2d = true
	under.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	under.msaa_3d = Viewport.MSAA_2X
	add_child(under)
	eye = Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.cull_mask = SUNKEN
	eye.environment = weather.mirror.eye.environment.duplicate()
	eye.environment.background_color = Color.BLACK
	under.add_child(eye)
	stone.set_shader_parameter("dusk",under.get_texture())
	if t.mode==T.SHADE and t.count==1:
		var mirror_ink := ShaderMaterial.new()
		mirror_ink.shader = preload("echo.gdshader")
		mirror_ink.render_priority = 2
		mirror_ink.set_shader_parameter("pose",under.get_texture())
		silhouette = Models.part(QuadMesh.new(),mirror_ink)
		silhouette.layers = Weather.Mirror.REAL
		silhouette.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		silhouette.extra_cull_margin = 28.0
		add_child(silhouette)
	stone.set_shader_parameter("local_echo",t.mode==T.SHADE and t.count>1)
	stone.set_shader_parameter("contact",T.CONTACT)
	_ground(t,weather)
	_docks([1,2,0][t.mode])
	plate = _medallion(t.pad,Props.ROSE)
	if t.mode==T.DUSK:
		_maze(t)
	else:
		_score(8 if t.mode==T.CATCH else 6)
	if t.mode==T.CATCH:
		wake.resize(33)
		wake.fill(Vector2(100,100))
		thief = Thief.new()
		add_child(thief)
		thief.build(solid,t.count)
		var wells := PackedVector2Array(T.Chase.STALLS)
		wells.append(Vector2.ZERO)
		stone.set_shader_parameter("wells",wells)
	for i in t.count:
		var mark := Mark.make(i)
		mark.layers = Weather.Mirror.REAL
		add_child(mark)
		marks.append(mark)
		var hint := Label3D.new()
		hint.layers = Weather.Mirror.REAL
		hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		hint.no_depth_test = true
		hint.render_priority = 14
		hint.outline_render_priority = 13
		hint.modulate = Color("ffdd48")
		hint.outline_modulate = Mark.PAINT[i].darkened(0.68)
		hint.font_size = 48
		hint.outline_size = 13
		hint.pixel_size = 0.0068
		add_child(hint)
		prompts.append(hint)
	for i in 6:
		var spray := _drops(25,Color.WHITE)
		_batches.append(spray.multimesh)
		_bursts.append({"age":-1,"spray":spray})
	for i in (0 if t.mode==T.CATCH else 6):
		var fan := []
		for side in 5:
			var mat := ShaderMaterial.new()
			mat.shader = RAY
			mat.render_priority = 3+side
			mat.set_shader_parameter("band",side)
			mat.set_shader_parameter("gap",T.SLIT if t.challenge else T.GAP)
			mat.set_shader_parameter("extent",T.HALF)
			var beam := Models.part(QuadMesh.new(),mat)
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			beam.layers = Weather.Mirror.REAL
			beam.extra_cull_margin = 22
			add_child(beam)
			fan.append(beam)
		fans.append(fan)
	chest = Models.part(Reflection.chest_body(),solid)
	lid = Models.part(Reflection.chest_lid(),solid,Vector3(0,0.554,-0.42))
	add_child(chest)
	chest.add_child(lid)
	chest.add_child(gift)
	gift.build(solid)
	for i in 3:
		var jewel := Models.part(Models.ball(0.081),Models.paint(Color("ffbe29"),0.4,2.4),Vector3((i-1)*0.34,0.26,0.475))
		lid.add_child(jewel)
		jewels.append(jewel)


func _ground(t: T,weather: Weather) -> void:
	var floor_mesh := Shape.new()
	var edge := Shape.new()
	var banks: Array[Rect2] = []
	if t.mode==T.SHADE:
		banks.append(Rect2(-T.HALF,Vector2(T.HALF.x-0.59,2*T.HALF.y)))
		banks.append(Rect2(Vector2(0.59,-T.HALF.y),Vector2(T.HALF.x-0.59,2*T.HALF.y)))
		bridge = Node3D.new()
		add_child(bridge)
		var bed := Shape.new()
		var rim := Shape.new()
		_bank(bed,rim,Vector2(-0.59,-T.PIER),Vector2(0.59,T.PIER))
		for d: float in [-1,1]:
			rim.dressed(Props._at(0,0,d*(T.PIER-0.07)),Vector3(1.15,0.086,0.14),0.035,Props.GOLD)
		for part in [Models.part(bed.mesh(),stone),Models.part(rim.mesh(),solid)]:
			part.layers = Weather.Mirror.REAL
			bridge.add_child(part)
	else:
		banks.append(Rect2(-T.HALF,T.HALF*2+Vector2(0,1.32)))
	for r in banks:
		_bank(floor_mesh,edge,r.position,r.end)
		if r.size.x>2:
			_edge(edge,r)
	for side: float in [-1,1]:
		for j in 3:
			var x := (5.24+0.92*j)*side
			_prop(&"rail_low",x,0.033,-4.29,0,0.922)
		_prop(&"post_tall",side*4.78,0.04,-4.29)
		_prop(&"lamp",side*4.78,0.82,-4.29,PI if side>0 else 0.0).scale.y = 0.63
		if t.mode==T.SHADE:
			for j in 2:
				_prop(&"post_low",side*0.59,0.05,T.PIER*(1-2*j))
		else:
			for j in 4:
				_prop(&"rail_low",side*(0.94+1.85*j),0.017,4.318,0,1.83).scale.y=0.47
	for node in [Models.part(floor_mesh.mesh(),stone),Models.part(edge.mesh(),solid)]:
		node.layers = Weather.Mirror.REAL
		add_child(node)
	var mask := Image.create(128,128,false,Image.FORMAT_L8)
	for z in 128:
		for x in 128:
			var p := T.flat(Vector3(x-64,0,z-64)/4.0)
			for r in banks:
				if r.grow(0.18).has_point(p):
					mask.set_pixel(x,z,Color.WHITE)
					break
	weather.set_ground([mask,Rect2(-16,-16,32,32)])


func _medallion(p: Vector2,hue: Color) -> MeshInstance3D:
	var s := Shape.new()
	s.tube(Transform3D.IDENTITY,1.39,1.33,0.093,Props.TAR,48)
	s.tube(Props._at(0,0.093,0),1.32,1.31,0.034,Props.GOLD,48)
	s.tube(Props._at(0,0.127,0),1.22,1.18,0.035,hue,48)
	for i in 12:
		var f := func(u: float,v: float) -> Vector3:
			var q := Vector3(0.14+0.94*v,0.163+0.04*sin(PI*v),(u-0.5)*0.31*sin(v*PI))
			return q.rotated(Vector3.UP,TAU*i/12.0+v*0.53)
		s.sheet(f,func(_u,_v): return Props.MILK if i%2 else Props.HEMP,3,10)
	s.tube(Props._at(0,0.162,0),0.236,0.22,0.037,Props.GOLD,20)
	var item := Models.part(s.mesh(),solid,xyz(p))
	item.layers = Weather.Mirror.REAL
	add_child(item)
	return item


func _lantern(on: bool,cool: bool) -> Mesh:
	var s := Shape.new()
	var shell := Props._c("62ece9" if cool else "ffb541",Shape.GLOW) if on else Props.TAR
	var body := PackedVector2Array([Vector2(0.09,0),Vector2(0.227,0.087),Vector2(0.272,0.254),
			Vector2(0.246,0.433),Vector2(0.135,0.551),Vector2(0,0.56)])
	s.lathe(Transform3D.IDENTITY,body,shell,24,true)
	for i in 8:
		var a := TAU*i/8
		var d := Vector3(cos(a),0,sin(a))
		for k in 4:
			s.stick(d*body[k].x+Vector3.UP*body[k].y,d*body[k+1].x+Vector3.UP*body[k+1].y,0.014,Props.BARK)
	for h: float in [-0.04,0.531]:
		s.tube(Props._at(0,h,0),0.154,0.16,0.065,Props.GOLD,16)
	s.stick(Vector3.ZERO,Vector3.DOWN*0.26,0.036,Props.ROSE)
	return s.mesh()


func _score(total: int) -> void:
	var rack := Shape.new()
	for d: float in [-1,1]:
		rack.stick(Vector3(d*3.04,-0.85,-4.83),Vector3(d*3.04,1.72,-4.83),0.076,Props.BARK,12)
		rack.ball(Vector3(d*3.04,1.73,-4.83),0.112,Props.GOLD)
	rack.stick(Vector3(-3.28,1.52,-4.83),Vector3(3.28,1.52,-4.83),0.083,Props.TAR,12)
	var on := _lantern(true,false)
	var off := _lantern(false,false)
	for i in total:
		var x := (i-(total-1)*0.5)*5.88/total
		rack.stick(Vector3(x,1.54,-4.83),Vector3(x,1.11,-4.83),0.018,Props.HEMP)
		var lamp := Models.part(off,solid,Vector3(x,0.54,-4.83))
		var glow := Models.part(on,solid,lamp.position)
		add_child(lamp)
		add_child(glow)
		lamps.append(lamp)
		lanterns.append(glow)
	add_child(Models.part(rack.mesh(),solid))


func _maze(t: T) -> void:
	finish = _medallion(T.EXIT,Props.JADE)
	for wall in t.walls:
		var s := Shape.new()
		var depth: float = wall.size.y
		var n := ceili(depth/0.92)
		var below: bool = wall.plane==1
		var foot := Props.JADE if below else Props.ROSE
		s.dressed(Props._at(0,0,0),Vector3(0.81,0.28,depth),0.043,foot)
		s.dressed(Props._at(0,0.264,0),Vector3(0.823,0.06,depth),0.028,Props.HEMP if below else Props.GOLD)
		for i in n:
			var z := ((i+0.5)/n-0.5)*depth
			if below:
				Props.new()._basket(s,Props._at(0,0.314,z),0.373,0.264,"eb822f" if i%2 else "a6c54a",14)
			else:
				Props.new()._steamer(s,Props._at(0,0.319,z),0.348,1+(i%3)/2,i%3!=0)
		var model := Models.part(s.mesh(),solid,xyz(wall.pos))
		model.layers = SUNKEN if below else Weather.Mirror.REAL
		if below:
			# Keep the fruit stalls behind passing submerged players in the
			# underwater camera, without shifting their projected footprint.
			model.position.y = -3.22
			model.position.z -= 2.86/tan(deg_to_rad(42.0))
			model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			screens.append(model)
		add_child(model)
	for seal in t.seals:
		var item := Models.part(_lantern(true,seal.plane==1),solid,xyz(seal.pos,0.37))
		item.layers = SUNKEN if seal.plane==1 else Weather.Mirror.REAL
		item.scale = Vector3.ONE*1.32
		if seal.plane==1:
			item.scale.y *= -1
		add_child(item)
		tokens.append(item)
		var lamp := Models.part(_lantern(true,seal.plane==1),solid,xyz(T.EXIT+Vector2((lamps.size()-(t.seals.size()-1)*0.5)*0.59,0),0.29))
		add_child(lamp)
		lamps.append(lamp)


func ripple(p: Vector2,color: Color) -> void:
	ripples[ring_index] = Vector4(p.x,p.y,0.06,1.0)
	ring_index = (ring_index+1)%ripples.size()
	_burst(p,0.041,color)


func show_tide(t: T,cam: Camera3D) -> void:
	var time := t.ticks*T.DT
	present(time)
	cam.cull_mask &= ~SUNKEN
	under.size = Vector2i(get_viewport().get_visible_rect().size)
	eye.size = cam.size
	eye.keep_aspect = cam.keep_aspect
	eye.global_transform = cam.get_camera_transform()
	if bridge:
		if not silhouette:
			var src := cam.get_camera_transform()
			var flip := Basis.from_scale(Vector3(1,-1,1))
			eye.global_transform = Transform3D(flip*src.basis*flip,flip*src.origin)
		bridge.position.y = -(1.0-t.bridge())*1.26
		bridge.visible = t.bridge()>0.001
		stone.set_shader_parameter("linked",1.0-t.bridge())
		if silhouette:
			silhouette.visible = t.bridge()<1
			silhouette.material_override.set_shader_parameter("linked",1.0-t.bridge())
			silhouette.material_override.set_shader_parameter("clock",time)
		if t.phase==T.PLAY and t.ticks-t.started==T.PUSH_OFF+13 or t.phase==T.JOINING and t.age==28:
			for d: float in [-1,1]:
				ripple(Vector2(d*0.56,0),Color("bceee9"))
	if finish:
		for screen in screens:
			var obscured := false
			for f in t.fighters:
				var p := to_local(f.global_position)
				if t.below[f.slot] and absf(p.x-screen.position.x)<1.38 and absf(p.z-screen.position.z)<screen.mesh.get_aabb().size.z/2+1.94:
					obscured = true
			screen.transparency = move_toward(screen.transparency,0.94 if obscured else 0.0,0.17)
		finish.transparency = 0.77 if t.fighters.any(func(f):
			return t.below[f.slot] and T.flat(f.global_position).distance_to(T.EXIT)<2.6) else 0.0
	for e in t.events:
		match e.kind:
			&"ripple_cut":
				ripple(T.flat(e.at),Color("fded94"))
				if t.count==1: ripple(T.flat(e.other),Color("70fafc"))
			&"save",&"dive",&"begin",&"result",&"reset_pad": ripple(T.flat(e.at),Color("88f7ff"))
			&"burn":
				if e.echo:
					fractured = t.ticks
				ripple(T.flat(e.at),Color("47bfff") if e.echo else Color("ff491a"))
			&"surface",&"snatch": ripple(T.flat(e.at),Color("b5efef"))
			&"bonk",&"surrender": _burst(T.flat(e.at),0.93,Color("ffce48"))
			&"knock": _burst(T.flat(e.at),0.61,Mark.PAINT[e.slot].lightened(0.27))
			&"empty_lid": _burst(T.flat(e.at),0.46,Color("fff5ce"))
			&"lit": ripple(T.flat(e.at),Color("ffd356"))
			&"dodge": ripple(T.flat(e.fighter.global_position),Color("c1f5e9"))
	for i in ripples.size():
		var r := ripples[i]
		ripples[i] = Vector4(r.x,r.y,r.z+0.036,maxf(0.0,r.w-0.015))
	stone.set_shader_parameter("rings",ripples)
	stone.set_shader_parameter("clock",time)
	if thief:
		var h := t.hunt
		thief.show_hunt(t)
		# First three entries are live heads, followed by ten three-way samples.
		if t.ticks%3==0:
			for i in range(wake.size()-1,2,-1):
				wake[i] = wake[i-3]
		for i in 3:
			wake[i] = Vector2(100,100)
			if not thief.visible or i>h.decoys.size(): continue
			if i>0:
				var hit := h.decoys[i-1].fooled
				if hit>=0 and h.clock-hit>=54: continue
			wake[i] = h.at(i)
			if h.elapsed()<-10 and t.ticks%13==0:
				ripples[ring_index] = Vector4(wake[i].x,wake[i].y,0.13,0.48)
				ring_index = (ring_index+1)%ripples.size()
		stone.set_shader_parameter("wake",wake)
		stone.set_shader_parameter("widening",h.height() if h.finale() and t.phase==T.PLAY else 0.0)
	_spray()
	plate.visible = t.phase==T.WAIT
	plate.rotation.y = time*0.23+t.gathering*0.019
	plate.position.y = -0.113*t.gathering/90.0
	for f in t.fighters:
		var i := f.slot
		var pos := T.flat(f.global_position)
		var raised := (plate.visible and pos.distance_to(t.pad)<1.42) or (finish and finish.visible and pos.distance_to(T.EXIT)<1.42)
		marks[i].position = xyz(pos,0.214 if raised else 0.062)
		marks[i].visible = t.count>1 or t.mode==T.DUSK
		marks[i].scale = Vector3.ONE*(1.34 if t.below[i] else 1.0)
		if t.mode==T.DUSK and t.ticks-t.hit_at[i]<29:
			marks[i].scale *= 1.0+0.47*absf(sin(0.25*t.ticks))
			marks[i].visible = true
		prompts[i].visible = t.can_use(f)
		if prompts[i].visible:
			_key_hint(cam,i,pos,0.68 if t.below[i] else 2.03+0.06*sin(5*time))
		if bridge:
			var reflected := t.reflection(pos)
			swimmers[i] = reflected
			if silhouette:
				var size := cam.get_viewport().get_visible_rect().size
				var center := cam.unproject_position(T.point(reflected)+Vector3.UP*0.86)/size
				var scar := Vector4(center.x,center.y,size.y*1.62/cam.size,1.0-smoothstep(0,26,t.ticks-fractured))
				silhouette.material_override.set_shader_parameter("scar",scar)
		else:
			swimmers[i] = pos if t.below[i] else Vector2(100,100)
	stone.set_shader_parameter("swimmers",swimmers)
	if finish:
		finish.visible = t.phase<=T.PLAY
		finish.rotation.y = time*0.24
		for i in tokens.size():
			var low: bool = t.seals[i].plane==1
			tokens[i].visible = not t.seals[i].got
			tokens[i].position.y = (-1 if low else 1)*(0.28+0.11*sin(time*2.73+i))
			tokens[i].rotation.z = 0.11*sin(2.95*time+i)
			lamps[i].visible = not tokens[i].visible and finish.visible
	else:
		for i in lamps.size():
			lanterns[i].visible = i<t.hunt.score if t.hunt else i<t.rounds.size() and t.rounds[i]>0
			lamps[i].visible = not lanterns[i].visible
			lanterns[i].rotation.z = 0.10*sin(time*3.15+i)
			if lanterns[i].visible and not t.hunt:
				lanterns[i].scale = Vector3.ONE*(1.11 if t.rounds[i]==t.count else 0.84)
	_cast(t,time)
	_prize(t)


func _key_hint(cam: Camera3D,i: int,pos: Vector2,height: float) -> void:
	var hint := prompts[i]
	hint.text = prompt_keys[i]
	hint.position = xyz(pos,height)
	# Keep crowded keys legible in projected space, not in ground coordinates.
	for attempt in i:
		var clash := false
		for j in i:
			if not prompts[j].visible:
				continue
			var delta := cam.global_basis.transposed()*(hint.global_position-prompts[j].global_position)
			var width := 0.23+0.11*(prompt_keys[i].length()+prompt_keys[j].length())
			if absf(delta.x)<width and absf(delta.y)<0.42:
				clash = true
				break
		if not clash:
			break
		hint.global_position += cam.global_basis.y*0.48


func _cast(t: T,time: float) -> void:
	for i in fans.size():
		for part in fans[i]:
			part.visible = i<t.rays.size()
			if not part.visible:
				continue
			var ray := t.rays[i]
			var mat: ShaderMaterial = part.material_override
			mat.set_shader_parameter("head",ray.center)
			mat.set_shader_parameter("axis",ray.normal)
			mat.set_shader_parameter("tangent",ray.along)
			mat.set_shader_parameter("holes",ray.holes)
			mat.set_shader_parameter("opening",ray.opening)
			mat.set_shader_parameter("echo",ray.echo)
			mat.set_shader_parameter("bank",float(ray.bank))
			mat.set_shader_parameter("warm",ray.warm)
			mat.set_shader_parameter("clock",time)


func _prize(t: T) -> void:
	chest.visible = t.phase in [T.REVEAL,T.CLAIMED]
	if not chest.visible:
		return
	for i in jewels.size():
		jewels[i].visible = i<t.tier
	var u := smoothstep(0,43,t.age) if t.phase==T.REVEAL else 1.0
	chest.position = xyz(t.prize,0.01+1.94*sin(PI*u))
	chest.rotation = Vector3(-0.2*sin(TAU*u),-0.14+0.61*sin(PI*u),0.2*sin(TAU*u))
	chest.scale = Vector3.ONE*maxf(0.01,smoothstep(0,0.31,u))
	if t.phase==T.CLAIMED:
		gift.open(t.age,chest,lid,t.fighters[t.winner].global_position)
