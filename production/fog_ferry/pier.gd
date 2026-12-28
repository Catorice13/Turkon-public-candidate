extends RefCounted
## Fittings shared by the walkable mall pontoon and the close-up set.
const Forge = preload("../mall_room/view/forge.gd")
const Coat = Forge.Coat


static func at(x:float,y:float,z:float) -> Transform3D:
	return Transform3D(Basis.IDENTITY,Vector3(x,y,z))


static func seat(f:Forge,p:Transform3D) -> void:
	for side:float in [-1,1]:
		var foot := p*at(side*.81,0,0)
		f.box(foot,Vector3(.23,.05,.66),Coat.dark_steel,.022)
		f.box(foot*at(0,.047,0),Vector3(.11,.39,.48),Coat.steel,.036)
		f.bar(foot*Vector3(0,.35,-.24),foot*Vector3(0,.89,-.38),Vector2(.07,.063),Coat.steel,.01)
	f.box(p*at(0,.337,0),Vector3(2.21,.092,.47),Coat.dark_steel,.022)
	for i in 5:
		f.box(p*at(0,.415,.28-i*.126),Vector3(2.35,.072,.116),Coat.wood,.019)
	for i in 3:
		f.box((p*at(0,.535+.13*i,-.307-i*.032)).rotated_local(Vector3.RIGHT,-.23),
			Vector3(2.34,.117,.066),Coat.wood,.018)
	for s:float in [-1,1]:
		var arm := p*at(s*1.087,.448,0)
		f.box(arm,Vector3(.058,.187,.052),Coat.steel,.015)
		f.box(arm*at(0,.174,0),Vector3(.092,.058,.51),Coat.steel,.023)


static func mooring(f:Forge,p:Transform3D) -> void:
	f.tube(p,.213,.213,.055,Coat.dark_steel,28,.016)
	f.tube(p*at(0,.047,0),.105,.098,.32,Coat.steel,28)
	f.tube(p*at(0,.349,0),.147,.156,.071,Coat.steel,28,.018)
	for k in 4:
		var a := k*PI*.5
		f.tube(p*at(.16*cos(a),.055,.16*sin(a)),.021,.021,.018,Coat.steel,6)
		f.lathe(p*at(0,.123+k*.032,0),PackedVector2Array([Vector2(.102,0),Vector2(.135,.009),
			Vector2(.132,.027),Vector2(.104,.032)]),Coat.wood,24)


static func ring(f:Forge,p:Transform3D) -> void:
	var orange := Coat.paint(Color("eb6743"),.34)
	var cord := Coat.paint(Color("e3caa4"),.67)
	for i in 48:
		var a := TAU*i/48.
		var b := TAU*(i+1)/48.
		var axis := Vector3(sin(a),cos(a),0)
		var other := Vector3(sin(b),cos(b),0)
		var paint := Coat.white if (i+2)%12<4 else orange
		var r := .409+.028*sin(a*4)
		f.bar(p*(axis*r),p*(other*(.409+.028*sin(b*4))),Vector2(.018,.018),cord)
		for k in 9:
			var u := TAU*k/9.
			var v := TAU*(k+1)/9.
			var lo := .303+.089*cos(u)
			var hi := .303+.089*cos(v)
			var z := Vector3.BACK*.089
			f.face([p*(axis*lo+z*sin(u)),p*(other*lo+z*sin(u)),p*(other*hi+z*sin(v)),
				p*(axis*hi+z*sin(v))],p.basis*(axis*cos(u+.349)+Vector3.BACK*sin(u+.349)),paint)


static func signboard(f:Forge,p:Transform3D) -> void:
	var enamel := Coat.paint(Color("193e4b"),.26)
	for s:float in [-1.,1.]:
		f.tube(p*at(s*.86,0,0),.064,.064,2.38,Coat.steel,16)
		f.tube(p*at(s*.86,0,0),.123,.097,.096,Coat.dark_steel,16)
	f.box(p*at(0,1.57,.014),Vector3(2.47,.853,.156),Coat.steel,.073)
	f.box(p*at(0,1.604,.098),Vector3(2.394,.776,.064),enamel,.026)
	f.box(p*at(0,1.633,.131),Vector3(2.13,.018,.013),Coat.warm)
	f.words("雾 渡",.384,p*at(0,2.095,.142),Coat.lamp(Color("fff1d3"),1.41),Coat.steel,.012)
	f.words("F E R R Y",.151,p*at(0,1.803,.142),Coat.cool,enamel,.009)
	f.box(p*at(0,2.413,.07),Vector3(2.52,.072,.38),Coat.white,.029)
	f.box(p*at(0,2.396,.222),Vector3(2.344,.023,.045),Coat.warm,.01)


static func planter(f:Forge,p:Transform3D) -> void:
	f.box(p,Vector3(1.98,.56,.72),Coat.white,.089)
	f.box(p*at(0,.069,0),Vector3(1.993,.04,.73),Coat.steel,.018)
	f.box(p*at(0,.54,0),Vector3(1.92,.034,.66),Coat.soil,.016)
	for j in 58:
		var a := j*2.4
		var dir := Vector3(cos(a),0,sin(a))
		var h := .38+.19*cos(j*.73)+.24*sin(j*3.1)
		var base := p*Vector3(.804*sin(j*1.34),.56,.17*cos(j*1.77))
		f.leaf(base,p.basis*dir*(.26+.14*cos(j)),h+.16,.124,.29+.31*cos(a),
			Coat.paint(Color("245047")),Coat.paint(Color("92b66b").darkened(.15+.13*sin(a))))
		if j%7==0:
			f.bar(base,base+Vector3.UP*.55,Vector2(.012,.012),Coat.leaf)
			f.ball(at(base.x,base.y+.566,base.z),Vector3(.043,.099,.05),Coat.white,9)
