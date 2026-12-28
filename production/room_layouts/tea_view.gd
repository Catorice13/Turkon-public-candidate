extends "dock.gd"
## A stone arch under a level towpath. Only the coping rises over the crown.
const Tea = preload("tea.gd")
const Terrace = preload("terrace.gd")
const R := Tea.HALF_RIVER
const W := Tea.HALF_PATH
const JADE := Color("416962",Shape.GLAZE)
const SLATE := Color("586969",Shape.STONE)
const IVORY := Color("d1cbb5",Shape.STONE)
const TABLE := Color("965834",Shape.WOOD)
const TEAL := Color("2b686e",Shape.CANVAS)
const RUSSET := Color("b34932",Shape.CANVAS)


func jobs(from: World) -> Array[Array]:
	for f in from.sheet.fittings:
		if f is Terrace:
			for pool: Rect2 in f.pools:
				var a: Vector2 = f.point(pool.position.x,pool.position.y)
				var b: Vector2 = f.point(pool.end.x,pool.end.y)
				waterways.append(Rect2(a,b-a).abs())
		elif f is Tea:
			for side: float in [-1,1]:
				var a: Vector2 = f.point(-R+.24,side*(W+.22))
				var b: Vector2 = f.point(R-.24,side*(f.half_length+.8))
				waterways.append(Rect2(a,b-a).abs())
	return super.jobs(from)


func _surround() -> void:
	super._surround()
	for f in world.sheet.fittings:
		if f is Tea:
			var half := Vector2(f.half_width(),f.half_length).rotated(-f.axis).abs()
			var origin: Vector2 = f.point(0,0)
			var channel := Vector4(origin.x,origin.y,half.x,half.y)
			for paint: ShaderMaterial in [weather.water_paint,weather.fog_paint]:
				paint.set_shader_parameter("channel",channel)


func _raise(i: int) -> void:
	if i >= world.plan.rooms.size() or not world.sheet.fittings[i] is Tea:
		super._raise(i)
		return
	var f: Tea = world.sheet.fittings[i]
	var room := world.plan.rooms[i]
	var root := Node3D.new()
	root.name = ["TeaBridge","TeaWalk","TeaIsles"][f.variant-3]
	add_child(root)
	var ground := Shape.new()
	var bank := Shape.new()
	var solid := Shape.new()
	var many := {}
	for side in f.banks:
		ground.slab(side,0,Color(Marks.STONES[room.kind].lerp(Color.WHITE,.55),1))
	if f is Terrace:
		for path: Rect2 in f.decks:
			var a := path.position
			var b := path.end
			var across := is_equal_approx(path.size.x,2*Terrace.TURN) and f.variant==Terrace.BEND
			var laid := .5 if across==(f.axis!=0) else .25
			if f.variant==Terrace.ISLES and path.size.x>Terrace.ISLAND:
				laid = 1
			ground.slab(PackedVector2Array([f.point(a.x,a.y),f.point(b.x,a.y),f.point(b.x,b.y),f.point(a.x,b.y)]),
				0,Color(1,.99,.94,laid))
	else:
		ground.slab(PackedVector2Array([f.point(-R,-W),f.point(R,-W),f.point(R,W),f.point(-R,W)]),
			0,Color(1,.99,.94,.75 if f.axis==0 else .65))
	_put(root,ground,_stone,false,true)
	# The two cut ends open into the harbour. Keep the graph's door posts and rails.
	var width := f.half_width()
	var cut := PackedVector2Array([f.point(-width,-f.half_length-1),f.point(width,-f.half_length-1),
		f.point(width,f.half_length+1),f.point(-width,f.half_length+1)])
	for w: Walls.Wall in world.sheet.walls[i]:
		for line in Geometry2D.clip_polyline_with_polygon(PackedVector2Array([w.from,w.to]),cut):
			var part := Walls._wall(line[0],line[-1],w.outward)
			Walls._look_behind(part,_floors)
			_rail(many,part,false,_near_door(room,part.from),_near_door(room,part.to))
			_bank(bank,part)
	for key: StringName in many:
		_scatter(root,key,many[key])
	_doors(root,solid,room)
	_put(root,bank,_solid,false,true)
	_put(root,solid,_solid,true,false)
	var origin := f.point(0,0)
	_build_span(root,f,pos(origin.x,0,origin.y,f.axis))
	for prop in f.props:
		if prop.def.look == &"tea":
			_table(root,pos(prop.at.x,0,prop.at.y,prop.turn),f.local(prop.at).x > 0)
		elif prop.def.look != &"channel":
			_prop(root,prop)
	var bounds := AABB(World.solid(Vector2(room.bounds.position)),World.solid(Vector2(room.bounds.size)))
	add_piece(root,bounds.grow(3))


func _build_span(root: Node3D,f: Tea,frame: Transform3D) -> void:
	var masonry := Shape.new()
	var rail := Shape.new()
	var pads := Shape.new()
	for side: float in [-1,1]:
		_arch(masonry,rail,side)
		for end: float in [-1,1]:
			_towpath(masonry,rail,side,end,f.half_length)
			if side == end:
				_lotus(pads,side,end)
			else:
				var post := pos(side*(R-.19),0,end*(W+.2))
				_lamp(rail,post)
				_glow(root,frame*post*Vector3(0,.84,0),.83)
	_put(root,masonry,_solid,false,true).transform = frame
	_put(root,rail,_solid,true,false).transform = frame
	_put(root,pads,_solid,false,false).transform = frame
	var berth := frame*pos(1.32,-Weather.DROP,-6.16,-PI*.5+.058)
	var skiff := _good(root,&"boat_tea",berth)
	_boats.append([skiff,berth,.31])
	_puff(skiff,Vector3(1.28,.8,.05),.52)
	_glow(root,berth*Vector3(2.02,1.79,-.18),.74)
	var lines := Shape.new()
	_rope(lines,Vector3(R-.14,.17,-5.42),Vector3(1.71,.02,-4.12),.13)
	_put(root,lines,_solid,true,false).transform = frame


func _towpath(bank: Shape,rail: Shape,side: float,end: float,length: float) -> void:
	var span := length+.2-W
	var x := (R-.15)*side
	var mid := end*(W+span*.5)
	bank.box(pos(x,-DEPTH,mid),Vector3(.32,DEPTH,span),GRANITE)
	var count := roundi(span/2)
	var step := span/count
	for k in count:
		var z := end*(W+(k+.5)*step)
		rail.block(pos(x,0,z),Vector3(.39,.11,step-.014),.025,GRANITE)
		rail.dressed(pos(x,.11,z),Vector3(.17,.18,step-.018),.036,RIM)
		if k > 0:
			var joint := end*(W+k*step)
			rail.dressed(pos(x,.08,joint),Vector3(.34,.35,.34),.047,GRANITE)
			rail.dressed(pos(x,.43,joint),Vector3(.38,.084,.38),.057,RIM)
			rail.tube(pos(x,.514,joint),.126,.074,.063,RIM)


func _arch(bank: Shape,rail: Shape,side: float) -> void:
	var z := (W+.16)*side
	var count := 24
	var prev := Vector3.ZERO
	for i in count+1:
		var t := float(i)/count
		var x := lerpf(-R,R,t)
		var rise := 1.0-pow(x/R,2.0)
		var here := Vector3(x,.34+.32*rise,z)
		if i:
			var u := prev.x
			var a := Vector3(u,-.15-.96*pow(u/R,2),z+.025*side)
			var b := Vector3(x,-.15-.96*pow(x/R,2),z+.025*side)
			var inner := Vector3(0,0,-z-.025*side)
			var color := IVORY if i in [12,13] else (RIM if i%2 else GRANITE.lightened(.15))
			var top_a := Vector3(a.x,.018,a.z)
			var top_b := Vector3(b.x,.018,b.z)
			if side > 0:
				bank.quad(a,top_a,top_b,b,color)
				bank.quad(a,b,b+inner,a+inner,SLATE)
			else:
				bank.quad(b,top_b,top_a,a,color)
				bank.quad(b,a,a+inner,b+inner,SLATE)
			bank.stick(a,b,.035,SLATE,8)
			if i%2 == 0 and i!=count:
				bank.stick(b,top_b,.011,SLATE)
			rail.stick(prev,here,.098,IVORY,10)
			rail.stick(prev-Vector3.UP*.091,here-Vector3.UP*.091,.053,JADE,8)
			if i%4 == 0:
				var width := R*2/6
				rail.block(pos(x-width*.5,-.022,z),Vector3(width-.007,.147,.346),.024,RIM)
		if i%4 == 0 and i > 0 and i < count:
			var top := here.y-.076
			rail.dressed(pos(x,.094,z),Vector3(.185,top-.07,.199),.035,GRANITE)
			rail.dressed(pos(x,top-.078,z),Vector3(.275,.095,.252),.037,RIM)
			rail.tube(pos(x,top+.122,z),.117,.09,.078,RIM,10)
			rail.ball(Vector3(x,top+.22,z),.079,IVORY)
		prev = here
	for end: float in [-1,1]:
		var x := (R-.19)*end
		rail.dressed(pos(x,0,z),Vector3(.426,.49,.43),.057,GRANITE)
		rail.dressed(pos(x,.436,z),Vector3(.46,.1,.46),.058,RIM)
		if end == side:
			rail.lathe(pos(x,.536,z),PackedVector2Array([Vector2(.14,0),Vector2(.09,.065),
				Vector2(.147,.137),Vector2(.134,.21),Vector2(0,.313)]),RIM,16,true)
	bank.block(pos(0,-.22,z+side*.044),Vector3(.348,.245,.217),.027,IVORY)
	bank.stick(Vector3(0,-.099,z+side*.141),Vector3(0,-.099,z+side*.167),.069,JADE,12)


func _lamp(s: Shape,at: Transform3D) -> void:
	s.dressed(at*pos(0,.536,0),Vector3(.39,.06,.39),.036,RAIL)
	s.block(at*pos(0,.596,0),Vector3(.291,.32,.291),.018,Shape.of("ffbc66",Shape.GLOW))
	for x: float in [-.15,.15]:
		for z: float in [-.15,.15]:
			s.block(at*pos(x,.58,z),Vector3(.042,.358,.042),.007,RAIL)
	s.block(at*pos(0,.914,0),Vector3(.42,.066,.42),.02,RAIL)
	s.lathe(at*pos(0,.977,0,PI*.25),PackedVector2Array([Vector2(.35,0),Vector2(.21,.06),
		Vector2(.076,.153),Vector2(0,.155)]),JADE,4)
	s.ball(at*Vector3(0,1.143,0),.054,BRASS)


func _lotus(s: Shape,side: float,end: float) -> void:
	# Waxy split leaves clustered only at the sheltered foot of the arch.
	_leaves(s,pos(0,0,0),side,end)


func _leaves(s: Shape,origin: Transform3D,side: float,end: float) -> void:
	for i in 11:
		var at := origin*pos(side*(R-.65-.65*sin(i*1.9)*sin(i*1.9)),.03-Weather.DROP+.004*i,
			end*(W+.66+i*.287),i*2.37)
		var r := .214+.13*sin(i*1.4)
		var leaf := Shape.of(["54806a","739454","386f64"][i%3],Shape.CLOTH)
		for j in 12:
			var a := .27+j*.47
			var b := a+.47
			for p: Vector3 in [Vector3.ZERO,Vector3(r*cos(a),.025+.015*cos(a*3),r*sin(a)),
					Vector3(r*cos(b),.025+.015*cos(b*3),r*sin(b))]:
				s._corner(at*p,Vector3.UP,leaf)
		if i in [1,6]:
			for j in 9:
				var petal := at*pos(0,.09,0,TAU*j/9)*pos(.05,0,0)
				petal = petal.rotated_local(Vector3.BACK,-.91)
				s.lathe(petal,PackedVector2Array([Vector2(.015,0),Vector2(.053,.066),Vector2(0,.147)]),
					Shape.of("f5c6ab" if j%2 else "ffebdb",Shape.CLOTH),7,true)
			s.ball(at*Vector3(0,.141,0),.06,HEMP)


func _table(root: Node3D,at: Transform3D,second: bool) -> void:
	var s := Shape.new()
	var cloth := RUSSET if second else TEAL
	for side: float in [-1,1]:
		for k: float in [-1,1]:
			s.dressed(pos(side*1.08,0,k*.29),Vector3(.116,.68,.12),.016,RAIL)
			s.block(pos(side*.87,0,k*.71),Vector3(.14,.353,.29),.022,RAIL)
		s.block(pos(0,.525,side*.29),Vector3(2.36,.139,.1),.023,RAIL)
		s.dressed(pos(.056*side,.351,side*.71),Vector3(2.38,.102,.348),.032,PINE)
		s.dressed(pos(.49*side,.453,side*.71),Vector3(.66,.054,.335),.064,cloth)
		s.block(pos(0,.651,side*.214),Vector3(2.715,.11,.423),.019,TABLE)
	s.block(pos(-.23,.761,0),Vector3(.88,.012,.874),.004,cloth)
	for x: float in [-.615,.15]:
		s.box(pos(x,.773,0),Vector3(.017,.003,.87),HEMP)
	for k in 2:
		var x := -.89 if k==0 else .42
		var z := .21 if k==1 else -.18
		s.tube(pos(x,.762,z),.144,.158,.027,JADE,16)
		_cargo._bowl(s,pos(x,.789,z),.117,"e9e8d6","ab6126")
	_puff(root,at*Vector3(.42,.862,.21),.48)
	var pot := pos(-.24,.777,-.04,.56 if second else -.3)
	_teapot(s,pot)
	if second:
		_cargo._steamer(s,pos(.904,.762,-.046),.245,1,false)
	else:
		_cargo._basket(s,pos(.947,.762,.084),.219,.136,"e8a040",6)
	for i in 2:
		s.stick(Vector3(.28,.783,-.35+.046*i),Vector3(.61,.783,-.236+.038*i),.012,HEMP)
	# One last folded paper umbrella left against the end of the bench.
	var handle := pos(-1.51,.008,.37).rotated_local(Vector3.BACK,-.27)
	if second:
		handle = pos(-1.13,.464,.68).rotated_local(Vector3.BACK,-1.29)
	s.tube(handle,.024,.024,1.32,RAIL,10)
	s.sheet(func(u: float,v: float) -> Vector3:
		var a := u*TAU
		var r := (.042+.14*v+.064*v*v)*(.87+.13*cos(12*a))
		return handle*Vector3(cos(a)*r,.092+v*(.88+.037*cos(12*a)),sin(a)*r),
		func(u: float,v: float) -> Color: return HEMP if v>.86 or int(u*48)%4==0 else cloth,48,9)
	s.tube(handle*pos(0,.45,0),.109,.122,.077,HEMP,18)
	s.tube(handle*pos(0,1.096,0),.047,.049,.235,PINE,12)
	_put(root,s,_solid,true,false).transform = at


func _teapot(s: Shape,at: Transform3D) -> void:
	s.lathe(at,PackedVector2Array([Vector2(.114,0),Vector2(.198,.069),Vector2(.214,.159),
		Vector2(.18,.23),Vector2(.117,.254),Vector2(.133,.27),Vector2(.133,.304),
		Vector2(0,.327)]),JADE,20,true)
	s.ball(at*Vector3(0,.339,0),.038,BRASS)
	s.lathe(at*pos(.15,.096,0).rotated_local(Vector3.BACK,-.8),PackedVector2Array([
		Vector2(.081,0),Vector2(.057,.147),Vector2(.041,.226),Vector2(.058,.25)]),JADE,12)
	for k in 12:
		var a := PI*k/12
		var b := PI*(k+1)/12
		s.stick(at*Vector3(0,.221+.242*sin(a),.15*cos(a)),
			at*Vector3(0,.221+.242*sin(b),.15*cos(b)),.022,HEMP)
