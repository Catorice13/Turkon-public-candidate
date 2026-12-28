extends RefCounted

const Shape = preload("../morning_room/view/shape.gd")
const Goods = preload("../morning_room/view/goods.gd")
const DARK := Color("382921",Shape.WOOD)
const PINE := Color("a36b46",Shape.WOOD)
const RATTAN := Color("bf8e58",Shape.BAMBOO)
const BIND := Color("897048",Shape.BAMBOO)
const LACQUER := Color("223b3a",Shape.GLAZE)
const DECK := .46


static func at(x: float,y: float,z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY,Vector3(x,y,z))


static func width(x: float) -> float:
	return .98-.77*pow(absf(x/3.22),2.65)


static func hull(x: float,h: float,side: float) -> Vector3:
	var end := pow(absf(x/3.22),4)
	return Vector3(x*(.94+.06*h),-.27+.84*h+end*.37,side*width(x)*(.73+.27*h))


static func build(canvas: Shape) -> Shape:
	var s := Shape.new()
	for side: float in [-1,1]:
		s.sheet(func(u: float,v: float) -> Vector3: return hull(6.44*u-3.22,v,side),
			func(_u: float,v: float) -> Color:
				return Shape.of(["253434","3e3028","644031","85513c","543426","293e3e"][int(v*6)],Shape.WOOD),40,6)
		for row: float in [.35,.55,.83,1]:
			var p := hull(-3.22,row,side)
			for i in range(1,33):
				var q := hull(6.44*i/32-3.22,row,side)
				s.stick(p,q,.044 if row==1 else .014,PINE if row==1 else DARK,8)
				p = q
		for i in 13:
			var x := -3.0+i*.5
			s.stick(hull(x,.49,side),hull(x,1.04,side),.029,DARK)
		var a := 3.18*side
		s.dressed(at(a,.53,0),Vector3(.14,.443,.52),.052,LACQUER)
		s.dressed(at(a,.941,0),Vector3(.163,.056,.536),.025,PINE)
		s.stick(Vector3(a,.91,0),Vector3(a+.12*side,1.06,0),.068,DARK)
	for j in 32:
		var x := (j-15.5)*.197
		var end := pow(absf(x/3.22),4)
		s.block(at(x,DECK-.07+end*.22,0),Vector3(.196,.07,width(x)*1.94),.009,
			PINE.darkened(.11+.036*(j%4)))
	# Overlapping oiled canvas panels lie on separate bent bamboo hoops.
	for i in 3:
		var start := -.09-.695*i
		var r := .976-.021*i
		var hood := func(u: float,v: float) -> Vector3:
			var a := lerpf(-.1,PI+.1,v)
			var arc := r-.024*sin(PI*u)+.004*sin(47*v)
			return Vector3(start-u*.738,.73+arc*1.19*sin(a),arc*cos(a))
		canvas.sheet(hood,func(u: float,v: float) -> Color:
			return Shape.of("202f30" if u>.91 else ("293c40" if v>.32 else "1d3236"),Shape.CANVAS),7,34)
		for edge: float in [0,.94]:
			var p: Vector3 = hood.call(edge,0)
			for j in 28:
				var q: Vector3 = hood.call(edge,(j+1)/28.0)
				s.stick(p,q,.026 if edge==0 else .014,BIND if edge==0 else DARK,8)
				p=q
		for side: float in [-1,1]:
			s.stick(Vector3(start,.49,side*.83),Vector3(start,.8,side*r),.038,PINE)
			s.stick(Vector3(start,.647,side*r),Vector3(start-.733,.647,side*r),.027,RATTAN)
			for j in 4:
				var b := Vector3(start-j*.16,.676,side*r)
				s.stick(b+Vector3.LEFT*.062,b+Vector3.UP*.096,.009,BIND)
	var goods := Goods.new()
	goods._basket(s,at(-2.50,.56,.05),.31,.26,"d8983a",13)
	goods._steamer(s,at(-.49,DECK,.04),.287,2,true)
	goods._bowl(s,at(-.33,DECK,.54),.12,"b7cec1","663d26")
	s.stick(Vector3(-3.45,.23,.74),Vector3(-1.69,.94,.982),.035,PINE,10)
	s.dressed(at(-3.47,.15,.75).rotated_local(Vector3.BACK,-1.19),Vector3(.055,.52,.18),.024,DARK)
	for i in 5:
		s.ring(Vector3(2.36,.553+i*.02,.03),.16,.196,24,BIND)
	var pole := Vector3(2.75,.61,-.19)
	var tip := Vector3(2.91,2.09,-.145)
	s.stick(pole,tip,.033,DARK,10)
	s.stick(tip-Vector3(.49,.06,0),tip+Vector3(.095,0,0),.023,PINE,10)
	s.stick(pole+Vector3.UP*.96,tip-Vector3(.30,.05,0),.018,PINE)
	for i in 5:
		s.tube(at(2.779,.814+i*.027,-.181),.051,.05,.023,RATTAN)
	return s


static func lamp() -> Shape:
	var s := Shape.new()
	s.stick(Vector3.ZERO,Vector3.DOWN*.189,.009,BIND)
	var origin := at(0,-.65,0)
	Goods._lantern(s,origin,.344,"ffa04c")
	for i in 11:
		var a := TAU*i/11
		var d := Vector3(cos(a),0,sin(a))
		var p := origin.origin+d*.147+Vector3.UP*.035
		for step: Vector2 in [Vector2(.284,.095),Vector2(.322,.21),Vector2(.279,.33),Vector2(.151,.46)]:
			var q := origin.origin+d*step.x+Vector3.UP*step.y
			s.stick(p,q,.0075,BIND)
			p=q
	for i in 8:
		s.stick(Vector3(.016*sin(i),-.627,.016*cos(i)),Vector3(.027*sin(i),-.883+.03*sin(i),.027*cos(i)),.009,Shape.of("983b24",Shape.CLOTH))
	return s
