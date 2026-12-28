extends "../morning_room/view/breakfast.gd"
## Hand tools on the bank. Each work surface has its own outline, including the far side.
const BEAM := Color("644335",W)
const WORN := Color("976444",W)
const BAMBOO := Color("bf985d",B)
const TWINE := Color("dcc396",B)
const LINEN := Color("d6c8a7",Shape.CANVAS)
const INDIGO := Color("446774",Shape.CANVAS)
const CELADON := Color("72948a",G)
const CLAY := Color("a07c5e",S)
const ROCK := Color("74827b",S)
const CHAR := Color("3c3530",W)
const LEAF := Color("577348",C)
const TIP := Color("9fa960",C)


func station(s: Shape,high: Shape,key: StringName,harvest: int) -> void:
	match key:
		&"steam_row": _steam_row(s,high,harvest)
		&"noodles": _noodles(s,high)
		&"soy_mill": _grind(s,high,harvest)
		&"strainer": _press(s,high)
		&"handcart": _cart(s,harvest)
		&"fritter": _oil(s,high)
		&"rice_wrap": _wrap(s,high,harvest)
		&"draw_well": _well(s,high)
		&"winnow": _trays(s,high,harvest)


func _trestle(s: Shape,at: Transform3D,width: float,depth: float,shelf := false) -> void:
	var span := width*.5-.193
	var offset := depth*.5-.157
	for end: float in [-1,1]:
		var bent := at*_at(end*span,0,0)
		s.block(bent*_at(0,.128,0),Vector3(.118,.101,depth-.134),.012,BEAM)
		s.block(bent*_at(0,.531,0),Vector3(.152,.187,depth-.205),.015,WORN)
		for side: float in [-1,1]:
			var leg := bent*_at(0,0,side*offset)
			s.dressed(leg,Vector3(.234,.086,.218),.034,ROCK)
			s.block(leg*_at(0,.079,0),Vector3(.164,.645,.156),.013,BEAM)
			s.block(leg*_at(0,.085,0),Vector3(.172,.108,.166),.008,BEAM.darkened(.24))
			s.block(leg*_at(0,.604,side*.079),Vector3(.087,.064,.035),.007,BOARD)
			s.ball(leg*Vector3(.086*end,.182,0),.021,BOARD,7,4)
			# Broad curved shoulders carry the apron into the leg.
			for i in 5:
				var x := .081+i*.057
				var drop := .056+.122*pow(1-i*.21,2)
				s.block(leg*_at(-end*x,.57-drop,0),Vector3(.059,drop+.016,.09),.006,BEAM)
	for side: float in [-1,1]:
		s.block(at*_at(0,.562,side*offset),Vector3(2*span,.159,.098),.012,WORN)
		s.block(at*_at(0,.56,side*offset),Vector3(2*span-.158,.036,.116),.008,BEAM)
		s.block(at*_at(0,.702,side*(depth*.5-.056)),Vector3(width-.094,.035,.082),.009,BEAM)
	if shelf:
		for j in 6:
			s.block(at*_at(0,.225,(j-2.5)*(depth-.425)/6),Vector3(width-.173,.049,(depth-.425)/6-.014),.009,
				WORN.darkened(.14 if j%3 else .2))
	else:
		s.block(at*_at(0,.172,0),Vector3(width-.197,.099,.121),.012,BEAM)
	for i in 4:
		s.dressed(at*_at(0,.719,(i-1.5)*depth*.25),Vector3(width,.091,depth*.25-.007),.027,
			WORN.lightened(.053*((i*3)%4)))
		for side: float in [-1,1]:
			s.tube(at*_at((width*.5-.179)*side,.81,(i-1.5)*depth*.25),.017,.017,.005,INK,7)


func _hearth(s: Shape,at: Transform3D,width: float) -> void:
	s.dressed(at,Vector3(width,.081,1.291),.053,ROCK.darkened(.24))
	for i in 4:
		s.dressed(at*_at((i-1.5)*width*.25,.067,0),Vector3(width*.25-.008,.102,1.272),.023,
			ROCK.lightened(.041*(i%3)))
	s.dressed(at*_at(0,.154,-.1),Vector3(width-.114,.589,1.032),.086,CLAY)
	for side: float in [-1,1]:
		for j in 4:
			s.block(at*_at(side*(width*.5-.057),.164+j*.14,-.509),Vector3(.083,.133,.205+.192*(j%2)),.013,
				CLAY.darkened(.12+.045*(j%2)))
	s.block(at*_at(0,.674,0),Vector3(width-.071,.074,1.196),.017,ROCK.darkened(.25))
	s.dressed(at*_at(0,.736,0),Vector3(width,.094,1.252),.051,ROCK)
	# Two cheeks and a lintel enclose the embers. Only a few split ends protrude.
	for side: float in [-1,1]:
		var w := (width-.703)*.5
		s.block(at*_at(side*(.295+w*.5),.163,.532),Vector3(w,.516,.129),.022,CLAY)
		for i in 3:
			s.block(at*_at(side*.367,.155+i*.136,.584),Vector3(.162,.129,.053),.014,ROCK)
	s.block(at*_at(0,.549,.489),Vector3(.914,.184,.228),.021,ROCK.darkened(.24))
	s.box(at*_at(0,.154,.421),Vector3(.605,.394,.031),CHAR)
	for i in 7:
		s.ball(at*Vector3(.071*(i-3),.201+.035*cos(i),.463),.055,_c("e98937" if i%3 else "ffd088",L),8,4)
	for i in 4:
		s.stick(at*Vector3((i-1.5)*.116,.299,.45),at*Vector3((i-1.6)*.127,.215+.07*(i%2),.605+.041*sin(i*4)),.054,BEAM,7)


func _towel(s: Shape,at: Transform3D,wide: float,dye: Color) -> void:
	var fold := func(u: float,v: float) -> Vector3:
		var fall := maxf(0,v-.52)*2.0833
		var ripple := .018*sin(18*u+v)+.009*sin(39*u-v)
		return at*Vector3((u-.5)*wide,.018+ripple*.5-.427*fall+.043*fall*sin(5*u),
			minf(0,v-.52)+.032+fall*ripple)
	s.sheet(fold,func(u: float,v: float) -> Color:
		return TWINE if int(v*22) in [18,20] or u<.04 else dye,24,22)
	_dew(s,fold.call(.836,1),.012)


func _lid(s: Shape,at: Transform3D,r: float) -> void:
	s.lathe(at,PackedVector2Array([Vector2(r,0),Vector2(r,.057),Vector2(.91*r,.082),
		Vector2(.78*r,.089),Vector2(0,.105)]),BAMBOO,28)
	for k in 9:
		var z := (k-4)*r*.193
		var len := sqrt(.765*r*r-z*z)
		s.block(at*_at(0,.093,z),Vector3(len*2,.019,.174*r),.006,TWINE if k%3 else BAMBOO)
	for side: float in [-1,1]:
		s.stick(at*Vector3(side*.104,.111,0),at*Vector3(side*.086,.188,0),.021,WORN)
	s.stick(at*Vector3(-.093,.188,0),at*Vector3(.093,.188,0),.024,BEAM)


func _stack(s: Shape,at: Transform3D,r: float,n: int,open: bool) -> void:
	if open:
		_steamer(s,at,r,n,false)
	else:
		for k in n:
			s.lathe(at*_at(0,k*.165,0),PackedVector2Array([Vector2(r,0),Vector2(r,.138),
				Vector2(r*1.034,.146),Vector2(r*1.034,.165),Vector2(.958*r,.165)]),
				BAMBOO.lightened(.044*(k%3)),28)
		_lid(s,at*_at(0,n*.165,0,.43),r*1.03)
	for i in n:
		var band := at*_at(0,.165*i+.021,0)
		s.lathe(band,PackedVector2Array([Vector2(r+.003,0),Vector2(r+.003,.023)]),WORN,24)
		for j in 3:
			var clasp := band*_at(0,0,0,j*2.094+i*.34)*_at(0,0,r)
			s.block(clasp,Vector3(.046,.094,.019),.005,BEAM)


func _steam_row(s: Shape,h: Shape,seed_value: int) -> void:
	var stove := _at(-1.409,0,0)
	_hearth(s,stove,2.245)
	_stack(h,stove*_at(-.518,.83,-.021),.492,6+seed_value%2,false)
	_stack(h,stove*_at(.528,.83,.053),.474,3,true)
	_trestle(s,_at(1.143,0,0),2.737,1.29)
	_dough(s,_at(1.034,.81,.076,-.048))
	_bowl(s,_at(2.055,.81,-.176),.318,"446562","ab774c")
	_greens(s,_at(2.044,.82,.343),Vector2(.38,.18),6)
	_towel(s,_at(.413,.81,.645),.805,INDIGO)
	_lid(h,_at(.016,1.159,-.167,-.094).rotated_local(Vector3.BACK,.936),.415)
	_pail(s,_at(1.522,0,.305,-.32),.208)


func _rack_post(s: Shape,x: float,z: float,height: float) -> void:
	var socket := _at(x,.806,z)
	s.dressed(socket,Vector3(.256,.103,.264),.035,BEAM)
	s.block(socket*_at(0,.081,0),Vector3(.141,height-.887,.135),.018,WORN)
	s.block(_at(x,height-.082,z),Vector3(.171,.101,.166),.023,BEAM)
	for i in 3:
		s.tube(socket*_at(0,.114+.031*i,0),.109,.109,.028,TWINE,10)


func _noodles(s: Shape,h: Shape) -> void:
	_trestle(s,Transform3D.IDENTITY,4.52,1.264,true)
	for i in 3:
		var sieve := _at(-1.29+.026*i,.274+.081*i,.012,.29*i)
		s.lathe(sieve,PackedVector2Array([Vector2(.321,0),Vector2(.373,.131),Vector2(.381,.15),
			Vector2(.35,.151),Vector2(.312,.033),Vector2(0,.033)]),BAMBOO,22)
		s.lathe(sieve,PackedVector2Array([Vector2(.369,.102),Vector2(.386,.133)]),BEAM,22)
	for j in 4:
		_bowl(s,_at(.947,.274+.064*j,.121),.227,"6a8c86")
	for x: float in [-1.95,.61]:
		_rack_post(h,x,-.385,2.167)
		h.block(_at(x,.813,-.154),Vector3(.124,.074,.676),.014,BEAM)
		h.block(_at(x,.858,.117).rotated_local(Vector3.RIGHT,-.84),Vector3(.097,.672,.089),.013,WORN)
		for i in 4:
			h.tube(_at(x,1.946+i*.035,-.366),.122,.122,.03,TWINE,10)
	h.stick(Vector3(-2.151,2.046,-.291),Vector3(.839,2.046,-.291),.047,BAMBOO,10)
	# Each sheaf is folded over the rail. Gaps show where a portion was just taken.
	for k in 9:
		if k in [2,6]:
			continue
		for j in 8:
			var x := -1.78+k*.264+j*.024
			var top := Vector3(x,2.103,-.291)
			for side: float in [-1,1]:
				var a := top+Vector3(0,-.063,side*.063)
				var b := a+Vector3(.029*sin(k),-.583-.097*cos(k*2.8+j*.14)-.053*sin(3*j+side),.014*sin(j))
				var dough := FLOUR if j%3 else TWINE
				h.stick(top,a,.013,dough,5)
				var mid := a.lerp(b,.43)+Vector3((3.5-j)*.006,.0,-side*.026)
				h.stick(a,mid,.012,dough,5)
				h.stick(mid,b,.012,dough,5)
	_basket(s,_at(-1.524,.812,.099),.405,.202,"ccb272",0)
	_greens(s,_at(-1.543,.975,.128),Vector2(.39,.25),10)
	_dough(s,_at(-.161,.81,.121,.056))
	for k in 3:
		_bowl(s,_at(.91,.81+.076*k,.24),.218,"738f88")
	_stack(s,_at(1.688,.81,-.032),.393,1,true)
	_towel(s,_at(1.269,.81,.632),.575,LINEN)


func _grind(s: Shape,h: Shape,seed_value: int) -> void:
	s.dressed(_at(-1.673,0,0),Vector3(2.984,.18,1.467),.098,ROCK)
	s.dressed(_at(-1.673,.18,0),Vector3(2.798,.433,1.317),.08,CLAY)
	s.dressed(_at(-1.673,.612,0),Vector3(2.973,.095,1.422),.062,ROCK)
	var pivot := _at(-1.546,.707,0)
	s.lathe(pivot,PackedVector2Array([Vector2(.556,0),Vector2(.689,.172),Vector2(.679,.243),
		Vector2(.606,.236),Vector2(.562,.156),Vector2(0,.156)]),ROCK,40)
	s.tube(pivot*_at(0,.159,0),.579,.567,.275,ROCK.darkened(.22),36)
	h.tube(pivot*_at(0,.448,0),.571,.563,.23,ROCK,36)
	h.tube(pivot*_at(0,.675,0),.562,.51,.06,ROCK.lightened(.1),36)
	for i in 28:
		var tooth := pivot*_at(0,0,0,TAU*i/28)*_at(0,.482,.565)
		h.box(tooth,Vector3(.02,.135,.011),ROCK.darkened(.32))
	h.lathe(pivot,PackedVector2Array([Vector2(.116,.727),Vector2(.271,1.053),Vector2(.24,1.064),
		Vector2(.093,.806),Vector2(0,.771)]),BAMBOO,12)
	for k in 18:
		var r := sqrt(k/18.0)*.146
		h.ball(pivot*Vector3(r*cos(k*2.4),.999-r*.24,r*sin(k*2.4)),.037,TWINE,7,4)
	h.stick(pivot*Vector3(.258,.792,.261),pivot*Vector3(1.238,.792,.339),.048,BEAM,12)
	h.stick(pivot*Vector3(.258,.697,.261),pivot*Vector3(.258,.874,.261),.071,WORN,10)
	h.stick(pivot*Vector3(1.221,.792,.339),pivot*Vector3(1.221,1.122,.339),.057,BOARD,10)
	_basket(s,_at(-2.677,.713,.029),.371,.244,"dbb97b",16)
	_trestle(s,_at(1.47,0,0),3.36,1.433)
	_pail(s,_at(.435,.81,-.167),.318)
	_stack(s,_at(1.312,.81,.075),.397,2,seed_value%2==0)
	for k in 5:
		var bowl := _at(1.989+.402*(k%3),.81,-.252+.448*(k/3))
		_bowl(s,bowl,.186,"456669","f0dfb2")
	_towel(s,_at(2.651,.81,.716),.625,INDIGO)


func _press(s: Shape,h: Shape) -> void:
	_trestle(s,Transform3D.IDENTITY,4.403,1.441)
	for x: float in [-1.871,.475]:
		_rack_post(h,x,-.353,2.338)
		h.block(_at(x,1.681,-.366).rotated_local(Vector3.RIGHT,.764),Vector3(.104,.65,.11),.017,BEAM)
		h.block(_at(x,2.084,-.102),Vector3(.154,.113,.843),.02,WORN)
		for i in 3:
			h.tube(_at(x,2.18+i*.039,.105),.104,.104,.037,TWINE,10)
	h.stick(Vector3(-2.064,2.228,.105),Vector3(.649,2.228,.105),.058,WORN,10)
	for i in 2:
		var at := _at(-1.274+1.143*i,.81,.105)
		_pail(s,at,.304)
		h.sheet(func(u: float,v: float) -> Vector3:
			var a := TAU*u
			var r := (.019+.273*pow(sin(PI*v),.72))*(1+.064*sin(8*a+v))
			return at*Vector3(cos(a)*r,.687+.616*v,sin(a)*r),
			func(_u: float,v: float) -> Color: return LINEN if v>.213 else TWINE,24,10)
		h.stick(at*Vector3(0,1.272,0),at*Vector3(0,1.479,0),.024,BAMBOO)
		for n in 3:
			h.tube(at*_at(0,1.245+.021*n,0),.148-.022*n,.132-.022*n,.025,BAMBOO,14)
	_basket(s,_at(1.342,.815,0),.49,.265,"e5c482",21)
	_towel(s,_at(.873,.81,.721),.57,LINEN)


func _cart(s: Shape,seed_value: int) -> void:
	for side: float in [-1,1]:
		var wheel := _at(-.43,.416,side*.582).rotated_local(Vector3.RIGHT,PI*.5)
		s.lathe(wheel,PackedVector2Array([Vector2(.362,-.05),Vector2(.411,-.05),Vector2(.411,.05),
			Vector2(.362,.05),Vector2(.362,-.05)]),BEAM,24)
		for k in 10:
			s.stick(wheel.origin,wheel*Vector3(.373*cos(k*TAU/10),0,.373*sin(k*TAU/10)),.024,WORN)
		s.stick(Vector3(-.43,.416,0),Vector3(-.43,.416,.655*side),.076,BEAM,10)
		s.stick(Vector3(-1.29,.48,.398*side),Vector3(1.404,.643,.398*side),.057,WORN)
		s.stick(Vector3(.457,0,.407*side),Vector3(.397,.631,.407*side),.048,BEAM)
	s.block(_at(-.31,.583,0),Vector3(2.048,.092,1.033),.019,BOARD)
	_basket(s,_at(-.819,.675,.026),.399,.344,"d59b45",13+seed_value)
	_basket(s,_at(.051,.675,-.042),.402,.302,"bca36e",0)
	_greens(s,_at(.06,.896,-.035),Vector2(.472,.3),11)


func _oil(s: Shape,h: Shape) -> void:
	_hearth(s,_at(.325,0,0),1.689)
	_wok(s,_at(.332,.835,0).scaled_local(Vector3.ONE*1.31))
	_trestle(s,_at(-1.84,0,0),2.56,1.27)
	_rack(s,_at(-1.441,.819,.052,.05).scaled_local(Vector3.ONE*1.34))
	_towel(s,_at(-2.553,.81,.635),.675,LINEN)
	for i in 3:
		_bowl(s,_at(-2.662,.811+.073*i,-.211),.246,"506f71")
	_trestle(s,_at(2.148,0,0),1.863,1.27)
	_stack(h,_at(1.734,.81,-.038),.381,4,false)
	_stack(h,_at(2.576,.81,.125),.369,2,true)


func _wrap(s: Shape,h: Shape,seed_value: int) -> void:
	_trestle(s,Transform3D.IDENTITY,5.569,1.265)
	_basket(s,_at(1.974,.81,.003),.434,.28,"add179",0)
	for k in 8:
		var root := _at(1.977+.252*cos(2.4*k),1.034,.236*sin(2.4*k),2.4*k)
		h.sheet(func(u: float,v: float) -> Vector3:
			return root*Vector3((u-.5)*.184*sin(v*PI),v*.628-v*v*.321,v*v*.268),
			func(u: float,v: float) -> Color: return LEAF.lerp(TIP,.22*v+.31*u),4,6)
	var tray := _at(-.98,.81,.018,.039)
	s.dressed(tray,Vector3(2.614,.077,.996),.068,BOARD)
	for p: Vector3 in [Vector3(-1.03,.12,.69),Vector3(-.68,-.199,.141),Vector3(-.473,.182,2.06),
		Vector3(.089,.128,-.42),Vector3(.366,-.202,1.057),Vector3(.64,.182,-1.171),Vector3(1.015,-.146,.27)]:
		_parcel(s,tray*_at(p.x,.077,p.y,p.z),p.z+seed_value)
	_parcel(s,tray*_at(.489,.282,-.02,-.54).rotated_local(Vector3.BACK,.127),1.45)
	s.stick(tray*Vector3(-1.21,.104,-.298),tray*Vector3(-.856,.104,-.227),.026,TWINE)
	s.stick(tray*Vector3(-1.163,.105,-.367),tray*Vector3(-.83,.105,-.295),.019,TWINE)
	_bowl(s,_at(.993,.814,-.081),.356,"709088","f6e6c1")
	_towel(s,_at(.817,.81,.631),.896,INDIGO)


func _parcel(s: Shape,at: Transform3D,tone: float) -> void:
	var leaf := LEAF.lerp(TIP,.21+.19*sin(tone))
	var fold := func(u: float,v: float) -> Vector3:
		var a := u*TAU
		var r := .181*(.88+.12*sin(3*a+v))*(1.0-.55*v*v)*sin(.724+2.409*v)
		return at*Vector3(cos(a)*r*1.336+.096*v*v,v*.292,sin(a)*r)
	s.sheet(fold,func(u: float,v: float) -> Color:
		return leaf.lightened(.186 if u+.36*v>.813 else .022*(int(u*16)%3)),18,8)
	for j in 2:
		var last := Vector3.ZERO
		for k in 21:
			var u := k/20.0
			var here: Vector3 = fold.call(u,.286+j*.147+.068*sin(TAU*u))
			if k:
				s.stick(last,here,.009,TWINE,5)
			last = here
	var knot: Vector3 = fold.call(.128,.49)
	s.stick(knot,knot+Vector3(.041,.092,-.006),.01,TWINE)
	s.stick(knot,knot+Vector3(.081,.023,.006),.008,TWINE)


func _well(s: Shape,h: Shape) -> void:
	var base := _at(-.18,0,0)
	s.dressed(base,Vector3(2.247,.193,2.19),.332,ROCK)
	s.tube(base*_at(0,.193,0),.851,.851,.392,INK,32)
	s.tube(base*_at(0,.584,0),.722,.726,.019,CELADON,32)
	for j in 3:
		for k in 12:
			var stone := base*_at(0,.192+j*.241,0,(k+.5*(j%2))*TAU/12)*_at(0,0,.833)
			s.block(stone,Vector3(.449,.239,.309),.024,ROCK.lightened(.091*((j+k)%3)))
	s.lathe(base*_at(0,.906,0),PackedVector2Array([Vector2(.992,0),Vector2(.992,.068),
		Vector2(.956,.092),Vector2(.696,.092),Vector2(.664,.056),Vector2(.664,0)]),ROCK.lightened(.206),36)
	for side: float in [-1,1]:
		var post := base*_at(side*1.046,.163,0)
		h.block(post,Vector3(.176,1.984,.186),.034,BEAM)
		h.stick(post*Vector3(0,.12,-.459),post*Vector3(0,1.138,0),.053,WORN,8)
		for j in 3:
			h.tube(post*_at(0,1.707+j*.042,0),.128,.127,.041,BAMBOO,8)
		h.stick(post*Vector3(.16,1.947,0),post*Vector3(-.16,1.947,0),.114,BEAM)
	h.stick(Vector3(-1.334,2.079,0),Vector3(1.14,2.079,0),.082,BEAM,10)
	h.stick(Vector3(1.129,2.079,0),Vector3(1.129,1.816,.203),.046,BEAM)
	h.stick(Vector3(1.129,1.816,.203),Vector3(1.341,1.816,.203),.042,WORN)
	for k in 14:
		var roll := _at(-.615+.049*k,2.079,0).rotated_local(Vector3.BACK,-PI*.5)
		h.tube(roll,.136,.132,.044,TWINE if k%3 else BAMBOO,14)
	h.stick(Vector3(-.135,.608,.115),Vector3(-.135,2.124,.115),.018,BAMBOO)
	_pail(h,_at(.604,.998,.294,-.295),.228)
	_greens(s,_at(-.925,.192,.821),Vector2(.425,.217),5)


func _trays(s: Shape,h: Shape,seed_value: int) -> void:
	_trestle(s,Transform3D.IDENTITY,4.315,1.197)
	for k in 3:
		var tray := _at(1.346*(k-1),.813,.057*sin(k)).rotated_local(Vector3.RIGHT,.145)
		s.block(_at(1.346*(k-1),.812,-.415),Vector3(.577,.138,.119),.019,WORN)
		tray.origin.y += .095
		s.lathe(tray,PackedVector2Array([Vector2(.005,0),Vector2(.6,0),Vector2(.646,.114),
			Vector2(.62,.127),Vector2(.571,.037),Vector2(0,.037)]),BAMBOO,28)
		for i in 16:
			var x := (i-7.5)*.069
			s.box(tray*_at(x,.038,0),Vector3(.061,.008,2*sqrt(.328-x*x)),TWINE)
		for i in 19+seed_value:
			var r := sqrt(i/25.0)*.482
			var slice := tray*_at(r*sin(i*2.4),.047,r*cos(i*2.4),i*1.412)
			if k==1:
				h.block(slice,Vector3(.149,.053,.089),.018,_c("c8783a",C))
			else:
				h.tube(slice,.076,.068,.036,LEAF if k else FLOUR,9)


func empty_tiers(s: Shape,part: int,cuts: Array) -> void:
	for k in 3+part:
		var tier := _at(.015*sin(k),k*.188,.01*cos(k),.231*k)
		s.lathe(tier,PackedVector2Array([Vector2(.387,0),Vector2(.39,.158),Vector2(.401,.166),
			Vector2(.4,.188),Vector2(.36,.188),Vector2(.358,.039),Vector2(0,.039)]),BAMBOO,24)
		for i in 7:
			var x := (i-3)*.097
			s.box(tier*_at(x,.039,0),Vector3(.085,.019,sqrt(.126-x*x)*2),TWINE)
		s.lathe(tier,PackedVector2Array([Vector2(.393,.029),Vector2(.393,.053)]),WORN,24)
		if part==0 or k<3:
			cuts.append(s._points.size()/3)
	if part==0:
		_lid(s,_at(-.012,.564,0,.31),.398)
