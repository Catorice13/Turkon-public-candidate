extends "terrace_view.gd"
## Low riverside workshops outside the existing rail, under the same morning light.
const Village = preload("village.gd")
const Pantry = preload("street_goods.gd")
const WASH = preload("stall_wash.gdshader")
const FLOW = preload("mill_water.gdshader")
const MillSound = preload("mill_sound.gd")
const SCOOPS := 24
const SPEED := .228
const PLASTER := Color("d2c6aa",Shape.STONE)
const TILE := Color("48595b",Shape.STONE)
const MOSS := Color("799067",Shape.CLOTH)
const WILLOW := Color("596d49",Shape.CLOTH)
const BARK := Color("584938",Shape.WOOD)
var _pantry := Pantry.new()
var _wheel: MeshInstance3D
var _current: ShaderMaterial
var _brook: MillSound
var _axle: Transform3D
var _reserved: Array[Rect2] = []
var _wash: ShaderMaterial


func jobs(from: World) -> Array[Array]:
	for fit in from.sheet.fittings:
		if fit is Village:
			_reserved.append(fit.berth)
	return super.jobs(from)


func _afloat(at: Vector2,along: Vector2,size: Vector2) -> bool:
	var half := (along.abs()*size.x+along.orthogonal().abs()*size.y)*.5
	var hull := Rect2(at-half,half*2)
	return not _reserved.any(func(r): return r.intersects(hull)) and super._afloat(at,along,size)


func present(session: Session,delta: float) -> void:
	super.present(session,delta)
	if is_instance_valid(_wheel):
		var angle := fmod(_age*SPEED,TAU)
		_wheel.transform = _axle.rotated_local(Vector3.BACK,-angle)
		_current.set_shader_parameter("turn",angle)
		_current.set_shader_parameter("age",_age)
		if _brook!=null:
			_brook.follow(_breaks._foley,delta,angle*SCOOPS)


func _prop(root: Node3D,prop: Blueprint.Prop) -> void:
	var key := prop.def.look
	var at := pos(prop.at.x,0,prop.at.y,prop.turn)
	if key==&"baskets":
		for part: int in prop.count:
			var baskets := Shape.new()
			var cuts := []
			_pantry.empty_tiers(baskets,part,cuts)
			var pitch: float = prop.def.size.x / prop.count
			var scale_xz := pitch / .97
			if not is_equal_approx(scale_xz, 1.0):
				# Bake before fracture so rigid shards use the same unscaled basis.
				var stretch := Vector3(scale_xz, 1, scale_xz)
				for i in baskets._points.size():
					baskets._points[i] *= stretch
					baskets._normals[i] = (baskets._normals[i] / stretch).normalized()
			var node := _put(root,baskets,_solid,true,false)
			node.transform = at * pos((part-(prop.count-1)*.5)*pitch,0,0)
			_breaks.attach(node,world.parts[prop][part],Mirror.REAL,"wood",cuts)
		return
	if key not in [&"steam_row",&"noodles",&"soy_mill",&"strainer",&"handcart",&"fritter",&"rice_wrap",&"draw_well",&"winnow"]:
		super._prop(root,prop)
		return
	var fit: Village = world.sheet.fittings[world.plan.room_at(prop.at)]
	var low := Shape.new()
	var high := Shape.new()
	_pantry.station(low,high,key,fit.harvest)
	var table := _put(root,low,_solid,true,false)
	table.name = "Street_"+String(key)
	table.transform = at
	if key!=&"handcart":
		_footing(table,prop.def.size,key in [&"noodles",&"steam_row",&"fritter"])
	if not high.empty():
		_prepare_shade()
		var rack := _put(root,high,_shade,true,false)
		rack.name = table.name+"_top"
		rack.transform = at
	match key:
		&"steam_row":
			_puff(table,Vector3(-1.927,1.96+.165*(fit.harvest%2),0),1.36)
			_puff(table,Vector3(-.881,1.414,.05),.89)
			_glow(table,Vector3(-1.41,.37,.78),.51)
		&"soy_mill": _puff(table,Vector3(2.12,.94,-.18),.63)
		&"fritter":
			_puff(table,Vector3(.33,1.1,0),.72)
			_puff(table,Vector3(1.74,1.58,0),1.16)
			_glow(table,Vector3(.32,.41,.764),.46)


func _footing(table: Node3D,size: Vector3,steaming: bool) -> void:
	if _wash==null:
		_wash = ShaderMaterial.new()
		_wash.shader = WASH
		_wash.set_shader_parameter("cloud",Weather.cloud())
		_wash.render_priority = 1
	var s := Shape.new()
	var x := size.x*.5+.4
	var z := size.z*.5+.4
	s.quad(Vector3(-x,.006,-z),Vector3(x,.006,-z),Vector3(x,.006,z),Vector3(-x,.006,z),
		Color(0,(x-.454)*.25,minf(1,z-.46)))
	if steaming:
		for side: float in [-1,1]:
			var edge := (z-.39)*side
			s.quad(Vector3(-x,0,edge),Vector3(x,0,edge),Vector3(x,.48,edge+.112*side),
				Vector3(-x,.48,edge+.112*side),Color(1,x*.25,0))
	_put(table,s,_wash,false,true).name = "DampStone"


func _moor(root: Node3D,i: int) -> void:
	var fit := world.sheet.fittings[i]
	if not fit is Village:
		super._moor(root,i)
		return
	var frame := pos(fit.front.x,0,fit.front.y,fit.axis)
	var s := Shape.new()
	root.name = "Village_"+"ABC"[fit.variant-Village.ALLEY]
	match fit.variant:
		Village.ALLEY:
			_skiff(root,frame*pos(-4.89,-Weather.DROP,-1.71,-.093),0,fit.harvest)
			_skiff(root,frame*pos(-.11,-Weather.DROP,-1.64,.025),1,fit.harvest)
			_skiff(root,frame*pos(4.78,-Weather.DROP,-1.92,.117),2,fit.harvest)
			for x: float in [-6.43,-2.65,2.54,6.23]:
				_bollard(s,pos(x,-.436,-.457))
				_rope(s,Vector3(x,.249,-.455),Vector3(x+.39,.026,-1.166),.094)
			_reeds(s,pos(2.52,-.56,-1.731),15)
			_reeds(s,pos(-6.81,-.56,-.986),8)
			_screen(s,pos(1.84,-.136,-3.87),fit.harvest)
		Village.MILL:
			_watermill(root,s,frame)
			_skiff(root,frame*pos(4.26,-Weather.DROP,-2.961,1.451),0,fit.harvest)
			_bollard(s,pos(4.62,-.442,-.467))
			_rope(s,Vector3(4.62,.25,-.467),Vector3(4.07,.1,-1.06),.095)
			_reeds(s,pos(-4.87,-.55,-1.31),18)
		Village.FERRY:
			_skiff(root,frame*pos(-3.86,-Weather.DROP,-1.97,-.174),2,fit.harvest)
			_skiff(root,frame*pos(3.88,-Weather.DROP,-2.141,.129),3,fit.harvest)
			_landing(s)
			_willow(s,pos(-1.154,.014,-.903),fit.harvest)
			_reeds(s,pos(-1.271,-.55,-3.42),19)
			_reeds(s,pos(1.477,-.55,-1.089),9)
			_leaves(s,pos(.834,-.002,-.183),-1,-1)
	var shore := _put(root,s,_solid,true,false)
	shore.name = "Riverside"
	shore.transform = frame


func _skiff(root: Node3D,anchor: Transform3D,kind: int,harvest: int) -> void:
	var boat := Shape.new()
	_cargo._hull(boat,"57453a" if kind!=2 else "4b5046")
	boat.stick(Vector3(-1.858,.551,-.342),Vector3(1.77,.426,-.534),.033,PINE,9)
	boat.block(pos(-1.652,.531,-.364,.052),Vector3(.64,.041,.136),.016,RAIL)
	match kind:
		0:
			_cargo._basket(boat,pos(-1.017,.154,.072),.413,.389,"d69541",11+harvest)
			_cargo._basket(boat,pos(-.112,.154,-.027),.379,.347,"a9ae6a",7+harvest)
			_cargo._pail(boat,pos(1.092,.154,.207),.292)
			_cargo._greens(boat,pos(.593,.171,-.047),Vector2(.349,.717),14)
			_hat(boat,pos(-.792,.778,.046,.319).rotated_local(Vector3.RIGHT,.237),.434)
		1:
			boat.dressed(pos(-.094,.157,0),Vector3(3.036,.533,.983),.043,RAIL)
			boat.dressed(pos(-.094,.688,0),Vector3(3.146,.073,1.144),.044,PINE)
			_pantry._stack(boat,pos(-1.089,.762,0),.414,6,true)
			_pantry._stack(boat,pos(-.199,.762,.083),.371,4,false)
			_cargo._dough(boat,pos(.857,.762,.026).scaled_local(Vector3(.764,1,1)))
			_cloth(boat)
		2:
			_reed_cover(boat)
			_cargo._basket(boat,pos(1.102,.155,.029),.343,.384,"dbbc6b",13)
			_cargo._pail(boat,pos(.487,.155,.196),.219)
			_cargo._greens(boat,pos(1.15,.521,-.147),Vector2(.296,.252),5)
		3:
			_porridge(boat)
	var ferry := _put(root,boat,_solid,true,false)
	ferry.name = "Skiff"+str(kind)
	ferry.transform = anchor
	if kind==1:
		_puff(ferry,Vector3(-1.102,1.878,0),1.71)
		_puff(ferry,Vector3(-.196,1.534,.105),1.04)
		_glow(ferry,Vector3(1.347,1.825,.997),.766)
	elif kind==3:
		_puff(ferry,Vector3(-.788,1.19,.005),1.25)
		_glow(ferry,Vector3(1.319,1.473,.786),.58)
	_boats.append([ferry,anchor,kind*2.36+harvest*.29])


func _porridge(s: Shape) -> void:
	s.dressed(pos(0,.15,0),Vector3(3.1,.564,1.079),.062,RAIL)
	s.dressed(pos(0,.708,0),Vector3(3.18,.067,1.147),.054,PINE)
	var pot := pos(-.788,.775,.005)
	s.lathe(pot,PackedVector2Array([Vector2(.288,0),Vector2(.446,.096),Vector2(.482,.274),
		Vector2(.428,.419),Vector2(.389,.429),Vector2(.363,.327),Vector2(0,.315)]),IRON,28,true)
	s.tube(pot*pos(0,.361,0),.397,.389,.023,Breakfast.FLOUR,24)
	s.stick(pot*Vector3(.041,.374,-.049),pot*Vector3(.354,.781,-.22),.024,HEMP)
	for k in 3:
		_cargo._bowl(s,pos(.085,.775+k*.064,.19),.172,"567979")
	_pantry._stack(s,pos(.84,.775,-.061),.347,2,true)
	for side: float in [-1,1]:
		var x := .427+side*1.062
		s.stick(Vector3(x,.379,-.607),Vector3(x,2.364,-.607),.044,RAIL)
		s.stick(Vector3(x,2.329,-.607),Vector3(x,1.893,.799),.039,PINE)
		s.stick(Vector3(x,1.61,-.607),Vector3(x,2.09,.126),.04,PINE)
	var fly := func(u: float,v: float) -> Vector3:
		return Vector3(.427+(u-.5)*2.533,2.386-.465*v-.102*sin(PI*u)+.017*sin(25*u+v),1.435*v-.625)
	s.sheet(fly,func(u: float,v: float) -> Color:
		return Pantry.INDIGO if int(u*34) in [2,4,30] or v>.937 else Pantry.LINEN,34,16)
	s.stick(Vector3(1.46,1.912,.759),Vector3(1.46,1.664,.759),.016,RAIL)
	Goods._lantern(s,pos(1.46,1.389,.759),.207,"ffbf6b")
	for u: float in [.34,.828]:
		_cargo._dew(s,fly.call(u,1),.014)


func _cloth(s: Shape) -> void:
	var roof := func(u: float,v: float) -> Vector3:
		var fall := maxf(0,v-.8)*5
		var x := (u-.5)*3.693
		var y := 2.841-.392*v-.191*sin(u*PI)+.05*sin(u*5)-fall*(.172+.038*sin(u*11))
		return Vector3(x,y+.021*sin(29*u+v)*sin(PI*v),-1.01+minf(v,.8)*2.296+fall*.034*sin(31*u))
	for u: float in [.054,.946]:
		for v: float in [.091,.766]:
			var a: Vector3 = roof.call(u,v)
			s.stick(Vector3(a.x,.347,a.z),a,.043,RAIL,10)
			s.stick(a-Vector3.UP*.386,roof.call(lerpf(u,.5,.216),v),.029,PINE)
		s.stick(roof.call(u,0),roof.call(u,.8),.041,RAIL)
	for i in 12:
		s.stick(roof.call(i/12.0,.766),roof.call((i+1)/12.0,.766),.036,PINE)
	s.sheet(roof,func(u: float,v: float) -> Color:
		if v>.942 or u<.049 or u>.956:
			return Pantry.LINEN
		if u>.689 and u<.832 and v>.51 and v<.73:
			return Shape.of("75827b",Shape.CANVAS)
		return Pantry.INDIGO if u<.36 else Shape.of("507571",Shape.CANVAS),42,20)
	for u: float in [.182,.636,.653]:
		_cargo._dew(s,roof.call(u,1),.016)
	var cord: Vector3 = roof.call(.879,.784)
	s.stick(cord,cord-Vector3.UP*.433,.012,HEMP)
	Goods._lantern(s,pos(cord.x,cord.y-.702,cord.z),.211,"ffc47e")


func _reed_cover(s: Shape) -> void:
	var arc := func(u: float,v: float) -> Vector3:
		return Vector3(-1.612+1.831*u,.359+1.201*sin(PI*v)-.071*sin(u*PI),.717*cos(PI*v))
	s.sheet(arc,func(u: float,v: float) -> Color:
		return Pantry.BAMBOO.darkened(.062*(int(v*43)%3)+.035*sin(u*18)),12,43)
	for u: float in [0,.139,.604,.957,1]:
		for k in 16:
			s.stick(arc.call(u,k/16.0),arc.call(u,(k+1)/16.0),.027,RAIL)


func _hat(s: Shape,at: Transform3D,r: float) -> void:
	s.lathe(at,PackedVector2Array([Vector2(r,0),Vector2(r,.027),Vector2(r*.19,r*.518),Vector2(0,r*.554)]),HEMP,28)
	s.lathe(at,PackedVector2Array([Vector2(r+.004,0),Vector2(r+.004,.032)]),RAIL,28)
	for k in 14:
		var rib := at*pos(0,0,0,k*TAU/14)
		s.stick(rib*Vector3(0,.026,r),rib*Vector3(0,r*.523,r*.198),.008,Pantry.BAMBOO)


func _reeds(s: Shape,at: Transform3D,count: int) -> void:
	for k in count:
		var stem := at*pos(.214*sin(k*1.45),-.112,.344*cos(k*1.87),k*2.4)
		var h := .508+.379*absf(sin(3.78*k))
		for j in 3:
			var leaf := stem*pos(0,0,0,j*1.973)
			s.sheet(func(u: float,v: float) -> Vector3:
				return leaf*Vector3((u-.5)*.063*(1-v*v),h*v*(1.15-.31*v),v*v*(.189+.114*j)),
				func(_u: float,v: float) -> Color: return WILLOW.lerp(Pantry.TIP,v*.83),1,5)
		if k%5==0:
			s.stick(stem.origin,stem*Vector3(0,h+.14,.053),.012,WILLOW)
			s.stick(stem*Vector3(0,h,.046),stem*Vector3(0,h+.16,.053),.028,RAIL)


func _screen(s: Shape,at: Transform3D,harvest: int) -> void:
	for i in 3:
		var pole := at*pos(-1.968+1.968*i,-.78,0)
		s.tube(pole,.061,.043,2.842,RAIL,9)
		for k in 3:
			s.tube(pole*pos(0,2.555+.042*k,0),.071,.07,.039,HEMP,9)
	for k in 2:
		s.stick(at*Vector3(-2.094,.762+k*1.097,0),at*Vector3(2.094,.762+k*1.097,0),.044,PINE,9)
	for i in 26:
		var x := -1.83+.145*i
		s.stick(at*Vector3(x,.542,-.051),at*Vector3(x+.018,1.781+.048*sin(i),-.051),.042,Pantry.BAMBOO)
	_hat(s,at*pos(-1.144,1.397,.132,.031).rotated_local(Vector3.RIGHT,1.357),.491)
	for i in 5:
		var x := .368+i*.271
		var h := 1.263+.118*cos(i+harvest)
		s.stick(at*Vector3(x,h,.118),at*Vector3(x,1.872,0),.016,HEMP)
		s.lathe(at*pos(x,h-.236,.129),PackedVector2Array([Vector2(.03,0),Vector2(.096,.102),
			Vector2(.093,.332),Vector2(.036,.456),Vector2(0,.472)]),Shape.of("daac58",Shape.CLOTH),10,true)
		for side: float in [-1,1]:
			s.stick(at*Vector3(x,h+.14,.123),at*Vector3(x+side*.114,h+.311,.091),.034,MOSS)


func _watermill(root: Node3D,s: Shape,frame: Transform3D) -> void:
	var base := pos(.811,0,-3.15)
	s.dressed(base*pos(0,-1.066,0),Vector3(4.494,1.331,3.767),.107,GRANITE)
	for i in 15:
		s.block(base*pos((i-7)*.304,.255,0),Vector3(.297,.112,3.874),.012,PINE if i%3 else TABLE)
	for j in 2:
		for k in 6:
			s.dressed(base*pos((k-2.5)*.746,-.31+j*.275,1.819),Vector3(.738,.27,.298),.034,
				GRANITE.lightened(.05*((j+2*k)%3)))
	s.block(base*pos(0,.209,1.916),Vector3(4.513,.145,.132),.018,RAIL)
	s.block(base*pos(0,2.195,1.695),Vector3(4.417,.184,.179),.018,RAIL)
	s.block(base*pos(0,2.178,1.689),Vector3(4.511,.047,.207),.01,PINE)
	# A single plaster bay. The opening is recessed; the bench is at the window, not on the facade.
	s.dressed(base*pos(0,.366,-1.448),Vector3(4.126,2.115,.198),.034,PLASTER)
	for side: float in [-1,1]:
		s.dressed(base*pos(1.996*side,.365,-.301),Vector3(.151,2.075,2.276),.03,PLASTER)
		var gable := base*pos(2.004*side,2.422,0)
		for j in 15:
			var z := -.319+(j-7)*.161
			var f := absf(z)/2.166
			s.block(gable*pos(0,0,z),Vector3(.138,.813-1.218*f+.316*f*f,.163),.012,PLASTER)
		for sign_z: float in [-1,1]:
			for j in 6:
				var u := j/6.0
				var v := (j+1)/6.0
				s.stick(gable*Vector3(0,.833-1.218*u+.316*u*u,sign_z*2.166*u),
					gable*Vector3(0,.833-1.218*v+.316*v*v,sign_z*2.166*v),.084,RAIL,9)
		s.block(gable*pos(0,-.072,-.31),Vector3(.211,.125,2.558),.014,RAIL)
		var lattice := base*pos(2.076*side,1.156,-.433,side*PI*.5)
		s.block(lattice,Vector3(1.266,.914,.083),.028,RAIL)
		s.box(lattice*pos(0,.068,.041),Vector3(1.112,.769,.014),Pantry.CHAR)
		for j in 8:
			s.box(lattice*pos((j-3.5)*.14,.069,.057),Vector3(.036,.776,.037),PINE)
		for j in 2:
			s.box(lattice*pos(0,.235+j*.41,.073),Vector3(1.169,.033,.042),RAIL)
		s.block(lattice*pos(0,-.035,.071),Vector3(1.433,.08,.261),.014,PINE)
		for z: float in [-1.441,.831,1.692]:
			var pier := base*pos(side*2.011,.368,z)
			s.dressed(pier,Vector3(.332,.116,.333),.033,GRANITE)
			s.dressed(pier*pos(0,.108,0),Vector3(.263,.191,.26),.029,SLATE)
			s.block(pier*pos(0,.277,0),Vector3(.194,1.828,.191),.017,RAIL)
			s.block(pier*pos(0,.293,0),Vector3(.214,.077,.219),.01,PINE)
			s.block(pier*pos(0,1.72,0),Vector3(.282,.117,.273),.022,PINE)
		var bracket := base*pos(side*2.011,1.691,1.692)
		s.block(bracket.rotated_local(Vector3.BACK,side*.88),Vector3(.123,.793,.128),.015,RAIL)
		s.block(bracket*pos(-side*.297,.394,0),Vector3(.781,.114,.159),.018,Pantry.WORN)
		s.block(bracket*pos(0,.625,-.512),Vector3(.261,.155,1.661),.018,RAIL)
		s.block(bracket*pos(0,.493,-.203),Vector3(.315,.144,.794),.02,PINE)
		s.ball(bracket*Vector3(0,.37,.108),.034,BRASS)
		for i in 4:
			s.block(base*pos(side*1.536,.392+.127*i,.918),Vector3(.963,.12,.099),.012,
				RAIL.lightened(.026*(i%3)))
		s.block(base*pos(0,.369,side*1.016-.207),Vector3(4.06,.597,.177),.02,Pantry.BEAM)
		s.block(base*pos(side*1.486,.958,.819),Vector3(1.006,1.373,.121),.015,PLASTER)
		s.block(base*pos(side*1.518,1.275,.904),Vector3(.757,.826,.118),.029,RAIL)
		for k in 5:
			var shutter := base*pos(side*1.515+(k-2)*.131,1.339,.969)
			s.box(shutter,Vector3(.097,.683,.018),Pantry.WORN if k%2 else PINE)
	for i in 12:
		s.block(base*pos((i-5.5)*.16,.38,.902),Vector3(.152,.549,.094),.01,RAIL.lightened(.035*(i%3)))
	s.block(base*pos(0,.826,.998),Vector3(4.116,.127,.235),.021,RAIL)
	s.block(base*pos(0,.954,.963),Vector3(4.267,.101,.727),.031,PINE)
	s.block(base*pos(0,2.241,.857),Vector3(4.201,.16,.197),.024,RAIL)
	for i in 9:
		s.stick(base*Vector3(-.965,2.23-.042*i,1.018),base*Vector3(.962,2.238-.042*i,1.018),.022,Pantry.BAMBOO)
	s.stick(base*Vector3(-.974,1.876,1.023),base*Vector3(.984,1.889,1.023),.079,HEMP,12)
	# Short split curtains hang clear of the serving opening.
	for j in 4:
		var flag := base*pos((j-1.5)*.481,2.213,1.842)
		s.sheet(func(u: float,v: float) -> Vector3:
			return flag*Vector3((u-.5)*.459+.021*v*v,
				-(.453+.039*sin(2*j)+.024*sin(4*u+j))*v,.044*sin(7*u+j)+.069*v*v),
			func(_u: float,v: float) -> Color: return Pantry.LINEN if int(v*17) in [13,15] else SAIL,10,17)
	s.stick(base*Vector3(-1.086,2.221,1.837),base*Vector3(1.086,2.221,1.837),.037,PINE,9)
	for x: float in [-.712,.602]:
		s.stick(base*Vector3(x,1.828,1.101),base*Vector3(x,2.304,1.101),.014,RAIL)
	_pantry._towel(s,base*pos(.068,1.055,1.326),.477,Pantry.INDIGO)
	_cargo._basket(s,base*pos(-.589,1.055,.939),.312,.247,"dcb26d",14)
	_cargo._pail(s,base*pos(1.539,.367,1.524),.274)
	for i in 4:
		_cargo._bowl(s,base*pos(.645,1.055+i*.074,1.033),.211,"719087")
	Goods._lantern(s,base*pos(-1.707,1.707,1.77),.207,"ffcf82")
	s.stick(base*Vector3(-1.707,1.993,1.77),base*Vector3(-1.707,2.418,1.77),.014,HEMP)
	_glow(root,frame*base*Vector3(-1.707,1.752,1.951),.75)
	_tiles(s,base)
	var hub := pos(-3.398,.781,-1.937)
	_feed(s,hub)
	for side: float in [-1,1]:
		var foot := hub*pos(0,-1.674,side*.684)
		for k: float in [-1,1]:
			s.stick(foot*Vector3(k*.731,0,0),foot*Vector3(0,1.717,0),.089,RAIL,8)
		s.block(foot*pos(0,1.526,0),Vector3(.437,.31,.26),.034,PINE)
		s.stick(foot*Vector3(-.681,.55,0),foot*Vector3(.681,.55,0),.05,PINE)
	s.stick(hub*Vector3(0,0,-1.026),hub*Vector3(0,0,1.034),.098,RAIL,12)
	var wheel := Shape.new()
	for side: float in [-1,1]:
		var ring := pos(0,0,.348*side).rotated_local(Vector3.RIGHT,PI*.5)
		wheel.lathe(ring,PackedVector2Array([Vector2(1.232,-.058),Vector2(1.379,-.058),
			Vector2(1.379,.058),Vector2(1.232,.058),Vector2(1.232,-.058)]),Pantry.WORN,40)
		wheel.tube(ring*pos(0,-.089,0),.233,.233,.178,PINE,16)
		for k in 12:
			var bar := pos(0,0,.348*side).rotated_local(Vector3.BACK,TAU*k/12)
			wheel.block(bar*pos(0,.178,0),Vector3(.087,1.106,.079),.011,RAIL)
			wheel.ball(bar*Vector3(0,1.309,side*.057),.039,IRON,7,4)
	for k in SCOOPS:
		var scoop := Transform3D(Basis(Vector3.BACK,k*TAU/SCOOPS),Vector3.ZERO)*pos(0,1.143,0)
		wheel.block(scoop.rotated_local(Vector3.BACK,.334),Vector3(.066,.353,.607),.013,PINE if k%3 else Pantry.WORN)
		wheel.block(scoop*pos(-.013,.236,0),Vector3(.172,.054,.608),.01,RAIL)
		wheel.block(scoop*pos(.068,.083,0),Vector3(.209,.045,.632),.012,Pantry.BEAM)
		wheel.block(scoop*pos(.152,.111,0),Vector3(.045,.113,.602),.009,Pantry.WORN)
	_axle = frame*hub
	_wheel = _put(root,wheel,_solid,true,false)
	_wheel.name = "MillWheel"
	_wheel.transform = _axle
	_race(root)


func _feed(s: Shape,hub: Transform3D) -> void:
	# The chute stops behind the rotating hoops. The stream clears the lip by gravity.
	var chute := hub*pos(.24,1.648,-1.924).rotated_local(Vector3.RIGHT,.0546)
	s.block(chute,Vector3(.658,.082,2.856),.016,RAIL)
	for side: float in [-1,1]:
		s.block(chute*pos(.278*side,.058,0),Vector3(.089,.279,2.856),.013,PINE)
		for z: float in [-1.223,.917]:
			var post := hub*pos(.239+side*.246,-1.431,z-1.924)
			s.dressed(post,Vector3(.371,.614,.38),.041,GRANITE)
			s.block(post*pos(0,.546,0),Vector3(.152,2.519-.055*z,.155),.018,RAIL)
			s.block(chute*pos(.328*side,.018,z),Vector3(.03,.322,.092),.007,IRON)
			s.ball(chute*Vector3(.348*side,.241,z),.031,BRASS)
	for z: float in [-1.223,.917]:
		s.block(chute*pos(0,-.126,z),Vector3(.887,.136,.19),.012,Pantry.WORN)
	s.dressed(chute*pos(0,-.057,-1.481),Vector3(.817,.578,.395),.062,SLATE)
	s.block(chute*pos(0,.081,-1.281),Vector3(.462,.312,.037),.015,Pantry.CHAR)


func _race(root: Node3D) -> void:
	# Vertices carry the part number; UV2 picks a scoop. The shader animates all
	# droplets in one draw, in axle space, including the copy seen in the mirror.
	var points := PackedVector3Array()
	var uv := PackedVector2Array()
	var phase := PackedVector2Array()
	var indices := PackedInt32Array()
	for part in 6:
		var count: int = [1,1,SCOOPS,SCOOPS*5,1,21][part]
		var rows: int = [1,11,14,1,1,1][part]
		for k in count:
			var lookup := Vector2(fmod(.317+k*.618,1.0),(k%SCOOPS)*TAU/SCOOPS)
			for i in rows+1:
				var index := points.size()
				for side in 2:
					points.append(Vector3(side,i,part))
					uv.append(Vector2(side,float(i)/rows))
					phase.append(lookup)
				if i:
					indices.append_array(PackedInt32Array([index-2,index-1,index,index,index-1,index+1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = phase
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.custom_aabb = AABB(Vector3(-1.77,-1.42,-3.4),Vector3(3.85,3.55,4.44))
	_current = ShaderMaterial.new()
	_current.shader = FLOW
	_current.set_shader_parameter("cloud",Weather.cloud())
	_current.set_shader_parameter("river",-Weather.DROP-_axle.origin.y)
	_current.render_priority = 2
	var stream := Models.part(mesh,_current)
	stream.name = "MillRace"
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stream.transform = _axle
	root.add_child(stream)
	if DisplayServer.get_name()!="headless":
		_brook = MillSound.new()
		_brook.name = "MillRunoff"
		root.add_child(_brook)
		_brook.setup(_breaks._foley,_axle*Vector3(1.07,-_axle.origin.y,.53))
		world.props_restored.connect(_brook.reset)


func _tiles(s: Shape,at: Transform3D) -> void:
	var ridge := func(u: float,v: float,side: float) -> Vector3:
		var rise := .153*pow(2*absf(u-.5),3)
		return at*Vector3((u-.5)*4.862,3.256+rise-1.218*v+.316*v*v,side*2.166*v)
	for side: float in [-1,1]:
		s.sheet(func(u: float,v: float) -> Vector3: return ridge.call(u,v,side),
			func(u: float,v: float) -> Color: return TILE.lightened(.022*(int(u*29+v*3)%4)),29,10)
		for k in 30:
			var u := k/29.0
			for j in 6:
				s.stick(ridge.call(u,j/6.0,side),ridge.call(u,(j+1)/6.0,side),.041,SLATE,7)
			var tip: Vector3 = ridge.call(u,1,side)
			s.stick(tip-Vector3.UP*.064,tip+Vector3.UP*.012,.051,TILE,8)
			if k%3==0:
				s.stick(tip-Vector3.UP*.111,ridge.call(u,.312,side)-Vector3.UP*.094,.072,RAIL,8)
		for k in 12:
			s.stick(ridge.call(k/12.0,1,side)-Vector3.UP*.069,
				ridge.call((k+1)/12.0,1,side)-Vector3.UP*.069,.066,RAIL,8)
	for k in 12:
		s.stick(ridge.call(k/12.0,0,1),ridge.call((k+1)/12.0,0,1),.094,TILE,10)


func _landing(s: Shape) -> void:
	for i in 5:
		var y := -.085-.154*i
		s.dressed(pos(.325,y-.345,-.485-i*.412),Vector3(1.794-.023*i,.345,.421),.04,
			GRANITE.lightened(.057*(i%3)))
	for i in 4:
		s.dressed(pos(-1.111,-.788+i*.196,-.899),Vector3(1.054,.214,1.192),.113,SLATE if i<3 else GRANITE)
	for x: float in [-2.683,1.624,5.375]:
		_bollard(s,pos(x,-.526,-.467))
		_rope(s,Vector3(x,.189,-.473),Vector3(x+.313,-.019,-1.617),.163)
	_cargo._pail(s,pos(.88,-.086,-.489),.207)


func _limb(s: Shape,at: Transform3D,curve: PackedVector3Array,r: float,tip: float) -> Callable:
	var axis := func(t: float) -> Vector3:
		return curve[0].bezier_interpolate(curve[1],curve[2],curve[3],t)
	# Sweep a taper along the centreline. Use a fixed side vector for a continuous bark seam.
	var side := (curve[3]-curve[0]).cross(Vector3.UP).normalized()
	var sections := 14 if r>.25 else 9
	s.sheet(func(u: float,t: float) -> Vector3:
		var along := curve[0].bezier_derivative(curve[1],curve[2],curve[3],t).normalized()
		var across := along.cross(side).normalized()
		var a := u*TAU+.471*t
		var radius := lerpf(tip,r,pow(1-t,1.32))*(1+.081*sin(5*a+t))
		return at*(axis.call(t)+(across*cos(a)+across.cross(along)*sin(a))*radius),
		func(u: float,t: float) -> Color:
			var bark := BARK.lightened(.054+.053*sin(u*38+.64*t))
			return bark.lerp(Color("63613d",Shape.WOOD),.72*(1-t)*smoothstep(.17,.315,r)),sections,9,false)
	return axis


func _willow(s: Shape,at: Transform3D,seed_value: int) -> void:
	var trunk := _limb(s,at,PackedVector3Array([Vector3(0,-.027,0),Vector3(-.537,1.215,-.083),
		Vector3(.611,1.931,-.538),Vector3(.285,2.85,-1.052)]),.355,.109)
	for i in 6:
		var root := at*pos(0,0,0,i*2.39)
		_limb(s,root,PackedVector3Array([Vector3(0,.335,0),Vector3(.143,.072,.025),
			Vector3(.322,.118,.075),Vector3(.487,-.03,0)]),.129,.016)
	# Tall airy crown, then a lower fan leaning out towards the water.
	for k in 11:
		var a := k*2.4+seed_value*.259
		var low := k%3==0
		var start: Vector3 = trunk.call(.54+.049*k if low else .76+.024*k)
		var out := Vector3(cos(a),0,sin(a)*.635)
		var crown := Vector3(.173,3.226+.355*sin(k*4.02)-(.53 if low else 0),-1.312)
		var radius := 1.664+.447*sin(a*2.35)
		var branch := _limb(s,at,PackedVector3Array([start,start+out*.493+Vector3.UP*.751,
			crown+out*radius*.718+Vector3.UP*.489,crown+out*radius]),.117 if low else .088,.012)
		for i in 15:
			var joint: Vector3 = branch.call(.324+.676*i/14)
			var spread := out*.347+Vector3(.386*cos(i*2.4),.169+.274*sin(i*4.1),.37*sin(i*2.4))
			if i<3:
				spread += Vector3(.012,.311,.247)
			var length := 1.36+.966*sin(i*.77+k*4.81)+.45*absf(cos(i*2.45))
			var tail := joint+spread+Vector3(.18,-minf(length,joint.y-.394),-.068)
			var last := joint
			for j in 10:
				var t := (j+1)*.1
				var q := joint.bezier_interpolate(joint+spread*1.55,tail+Vector3(-.21,.864,.087),tail,t)
				var p := at*last
				var end := at*q
				var half := PartyFrame.right()*(.014-.009*t)
				s.quad(p-half,p+half,end+half,end-half,WILLOW)
				s.quad(p+half,p-half,end-half,end+half,WILLOW)
				last = q
				for side: float in [-1,1]:
					var leaf := p.lerp(end,.47+.314*side)
					var reach := (.31+.119*sin(i*2.43+j*.862+k))*(1.15-.39*t)
					var away := at.basis*Vector3(.17*side,.0,.139*cos(i+j))
					var green := WILLOW.lerp(Pantry.TIP,.33+.29*sin(k*4.33+i*.76)+.227*sin(j*1.37))
					var width := PartyFrame.right()*(.049+.017*sin(i+k))*(1.29-.59*t)
					var mid := leaf+away*.76-Vector3.UP*reach*.31
					var point := leaf+away-Vector3.UP*reach
					s.quad(leaf,mid-half-width,point,mid+width,green)
					s.quad(leaf,mid+width,point,mid-half-width,green.lightened(.082))
