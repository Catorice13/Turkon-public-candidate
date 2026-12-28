extends "dessert_view.gd"
## Dining sets and the open side of the exhibition halls.
const Hall = preload("concourse.gd")
const STRAIGHT := 6.64
const BEND := .48
const LOOP := 2*STRAIGHT+TAU*BEND
var porcelain := Coat.paint(Color("fff9e9"),.18)
var velvet := Coat.paint(Color("23686c"),.63)
var cherry := Coat.paint(Color("be6253"),.55)
var honey := Coat.paint(Color("e5ab55"),.56)
var porcelain_blue := Coat.paint(Color("345c82"),.21)
var salmon := Coat.paint(Color("f37b58"),.31)
var warm_bulb := Coat.lamp(Color("ffdb9a"),1.62)
var dishes: Array[MeshInstance3D] = []
var track: Transform3D


func _wall(root: Node3D,s: Forge,g: Forge,wall: Walls.Wall) -> void:
	if pieces.size()<world.plan.rooms.size():
		var fit := world.sheet.fittings[pieces.size()]
		if fit is Hall and fit.balcony==wall:
			_edge(s,wall.from,wall.to,wall.outward)
			_rail(s,g,wall.from,wall.to)
			return
	super._wall(root,s,g,wall)


func _prop(s: Forge,p: Blueprint.Prop) -> void:
	if p.def.look not in [&"arbour",&"family",&"sushi",&"nook",&"moon_stage",&"tea_stage",&"auditorium"]:
		super._prop(s,p)


func _raise(i: int) -> void:
	super._raise(i)
	if i>=world.plan.rooms.size() or not world.sheet.fittings[i] is Hall:
		return
	var f: Hall = world.sheet.fittings[i]
	var root := pieces[i]
	root.name = "Concourse_"+"ABCDEF"[f.variant-Hall.WINDOW]
	_loose(root,f.props)
	for j in f.props.size():
		var p := f.props[j]
		var at := pos(p.at.x,0,p.at.y,p.turn)
		var s := Forge.new()
		match p.def.look:
			&"arbour":
				_window(s,at,f.edition)
				for x: float in [-1.87,1.87]:
					_glow(root,at*Vector3(x,1.65,-.08),Color("ffce8d"),.76,2.62)
			&"family": _family(s,at,f.edition)
			&"nook": _nook(s,at,j,f.edition)
			&"sushi": _train(root,s,at,f.edition)
			_: continue
		_put(root,"Hall_"+String(p.def.look)+str(j),s,_solid,true)


func _window(s: Forge,at: Transform3D,edition: int) -> void:
	_banquette(s,at*pos(0,0,-.472),5.34,velvet)
	for x: float in [-1.86,0,1.86]:
		var frame := at*pos(x,0,-.778)
		var r := .78 if x else .946
		for hand: float in [-1,1]:
			s.tube(frame*pos(hand*r,.766,0),.041,.041,.763,brass,10)
		for j in 20:
			var a := PI*j/20
			var b := PI*(j+1)/20
			var v := Vector3(r*cos(a),1.516+r*sin(a),0)
			var w := Vector3(r*cos(b),1.516+r*sin(b),0)
			s.bar(frame*v,frame*w,Vector2(.083,.083),brass)
			if j in [2,5,8,11,14,17]:
				s.bar(frame*Vector3(0,.98,0),frame*v,Vector2(.021,.024),teal)
		var pendant := frame*pos(0,1.516+r,0)
		s.bar(pendant.origin,pendant*Vector3(0,-.358,.209),Vector2(.024,.024),brass)
		s.tube(pendant*pos(0,-.39,.207),.07,.048,.085,brass,10)
		s.ball(pendant*pos(0,-.506,.207),Vector3(.131,.162,.131),warm_bulb,14)
		_planter(s,frame*pos(0,.932,.074),1.54,edition+int(x))
		var table := at*pos(x,0,.06)
		_desk(s,table,1.456)
		_lunch(s,table*pos(-.236,.75,0,.11*x),edition+int(x)+1)
		Dining._chair(s,at*pos(x+.19,0,.591,-.12*x),frost,false)
		if x==0:
			Dining._bag(s,at*pos(.58,.469,-.464,-.23))


func _planter(s: Forge,at: Transform3D,w: float,seed_value: int) -> void:
	s.box(at,Vector3(w,.123,.192),teal,.026)
	s.box(at*pos(0,.114,0),Vector3(w+.016,.023,.208),brass,.008)
	for k in 13:
		var base := at*Vector3(w*(k-6)/14,.134,0)
		for j in 5:
			var dir := at.basis*Vector3.RIGHT.rotated(Vector3.UP,k*2.47+j*1.257)
			s.leaf(base,dir,.173+.114*absf(sin(k+j+seed_value)),.104,.216,mint if j%2 else teal,Coat.leaf_tip)
		if (k+seed_value)%3==0:
			var ball := at*pos(w*(k-6)/14,.274,.036)
			s.ball(ball,Vector3.ONE*.076,amber,9)
			s.leaf(ball.origin+Vector3.UP*.069,at.basis.x,.074,.047,.4,mint,Coat.leaf_tip)


func _banquette(s: Forge,at: Transform3D,w: float,fabric: Coat) -> void:
	s.box(at,Vector3(w-.11,.17,.56),Coat.stone,.035)
	s.box(at*pos(0,.136,0),Vector3(w,.236,.644),Coat.wood,.039)
	s.belt(at*pos(0,.182,0),Vector3(w+.01,.018,.654),Vector2(w,.644),brass)
	s.box(at*pos(0,.345,0),Vector3(w,.121,.654),fabric,.052)
	s.box(at*pos(0,.388,-.269),Vector3(w,.552,.137),brass,.024)
	var ribs := roundi(w/.212)
	for i in ribs:
		var panel := at*pos(w*((i+.5)/ribs-.5),.445,-.182).rotated_local(Vector3.RIGHT,-.106)
		s.box(panel,Vector3(w/ribs-.003,.484,.145),fabric,.04)
	for hand: float in [-1,1]:
		s.box(at*pos(hand*(w*.5-.039),.36,0),Vector3(.078,.29,.643),fabric,.033)
		s.box(at*pos(hand*(w*.5-.039),.65,0),Vector3(.08,.023,.649),brass,.011)


func _desk(s: Forge,at: Transform3D,w: float) -> void:
	s.tube(at,.28,.253,.052,Coat.dark_steel,18,.013)
	s.tube(at*pos(0,.05,0),.075,.056,.634,brass,12)
	s.box(at*pos(0,.671,0),Vector3(w,.062,.676),Coat.wood,.019)
	s.box(at*pos(0,.727,0),Vector3(w-.017,.023,.659),porcelain,.011)


func _lunch(s: Forge,at: Transform3D,kind: int) -> void:
	var cloth: Coat = [teal,porcelain_blue,cherry][kind%3]
	s.box(at,Vector3(.572,.024,.401),cloth,.012)
	s.tube(at*pos(-.063,.024,0),.126,.166,.038,porcelain,16,.009)
	match kind%4:
		0: _croissant(s,(at*pos(-.071,.069,0,.22)).scaled_local(Vector3.ONE*.52))
		1: Shops._sample(s,0,at*pos(-.078,.06,0),.177)
		2: Shops._sample(s,3,at*pos(-.078,.06,0,.32),.203)
		3:
			s.tube(at*pos(-.071,.061,0),.115,.117,.074,biscuit,16,.009)
			s.tube(at*pos(-.071,.136,0),.116,.113,.018,cream,16)
			_berry(s,at*pos(-.073,.154,0),.059)
	Shops._sample(s,1 if kind%3 else 4,at*pos(.193,.025,-.072),.212)
	s.box(at*pos(.643,.002,.031,.13),Vector3(.217,.014,.194),cloth,.004)
	for j in 2:
		s.box(at*pos(.62+.036*j,.016,.03,.13),Vector3(.016,.014,.297),brass,.004)


func _family(s: Forge,at: Transform3D,edition: int) -> void:
	for side: float in [-1,1]:
		var table := at*pos(side*1.133,0,0)
		_desk(s,table,2.22)
		_lunch(s,table*pos(-.44,.75,.04,side*.072),edition+int(side)+2)
		for k in 2:
			var x := side*1.13+(k-.5)*1.03
			Dining._chair(s,at*pos(x,0,-.553,PI+.11*x),cherry,false)
			if k==1 and side>0:
				Dining._child(s,at*pos(x,0,.554,-.19))
			else:
				Dining._chair(s,at*pos(x+.067,0,.528,-.083*x),honey,false)
		Dining._bag(s,table*pos(.662,.75,0,side*.132))


func _nook(s: Forge,at: Transform3D,k: int,edition: int) -> void:
	var fabric: Coat = [cherry,honey,velvet][(k+edition)%3]
	_banquette(s,at*pos(0,0,-.518),3.09,fabric)
	for j in 9:
		var x := (j-4)*.329
		var h := .251+.635*sqrt(1.0-pow(x/1.486,2))
		var rib := at*pos(x,.856,-.819)
		s.box(rib,Vector3(.32,h,.078),Coat.wood,.029)
		s.box(rib*pos(0,.018,.041),Vector3(.264,h-.052,.024),cream,.011)
		var sun := sqrt(maxf(0,.475*.475-x*x))
		if sun>0:
			s.box(rib*pos(0,.436,.056),Vector3(.263,sun+.081,.021),amber,.01)
		for layer in 2:
			var hill := .309+.153*cos(j*.883+k*2+layer*2.4)-layer*.112
			s.box(rib*pos(0,.031,.067+.012*layer),Vector3(.263,hill,.015),frost if not layer else fabric,.007)
		s.tube(rib*pos(0,h,0),.052,.04,.032,brass,8)
		if j%2:
			s.ball(rib*pos(0,h+.064,0),Vector3.ONE*.054,warm_bulb,8)
	_desk(s,at*pos(0,0,.067),2.51)
	_lunch(s,at*pos(-.742,.75,.095,-.066),edition+k)
	for i in 3:
		Dining._chair(s,at*pos((i-1)*.854,0,.64+.035*sin(k+i),.194*cos(i+edition)),fabric,false)
	match k:
		0:
			var stand := at*pos(.812,.75,.034)
			s.tube(stand,.109,.098,.017,brass,14)
			s.tube(stand*pos(0,.017,0),.037,.069,.097,teal,16,.008)
			Shops._sample(s,2,stand*pos(0,.041,0),.311)
		1: Dining._bag(s,at*pos(.886,.75,0,.216))
		2: _lunch(s,at*pos(.776,.75,.013,PI-.09),edition+1)


static func _runner(distance: float) -> Transform3D:
	var t := fposmod(distance,LOOP)
	var far := t>=LOOP*.5
	if far:
		t -= LOOP*.5
	var flip := PI if far else 0.0
	var a := maxf(0,t-STRAIGHT)/BEND
	return pos(0,0,0,flip)*pos(minf(t,STRAIGHT)-STRAIGHT*.5,0,0,a)*pos(0,0,BEND)


func _train(root: Node3D,s: Forge,at: Transform3D,edition: int) -> void:
	track = at*pos(0,.913,0)
	s.box(at,Vector3(8.16,.17,1.81),Coat.stone,.064)
	s.box(at*pos(0,.159,0),Vector3(8.42,.58,1.951),ink,.056)
	s.belt(at*pos(0,.182,0),Vector3(8.44,.037,1.97),Vector2(8.42,1.951),Coat.warm)
	for hand: float in [-1,1]:
		for k in 39:
			var x := (k-19)*.211
			s.box(at*pos(x,.246,hand*.982),Vector3(.147,.437,.066),Coat.wood if k%4 else biscuit,.019)
		for x: float in [-3.74,3.74]:
			for j in 5:
				var stack := at*pos(x,.819+j*.031,hand*.824)
				s.tube(stack,.119,.154,.036,porcelain,14,.008)
	s.box(at*pos(0,.716,0),Vector3(8.63,.108,2.231),teal,.049)
	s.box(at*pos(0,.824,0),Vector3(8.57,.026,2.18),cream,.012)
	for k in 96:
		var u := track*_runner(LOOP*k/96)
		var v := track*_runner(LOOP*(k+1)/96)
		s.bar(u*Vector3(0,-.037,0),v*Vector3(0,-.037,0),Vector2(.518,.07),Coat.dark_steel)
		for side: float in [-1,1]:
			var edge := Vector3(0,-.029,.265*side)
			s.bar(u*edge,v*edge,Vector2(.024,.091),brass)
	s.box(at*pos(0,.85,0),Vector3(6.84,.236,.37),ink,.045)
	s.box(at*pos(0,1.086,0),Vector3(6.72,.034,.323),warm_bulb,.013)
	for x: float in [-2.76,0,2.76]:
		s.tube(at*pos(x,1.12,0),.048,.045,.583,brass,10)
		s.lathe(at*pos(x,1.686,0),PackedVector2Array([Vector2(.109,0),Vector2(.188,.059),
			Vector2(.221,.22),Vector2(.174,.396),Vector2(.105,.442),Vector2(0,.446)]),warm_bulb,18)
		for j in 7:
			var r := .193+.035*sin(j*PI/6)-.002*j
			s.lathe(at*pos(x,1.749+j*.051,0),PackedVector2Array([Vector2(r,0),Vector2(r,.009)]),brass,18)
		for h: float in [1.681,2.115]:
			s.tube(at*pos(x,h,0),.128,.119,.034,ink,12)
		_glow(root,at*Vector3(x,1.616,.056),Color("ffbd83"),.64,2.71)
	for side: float in [-1,1]:
		for n in 3:
			var tray := at*pos((n-1)*2.54+.213*side,.85,.908*side)
			s.box(tray,Vector3(.486,.029,.265),Coat.wood,.011)
			s.lathe(tray*pos(-.11,.028,0),PackedVector2Array([Vector2(.073,0),Vector2(.091,.043),
				Vector2(.045,.161),Vector2(.042,.193)]),cocoa,12)
			s.tube(tray*pos(-.11,.215,0),.062,.066,.031,cherry,12)
			s.tube(tray*pos(.094,.029,0),.069,.097,.05,porcelain,12)
			for j in 3:
				s.ball(tray*pos(.094+.03*sin(j*2.09),.087,.03*cos(j*2.09)),Vector3.ONE*.039,Coat.leaf_tip,8)
	var plates: Array[ArrayMesh] = []
	for k in 4:
		var meal := Forge.new()
		_plate_of_sushi(meal,k)
		plates.append(meal.mesh())
	for k in 23:
		var dish := _hang(root,plates[(k+edition)%4],_solid,track*_runner(LOOP*k/23))
		dish.name = "Hall_Dish%d" % k
		dishes.append(dish)


func _plate_of_sushi(s: Forge,k: int) -> void:
	var rim: Coat = [cherry,teal,honey,porcelain_blue][k]
	s.lathe(pos(0,0,0),PackedVector2Array([Vector2(.131,0),Vector2(.207,.034),
		Vector2(.217,.061),Vector2(.193,.065),Vector2(.158,.047),Vector2(0,.047)]),rim,20)
	s.tube(pos(0,.041,0),.168,.172,.009,porcelain,18)
	for side: float in [-1,1]:
		var p := pos(0,.05,.081*side,.11*side)
		if k%2:
			s.tube(p,.078,.077,.121,ink,12,.012)
			s.tube(p*pos(0,.114,0),.069,.071,.014,porcelain,12)
			for j in 5:
				s.ball(p*pos(.036*cos(j*1.257),.134,.036*sin(j*1.257)),Vector3.ONE*.022,salmon if k==1 else mint,6)
		else:
			s.box(p,Vector3(.214,.079,.124),porcelain,.035)
			s.ball(p*pos(0,.088,0),Vector3(.147,.044,.071),salmon if k==0 else amber,10)
			if k==0:
				for j in 3:
					s.box(p*pos((j-1)*.048,.125,0,.33),Vector3(.01,.007,.081),cream)
			else:
				s.box(p,Vector3(.051,.139,.13),ink,.009)


func present(session: Session,delta: float) -> void:
	super.present(session,delta)
	for k in dishes.size():
		dishes[k].transform = track*_runner(LOOP*k/dishes.size()+ground.clock*.53)
