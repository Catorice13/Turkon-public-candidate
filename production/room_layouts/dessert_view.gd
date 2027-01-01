extends "queue.gd"
## A fitted counter has several colliders but one continuous skin. Local +Z faces the aisle.
const Dessert = preload("dessert.gd")
var cream := Coat.paint(Color("fff1d7"),.35)
var jam := Coat.paint(Color("cc2347"),.22)
var rose := Coat.paint(Color("ea8795"),.39)
var wine := Coat.paint(Color("82253c"),.3)
var brass := Coat.new(Color("fbb963"),.27,.57)
var biscuit := Coat.paint(Color("e39948"),.64)
var cocoa := Coat.paint(Color("542836"),.34)
var caramel := Coat.paint(Color("ae4b30"),.36)
var frost := Coat.paint(Color("98e1d5"),.31)
var mint := Coat.paint(Color("348d66"),.51)
var carousel: MeshInstance3D
var spindle: Transform3D


func _prop(solid: Forge,prop: Blueprint.Prop) -> void:
	match prop.def.look:
		&"cafe", &"patisserie", &"parcel": pass
		&"booth": Dining.group(solid,pos(prop.at.x,0,prop.at.y,prop.turn),0,world.plan.seed_used)
		_: super._prop(solid,prop)


func _raise(i: int) -> void:
	super._raise(i)
	if i>=world.plan.rooms.size():
		return
	_loose(pieces[i],world.sheet.fittings[i].props)
	if not world.sheet.fittings[i] is Dessert:
		return
	var fit: Dessert = world.sheet.fittings[i]
	var root := pieces[i]
	root.name = "Dessert_"+"ABC"[fit.variant-Dessert.RING]
	var s := Forge.new()
	var glass := Forge.new()
	var at := pos(fit.origin.x,0,fit.origin.y,fit.axis)
	match fit.variant:
		Dessert.RING:
			_round_case(s,glass,at)
			var platter := Forge.new()
			_cakes(platter,fit.flavor)
			spindle = at*pos(0,.91,0)
			carousel = _hang(root,platter.mesh(),_solid,spindle)
			carousel.name = "DessertCounterTier"
			_glow(root,at*Vector3(.77,3.21,2.12),Color("ffd6b2"),.64,3.6)
		Dessert.PAIR:
			for side: float in [-1,1]:
				var p := Dessert.arm_center(side)
				var bar := at*pos(p.x,0,p.y,-side*PI*.5)
				_freezer(s,glass,bar,side<0,fit.flavor)
				_glow(root,bar*Vector3(0,1.56,.19),Color("adffff"),.79,3.15)
		Dessert.MOON:
			_bakery(s,glass,at,fit.flavor)
			for side: float in [-1,1]:
				_glow(root,_bend(at,side*.98,1.64,.54).origin,Color("ffb564"),1.24,3.85)
	_put(root,"DessertCounter",s,_solid,true)
	_put(root,"DessertGlass",glass,_glass,false)


func _loose(root: Node3D,props: Array[Blueprint.Prop]) -> void:
	for prop in props:
		if prop.def.look==&"parcel":
			for part: int in prop.count:
				var parcel := Forge.new()
				var seams := []
				_takeaway(parcel,part,seams)
				var anchor := pos(prop.at.x,0,prop.at.y,prop.turn)*pos((part-(prop.count-1)*.5)*.94,0,0)
				var package := _hang(root,parcel.mesh(),_solid,anchor)
				package.layers = 1
				_breaks.attach(package,world.parts[prop][part],1,"wood",seams)
		if prop.def.look!=&"cafe":
			continue
		var table := pos(prop.at.x,0,prop.at.y,prop.turn)
		for part in prop.count:
			var group := Forge.new()
			var cuts := []
			var side: int = part*2-1
			Dining.group(group,table,1,world.plan.seed_used,side,cuts)
			var node := _hang(root,group.mesh(),_solid,Transform3D.IDENTITY)
			node.layers = 1
			node.sorting_offset = -PartyFrame.ahead().dot(node.mesh.get_aabb().get_center())
			_breaks.attach(node,world.parts[prop][part],1,"furniture",cuts,table*Vector3(side*.63,.79,0))


func present(session: Session,delta: float) -> void:
	super.present(session,delta)
	if is_instance_valid(carousel):
		carousel.transform = spindle.rotated_local(Vector3.UP,ground.clock*.145)


func _takeaway(s: Forge,part: int,cuts: Array) -> void:
	for k in 2+part:
		var w := .746-k*.096
		var d := .545-k*.062
		var stack := pos(.021*sin(k*4),k*.267,.013*k,.148*sin(4*k+part))
		var accent := rose if (k+part)%2 else frost
		s.box(stack,Vector3(w,.209,d),cream,.018)
		s.box(stack*pos(0,.198,0),Vector3(w+.025,.069,d+.026),accent,.014)
		for side: float in [-1,1]:
			s.box(stack*pos(side*w*.32,0,d*.5),Vector3(.044,.207,.011),accent)
			s.box(stack*pos(side*w*.32,.266,0),Vector3(.044,.006,d+.025),cream)
		s.box(stack*pos(0,.043,d*.5),Vector3(.163,.191,.017),wine,.006)
		s.tube((stack*pos(0,.126,d*.5+.01)).rotated_local(Vector3.RIGHT,PI*.5),.047,.047,.01,brass,10)
		cuts.append(s.count())
	var top := pos(0,(2+part)*.267,0)
	for side: float in [-1,1]:
		s.box(top*pos(0,0,side*.072).rotated_local(Vector3.RIGHT,-side*.55),Vector3(.312,.138,.013),cream)
	s.box(top*pos(0,.115,0),Vector3(.312,.036,.024),wine,.009)


func _round_case(s: Forge,g: Forge,at: Transform3D) -> void:
	var r := Dessert.RADIUS
	s.tube(at,r-.22,r-.22,.15,wine,64)
	s.tube(at*pos(0,.126,0),r-.17,r-.17,.628,rose,64)
	for k in 64:
		var rib := at*pos(0,0,0,k*TAU/64)*pos(0,.152,r-.172)
		s.box(rib,Vector3(.233,.571,.102),cream if k%8==0 else rose,.049)
	s.tube(at*pos(0,.151,0),r-.098,r-.098,.042,brass,64)
	s.tube(at*pos(0,.691,0),r-.079,r-.079,.044,Coat.warm,64)
	s.tube(at*pos(0,.735,0),r,r,.125,cream,80,.042)
	s.tube(at*pos(0,.86,0),r-.105,r-.105,.037,brass,80,.014)
	s.tube(at*pos(0,.897,0),r-.183,r-.183,.012,wine,80)
	for k in 12:
		var bay := at*pos(0,0,0,(k+.5)*TAU/12)
		s.tube(bay*pos(0,.896,2.876),.031,.024,.579,brass,10)
		for j in 6:
			var a := bay*pos(0,0,0,j*TAU/72)
			var b := bay*pos(0,0,0,(j+1)*TAU/72)
			g.face([a*Vector3(0,.898,2.876),b*Vector3(0,.898,2.876),
				b*Vector3(0,1.456,2.876),a*Vector3(0,1.456,2.876)],a.basis.z,Coat.white)
			s.bar(a*Vector3(0,1.466,2.876),b*Vector3(0,1.466,2.876),Vector2(.044,.031),brass)


func _berry(s: Forge,at: Transform3D,r: float,full := false) -> void:
	var t := at.scaled_local(Vector3.ONE*r)
	s.lathe(t,PackedVector2Array([Vector2(.16,0),Vector2(.66,.54),Vector2(.98,1.23),
		Vector2(.97,1.72),Vector2(.67,2.08),Vector2(0,2.15)]),jam,18 if full else 10)
	for k in 5:
		var dir := at.basis*Vector3.RIGHT.rotated(Vector3.UP,1.257*k)
		s.leaf(t*Vector3(0,2.15,0),dir,.93*r,.56*r,1.13,mint,Coat.leaf_tip)
	if full:
		for j in 3:
			for k in 8:
				var a := (k+.5*j)*TAU/8
				var seed := t*pos(0,0,0,a)*pos(0,.64+j*.49,[.714,.949,.99][j])
				s.ball(seed,Vector3(.058,.102,.041),cream,6)


func _cakes(s: Forge,flavor: int) -> void:
	s.tube(Transform3D.IDENTITY,2.79,2.79,.064,cream,72,.024)
	s.tube(pos(0,.064,0),1.64,1.47,.16,wine,56,.036)
	s.tube(pos(0,.224,0),1.56,1.56,.063,brass,56,.019)
	# Jam, sponge, icing with uneven scallops, then freshly piped rosettes.
	for tier in 2:
		var r := 1.395-.51*tier
		var base := pos(0,.287+tier*.539,0)
		s.tube(base,r,r,.462,biscuit,56)
		s.tube(base*pos(0,.126,0),r+.013,r+.013,.124,cream,56)
		s.tube(base*pos(0,.198,0),r+.022,r+.022,.048,jam,56)
		s.tube(base*pos(0,.399,0),r+.044,r+.044,.14,cream,56,.046)
		var n := 24-8*tier
		for k in n:
			var rim := base*pos(0,0,0,k*TAU/n)
			s.ball(rim*pos(0,.411,r-.045),Vector3(.204,.102+.048*cos(4.2*k),.098),cream,10)
			var top := rim*pos(0,.539,r-.162)
			if k%2:
				_berry(s,top.rotated_local(Vector3.RIGHT,-.23),.137)
			else:
				s.lathe(top,PackedVector2Array([Vector2(.11,0),Vector2(.147,.074),
					Vector2(.11,.132),Vector2(.128,.15),Vector2(0,.274)]),cream,10)
	for k in 3:
		var tip := pos(0,1.293,0,k*TAU/3+.34)*pos(0,0,.151)
		_berry(s,tip.rotated_local(Vector3.RIGHT,.5),.25 if k else .305,true)
	for k in 14:
		var tray := pos(0,0,0,k*TAU/14)*pos(0,.064,2.18)
		var style := (flavor+k)%3
		s.tube(tray,.393,.43,.037,brass,20)
		s.tube(tray*pos(0,.037,0),.416,.425,.026,Coat.white,20)
		if style==2:
			for j in 3:
				var petit := tray*pos(0,0,0,j*TAU/3)*pos(0,.063,.189)
				s.tube(petit,.128,.174,.105,biscuit,12)
				s.ball(petit*pos(0,.12,0),Vector3(.144,.091,.144),cream,10)
				_berry(s,petit*pos(0,.18,0),.078)
		else:
			s.tube(tray*pos(0,.063,0),.312,.312,.192,cocoa if style else rose,22)
			s.tube(tray*pos(0,.138,0),.315,.315,.046,cream,22)
			s.tube(tray*pos(0,.255,0),.325,.325,.054,jam if style else cream,22,.016)
			for j in 4:
				_berry(s,tray*pos(0,0,0,j*PI*.5)*pos(0,.305,.172),.091)
			s.box(tray*pos(-.072,.3,-.094,.47).rotated_local(Vector3.BACK,.33),Vector3(.175,.191,.033),brass if style else cocoa)


func _capsule(s: Forge,at: Transform3D,r: float,h: float,paint: Coat) -> void:
	var w := Dessert.ARM
	s.box(at,Vector3(w*2,h,r*2),paint)
	for side: float in [-1,1]:
		var cap := at*pos(w*side,0,0,0 if side>0 else PI)
		var top := cap*Vector3(0,h,0)
		for i in 24:
			var a := cap.basis*Vector3.BACK.rotated(Vector3.UP,PI*i/24)
			var b := cap.basis*Vector3.BACK.rotated(Vector3.UP,PI*(i+1)/24)
			s.face([cap.origin+a*r,top+a*r,top+b*r,cap.origin+b*r],a+b,paint)
			s.face([top,top+a*r,top+b*r],Vector3.UP,paint)


func _freezer(s: Forge,g: Forge,at: Transform3D,display: bool,flavor: int) -> void:
	_capsule(s,at,.981,.12,ink)
	_capsule(s,at*pos(0,.12,0),1.029,.05,lit)
	_capsule(s,at*pos(0,.17,0),1.057,.583,teal if display else frost)
	_capsule(s,at*pos(0,.753,0),1.083,.056,Coat.steel)
	_capsule(s,at*pos(0,.809,0),Dessert.CAP,.108,Coat.white)
	_capsule(s,at*pos(0,.917,0),1.106,.028,frost if display else teal)
	for side: float in [-1,1]:
		var face := at*pos(0,0,0,0 if side>0 else PI)
		for i in 4:
			var panel := face*pos((i-1.5)*1.18,.214,1.049)
			s.box(panel,Vector3(1.137,.483,.068),frost if display else teal,.033)
			if i==0:
				for k in 5:
					s.box(panel*pos(0,.081+k*.067,.035),Vector3(.887,.033,.014),ink)
			else:
				s.box(panel*pos(0,.37,.055),Vector3(.44,.042,.08),Coat.steel,.016)
	var colors := [rose,cream,mint,biscuit,cocoa,Coat.paint(Color("b792d5"))]
	var bays := 7 if display else 4
	var centre := 0.0 if display else -.97
	var tub := at*pos(centre,.945,0)
	var w := bays*.65+.17
	s.box(tub,Vector3(w,.068,1.803),Coat.dark_steel,.031)
	for k in bays:
		for j in 2:
			var pan := tub*pos((k-(bays-1)*.5)*.65,.068,(j-.5)*.843)
			s.box(pan,Vector3(.614,.059,.809),Coat.steel,.027)
			s.box(pan*pos(0,.056,0),Vector3(.549,.012,.734),ink)
			var color: Coat = colors[(k+3*j+flavor)%6]
			if display:
				s.box(pan*pos(0,.067,0),Vector3(.535,.11,.719),color,.05)
				for u in 4:
					s.ball(pan*pos(.021*sin(k+u),.173,(u-1.5)*.164,.11),Vector3(.255,.128+.035*sin(k+u),.13),color,12)
			else:
				for u in 6:
					var pop := pan*pos((u%3-1)*.17,.067,(u/3-.5)*.343,.03*sin(k+u))
					s.box(pop*pos(0,0,.134),Vector3(.056,.044,.118),Coat.wood,.022)
					s.box(pop,Vector3(.154,.132,.261),color,.055)
					s.box(pop*pos(0,.033,-.054),Vector3(.156,.119,.158),cocoa if j else cream,.039)
			if display and (k+j)%3!=1:
				for u in 4:
					var chip := pan*pos(.096*sin(4.7*u),.283+.035*sin(k+u),(u-1.5)*.164,k+u)
					s.box(chip,Vector3(.053,.022,.037),cocoa if j else cream)
		var label := tub*pos((k-(bays-1)*.5)*.65,.083,.893).rotated_local(Vector3.RIGHT,-.4)
		s.box(label,Vector3(.41,.131,.026),cream,.011)
		s.box(label*pos(-.116,.023,.016),Vector3(.106,.078,.009),colors[(k+3+flavor)%6])
		for u in 2:
			s.box(label*pos(.056,.038+u*.04,.016),Vector3(.154,.016,.009),ink)
	# Tilted glass, with the open serving side toward the back.
	for side: float in [-1,1]:
		var a := tub*Vector3(side*w*.5,.043,.89)
		var b := tub*Vector3(side*w*.5,.672,.66)
		var c := tub*Vector3(side*w*.5,.672,-.65)
		s.bar(a,b,Vector2(.044,.059),Coat.steel)
		s.bar(b,c,Vector2(.044,.059),Coat.steel)
		g.face([a,b,c,tub*Vector3(side*w*.5,.043,-.65)],tub.basis.x*side,Coat.white)
	s.box(tub*pos(0,.636,.66),Vector3(w+.032,.059,.063),teal,.019)
	s.box(tub*pos(0,.614,.645),Vector3(w,.022,.044),lit)
	s.box(tub*pos(0,.632,-.65),Vector3(w,.06,.069),Coat.steel,.014)
	g.face([tub*Vector3(-w*.5,.05,.89),tub*Vector3(w*.5,.05,.89),
		tub*Vector3(w*.5,.668,.66),tub*Vector3(-w*.5,.668,.66)],tub.basis.z,Coat.white)
	g.face([tub*Vector3(-w*.5,.668,.66),tub*Vector3(w*.5,.668,.66),
		tub*Vector3(w*.5,.668,-.65),tub*Vector3(-w*.5,.668,-.65)],Vector3.UP,Coat.white)
	for side: float in [-1,1]:
		var corner := at*pos(side*2.843,.945,0)
		s.tube(corner,.41,.39,.061,Coat.steel,28,.019)
		for k in 3:
			var stack := corner*pos(0,0,0,k*TAU/3)*pos(0,.061,.196)
			if side<0:
				s.tube(stack,.111,.132,.255,teal,12)
				for n in 4+k:
					s.tube(stack*pos(0,.182+.056*n,0),.102,.157,.135,biscuit,12)
			else:
				s.tube(stack,.101,.157,.206,cream,16)
				for n in 5-k:
					s.tube(stack*pos(0,.136+.047*n,0),.141,.16,.061,rose if n%2 else cream,16)
	if not display:
		_dispenser(s,at*pos(1.48,.945,-.11))


func _dispenser(s: Forge,at: Transform3D) -> void:
	s.box(at,Vector3(1.43,.115,1.52),ink,.047)
	s.box(at*pos(0,.115,-.295),Vector3(1.334,1.19,.89),Coat.steel,.071)
	s.box(at*pos(0,.18,.153),Vector3(1.254,.54,.032),ink)
	s.box(at*pos(0,.721,-.106),Vector3(1.45,.685,1.31),cream,.084)
	s.box(at*pos(0,.836,.553),Vector3(1.289,.441,.054),teal,.024)
	for side: float in [-1,1]:
		var vent := at*pos(.725*side,.82,-.14,side*PI*.5)
		s.box(vent,Vector3(.86,.443,.027),teal,.013)
		for k in 8:
			s.box(vent*pos((k-3.5)*.082,.095,.018),Vector3(.036,.257,.022),ink,.011)
	for j in 17:
		s.box(at*pos((j-8)*.073,.113,.46),Vector3(.043,.031,.536),Coat.steel)
		s.box(at*pos((j-8)*.073,.388,-.743),Vector3(.027,.292,.027),Coat.dark_steel)
	for k in 3:
		var head := at*pos((k-1)*.393,0,.402)
		s.tube(head*pos(0,.598,0),.07,.109,.127,Coat.steel,16)
		s.tube(head*pos(0,.676,0),.131,.131,.051,ink,16)
		s.bar(head*Vector3(0,.903,.181),head*Vector3(0,1.179,.367),Vector2(.051,.056),Coat.steel)
		s.ball(head*pos(0,1.179,.367),Vector3.ONE*.083,[rose,cream,biscuit][k],12)
		s.box(head*pos(0,1.224,.186),Vector3(.202,.023,.02),lit)
		s.tube(head*pos(0,1.405,-.51),.159,.159,.057,ink,18)
		s.tube(head*pos(0,1.462,-.51),.153,.14,.206,[rose,cream,biscuit][k],18,.025)
		s.tube(head*pos(0,1.668,-.51),.156,.156,.046,Coat.steel,18,.015)


static func _bend(at: Transform3D,a: float,h: float,inset: float) -> Transform3D:
	var p := Dessert.moon(a,Dessert.ARC-inset)
	return at*pos(p.x,h,p.y,-a)


func _band(s: Forge,at: Transform3D,y: float,h: float,r: float,paint: Coat) -> void:
	for i in 64:
		var a := Dessert.SWEEP*(i/32.0-1)
		var b := Dessert.SWEEP*((i+1)/32.0-1)
		var left := _bend(at,a,y,0)
		var right := _bend(at,b,y,0)
		s.face([left*Vector3(0,h,-r),right*Vector3(0,h,-r),
			right*Vector3(0,h,r),left*Vector3(0,h,r)],Vector3.UP,paint)
		for side: float in [-1,1]:
			var z := side*r
			s.face([left*Vector3(0,0,z),right*Vector3(0,0,z),
				right*Vector3(0,h,z),left*Vector3(0,h,z)],left.basis.z*side,paint)
	for side: float in [-1,1]:
		var end := _bend(at,Dessert.SWEEP*side,y,0)
		s.face([end*Vector3(0,0,-r),end*Vector3(0,0,r),
			end*Vector3(0,h,r),end*Vector3(0,h,-r)],end.basis.x*side,paint)


func _bakery(s: Forge,g: Forge,at: Transform3D,flavor: int) -> void:
	_band(s,at,0,.133,.747,cocoa)
	_band(s,at,.133,.055,.834,brass)
	_band(s,at,.188,.552,.842,caramel)
	_band(s,at,.74,.042,.863,Coat.warm)
	_band(s,at,.782,.106,Dessert.HALF,cream)
	_band(s,at,.888,.04,.879,Coat.wood)
	for side: float in [-1,1]:
		for k in 96:
			var a := Dessert.SWEEP*((k+.5)/48-1)
			var panel := _bend(at,a,.21,side*.845)
			var w := .109 if side>0 else .173
			s.box(panel,Vector3(w,.511,.045),brass if k%8==0 else Coat.wood,.012)
		var end := _bend(at,side*Dessert.SWEEP,.19,0)
		for j in 8:
			s.box(end*pos(0,0,(j-3.5)*.202),Vector3(.051,.524,.18),Coat.wood,.016)
		_oven(s,_bend(at,side*1.678,.928,0)*pos(0,0,0,side*PI*.5),side<0)
	# Low curved glass with brass mullions. Taller ovens bookend the open middle.
	const SPAN := 1.41
	for i in 48:
		var left := _bend(at,(i/24.0-1)*SPAN,.928,0)
		var right := _bend(at,((i+1)/24.0-1)*SPAN,.928,0)
		for z: float in [-.73,.73]:
			var a := left*Vector3(0,.647,z)
			var b := right*Vector3(0,.647,z)
			g.face([left*Vector3(0,0,z),right*Vector3(0,0,z),b,a],left.basis.z*z,Coat.white)
			s.bar(a,b,Vector2(.06,.043),brass)
			if i%6==0:
				s.tube(left*pos(0,0,z),.033,.033,.647,brass,10)
			if i==47:
				s.tube(right*pos(0,0,z),.033,.033,.647,brass,10)
		g.face([left*Vector3(0,.647,-.73),right*Vector3(0,.647,-.73),
			right*Vector3(0,.647,.73),left*Vector3(0,.647,.73)],Vector3.UP,Coat.white)
		if i%6==0 or i==47:
			var brace := left if i%6==0 else right
			s.box(brace*pos(0,.625,0),Vector3(.044,.04,1.49),brass)
			s.box(brace*pos(0,.604,0),Vector3(.024,.022,1.34),Coat.warm)
	for k in 8:
		var bay := _bend(at,SPAN*((k+.5)/4-1),.928,0)
		for j in 2:
			var tray := bay*pos(0,.089 if j==0 else 0,(j-.5)*.654+.048)
			var width := 1.39 if j==0 else 1.183
			if j==0:
				s.box(bay*pos(0,0,-.28),Vector3(width-.06,.09,.517),cocoa,.024)
			s.box(tray,Vector3(width,.047,.598),brass,.019)
			s.box(tray*pos(0,.047,0),Vector3(width-.06,.008,.547),cream)
			var kind := (flavor+k+j)%3
			var n := 2 if kind==2 else 3
			for u in n:
				var pastry := tray*pos((u-(n-1)*.5)*width/n,.055,0,.13*sin(u+7*k))
				match kind:
					0: _croissant(s,pastry)
					1:
						s.ball(pastry*pos(0,.079,0),Vector3(.142,.108,.237),biscuit,12)
						s.ball(pastry*pos(0,.139,0),Vector3(.133,.076,.231),cocoa,12)
						for m in 3:
							s.box(pastry*pos(0,.21,.046*(m-1),.37),Vector3(.157,.012,.014),cream)
					2:
						s.tube(pastry,.197,.228,.111,biscuit,16)
						s.tube(pastry*pos(0,.11,0),.196,.196,.026,amber,16)
						for m in 4:
							_berry(s,pastry*pos(0,0,0,m*PI*.5)*pos(0,.134,.116),.07)
		var label := bay*pos(0,.025,.793).rotated_local(Vector3.RIGHT,-.54)
		s.box(label,Vector3(.358,.131,.028),cocoa,.012)
		for j in 2:
			s.box(label*pos(0,.038+.042*j,.016),Vector3(.138+.125*j,.016,.007),cream)


func _croissant(s: Forge,at: Transform3D) -> void:
	for k in range(-3,4):
		var a := k*.408
		var fold := at*pos(0,0,.107,-a)*pos(0,.066,-.162)
		var h := .124-.023*absf(k)
		s.ball(fold,Vector3(.058,h,h*1.13),biscuit if k%2 else Coat.paint(Color("d77b2c")),10)


func _oven(s: Forge,at: Transform3D,fresh: bool) -> void:
	s.box(at,Vector3(1.38,.088,1.448),Coat.dark_steel,.04)
	s.box(at*pos(0,.088,0),Vector3(1.375,.957,1.44),caramel,.086)
	s.box(at*pos(0,1.035,0),Vector3(1.382,.059,1.43),brass,.029)
	s.box(at*pos(0,.173,.704),Vector3(1.224,.637,.064),cocoa,.029)
	s.box(at*pos(0,.236,.735),Vector3(1.073,.406,.02),ink)
	s.box(at*pos(0,.256,.749),Vector3(1.015,.038,.016),Coat.strip(Color("ff8b3d"),1.73))
	for side: float in [-1,1]:
		s.box(at*pos(side*.492,.707,.793),Vector3(.058,.054,.125),Coat.steel)
		for n in 5:
			s.box(at*pos(.688*side,.301+n*.091,-.101),Vector3(.016,.043,.88),cocoa)
		s.tube((at*pos(side*.465,.918,.723)).rotated_local(Vector3.RIGHT,PI*.5),.079,.072,.068,brass,14)
	s.box(at*pos(0,.698,.862),Vector3(1.12,.078,.084),brass,.028)
	s.box(at*pos(0,.849,.722),Vector3(.496,.124,.025),ink,.012)
	for k in 5:
		s.box(at*pos((k-2)*.084,.883,.737),Vector3(.052,.052,.01),Coat.warm if k<4 else Coat.steel)
	var board := at*pos(-.032,1.094,.076,-.071)
	s.box(board,Vector3(1.166,.056,.94),Coat.wood,.022)
	if not fresh:
		var mitt := board*pos(-.196,.056,.107,.46)
		s.box(mitt,Vector3(.346,.064,.475),wine,.031)
		s.ball(mitt*pos(0,.032,-.206),Vector3(.177,.036,.156),wine,14)
		s.ball(mitt*pos(.181,.032,-.03,-.39),Vector3(.069,.032,.145),wine,12)
		s.box(mitt*pos(0,.057,.162),Vector3(.348,.012,.072),cream)
		for side: float in [-1,1]:
			var tong := board*pos(.273,.078,.339,-.236)
			s.bar(tong.origin,tong*Vector3(.091*side,0,-.63),Vector2(.035,.041),Coat.steel,.009)
			s.box(tong*pos(.094*side,-.017,-.615,.143*side),Vector3(.081,.041,.164),cocoa,.017)
		return
	for k in 3:
		var roll := board*pos((k-1)*.349,.157,.058*cos(k*3),-.095)
		s.ball(roll,Vector3(.168,.146,.404),biscuit,16)
		for j in 4:
			s.ball(roll*pos(0,.14-.022*absf(j-1.5),(j-1.5)*.147,.44),Vector3(.119,.019,.034),cream,8)
