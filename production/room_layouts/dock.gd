extends "../morning_room/view/quay.gd"
## Outboard scenery is anchored to a reserved wall span. Only fittings obstruct play.
const Layout = preload("layout.gd")
const Breakfast = preload("../morning_room/view/breakfast.gd")
const BreakView = preload("../room_props/break_view.gd")
const Fragile = preload("../room_props/fragile.gd")
const PINE := Color("ac7950",Shape.WOOD)
const RAIL := Color("624636",Shape.WOOD)
const IRON := Color("415353",Shape.GLAZE)
const HEMP := Color("ceb281",Shape.BAMBOO)
const SAIL := Color("43757b",Shape.CANVAS)
const GRANITE := Color("718481",Shape.STONE)
const RIM := Color("b3bcac",Shape.STONE)
const BRASS := Color("c09056",Shape.GLAZE)
var _breaks := BreakView.new()
var _cargo := Breakfast.new()


func jobs(from: World) -> Array[Array]:
	_breaks.setup(from,self,true)
	return super.jobs(from)


func present(session: Session, delta: float) -> void:
	super.present(session,delta)
	_breaks.present(session.battle,delta)


static func pos(x: float, y: float, z: float, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,turn),Vector3(x,y,z))


func _prop(root: Node3D, prop: Blueprint.Prop) -> void:
	var at := pos(prop.at.x,0,prop.at.y,prop.turn)
	if prop is Fragile:
		for part in prop.count:
			var shape := Shape.new()
			var cuts := []
			var jar := prop.def.look == &"jars"
			if jar:
				_cargo.jars(shape,part,cuts)
			else:
				_cargo.freight(shape,part,cuts)
			var model := _put(root,shape,_solid,true,false)
			model.transform = at if jar else at*pos((part-.5)*.97,0,0)
			_breaks.attach(model,world.parts[prop][part],Mirror.REAL,"ceramic" if jar else "wood",cuts)
	elif prop.def.look in [&"load",&"sled",&"basin",&"rollers",&"winch"]:
		var shape := Shape.new()
		var layout: Layout = world.sheet.fittings[world.plan.room_at(prop.at)]
		var side := (prop.at-layout.center).rotated(layout.axis).x
		match prop.def.look:
			&"load": _cargo.provisions(shape)
			&"sled": _sled(shape,layout.variant)
			&"basin": _basin(shape)
			&"rollers": _rollers(shape,side > 0)
			&"winch": _winch(shape,signf(side))
		_put(root,shape,_solid,true,false).transform = at
	else:
		super._prop(root,prop)


## A rinse trough with two water levels, a draining rack and a brass spout.
func _basin(s: Shape) -> void:
	s.dressed(pos(0,0,0),Vector3(6.39,.17,1.71),.092,GRANITE)
	s.dressed(pos(0,.17,0),Vector3(6.16,.47,1.54),.067,GRANITE.darkened(.14))
	for side: float in [-1,1]:
		for k in 6:
			s.block(pos((k-2.5)*1.028,.17,.769*side),Vector3(1.017,.5,.078),.024,
				GRANITE.lightened(.042*((k+1)%3)))
		s.dressed(pos(0,.64,.721*side),Vector3(6.36,.168,.266),.054,RIM)
	for x: float in [-3.045,.65,3.045]:
		s.dressed(pos(x,.64,0),Vector3(.249,.166,1.203),.04,RIM)
	for side: float in [-1,1]:
		var left := side < 0
		var x := -1.195 if left else 1.848
		var y := .695 if left else .727
		s.box(pos(x,.641,0),Vector3(3.47 if left else 2.151,y-.641,1.19),
			Shape.of("498384" if left else "629c92",Shape.GLAZE))
		for k in 5:
			s.block(pos(x+sin(k*4)*.59,y+.002,(k-2)*.189),Vector3(.12+.04*k,.005,.021),.002,
				Shape.of("a0cfc0",Shape.GLAZE))
	for k in 7:
		s.block(pos(-2.64+k*.143,.809,0),Vector3(.121,.064,1.56),.01,PINE)
	_cargo._greens(s,pos(-2.23,.867,.03),Vector2(.57,.88),6)
	for k in 7:
		var angle := 2.4*k
		var root := pos(1.78+cos(angle)*.67,.718,.327*sin(angle),angle)
		s.ball(root.origin,.116,Shape.of("c8d472" if k%3 else "efa754",Shape.CLOTH),10,6)
		s.stick(root*Vector3(0,.102,0),root*Vector3(.035,.15,0),.012,RAIL)
	for x: float in [-.86,-.34]:
		s.tube(pos(x,.804,-.721),.089,.067,.123,BRASS,12)
		s.stick(Vector3(x,.903,-.721),Vector3(x,.903,-.37),.049,BRASS,12)
		s.tube(pos(x,.848,-.368),.06,.06,.063,IRON,12)


func _rollers(s: Shape, full: bool) -> void:
	for x: float in [-2.14,0,2.14]:
		s.dressed(pos(x,0,0),Vector3(.38,.48,1.26),.04,GRANITE)
		for z: float in [-.562,.562]:
			s.block(pos(x,.396,z),Vector3(.265,.272,.172),.027,RAIL)
	for z: float in [-.55,.55]:
		s.dressed(pos(0,.423,z),Vector3(4.8,.203,.166),.029,PINE)
		for x: float in [-2.12,0,2.12]:
			s.block(pos(x,.426,z),Vector3(.135,.221,.191),.015,IRON)
	for k in 17:
		var x := (k-8)*.275
		s.stick(Vector3(x,.574,-.5),Vector3(x,.574,.5),.112,RAIL if k%4 == 0 else Breakfast.BOARD,12)
		for z: float in [-.641,.641]:
			s.stick(Vector3(x,.539,z*.96),Vector3(x,.539,z),.033,BRASS,8)
	for i in (2 if full else 1):
		var parcel := pos((-.76+i*1.32) if full else 1.23,.683,.011,.032-.061*i)
		s.dressed(parcel,Vector3(1.1,.211,.826),.086,SAIL if i or not full else HEMP)
		for x: float in [-.361,.324]:
			s.block(parcel*pos(x,.002,0),Vector3(.047,.218,.838),.01,RAIL)
		s.block(parcel*pos(.12,.211,.062,-.12),Vector3(.211,.007,.317),.003,Breakfast.FLOUR)
		for k in 3:
			s.box(parcel*pos(.106+.037*k,.218,.05),Vector3(.018,.004,.156-.023*k),IRON)


func _winch(s: Shape,side: float) -> void:
	s.dressed(pos(0,0,0),Vector3(4.14,.18,1.35),.078,GRANITE)
	s.dressed(pos(0,.18,0),Vector3(3.92,.288,1.19),.06,RAIL)
	for z: float in [-.553,.553]:
		s.block(pos(0,.47,z),Vector3(4.05,.19,.151),.023,PINE)
	s.stick(Vector3(-1.99,.656,0),Vector3(1.99,.656,0),.087,IRON,16)
	for x: float in [-1.77,-.21,1.77]:
		s.dressed(pos(x*side,.464,0),Vector3(.174,.365,1.04),.045,GRANITE)
		for z: float in [-.32,.32]:
			s.tube(pos(x*side,.829,z),.074,.061,.052,BRASS,8)
	for k in 2:
		var start := -.064 if k else -1.62
		var width := 1.68 if k else 1.26
		var drum := pos(start*side,.663,0).rotated_local(Vector3.BACK,-side*PI*.5)
		s.tube(drum,.206,.206,width,RAIL,18)
		for x: float in [0,width-.073]:
			s.tube(drum*pos(0,x,0),.311,.311,.073,IRON,22)
			s.tube(drum*pos(0,x+.021,0),.315,.315,.029,BRASS,22)
		for i in (17 if k else 9):
			var r := .234+.027*sin(i*.31)
			s.lathe(drum*pos(0,.084+i*.085,0),PackedVector2Array([
				Vector2(r-.018,0),Vector2(r,.034),Vector2(r-.016,.082)]),HEMP,16,true)
	_rope(s,Vector3(.42*side,.818,.21),Vector3(1.34*side,.66,.598),.057)


func _sled(s: Shape, variant: int) -> void:
	for z: float in [-.38,.38]:
		s.dressed(pos(0,0,z),Vector3(2.74,.17,.11),.05,RAIL)
	for k in 9:
		s.block(pos((k-4)*.28,.16,0),Vector3(.27,.09,1.09),.014,PINE if k%4 else Breakfast.BOARD)
	match variant:
		0: _covered_load(s)
		1:
			_cargo._basket(s,pos(-.84,.25,-.08),.371,.49,"df9237",9)
			_cargo._basket(s,pos(.03,.25,.064),.424,.35,"99ac47",11)
			_cargo._basket(s,pos(.86,.25,-.112),.339,.403,"efa646",8)
			for x: float in [-.84,.03,.86]:
				_cargo._greens(s,pos(x,.69,.066 if x>0 else -.2),Vector2(.16,.12),2)
		2: _rigging(s)


func _covered_load(s: Shape) -> void:
	# The canopy's striped hem returns on the shore, caught under two lashings.
	s.dressed(pos(-.42,.25,0),Vector3(1.56,.53,.82),.043,RAIL)
	var drape := func(u: float,v: float) -> Vector3:
		var drop := maxf(0.0,absf(v-.5)-.30)*5.0
		var fold := sin(21*u+3*v)*.023+sin(33*u-2*v)*.013
		var y := .834+.036*sin(PI*u)+fold-drop*(.455+.058*sin(u*11))
		var z := clampf((v-.5)*1.48,-.444,.444)+signf(v-.5)*drop*(.038+fold)
		return Vector3(-1.245+u*1.65,y,z)
	s.sheet(drape,func(u: float,v: float) -> Color:
		return HEMP if int(u*26) in [1,23] or v>.95 else SAIL,26,20)
	for u: float in [.2,.76]:
		var prev := Vector3(-1.245+u*1.65,.207,-.53)
		for k in 11:
			var v := k*.1
			var here: Vector3 = drape.call(u,v)+Vector3(0,.017,.032*signf(v-.5))
			s.stick(prev,here,.021,HEMP)
			prev = here
		s.stick(prev,Vector3(prev.x,.207,.53),.021,HEMP)
	for u: float in [.16,.67,.84]:
		_cargo._dew(s,drape.call(u,1.0),.012)
	var barrel := pos(.853,.25,.04,-.21)
	s.lathe(barrel,PackedVector2Array([Vector2(.299,0),Vector2(.351,.26),
		Vector2(.32,.57),Vector2(0,.57)]),PINE,18)
	for y: float in [.066,.465]:
		s.tube(barrel*pos(0,y,0),.346,.347,.044,IRON,18)
	s.tube(barrel*pos(0,.57,0),.324,.311,.041,HEMP,18)
	for x: float in [-.135,.135]:
		s.block(barrel*pos(x,.611,0),Vector3(.048,.036,.54),.009,RAIL)


func _rigging(s: Shape) -> void:
	# The crate has landed, its lifting lines are slack and the tackle is on deck.
	var crate := pos(-.573,.25,-.041,.066)
	for side: float in [-1,1]:
		for i in 3:
			s.block(crate*pos(0,i*.152,.406*side),Vector3(1.232,.128,.047),.011,Breakfast.BOARD)
			s.block(crate*pos(.59*side,i*.152,0),Vector3(.052,.128,.765),.011,PINE)
		for x: float in [-.46,.46]:
			s.block(crate*pos(x,0,.438*side),Vector3(.09,.445,.042),.01,RAIL)
	s.box(crate*pos(0,.29,0),Vector3(1.14,.066,.76),RAIL)
	for k in 18:
		var upper := k>=12
		var x := (k%4-1.5)*.272 if not upper else (k%3-1)*.266
		var z := (k/4-1)*.246 if not upper else ((k-12)/3-.5)*.241
		s.ball(crate*Vector3(x,.408+.161*int(upper)+.011*sin(k),z),.126,
			Shape.of("e99d34" if k%3 else "ffca63",Shape.GLAZE),9,5)
	var prev := Vector3(.801,.29,.026)
	for k in range(1,65):
		var a := TAU*k/16.0
		var r := .164+.00364*k
		var here := Vector3(.637+r*cos(a),.29+.008*sin(3*a),.026+r*sin(a))
		s.stick(prev,here,.032,HEMP)
		prev = here
	s.stick(Vector3(.22,.345,-.386),Vector3(1.19,.355,.287),.049,RAIL,10)
	s.stick(Vector3(.22,.344,-.386),Vector3(.435,.347,-.237),.06,IRON,10)


func _moor(root: Node3D, i: int) -> void:
	var f := world.sheet.fittings[i]
	if not f is Layout:
		super._moor(root,i)
		return
	var at := pos(f.front.x,0,f.front.y,atan2(f.normal.x,f.normal.y))
	var deck := Shape.new()
	match f.variant:
		0:
			var hull := Shape.new()
			_cargo._hull(hull,"533f34")
			for k in 7:
				hull.block(pos((k-3)*.43,.16,0),Vector3(.42,.095,1.17),.012,PINE)
			for side: float in [-1,1]:
				var leg := pos(-.69+side*.73,.25,0)
				for j in 12:
					var a := j*PI/12
					var b := (j+1)*PI/12
					hull.stick(leg*Vector3(0,.36+.77*sin(a),.73*cos(a)),
						leg*Vector3(0,.36+.77*sin(b),.73*cos(b)),.034,HEMP)
			hull.sheet(func(u: float,v: float) -> Vector3:
				return Vector3(-1.49+u*1.62,.61+.74*sin(v*PI)-.06*sin(u*PI),.72*cos(v*PI)),
				func(u: float,_v: float) -> Color: return HEMP if int(u*24) in [2,3,20] else SAIL,24,14)
			_cargo._basket(hull,pos(.57,.26,.2),.31,.3,"edaa45",15)
			_cargo._basket(hull,pos(1.24,.26,-.09),.34,.41,"7e9b48",14)
			hull.stick(Vector3(.2,.24,-.46),Vector3(.2,1.92,-.46),.045,RAIL)
			hull.stick(Vector3(.2,1.8,-.46),Vector3(.2,1.8,.4),.034,PINE)
			hull.stick(Vector3(.2,1.8,.32),Vector3(.2,1.66,.32),.018,HEMP)
			Goods._lantern(hull,pos(.2,1.47,.32),.164,"edaa58")
			var boat := _put(root,hull,_solid,true,false)
			var anchor := at*pos(0,-Weather.DROP,-2.04)*Transform3D(Basis.from_scale(Vector3(1.54,1.36,1.72)),Vector3.ZERO)
			boat.transform = anchor
			_boats.append([boat,anchor,1.3])
			_glow(root,anchor*Vector3(.2,1.44,.32),1.05)
			for side: float in [-1,1]:
				_bollard(deck,pos(side*2.6,-.34,-.49))
				_rope(deck,Vector3(side*2.6,.37,-.49),Vector3(side*2.95,.23,-1.49),.16)
		1:
			for side: float in [-1,1]:
				var pier := pos(side*3.32,0,0)
				_platform(deck,pier,side>0)
				_cargo._basket(deck,pier*pos(.39,-.08,-1.5),.42,.46,"e6a044",15)
				_cargo._pail(deck,pier*pos(-.46,-.08,-1.08),.34)
				_glow(root,at*pier*Vector3(0,1.86,-3.8),1.1)
			var skiff := _good(root,&"boat_fruit",at*pos(0,-Weather.DROP,-2.64,PI*.5))
			_boats.append([skiff,skiff.transform,.3])
		2:
			_derrick(deck)
			_glow(root,at*Vector3(-.72,2.6,-1.48),1.25)
			# Worn runner tracks taper off before the centre, never making a false door.
			var scars := Shape.new()
			var sled: Blueprint.Prop = f.props.filter(func(p): return p.def.look == &"sled")[0]
			var start := pos(sled.at.x,.012,sled.at.y,sled.turn)
			for side: float in [-1,1]:
				for k in 21:
					var track := start*pos(1.43+k*.22,0,.38*side+.018*sin(k*.55))
					var point := Vector2(track.origin.x,track.origin.z)
					if Blueprint.room_to_wall(world.plan.rooms[i],point) < .72:
						break
					var fade := (1.0-smoothstep(8,21,k))*(.53+.13*sin(k*2.2+side))
					scars.box(track,Vector3(.215,.003,.108+.025*cos(k)),Color("564329",fade))
			_put(root,scars,_paint,false,true)
	_put(root,deck,_solid,true,false).transform = at
	root.name = "Unloading_"+"ABC"[f.variant]


func _raise(i: int) -> void:
	super._raise(i)
	if i < world.plan.rooms.size() and world.sheet.fittings[i] is Layout:
		var rect: Rect2 = world.sheet.fittings[i].berth
		_boxes[i] = _boxes[i].merge(AABB(World.solid(rect.position)-Vector3.UP,World.solid(rect.size)+Vector3.UP*6))


func _rope(s: Shape, a: Vector3, b: Vector3, sag: float) -> void:
	var prev := a
	for k in range(1,13):
		var t := k/12.0
		var point := a.lerp(b,t)-Vector3.UP*sin(PI*t)*sag
		s.stick(prev,point,.026,HEMP)
		prev = point


func _bollard(s: Shape, at: Transform3D) -> void:
	s.tube(at,.15,.12,.92,RAIL,14)
	s.tube(at*pos(0,.85,0),.17,.16,.09,IRON,16)
	for j in 4:
		s.tube(at*pos(0,.57+j*.049,0),.15,.147,.042,HEMP,14)


func _platform(s: Shape, at: Transform3D, long: bool) -> void:
	var length := 4.62 if long else 4.04
	for i in 15:
		s.block(at*pos(0,-.23,-.23-length*(i+.5)/15),Vector3(2.56,.15,length/15-.015),.02,
			Shape.of(["966b48","b2875d","9e7451"][i%3],Shape.WOOD))
	for sign_x: float in [-1,1]:
		var x := sign_x*1.1
		for z: float in [-.53,-length]:
			_bollard(s,at*pos(x,-.68,z))
		_rope(s,at*Vector3(x,.08,-.53),at*Vector3(x,.08,-length),.13)
	var post := at*pos(-.78,-.08,-length+.42)
	s.tube(post,.076,.064,2.53,RAIL,12)
	s.stick(post*Vector3(-.25,2.35,0),post*Vector3(1.05,2.35,0),.048,PINE)
	Goods._lantern(s,post*pos(.85,1.98,0),.238,"ffc977")
	s.block(post*pos(.36,.95,0),Vector3(.49,1.29,.025),.01,SAIL)
	for k in 3 if long else 2:
		s.tube(at*pos(.53,-.08+.32*k,-length+.81),.4,.41,.31,PINE,18)
		s.tube(at*pos(.53,.18+.32*k,-length+.81),.415,.413,.048,IRON,18)


func _derrick(s: Shape) -> void:
	for i in 10:
		s.block(pos(0,-.25,-.49-i*.34),Vector3(4.16,.19,.324),.018,PINE)
	for side: float in [-1,1]:
		_bollard(s,pos(1.83*side,-.64,-3.46))
		_bollard(s,pos(1.83*side,-.64,-.56))
		s.stick(Vector3(-1.26,-.04,-1.75+side*1.04),Vector3(-1.26,2.58,-1.75),.1,PINE)
	s.dressed(pos(-1.26,-.04,-1.75),Vector3(.39,4.39,.39),.05,RAIL)
	s.stick(Vector3(-2.1,2.74,-1.75),Vector3(2.21,3.63,-1.75),.137,PINE,10)
	for y: float in [.2,.37,2.58,2.82,4.06]:
		s.tube(pos(-1.26,y,-1.75),.29,.29,.12,IRON,12)
	_rope(s,Vector3(-1.26,4.17,-1.75),Vector3(2.1,3.58,-1.75),.07)
	_rope(s,Vector3(-1.26,4.17,-1.75),Vector3(-2.03,2.77,-1.75),.02)
	s.stick(Vector3(1.44,3.45,-1.75),Vector3(1.44,2.07,-1.75),.035,HEMP)
	for side: float in [-1,1]:
		for z: float in [-1,1]:
			s.stick(Vector3(1.44,2.07,-1.75),Vector3(1.44+.42*side,.85,-1.75+.42*z),.023,HEMP)
	var basket := pos(1.44,.77,-1.75)
	_cargo._basket(s,basket,.57,.6,"dda342",0)
	for k in 23:
		var r := .38*sqrt(k/23.0)
		var at := Vector3(r*cos(k*2.4),.65-.13*k/23.0,r*sin(k*2.4))
		s.ball(basket*at,.116,Shape.of("ebae39" if k%3 else "ffca63",Shape.GLAZE),12,8)
	for k in 6:
		var r := .454+.021*k
		s.lathe(basket*pos(0,.018+k*.108,0),PackedVector2Array([Vector2(r,0),Vector2(r+.009,.028)]),HEMP,28)
	for x: float in [-1.26,1.44]:
		var h := 2.82 if x<0 else 3.49
		var axle := pos(x,h,-1.91).rotated_local(Vector3.RIGHT,PI*.5)
		s.tube(axle,.222,.222,.32,IRON,20)
		s.tube(axle*pos(0,.32,0),.16,.16,.036,HEMP,20)
		s.tube(axle*pos(0,.356,0),.076,.076,.039,IRON,16)
	for k in 7:
		s.tube(pos(-1.26,.71+k*.067,-1.75),.295,.294,.06,HEMP,20)
	Goods._lantern(s,pos(-1.96,2.3,-1.75),.28,"ffbe65")
	_cargo._pail(s,pos(.04,-.06,-2.9),.38)
