extends "../mall_room/view/mall.gd"
## Belts break into short, independently weighted stanchion pairs.
const Layout = preload("layout.gd")
var teal := Coat.paint(Color("087978"),.32)
var ink := Coat.paint(Color("18303c"),.34)
var amber := Coat.paint(Color("ffae46"),.4)
var lit := Coat.lamp(Color("8dfbef"),1.55)


func jobs(from: World) -> Array[Array]:
	dining_room = _flagship(from)
	if dining_room < 0:
		_breaks.setup(from,self,false)
	return super.jobs(from)


func _flagship(from: World) -> int:
	# Use the existing flagship wall once, with regular shop fronts in other halls.
	for i in from.sheet.fittings.size():
		if from.sheet.fittings[i] is Layout and from.sheet.fittings[i].variant < 3:
			return i
	return -1


static func pos(x: float,y: float,z: float,yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,yaw),Vector3(x,y,z))


func _raise(i: int) -> void:
	super._raise(i)
	if i >= world.plan.rooms.size() or not world.sheet.fittings[i] is Layout:
		return
	var layout: Layout = world.sheet.fittings[i]
	var root := pieces[i]
	if layout.variant < 3:
		root.name = "Queue_"+"ABC"[layout.variant]
	var floor_marks := Forge.new()
	if layout.variant == 1:
		var arch := Forge.new()
		var origin := pos(layout.center.x,0,layout.center.y,layout.axis)
		_arcade(arch,origin)
		_put(root,"OrderArcade",arch,_solid,true)
		_glow(root,origin*Vector3(0,2.52,.19),Color("fff1cf"),1.46,4.0)
	for prop in layout.props:
		var at := pos(prop.at.x,0,prop.at.y,prop.turn)
		if prop.def.look == &"belt":
			_guides(floor_marks,at,layout.variant,(prop.at-layout.center).rotated(layout.axis))
		if not prop is Fragile:
			if prop.def.look in [&"order",&"pickup",&"numbers"]:
				_glow(root,at*Vector3(0,1.12,.43),Color("63eee3"),.67,2.55)
			continue
		# The flagship already draws its own promotional stand.
		if prop.def.look != &"belt" and (prop.def.look != &"promotion" or i == dining_room):
			continue
		var pitch: float = prop.def.size.x / prop.count
		for part in prop.count:
			var mesh := Forge.new()
			var cuts := []
			var belt := prop.def.look == &"belt"
			if belt:
				_belt(mesh,cuts,layout.variant)
			else:
				Dining.promotion(mesh,part,cuts)
			var model := _hang(root,mesh.mesh(),_solid,at*pos((part-(prop.count-1)*.5)*pitch,0,0))
			model.layers = 1
			_breaks.attach(model,world.parts[prop][part],1,"furniture" if belt else "wood",cuts)
	_put(root,"QueueInlay",floor_marks,_solid,false)


func _prop(solid: Forge, prop: Blueprint.Prop) -> void:
	var at := pos(prop.at.x,0,prop.at.y,prop.turn)
	match prop.def.look:
		&"order":
			var layout: Layout = world.sheet.fittings[world.plan.room_at(prop.at)]
			_terminal(solid,at,(prop.at-layout.center).rotated(layout.axis).x < 0)
		&"pickup": _shelf(solid,at)
		&"numbers": _numbers(solid,at)
		&"garden": _garden(solid,at)
		&"janitor": _cleanup(solid,at)
		&"buffet": Dining.buffet(solid,at)
		&"belt", &"promotion", &"partition": pass
		_: super._prop(solid,prop)


func _garden(s: Forge, at: Transform3D) -> void:
	s.box(at,Vector3(4.95,.162,1.15),Coat.stone,.037)
	s.box(at*pos(0,.155,0),Vector3(5.06,.505,1.22),Coat.white,.066)
	s.belt(at*pos(0,.205,0),Vector3(5.075,.037,1.236),Vector2(5.05,1.21),Coat.warm)
	for side: float in [-1,1]:
		s.box(at*pos(0,.657,side*.554),Vector3(5.08,.078,.163),Coat.wood,.021)
		s.box(at*pos(2.45*side,.657,0),Vector3(.18,.078,.971),Coat.wood,.019)
		for i in 25:
			s.box(at*pos((i-12)*.188,.345,side*.61),Vector3(.067,.305,.03),teal,.014)
	s.box(at*pos(0,.656,0),Vector3(4.81,.023,.979),Coat.soil)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at.origin)
	for k in 34:
		var base := at*Vector3((k%17-8)*.259,.675,rng.randf_range(.08,.16)*(1 if k<17 else -1))
		for j in 3:
			var dir := at.basis*Vector3.RIGHT.rotated(Vector3.UP,2.094*j+k*2.4)
			var tall := rng.randf_range(.29,.5)
			s.leaf(base,dir,tall,.154,.48 if j else .74,Coat.leaf,Coat.leaf_tip if k%4 else teal)


## Both partitions have matching box colliders. Only the vault crosses the opening.
func _arcade(s: Forge, at: Transform3D) -> void:
	var width := Layout.SIZES[&"partition"].x
	var r := Layout.ARCH_HALF
	for side: float in [-1,1]:
		var wing := at*pos(side*(r+width*.5),0,0)
		s.box(wing,Vector3(width,.206,.9),Coat.stone,.042)
		s.box(wing*pos(0,.196,0),Vector3(width,2.14,.77),Coat.white,.062)
		s.box(wing*pos(0,2.32,0),Vector3(width,.16,.884),teal,.044)
		for x: float in [-1.978,1.978]:
			s.box(wing*pos(x,.19,0),Vector3(.368,2.145,.877),ink,.045)
			s.box(wing*pos(x,.24,.44),Vector3(.042,2.035,.018),Coat.warm)
		for i in 16:
			s.box(wing*pos((i-7.5)*.218,.33,.393),Vector3(.11,1.929,.082),Coat.wood,.02)
		s.box(wing*pos(0,.592,.433),Vector3(2.92,1.345,.093),ink,.042)
		s.box(wing*pos(0,.667,.479),Vector3(2.75,1.2,.019),teal,.008)
		var label := "01" if side < 0 else "02"
		s.words(label,.69,wing*pos(-.662,1.27,.496),Coat.white,Coat.trim,.011)
		s.words("点餐",.297,wing*pos(.627,1.42,.496),Coat.white,Coat.trim,.011)
		for k in 4:
			s.box(wing*pos(.325+.176*k,1.052,.49),Vector3(.127,.064,.017),lit if k<3 else amber)
	# The soffit and front trim share the same elliptical curve.
	var curve := func(angle: float, offset: float,z: float) -> Vector3:
		return at*Vector3(cos(angle)*(r+offset),2.16+sin(angle)*(1.19+offset),z)
	for k in 32:
		var a := k*PI/32
		var b := (k+1)*PI/32
		var inside := at.basis*Vector3(-cos(a),-sin(a),0)
		for edge: float in [0,.33]:
			s.face([curve.call(a,edge,-.39),curve.call(b,edge,-.39),
				curve.call(b,edge,.39),curve.call(a,edge,.39)],inside if edge == 0 else -inside,
				Coat.trim if edge == 0 else teal)
		for border: Vector2 in [Vector2(0,.064),Vector2(.064,.271),Vector2(.271,.33)]:
			s.face([curve.call(a,border.x,.39),curve.call(b,border.x,.39),
				curve.call(b,border.y,.39),curve.call(a,border.y,.39)],at.basis.z,
				Coat.warm if border.x == 0 else (Coat.white if border.y < .3 else teal))


func _cleanup(s: Forge,at: Transform3D) -> void:
	var yellow := Coat.paint(Color("ffbe25"),.33)
	var sign_at := at*pos(-.712,0,.012,.29)
	for side: float in [-1,1]:
		var board := sign_at*pos(0,.031,side*.263).rotated_local(Vector3.RIGHT,-side*.247)
		s.box(board,Vector3(.839,1.044,.064),yellow,.027)
		for x: float in [-.345,.345]:
			s.box(board*pos(x,-.023,0),Vector3(.104,.065,.097),Coat.rubber,.016)
		if side < 0:
			continue
		s.box(board*pos(0,.924,.031),Vector3(.306,.064,.02),ink,.009)
		s.words("小心",.243,board*pos(0,.445,.04),ink,ink,.007)
		s.words("地滑",.243,board*pos(0,.174,.04),ink,ink,.007)
		for k in 3:
			s.bar(board*Vector3(-.16+.117*k,.677,.043),board*Vector3(-.055+.117*k,.8,.043),
				Vector2(.018,.055),ink,.006)
	s.bar(sign_at*Vector3(-.398,1.046,0),sign_at*Vector3(.398,1.046,0),Vector2(.101,.085),yellow,.026)
	var cart := at*pos(.529,0,-.121)
	Dining._cart(s,cart)
	s.box(cart*pos(0,.29,.322),Vector3(.946,.338,.143),teal,.037)
	s.box(cart*pos(0,.626,.322),Vector3(.936,.045,.149),Coat.trim,.011)
	for k in 3:
		var bottle := cart*pos(-.275+.197*k,.671,.319)
		s.tube(bottle,.076,.068,.183,Coat.white,16,.016)
		s.tube(bottle*pos(0,.183,0),.048,.047,.047,amber if k==1 else teal,14,.01)


func _guides(s: Forge, at: Transform3D, variant: int, offset: Vector2) -> void:
	var flip := (variant == 0 and offset.y < 0) or (variant == 1 and offset.x < 0)
	var stripe := at*pos(0,.012,.65,PI if flip else 0.0)
	var paint := amber if variant == 2 else teal
	for side: float in [-1,1]:
		s.box(stripe*pos(-.24,0,.135*side,-side*.66),Vector3(.48,.005,.081),paint)
	for k in 4:
		s.box(stripe*pos(-1.53+.29*k,0,0),Vector3(.18,.005,.043),paint)
	s.box(stripe*pos(.88,0,0),Vector3(1.42,.005,.043),paint)
	if variant == 0:
		for side: float in [-1,1]:
			s.box(stripe*pos(1.93*side,0,0),Vector3(.66,.005,.043),paint)
	if variant == 1:
		# Queue dividers point to separate order terminals, not to the doors.
		for k in 5:
			s.box(stripe*pos(-1.96-k*.29,0,0),Vector3(.18,.005,.043),paint)


func _belt(s: Forge,cuts: Array,variant: int) -> void:
	for side: float in [-1,1]:
		var post := pos(side*.591,0,0)
		s.tube(post,.199,.185,.043,Coat.rubber,24,.012)
		s.tube(post*pos(0,.043,0),.177,.054,.065,Coat.steel,24)
		s.tube(post*pos(0,.108,0),.046,.046,.808,Coat.dark_steel,16)
		s.tube(post*pos(0,.737,0),.069,.069,.19,ink,18,.01)
		s.tube(post*pos(0,.918,0),.071,.063,.021,Coat.trim,18)
		s.tube(post*pos(0,.756,0),.072,.072,.018,amber,18)
		cuts.append(s.count())
	for i in 6:
		var x := i/6.0
		var p := Vector3((x-.5)*1.09,.846-.042*sin(PI*x),0)
		var q := Vector3((x+1.0/6-.5)*1.09,.846-.042*sin(PI*(x+1.0/6)),0)
		s.bar(p,q,Vector2(.028,.106),amber if variant == 2 else teal)
		if i == 2:
			cuts.append(s.count())


func _terminal(s: Forge, at: Transform3D, first: bool) -> void:
	var number := "01" if first else "02"
	var accent := teal if number == "01" else amber
	s.box(at,Vector3(1.54,.12,1.02),ink,.055)
	s.box(at*pos(0,.12,0),Vector3(1.44,.57,.96),Coat.white,.065)
	s.box(at*pos(0,.17,.48),Vector3(1.26,.41,.018),accent,.008)
	s.words(number,.24,at*pos(-.41,.37,.506),Coat.white,Coat.white,.008)
	for k in 6:
		s.box(at*pos(-.17+k*.056,.22,.502),Vector3(.021,.101,.01),ink)
	s.box(at*pos(0,.69,0),Vector3(1.54,.08,1.06),Coat.stone,.032)
	s.box(at*pos(0,.65,.482),Vector3(1.36,.027,.027),lit)
	s.box(at*pos(-.17,.755,-.14),Vector3(.72,.13,.34),ink,.025)
	var display := at*Transform3D(Basis(Vector3.RIGHT,-1.30),Vector3(-.17,.90,-.024))
	s.box(display*pos(0,-.378,-.066),Vector3(.96,.756,.077),ink,.032)
	s.box(display*pos(0,-.33,.012),Vector3(.89,.66,.012),Coat.lamp(Color("d6f5ee"),.72))
	for k in 3:
		s.box(display*pos(-.28+k*.28,-.12,.026),Vector3(.24,.30,.008),[teal,amber,ink][k])
		var icon := display*pos(-.28+k*.28,.029,.034)
		s.tube(icon.rotated_local(Vector3.RIGHT,PI*.5),.078,.078,.01,Coat.white,18)
		s.box(icon*pos(0,-.108,.002),Vector3(.131,.014,.01),Coat.white)
		s.box(icon*pos(0,-.078,.014),Vector3(.092,.016,.008),ink)
		s.box(icon*pos(0,-.031,.014),Vector3(.092,.044,.008),amber if k!=1 else teal)
	s.box(display*pos(0,-.279,.026),Vector3(.78,.108,.009),teal)
	s.words("点餐",.09,display*pos(0,-.226,.038),Coat.white,Coat.white,.005)
	s.box(at*pos(.51,.77,.133),Vector3(.244,.088,.38),ink,.032)
	s.box(at*pos(.51,.858,.163),Vector3(.166,.01,.207),lit)
	s.box(at*pos(.5,.36,.503),Vector3(.22,.045,.02),Coat.rubber)
	s.box(at*pos(.5,.29,.526),Vector3(.14,.081,.01),Coat.white)


func _shelf(s: Forge,at: Transform3D) -> void:
	s.box(at,Vector3(3,.76,.94),teal,.065)
	s.box(at*pos(0,.08,.475),Vector3(2.84,.038,.025),Coat.warm)
	s.box(at*pos(0,.76,0),Vector3(3.14,.096,1.05),Coat.white,.046)
	s.words("取餐",.345,at*pos(0,.433,.478),Coat.white,Coat.trim,.012)
	for side: float in [-1,1]:
		for k in 8:
			s.box(at*pos(side*(.62+.102*k),.205,.475),Vector3(.043,.487,.024),ink,.007)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at.origin)
	for k in 4:
		var tray := at*pos(-1.07+k*.69,.856,.08*cos(k),.12*sin(k))
		if k == 1:
			s.box(tray,Vector3(.49,.018,.33),Coat.wood,.007)
			s.box(tray*pos(-.063,.02,.02,-.2),Vector3(.117,.005,.203),Coat.white)
			continue
		Dining._tray(s,tray,k!=2,k%3,rng,[])
		s.box(tray*pos(.04,.001,-.32),Vector3(.45,.09,.18),Coat.wood,.018)
		s.box(tray*pos(.04,.091,-.32),Vector3(.464,.022,.195),Coat.trim,.008)
		s.box(tray*pos(.08,.113,-.32),Vector3(.092,.005,.198),amber)


func _numbers(s: Forge,at: Transform3D) -> void:
	s.box(at,Vector3(1.46,.18,.84),ink,.042)
	s.box(at*pos(0,.18,0),Vector3(1.35,.75,.67),Coat.white,.054)
	s.box(at*pos(0,.27,.339),Vector3(1.27,.57,.031),Coat.black,.013)
	s.words("A 062",.32,at*pos(0,.56,.367),lit,Coat.black,.009)
	s.box(at*pos(0,.93,0),Vector3(1.43,.068,.74),teal,.022)
	for k in 5:
		s.tube(at*pos((k-2)*.243,.999,0),.093,.093,.008,lit if k<3 else ink,16)
