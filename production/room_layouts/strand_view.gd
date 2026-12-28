extends "village_view.gd"
## The pale, dressed edge always marks a drop. Unrimmed rainwater is level paving.
const Strand = preload("strand.gd")
const WAKE = preload("footfall.gdshader")
const LICHEN := Color("647e60",Shape.STONE)
const INK := Color("395451",Shape.STONE)
const SILT := Color("887c62",Shape.STONE)
var _rain: ShaderMaterial
var _pond: Vector2
var _steps := PackedVector4Array()
var _last := {}
var _cursor := 0


func jobs(from: World) -> Array[Array]:
	for f in from.sheet.fittings:
		if not f is Strand:
			continue
		if f.berth.has_area():
			_reserved.append(f.berth)
		# Keep the low stone mist over the narrow, sheltered channels. Only
		# the open bay needs the harbour's full bank of fog.
		if f.variant==Strand.SPINE:
			continue
		for pool: Rect2 in f.pools:
			var a: Vector2 = f.point(pool.position)
			var b: Vector2 = f.point(pool.end)
			waterways.append(Rect2(a,b-a).abs())
	return super.jobs(from)


func _raise(i: int) -> void:
	if i>=world.plan.rooms.size() or not world.sheet.fittings[i] is Strand:
		super._raise(i)
		return
	var f: Strand = world.sheet.fittings[i]
	var room := world.plan.rooms[i]
	var root := Node3D.new()
	root.name = "RainQuay_"+"ABC"[f.variant-Strand.SKY]
	add_child(root)
	var frame := pos(f.center.x,0,f.center.y,f.axis)
	var land := Shape.new()
	var bank := Shape.new()
	var solid := Shape.new()
	var many := {}
	var wet := ShaderMaterial.new()
	wet.shader = STONE
	weather.add_wet(wet)
	wet.set_shader_parameter("soak",.48 if f.variant==Strand.SPINE else .51)
	var tint := Color(Marks.STONES[room.kind].lerp(Color.WHITE,.55),1)
	for poly in f.paving:
		if f.variant==Strand.SPINE and poly==f.paving[-1]:
			var path := ShaderMaterial.new()
			path.shader = STONE
			path.set_shader_parameter("soak",.19)
			weather.add_wet(path)
			var spine := Shape.new()
			spine.slab(poly,0,Color(1,.99,.92,.65 if f.axis==0 else .75))
			_put(root,spine,path,false,true).name = "DryRidge"
		else:
			land.slab(poly,0,tint)
	_put(root,land,wet,false,true).name = "RainStone"
	var cut := PackedVector2Array()
	for v in f.rim:
		cut.append(f.point(v))
	for wall: Walls.Wall in world.sheet.walls[i]:
		if cut.is_empty():
			_outer_edge(room,many,bank,wall)
		else:
			for run in Geometry2D.clip_polyline_with_polygon(PackedVector2Array([wall.from,wall.to]),cut):
				if run[0].distance_to(run[-1])<.1:
					continue
				var part := Walls._wall(run[0],run[-1],wall.outward)
				Walls._look_behind(part,_floors)
				_outer_edge(room,many,bank,part)
	for key: StringName in many:
		_scatter(root,key,many[key])
	_doors(root,solid,room)
	_put(root,bank,_solid,false,true)
	_put(root,solid,_solid,true,false)
	for p in f.props:
		if p is Fragile:
			_prop(root,p)
		elif p.def.look==&"tide_stone":
			_mooring(root,pos(p.at.x,0,p.at.y,p.turn),f.local(p.at).x>0)
	match f.variant:
		Strand.SKY: _mirror_pool(root,wet,f)
		Strand.SPINE: _rills(root,f,frame)
		Strand.COVE: _half_moon(root,f,frame)
	var box := AABB(World.solid(Vector2(room.bounds.position)),World.solid(Vector2(room.bounds.size)))
	if f.berth.has_area():
		box = box.merge(AABB(World.solid(f.berth.position),World.solid(f.berth.size)))
	add_piece(root,box.grow(3))


func _outer_edge(room: Plan.Room,many: Dictionary,bank: Shape,wall: Walls.Wall) -> void:
	_rail(many,wall,false,_near_door(room,wall.from),_near_door(room,wall.to))
	_bank(bank,wall)


func _mirror_pool(root: Node3D,wet: ShaderMaterial,f: Strand) -> void:
	_pond = f.center
	wet.set_shader_parameter("basin",Vector4(_pond.x,_pond.y,Strand.MIRROR_RADIUS,0))
	_rain = ShaderMaterial.new()
	_rain.shader = WAKE
	weather.add_wet(_rain)
	_steps.resize(8)
	_rain.set_shader_parameter("steps",_steps)
	_rain.set_shader_parameter("radius",Strand.MIRROR_RADIUS)
	var disc := Shape.new()
	disc.ring(Vector3.UP*.004,0,Strand.MIRROR_RADIUS,48,Color.WHITE)
	var node := _put(root,disc,_rain,false,true)
	node.name = "Footfall"
	node.position = World.solid(_pond)


func present(session: Session,delta: float) -> void:
	super.present(session,delta)
	if _rain==null:
		return
	var changed := false
	for k in _steps.size():
		if _steps[k].w>0:
			_steps[k].z += delta
			if _steps[k].z>=.96:
				_steps[k] = Vector4.ZERO
			changed = true
	for hero in session.battle.fighters:
		var at := Vector2(hero.global_position.x,hero.global_position.z)-_pond
		if not hero.alive() or at.length()>Strand.MIRROR_RADIUS-.21:
			_last.erase(hero.slot)
			continue
		var last: Vector2 = _last.get(hero.slot,at)
		if not _last.has(hero.slot):
			_last[hero.slot] = at
		var distance := at.distance_to(last)
		if distance<.78:
			continue
		_last[hero.slot] = at
		if distance>2.1:
			continue
		_steps[_cursor] = Vector4(at.x,at.y,0,1.42 if hero.dodging() else 1)
		_cursor = (_cursor+1)%_steps.size()
		changed = true
	if changed:
		_rain.set_shader_parameter("steps",_steps)


func _mooring(root: Node3D,frame: Transform3D,lit: bool) -> void:
	var s := Shape.new()
	s.dressed(pos(0,0,0),Vector3(2.636,.157,1.119),.115,SLATE)
	s.dressed(pos(0,.157,0),Vector3(2.47,.338,.94),.081,GRANITE)
	s.dressed(pos(0,.495,0),Vector3(2.587,.119,1.04),.055,RIM)
	for hand: float in [-1,1]:
		for k in 6:
			var x := (k-2.5)*.39
			var a := Vector3(x-.16,.323,hand*.47)
			var b := Vector3(x,.32+.05*hand,hand*.47)
			s.stick(a,b,.021,SLATE)
			s.stick(b,a+Vector3(.32,0,0),.021,SLATE)
	# A worn bronze ring, its iron staple and a length of line left behind.
	var peg := pos(-.775,.614,0)
	s.tube(peg,.27,.228,.079,INK,16)
	s.tube(peg*pos(0,.077,0),.164,.135,.085,BRASS,14)
	var hoop := peg*pos(.147,.147,0,-.44).rotated_local(Vector3.BACK,-.41)
	for k in 20:
		var a := k*TAU/20
		var b := (k+1)*TAU/20
		s.stick(hoop*Vector3(.234*cos(a),0,.234*sin(a)),hoop*Vector3(.234*cos(b),0,.234*sin(b)),.037,IRON,8)
	if lit:
		var lantern := pos(.762,.614,0,PI*.25).scaled_local(Vector3(.79,.71,.79))
		_lamp(s,lantern*pos(0,-.536,0))
		_glow(root,frame*Vector3(.762,.834,0),.67)
		for i in 5:
			var rim := pos(-.04,.629+i*.035,.21,.19*i)
			for j in 20:
				var a := TAU*j/20
				var b := TAU*(j+1)/20
				var r := .213+.018*sin(i*1.17)
				s.stick(rim*Vector3(r*cos(a),0,r*sin(a)),rim*Vector3(r*cos(b),0,r*sin(b)),.019,HEMP)
		_rope(s,Vector3(-.412,.692,.054),Vector3(-.196,.629,.177),.019)
	else:
		_hat(s,pos(.734,.618,.022),.41)
		_rope(s,Vector3(-.419,.689,.03),Vector3(.112,.658,.482),.033)
		_rope(s,Vector3(.112,.658,.482),Vector3(.168,.153,.548),.007)
	var model := _put(root,s,_solid,true,false)
	model.name = "MooringStone"
	model.transform = frame


func _rills(root: Node3D,f: Strand,frame: Transform3D) -> void:
	var shell := Shape.new()
	var coping := Shape.new()
	var lilies := Shape.new()
	for pool in f.pools:
		var a := pool.position
		var b := pool.end
		var corners := [a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]
		var edges := []
		var joints := {}
		for k in 4:
			_join(edges,joints,corners[k-1],corners[k],pool,false)
		for line in edges:
			_edge(shell,coping,line[0],line[1],false)
		for joint: Dictionary in joints.values():
			_post(shell,coping,joint.at+joint.shift,false)
		var hand := signf(pool.get_center().x)
		var x := pool.get_center().x
		var z := pool.get_center().y
		var end := z+hand*(Strand.RUN*.5-.83)
		var at := pos(x,-1,end)
		shell.dressed(at,Vector3(1.23,1,.85),.082,SLATE)
		_stone_light(coping,pos(x,0,end))
		_glow(root,frame*Vector3(x,.76,end),.74)
		_reeds(lilies,pos(x+.47*hand,-.55,end-.63*hand),9)
		_leaves(lilies,pos(x-1.49*hand,0,z+1.62*hand),hand,-hand)
		_lotus_stand(lilies,pos(x-.21*hand,-Weather.DROP,z-2.44*hand),f.season+int(hand))
		for j in 3:
			var scale := .37+.17*j
			var stone := pos(x-.49*hand,-.73,end+(.37-.4*j)*hand,.28*j)
			shell.dressed(stone,Vector3(.72*scale,.51*scale,.89*scale),.166,LICHEN)
	_put(root,shell,_solid,false,true).transform = frame
	_put(root,coping,_solid,true,false).transform = frame
	_put(root,lilies,_solid,false,false).transform = frame


func _lotus_stand(s: Shape,at: Transform3D,seed_value: int) -> void:
	# Lift a few leaves clear of the water; curl the split rim toward the stem.
	for i in 6:
		var yaw := 2.39*i+.18*seed_value
		var base := at*pos(cos(yaw)*.35,0,sin(yaw)*.86,yaw)
		var h := .19+.086*(i%3)
		var r := .235+.043*((i+1)%3)
		var pivot := base*pos(.108,h,0)
		s.stick(base*Vector3(0,-.14,0),pivot.origin,.011,WILLOW)
		var leaf := pivot.rotated_local(Vector3.RIGHT,.45*sin(yaw))
		var green := Shape.of(["58886e","4c8069","7e994f"][i%3],Shape.CLOTH)
		s.sheet(func(u: float,v: float) -> Vector3:
			var a := .19+u*(TAU-.38)
			return leaf*Vector3(cos(a)*r*v,.074*v*v+.016*sin(6*a)*v,sin(a)*r*v),
			func(u: float,v: float) -> Color:
				return green.lightened(v*(.12+.05*sin(u*27))),16,3)
		if i%3==0:
			var bloom := base*pos(-.078,h+.164,-.057)
			s.stick(base*Vector3(-.035,-.09,0),bloom.origin,.013,WILLOW)
			for j in 12:
				var petal := (bloom*pos(0,0,0,j*2.4)).rotated_local(Vector3.BACK,-.38-.052*j)
				s.lathe(petal,PackedVector2Array([Vector2(.022,0),Vector2(.064,.137),
					Vector2(.051,.172),Vector2(0,.227)]),Shape.of("f1af9b" if j%3 else "fff2d4",Shape.CLOTH),6,true)
			s.ball(bloom*Vector3(0,.153,0),.055,HEMP)


func _stone_light(s: Shape,at: Transform3D) -> void:
	s.dressed(at,Vector3(1.21,.13,.824),.076,RIM)
	s.lathe(at*pos(0,.13,0),PackedVector2Array([Vector2(.36,0),Vector2(.34,.071),
		Vector2(.203,.128),Vector2(.17,.26),Vector2(.245,.36),Vector2(.325,.406)]),GRANITE,8)
	_lamp(s,at)
	for x: float in [-.13,0,.13]:
		for side: float in [-1,1]:
			s.box(at*pos(x,.602,side*.149),Vector3(.014,.311,.014),RAIL)
			s.box(at*pos(side*.149,.602,x),Vector3(.014,.311,.014),RAIL)
	for y: float in [.657,.856]:
		s.block(at*pos(0,y,0),Vector3(.31,.015,.31),.005,RAIL)


func _half_moon(root: Node3D,f: Strand,frame: Transform3D) -> void:
	var quay := Shape.new()
	var edge := Shape.new()
	var pads := Shape.new()
	var hub := Vector2(0,-Strand.RADIUS-2)
	for hand: float in [-1,1]:
		var x := (Strand.RADIUS-.16)*hand
		var z := hub.y-Strand.THROAT*.5
		quay.box(pos(x,-DEPTH,z),Vector3(.36,DEPTH,Strand.THROAT+.02),GRANITE)
		edge.dressed(pos(x-.101*hand,0,z),Vector3(.505,.152,Strand.THROAT),.041,RIM)
		_reeds(pads,pos(hand*5.28,-Weather.DROP,z),11)
		_leaves(pads,pos(hand*2.84,0,z-1.65),hand,1)
	var n := Strand.SEGMENTS
	for k in n:
		var a := f.rim[k+1]-hub
		var b := f.rim[k+2]-hub
		# The sides of adjacent ashlar blocks converge toward the centre of the bay.
		# The two darker courses are below the walking surface, inside the collider.
		_course(quay,hub,a,b,6.25,5.72,-1.41,.015,SLATE)
		_course(quay,hub,a,b,5.73,5.31,-1.41,-.185,GRANITE if k%3 else LICHEN)
		_course(quay,hub,a,b,5.32,4.87,-1.41,-.389,LICHEN if k%4 else SILT)
		_course(quay,hub,a,b,4.88,4.39,-1.41,-.59,INK)
		_course(edge,hub,a,b,6.22,5.71,.015,.152,RIM if k%3 else IVORY)
		if k in [3,12]:
			var light := hub+(a+b).normalized()*5.08
			var base := pos(light.x,0,light.y,PI*((k+.5)/n-.5))
			quay.dressed(base*pos(0,-1,0),Vector3(1.22,1,.85),.049,SLATE)
			_stone_light(edge,base)
			_glow(root,frame*Vector3(light.x,.78,light.y),.93)
		elif k%4==0:
			var v := hub+a.normalized()*5.97
			edge.tube(pos(v.x,.152,v.y),.124,.1,.037,JADE,14)
			edge.tube(pos(v.x,.189,v.y),.066,.054,.014,BRASS,14)
	_lotus_stand(pads,pos(2.97,-Weather.DROP,hub.y+1.31),f.season)
	_put(root,quay,_solid,false,true).transform = frame
	_put(root,edge,_solid,true,false).transform = frame
	_put(root,pads,_solid,false,false).transform = frame
	var distant := Shape.new()
	_mist_bridge(distant)
	var bridge := _put(root,distant,_solid,false,false)
	bridge.name = "DistantArch"
	var side := 1 if f.axis==0 else -1
	bridge.transform = frame*pos(-1.94*side,-Weather.DROP,hub.y-3.49,.432*side).scaled_local(Vector3.ONE*.46)
	_paper_light(root,frame*pos(-.71*side,-Weather.DROP,hub.y+3.31,.57))


func _paper_light(root: Node3D,at: Transform3D) -> void:
	var s := Shape.new()
	s.tube(pos(0,0,0),.123,.197,.077,JADE)
	for k in 10:
		var petal := pos(0,.038,0,k*TAU/10).rotated_local(Vector3.BACK,-1.01 if k%2 else -.72)
		s.sheet(func(u: float,v: float) -> Vector3:
			var width := .111*sin(PI*v)
			return petal*Vector3(.086-.065*v*v+.056*absf(u-.5),v*.311,width*(2*u-1)),
			func(_u: float,v: float) -> Color: return Shape.of("ffbf7d" if v<.61 else "ffdda9",Shape.GLOW),3,6)
	s.ball(Vector3(0,.149,0),.075,Shape.of("ffefc1",Shape.GLOW))
	var light := _put(root,s,_solid,false,false)
	light.name = "FoldedLotus"
	light.transform = at
	_boats.append([light,at,1.73])
	_glow(root,at*Vector3.UP*.155,.48)


func _course(s: Shape,hub: Vector2,a: Vector2,b: Vector2,outer: float,inner: float,base: float,top: float,stone: Color) -> void:
	var bottom := PackedVector3Array()
	var cap := PackedVector3Array()
	var crown := PackedVector3Array()
	for corner: Vector2 in [Vector2(0,outer),Vector2(1,outer),Vector2(1,inner),Vector2(0,inner)]:
		var v := hub+a.lerp(b,lerpf(.004,.996,corner.x))*corner.y/Strand.RADIUS
		var bevel := hub+a.lerp(b,lerpf(.022,.978,corner.x))*(corner.y+(.024 if corner.y==inner else -.024))/Strand.RADIUS
		bottom.append(World.solid(v)+Vector3.UP*base)
		cap.append(World.solid(v)+Vector3.UP*(top-.025))
		crown.append(World.solid(bevel)+Vector3.UP*top)
	for k in 4:
		s.quad(bottom[k],bottom[k-1],cap[k-1],cap[k],stone)
		s.quad(cap[k],cap[k-1],crown[k-1],crown[k],stone.lightened(.13))
	s.quad(crown[3],crown[2],crown[1],crown[0],stone)


func _mist_bridge(s: Shape) -> void:
	# A little humpback bridge seen broadside, with two smaller flood arches.
	# No door finials or approach boards: this is a silhouette out at sea.
	var pale := Shape.of("9caeaa",Shape.STONE)
	var shadow := Shape.of("647b7c",Shape.STONE)
	for span: Vector3 in [Vector3(-5.89,1.78,1.01),Vector3(0,3.51,2.42),Vector3(5.89,1.78,1.01)]:
		var last := Vector3.ZERO
		var top := Vector3.ZERO
		for j in 21:
			var a := PI*j/20
			var x := span.x-span.y*cos(a)
			var here := Vector3(x,.04+span.z*sin(a),.72)
			var next := Vector3(x,1.04+1.96*exp(-.032*x*x),.72)
			if j:
				var back := Vector3.FORWARD*1.44
				s.quad(last,top,next,here,GRANITE)
				s.quad(last,here,here+back,last+back,shadow)
				s.quad(top,top+back,next+back,next,pale)
				s.stick(last,here,.099,pale,8)
				s.stick(top,next,.086,pale,8)
				s.stick(top+Vector3.UP*.397,next+Vector3.UP*.397,.061,pale,8)
				if j%2==0:
					s.stick(here,next,.013,shadow)
			if j%4==0:
				s.block(pos(x,next.y,.728),Vector3(.141,.518,.15),.022,pale)
				s.ball(next+Vector3.UP*.56,.099,pale,8,4)
			top = next
			last = here
	for hand: float in [-1,1]:
		for x: float in [3.81,7.91]:
			var height := 1.04+1.96*exp(-.032*x*x)
			s.block(pos(hand*x,-.44,0),Vector3(.637,height+.441,1.456),.032,GRANITE)
			s.block(pos(hand*x,-.18,0),Vector3(.868,.584,1.87),.071,shadow)
			s.dressed(pos(hand*x,.361,0),Vector3(.95,.112,1.942),.047,pale)
			s.block(pos(hand*x,height,0),Vector3(.747,.41,1.53),.041,pale)
			if x>7:
				for j in 5:
					var rock := pos(hand*(x+.19*j),-.46,.84*sin(j*2.36),j*2.74)
					s.dressed(rock,Vector3(1.32,1.72-.22*j,1.65),.31,shadow if j%2 else GRANITE)
				_reeds(s,pos(hand*8.87,.329,.47),13)
				_reeds(s,pos(hand*7.86,.422,1.48),9)
				continue
			Goods._lantern(s,pos(hand*x,height-.92,.97),.215,"ffc170")
			s.stick(Vector3(hand*x,height,.97),Vector3(hand*x,height-.61,.97),.029,RAIL)
