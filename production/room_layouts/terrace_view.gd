extends "tea_view.gd"
## Two extra tea houses. The riverbank and every rail follow the collision plan.
const LACQUER := Color("824633",Shape.WOOD)
const CANE := Color("ca9459",Shape.BAMBOO)
const PAPER := Color("f0d59a",Shape.CANVAS)
const SeeThrough = preload("../mall_room/see_through/see_through.gd")
const SHADE = preload("sunshade.gdshader")
const VEIL = preload("sunshade_veil.gdshader")
var see: SeeThrough
var _shade: ShaderMaterial


func _prepare_shade() -> void:
	if see!=null:
		return
	see = SeeThrough.new()
	_shade = ShaderMaterial.new()
	_shade.shader = SHADE
	_shade.set_shader_parameter("cloud",Weather.cloud())
	var veil := ShaderMaterial.new()
	veil.shader = VEIL
	veil.set_shader_parameter("cloud",Weather.cloud())
	veil.render_priority = SeeThrough.FIRST
	_shade.next_pass = veil
	see.adopt(_shade)


func _build_span(root: Node3D,f: Tea,frame: Transform3D) -> void:
	if not f is Terrace:
		super._build_span(root,f,frame)
		return
	_prepare_shade()
	var foot := Shape.new()
	var rail := Shape.new()
	var pads := Shape.new()
	var w := f.half_width()
	var edges := []
	var joints := {}
	for pool: Rect2 in f.pools:
		for side: float in [-1,1]:
			if is_equal_approx(pool.get_center().x+side*pool.size.x*.5,side*w):
				_join(edges,joints,Vector2(side*w,pool.position.y),Vector2(side*w,pool.end.y),pool,false)
		for path: Rect2 in f.decks:
			# Only wet/dry boundaries need a rail. Joints between decking remain open.
			var low := path.position.max(pool.position)
			var high := path.end.min(pool.end)
			if high.x<low.x-.001 or high.y<low.y-.001 or low.distance_to(high)<.05:
				continue
			var stone := f.variant==Terrace.ISLES and path.size.x>Terrace.ISLAND
			_join(edges,joints,low,high,pool,not stone)
	for joint in joints.values():
		if absf(joint.at.y)<f.half_length-.01:
			_post(foot,rail,joint.at+joint.shift,joint.wood)
	for pair in edges:
		_edge(foot,rail,pair[0],pair[1],pair[2])
	if f.variant==Terrace.BEND:
		_gallery(root,frame,pads)
	else:
		_punts(root,frame,rail,pads)
	_put(root,foot,_solid,false,true).transform = frame
	_put(root,rail,_solid,true,false).transform = frame
	_put(root,pads,_solid,false,false).transform = frame


func _join(edges: Array,joints: Dictionary,a: Vector2,b: Vector2,pool: Rect2,wood: bool) -> void:
	# Combine the two offsets at a corner before building either span.
	var normal := a.direction_to(b).orthogonal()
	var shift := normal*.105*signf(normal.dot(pool.get_center()-a))
	var pair := []
	for end: Vector2 in [a,b]:
		var key := Vector2i((end*100).round())
		var joint: Dictionary = joints.get_or_add(key,{"at":end,"shift":Vector2.ZERO,"wood":wood})
		joint.shift = (joint.shift+shift).clamp(Vector2.ONE*-.105,Vector2.ONE*.105)
		joint.wood = joint.wood and wood
		pair.append(joint)
	edges.append([pair[0],pair[1],wood])


func _edge(foot: Shape,rail: Shape,left: Dictionary,right: Dictionary,wood: bool) -> void:
	var a: Vector2 = left.at+left.shift
	var b: Vector2 = right.at+right.shift
	var along := a.direction_to(b)
	var length := a.distance_to(b)
	var center := (a+b)*.5
	var at := pos(center.x,0,center.y,-a.angle_to_point(b))
	var count := maxi(1,roundi(length/2.05))
	var step := length/count
	if wood:
		foot.block(at*pos(0,-.32,0),Vector3(length,.32,.29),.02,RAIL)
	else:
		foot.box(at*pos(0,-DEPTH,0),Vector3(length,DEPTH,.28),GRANITE)
	for k in count:
		if k>0:
			_post(foot,rail,a+along*step*k,wood)
		var start := .08 if (left.wood if k==0 else wood) else .146
		var stop := .08 if (right.wood if k==count-1 else wood) else .146
		var span := step-start-stop
		var part := at*pos((k+.5)*step-length*.5+(start-stop)*.5,0,0)
		if wood:
			rail.dressed(part*pos(0,.403,0),Vector3(span,.09,.13),.026,LACQUER)
			rail.block(part*pos(0,.105,0),Vector3(span,.068,.08),.01,RAIL)
			rail.block(part,Vector3(span,.08,.236),.012,PINE)
			for x: float in [-.36,.36]:
				rail.block(part*pos(x*span,.16,0),Vector3(.062,.25,.062),.009,PINE)
			if span>1:
				for sign_x: float in [-1,1]:
					for sign_y: float in [-1,1]:
						rail.stick(part*Vector3(0,.294+sign_y*.129,0),part*Vector3(.298*sign_x,.294,0),.024,CANE)
		else:
			rail.block(part,Vector3(span,.12,.34),.026,GRANITE)
			rail.dressed(part*pos(0,.12,0),Vector3(span,.16,.155),.029,RIM)


func _post(foot: Shape,rail: Shape,point: Vector2,wood: bool) -> void:
	var peg := pos(point.x,0,point.y)
	if wood:
		foot.tube(peg*pos(0,-1,0),.106,.092,1,RAIL)
		rail.dressed(peg,Vector3(.163,.538,.17),.018,LACQUER)
		rail.block(peg*pos(0,.535,0),Vector3(.21,.047,.21),.012,BRASS)
		rail.tube(peg*pos(0,.58,0),.098,.045,.067,JADE,12)
	else:
		rail.dressed(peg,Vector3(.298,.389,.291),.041,GRANITE)
		rail.block(peg*pos(0,.389,0),Vector3(.36,.102,.36),.027,RIM)
		rail.tube(peg*pos(0,.491,0),.103,.081,.045,JADE,12)


func _gallery(root: Node3D,frame: Transform3D,pads: Shape) -> void:
	# A half roof projects over the water instead of covering the playable centre.
	var s := Shape.new()
	var awning := pos(-Terrace.TURN-.12,0,1.79)
	for end: float in [-1,1]:
		var upright := awning*pos(0,0,1.94*end)
		s.tube(upright*pos(0,-.49,0),.121,.085,2.85,RAIL,12)
		for y: float in [.58,1.84,2.24]:
			s.tube(upright*pos(0,y,0),.11,.113,.067,BRASS,12)
		s.stick(upright*Vector3(0,1.48,0),upright*Vector3(-.92,2.18,0),.06,PINE)
		s.stick(upright*Vector3(.28,2.36,0),upright*Vector3(-1.54,2.03,0),.07,RAIL)
		var lamp := upright*pos(.19,1.75,0)
		s.stick(lamp.origin,lamp*Vector3(0,.56,0),.017,HEMP)
		Goods._lantern(s,lamp,.215,"ffab54")
		_glow(root,frame*lamp.origin,.93)
	# The ledge hangs outside the rail; a passer-by can set a bowl down here.
	var ledge := awning*pos(-.24,.62,0,-PI*.5)
	s.dressed(ledge,Vector3(3.55,.078,.637),.04,TABLE)
	for x: float in [-1.4,-.11,1.4]:
		s.stick(ledge*Vector3(x,-.44,-.231),ledge*Vector3(x,-.03,.232),.049,RAIL)
	s.block(ledge*pos(-.7,.078,0),Vector3(1.14,.008,.639),.003,TEAL)
	_teapot(s,ledge*pos(-.74,.088,-.032,.53))
	for x: float in [-1.09,-.29,.193]:
		_cargo._bowl(s,ledge*pos(x,.087,.049),.117,"eee8d6","98472b")
	_puff(root,frame*ledge*Vector3(-.29,.19,.049),.46)
	_cargo._steamer(s,ledge*pos(.89,.079,0),.296,1,false)
	_cargo._basket(s,ledge*pos(1.481,.08,0),.226,.115,"edb340",6)
	var drape := func(u: float,v: float) -> Vector3:
		var hem := maxf(0,v-.84)*6.25
		var t := minf(1,v/.84)
		var sag := .123*sin(u*PI)
		var pleat := .022*cos(12*PI*u+.62*v)
		return awning*Vector3(.4-t*2.02-hem*.053,2.5-sag-.35*t+pleat-hem*(.28-.05*cos(12*PI*u)),(u-.5)*4.49)
	s.sheet(drape,func(u: float,v: float) -> Color:
		return PAPER if v>.926 or int(u*48) in [1,46] else (TEAL if int(u*6)%2 else SAIL),48,18)
	for u: float in [.09,.37,.89]:
		_cargo._dew(s,drape.call(u,1),.015)
	_put(root,s,_shade,true,false).transform = frame
	_leaves(pads,pos(-1.58,0,-3.13),-1,1)
	_leaves(pads,pos(1.47,0,3.23),1,-1)
	var lights := Shape.new()
	for side: float in [-1,1]:
		var lamp := pos(side*4.495,0,side*5.155)
		_lamp(lights,lamp)
		_glow(root,frame*lamp*Vector3(0,.81,0),.75)
	_put(root,lights,_solid,true,false).transform = frame


func _punts(root: Node3D,frame: Transform3D,s: Shape,pads: Shape) -> void:
	# A low delivery boat in the gap: keep sight of the far crossing over its cargo.
	var boat := Shape.new()
	_cargo._hull(boat,"5c4637")
	_cargo._basket(boat,pos(-1.03,.16,.1),.396,.33,"eba24a",14)
	_cargo._basket(boat,pos(-.28,.16,.07),.31,.316,"b3bf5b",10)
	_cargo._pail(boat,pos(1.04,.16,-.12),.26)
	for k in 3:
		_cargo._steamer(boat,pos(.426,.16+k*.19,.139),.29,1,k==2)
	boat.stick(Vector3(-.39,.395,-.613),Vector3(1.98,.58,-.55),.032,HEMP)
	var berth := frame*pos(.85,-Weather.DROP,.08,-.097)
	var skiff := _put(root,boat,_solid,true,false)
	skiff.transform = berth
	_boats.append([skiff,berth,.55])
	_rope(s,Vector3(3.21,.34,1.39),Vector3(2.79,.033,.22),.15)
	for side: float in [-1,1]:
		var lamp := pos(-side*3.405,0,side*7.555)
		_lamp(s,lamp)
		_glow(root,frame*lamp*Vector3(0,.8,0),.86)
		if side<0:
			_leaves(pads,pos(-2.61,0,-3.22),-1,-1)
		else:
			_leaves(pads,pos(-2.61,0,3.22),-1,1)
	_leaves(pads,pos(-6.83,0,1.78,PI*.5),1,1)


func _prop(root: Node3D,prop: Blueprint.Prop) -> void:
	var at := pos(prop.at.x,0,prop.at.y,prop.turn)
	match prop.def.look:
		&"kettle": _kettle(root,at)
		&"parasol": _parasol(root,at)
		_: super._prop(root,prop)


func _parasol(root: Node3D,at: Transform3D) -> void:
	_table(root,at,false)
	var s := Shape.new()
	var pole := pos(.35,0,-.861).rotated_local(Vector3.RIGHT,-.135)
	s.tube(pole,.045,.031,2.61,RAIL,12)
	s.tube(pole*pos(0,1.79,0),.075,.069,.115,CANE,12)
	var canopy := func(u: float,v: float) -> Vector3:
		var angle := TAU*u
		var fold := (1-cos(20*angle))*.5
		var r := .044+v*(1.49-.036*fold)
		var y := 2.52-.57*v+.112*sin(PI*v)-.036*v*fold
		return pole*Vector3(cos(angle)*r,y,sin(angle)*r)
	s.sheet(canopy,func(u: float,v: float) -> Color:
		if v>.94 or (v>.77 and v<.82):
			return PAPER
		return RUSSET if int(u*20)%2 else Shape.of("ce6237",Shape.CANVAS),80,22)
	for i in 20:
		var u := i/20.0
		var prev: Vector3 = canopy.call(u,0)
		for j in range(1,7):
			var here: Vector3 = canopy.call(u,j/6.0)
			s.stick(prev,here,.012,CANE)
			prev = here
		s.stick(pole*Vector3(0,1.85,0),canopy.call(u,.63),.014,HEMP)
		if i in [2,6,16]:
			_cargo._dew(s,prev,.014)
	s.tube(pole*pos(0,2.511,0),.16,.07,.09,JADE,16)
	s.ball(pole*Vector3(0,2.635,0),.065,BRASS)
	_put(root,s,_shade,true,false).transform = at


func _kettle(root: Node3D,at: Transform3D) -> void:
	# Copper water urn and a half-cleared tray at the end of service.
	var s := Shape.new()
	for x: float in [-1.24,1.24]:
		for z: float in [-.44,.44]:
			s.dressed(pos(x,0,z),Vector3(.146,.75,.148),.027,RAIL)
	for y: float in [.133,.707]:
		s.dressed(pos(0,y,0),Vector3(2.89,.104,1.15),.043,TABLE)
	for x: float in [-.85,-.2,.44]:
		_cargo._steamer(s,pos(x,.24,.084),.289,2,true)
	_cargo._pail(s,pos(1.018,.24,.061),.207)
	s.block(pos(.646,.811,0),Vector3(1.39,.012,1.17),.004,TEAL)
	s.dressed(pos(.622,.823,.044,-.07),Vector3(1.224,.058,.8),.055,RAIL)
	_teapot(s,pos(.418,.881,-.028,.7))
	for k in 3:
		_cargo._bowl(s,pos(.9+.062*k,.881,.271-.23*k),.107,"f0e7d2","915632" if k==0 else "")
	var urn := pos(-.773,.811,0,-.23)
	s.tube(urn,.424,.379,.178,IRON,22)
	s.lathe(urn*pos(0,.178,0),PackedVector2Array([Vector2(.31,0),Vector2(.421,.106),
		Vector2(.394,.519),Vector2(.308,.643),Vector2(.261,.662),Vector2(.261,.719)]),Breakfast.COPPER,28,true)
	s.tube(urn*pos(0,.89,0),.302,.146,.062,BRASS,24)
	s.ball(urn*Vector3(0,.996,0),.078,RAIL)
	for sign_x: float in [-1,1]:
		s.stick(urn*Vector3(sign_x*.361,.65,0),urn*Vector3(sign_x*.55,.77,0),.043,IRON)
		s.stick(urn*Vector3(sign_x*.55,.77,-.158),urn*Vector3(sign_x*.55,.77,.158),.05,RAIL)
	s.stick(urn*Vector3(0,.39,.31),urn*Vector3(0,.39,.59),.046,BRASS)
	s.tube(urn*pos(0,.286,.56),.047,.043,.196,BRASS,12)
	s.stick(urn*Vector3(-.111,.481,.56),urn*Vector3(.105,.481,.56),.028,RAIL)
	_puff(root,at*urn*Vector3(.21,.93,0),.7)
	_put(root,s,_shade,true,false).transform = at
