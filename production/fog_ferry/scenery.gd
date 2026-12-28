extends "../room_layouts/strand_view.gd"
## One canal, two banks. The pier stays put while the set behind it changes.
const Skiff = preload("skiff.gd")
const Foundry = preload("foundry.gd")
const Pier = preload("pier.gd")
const Court = preload("../mall_room/view/food_court.gd")
const MALL_PAINT = preload("../mall_room/see_through/solid.gdshader")
const RIVER = preload("river.gdshader")
const PIER := 3.75
const TOUCH := 5.24
const PUSH := 16.56
const TIDE := -Weather.DROP
const LAND := TIDE+Skiff.DECK
var market := Node3D.new()
var mall := Node3D.new()
var ferry := Node3D.new()
var bow_lamp: Node3D
var glint: SpotLight3D
var amber: OmniLight3D
var pearl_light: OmniLight3D
var loop: Node3D
var leaves: Array[Node3D] = []
var drops: Array[Node3D] = []
var sun_energy: float
var shop_paint := ShaderMaterial.new()
var trail := PackedVector4Array()
var lift_stop := false
var two_boats := false


func build() -> void:
	add_child(_exit)
	if not Weather.noise_ready():
		Weather.keep_noise(Weather.make_noise())
	add_child(weather)
	weather.setup()
	var water := weather.water.mesh as PlaneMesh
	water.size=Vector2(32,16)
	water.subdivide_width=399
	water.subdivide_depth=199
	weather.water.extra_cull_margin=90.
	trail.resize(24)
	weather.water_paint.shader = RIVER
	weather.water_paint.set_shader_parameter("cloud",Weather.cloud())
	weather.water_paint.set_shader_parameter("mirror",weather.mirror.get_texture())
	weather.water_paint.set_shader_parameter("mirror_zoom",Mirror.ZOOM)
	weather.fog_paint.shader=preload("banks.gdshader")
	weather.fog_paint.set_shader_parameter("cloud",Weather.cloud())
	_solid.set_shader_parameter("cloud",Weather.cloud())
	weather.sun.basis = Basis.looking_at(Vector3(-.47,-.52,.71).normalized())
	sun_energy = weather.sun.light_energy
	for part in [market,mall,ferry]:
		add_child(part)
	if not lift_stop:
		loop=dock(self,market,-16,true,leaves)
		dock(self,mall,16,false,[])
	_village()
	_atrium()
	if lift_stop:
		weather.water.hide()
		return
	glint=SpotLight3D.new()
	amber=OmniLight3D.new()
	pearl_light=OmniLight3D.new()
	_crossing()
	var canvas := Shape.new()
	_put(ferry,Skiff.build(canvas),_solid,true,false)
	_put(ferry,canvas,_solid,true,false).layers|=8
	glint.light_cull_mask=8
	glint.light_color=Color("ffdbab")
	glint.light_volumetric_fog_energy=0.
	glint.position=Vector3(.36,3.25,-1.21)
	glint.basis=Basis.looking_at(Vector3(-.79,-1.39,1.48).normalized())
	glint.spot_range=3.84
	glint.spot_angle=20.
	glint.spot_angle_attenuation=1.85
	ferry.add_child(glint)
	bow_lamp = _put(ferry,Skiff.lamp(),_solid,true,false)
	bow_lamp.position = Vector3(2.474,2.042,-.145)
	_light(bow_lamp,Vector3.DOWN*.43,Color("ffa046"),2.14,1.5)


static func _light(parent: Node3D,spot: Vector3,tint: Color,reach: float,power: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position=spot
	lamp.light_color=tint
	lamp.light_energy=power
	lamp.omni_range=reach
	lamp.light_volumetric_fog_energy=.48
	parent.add_child(lamp)


static func dock(view:Node3D,parent:Node3D,x:float,village:bool,gates:Array) -> Node3D:
	var slabs := Shape.new()
	for k in 3:
		slabs.dressed(pos(x,-1.12,-1.48-.308*k),Vector3(7.82,.61+.161*k,.39),.034,GRANITE)
	for j in 6:
		for i in 7:
			slabs.block(pos(x+(i-3)*1.187,-.93,-2.697-j*.853),Vector3(1.184,.84,.851),.019,
				RIM.darkened(.04*((i*5+j*3)%4)) if village else IVORY)
	# The first paving row ends at -2.2715. Leave the same joint as the
	# neighbouring stones; the darker pier core must never reach the tread.
	slabs.block(pos(x+1.13,-1.06,-1.845),Vector3(1.52,.816,.81),.018,GRANITE)
	slabs.block(pos(x+1.13,LAND-.154,-1.845),Vector3(1.56,.154,.848),.019,
		RIM.darkened(.04) if village else IVORY)
	view._put(parent,slabs,view._solid,true,true)
	for side: float in [-1,1]:
		var end := x+1.13+side*1.06
		view._good(parent,&"post_tall",pos(end,LAND,-2.307))
		view._good(parent,&"rail_tall",pos(end+side*.83,LAND,-2.307).scaled_local(Vector3(1.47,1,1)))
		view._good(parent,&"post_tall",pos(end+side*1.65,LAND,-2.307))
		if village:
			gates.append(view._good(parent,&"rail_low",pos(end-side*.51,LAND,-2.307)))
	var s := Shape.new()
	for k in 4:
		s.stick(Vector3(x+2.19,.43+k*.043,-2.127),Vector3(x+2.19,.39+k*.043,-1.94),.032,HEMP)
	view._put(parent,s,view._solid,true,false)
	if village:
		var ring := Shape.new()
		for k in 28:
			var a := TAU*k/28
			var b := TAU*(k+1)/28
			ring.stick(Vector3(.119*sin(a),-.12+.119*cos(a),0),Vector3(.119*sin(b),-.12+.119*cos(b),0),.019,BRASS,8)
		var last := Vector3(0,-.219,0)
		for i in range(1,14):
			var u := i/13.0
			var q := Vector3(.63*u,-.219-.9*u*u,.79*u)
			ring.stick(last,q,.031,HEMP,8)
			last=q
		var rope:Node3D=view._put(parent,ring,view._solid,true,false)
		rope.position=Vector3(x+2.19,.452,-1.94)
		return rope
	return null


func _village() -> void:
	var plants := Shape.new()
	for i in 4:
		var x := -20.57+12.37*i
		var z := -7.1-2.93*i
		if not lift_stop:
			plants.dressed(pos(x,-1.6,z),Vector3(7.7,1.75,3.94),.19,GRANITE)
		_willow(plants,pos(x,.15,z,2.72).scaled_local(Vector3.ONE*(1.26+.11*i)),i*31)
	for k in 6:
		var x := (-24.31 if lift_stop else -26.22)+k*4.88
		var z := -13.8-sin(k*1.8)*2.26
		var h := 2.14+1.21*(k%2)
		plants.block(pos(x,-.86,z),Vector3(4.83,h+.86,3.61),.04,PLASTER)
		for side: float in [-1,1]:
			for j in 18:
				var a := pos(x, h+1.22, z+side*.153*j)
				var b := pos(x, h+1.22, z+side*.153*(j+1))
				a.origin.y -= 1.48*pow(j/18.0,.71)
				b.origin.y -= 1.48*pow((j+1)/18.0,.71)
				plants.stick(a.origin-Vector3.RIGHT*2.58,a.origin+Vector3.RIGHT*2.58,.113,TILE)
				plants.box(b*pos(0,-.139,0),Vector3(5.13,.155,.173),TILE)
			plants.box(pos(x+side*1.39,h-1.76,z+1.81),Vector3(.91,1.14,.078),RAIL)
			for j in 4:
				plants.box(pos(x+side*1.39+j*.196-.28,h-1.62,z+1.86),Vector3(.137,.86,.037),Shape.of("ffd195",Shape.GLOW))
	if not lift_stop:
		for j in [0,1,2,4,6,7]:
			_lotus_stand(plants,pos(-20.5+j*1.457,TIDE,(4.73 if two_boats else 2.92)+.73*cos(j*3.2)),j+3)
		_reeds(plants,pos(-19.75,TIDE,3.94 if two_boats else 1.86),21)
		_reeds(plants,pos(-11.34,TIDE,-1.962),17)
	_put(market,plants,_solid,true,false)
	var left := pos(-19.22,LAND,-8.46,-.32) if lift_stop else pos(-18.98,LAND,-6.26,-.23)
	var right := pos(-10.69,LAND,-8.81,.25) if lift_stop else pos(-13.63,LAND,-6.54,.16)
	if not lift_stop:
		var rear := Shape.new()
		rear.block(pos(-16.,LAND-.7,-7.78),Vector3(9.64,.7,2.38),.027,GRANITE)
		_put(market,rear,_solid,true,true)
	stands(self,market,left,right,-16.)
	var shade := Shape.new()
	_willow(shade,pos(-17.96,LAND,-10.23,2.47).scaled_local(Vector3.ONE*.99),12)
	if lift_stop:
		for k in 8:
			_good(market,&"post_tall",pos(-20.48+k*1.56,LAND,-10.82))
			if k<7:
				_good(market,&"rail_low",pos(-19.7+k*1.56,LAND,-10.82).scaled_local(Vector3(1.5,1.,1.)))
		_reeds(shade,pos(-16.03,LAND,-10.54),21)
		_reeds(shade,pos(-13.51,LAND,-10.68),18)
		_light(market,Vector3(-14.13,.69,-9.56),Color("ffc689"),3.53,1.7)
	_put(market,shade,_solid,true,false)
	var distant := Shape.new()
	_mist_bridge(distant)
	_put(market,distant,_solid,false,false).transform=pos(-6.7,TIDE,-9.43,-.63)
	var lotus := Shape.new()
	_lotus_stand(lotus,pos(-8.51,TIDE,-2.12),8)
	_lotus_stand(lotus,pos(-9.27,TIDE,2.17),33)
	_put(market,lotus,_solid,false,false)


static func stands(view:Node3D,root:Node3D,left:Transform3D,right:Transform3D,x:float) -> void:
	view._good(root,&"stall_b",left)
	view._good(root,&"stall",right)
	view._good(root,&"jars",pos(x-2.78,LAND,-4.39))
	var shade := Shape.new()
	for j in 2:
		var frame := left if j==0 else right
		Goods.new()._awning(shade,frame,Vector3(3.52,2.24,1.91),"ae674e" if j==0 else "3d6666","d2c9ac",7)
		var lantern := frame*pos(-1.47,1.57,1.12)
		Goods._lantern(shade,lantern,.239,"ffa765")
		_light(root,lantern.origin+Vector3(0,.15,.25),Color("ffbd79"),2.7,1.6)
	view._put(root,shade,view._solid,true,false)


static func waiting_area(rail:Court.Forge,root:Node3D) -> void:
	Pier.signboard(rail,pos(13.66,LAND,-5.94,.13))
	Pier.planter(rail,pos(13.58,LAND,-5.46,.13))
	Pier.seat(rail,pos(18.718,LAND,-5.66,-.11))
	Pier.planter(rail,pos(18.91,.315,-7.08))
	for x in [13.51,19.484]:
		Pier.mooring(rail,pos(x,LAND,-2.647))
	Pier.ring(rail,pos(14.487,LAND+.49,-2.224))
	_light(root,Vector3(13.904,1.86,-4.881),Color("ffdbad"),3.8,1.29)
	_light(root,Vector3(18.72,1.72,-4.89),Color("bde8ff"),4.4,1.42)


func _atrium() -> void:
	shop_paint.shader=MALL_PAINT
	var rail := Court.Forge.new()
	var pearl := Court.Coat.new(Color("ecdfd4"),.21)
	var strip := Court.Coat.strip(Color("ffd8a5"),3.25)
	for i in 6:
		var x := 4.61+4.20*i
		if lift_stop and i in [2,3,4]:
			continue
		var shop := Court.new()
		shop.build([1,3,0,2,1,3][i],i)
		for src in [shop.f,shop.glass,shop.letters]:
			if not src.empty():
				var part := Models.part(src.mesh(),shop_paint)
				part.position=Vector3(x,.33,-10.08)
				mall.add_child(part)
		_light(mall,Vector3(x,2.2,-8.87),Court.LIGHT[[1,3,0,2,1,3][i]],5.63,2.41)
	if lift_stop:
		return
	waiting_area(rail,mall)
	for j in 3:
		var h := .315+j*4.22
		rail.box(pos(15,h-.68,-10.23),Vector3(27.8,.68,7.34),pearl,.054)
		rail.box(pos(15,h-.33,-6.51),Vector3(27.8,.067,.093),strip)
		rail.box(pos(15,h+.947,-6.67),Vector3(27.8,.078,.082),Court.Coat.steel,.019)
		for i in 24:
			rail.box(pos(1.82+i*1.15,h,-6.67),Vector3(.048,.954,.051),Court.Coat.steel)
		if j>0:
			for i in 18:
				rail.box(pos(2.513+i*1.5,h,-11),Vector3(1.424,3.75,.2),Court.Coat.lamp(Court.LIGHT[i%4],.63))
	for i in 6:
		rail.tube(pos(2.16+i*4.2,-1,-8.58),.26,.276,13,pearl,22)
		rail.tube(pos(2.16+i*4.2,3.72,-8.58),.286,.288,.13,strip,22)
	for i in 4:
		rail.box(pos(16,.107*i-.124,-6.87-.343*i),Vector3(3.43,.116,.363),pearl,.02)
	var atrium := Models.part(rail.mesh(),shop_paint)
	mall.add_child(atrium)


func _crossing() -> void:
	var s := Shape.new()
	var stone := Shape.of("718481",Shape.STONE)
	# Each wedge has two faces and a curved soffit. The near abutment spans the shot at x=0.
	for j in 37:
		var a := PI*j/37
		var b := PI*(j+1)/37
		var arc := func(theta: float,r: float) -> Vector3:
			return Vector3(0,TIDE+(4.04+r)*sin(theta),-(4.72+r)*cos(theta))
		var l: Vector3 = arc.call(a,0)
		var r: Vector3 = arc.call(b,0)
		var reach := Vector3.RIGHT*PIER
		s.quad(l-reach,r-reach,r+reach,l+reach,SLATE)
		s.quad(l+reach,r+reach,r-reach,l-reach,SLATE)
		for side: float in [-1,1]:
			var p := l+side*reach
			var q := r+side*reach
			var c := Vector3(p.x,5.08-.035*p.z*p.z,p.z)
			var d := Vector3(q.x,5.08-.035*q.z*q.z,q.z)
			s.quad(p,q,d,c,stone)
			s.quad(c,d,q,p,stone)
			var edge := arc.call(a,.49) as Vector3
			var end := arc.call(b,.49) as Vector3
			var off := side*reach*1.007
			s.quad(l+off,r+off,end+off,edge+off,IVORY.darkened(.05*(j%3)))
			s.quad(edge+off,end+off,r+off,l+off,IVORY.darkened(.05*(j%3)))
			s.stick(l+off,edge+off,.018,SLATE)
			s.stick(c,d,.12,RIM)
			s.stick(c+Vector3.UP*.75,d+Vector3.UP*.75,.08,RIM)
			if j%3==0:
				s.dressed(pos(c.x,c.y,c.z),Vector3(.21,.88,.21),.033,RIM)
			if j%3!=0:
				for k in 5:
					var base := p.lerp(q,k/5.0)+Vector3.RIGHT*.04*side
					var span := .07+.53*pow(sin(j*4.52+k),4)
					s.stick(base,base+Vector3(.023,-span,.026),.021,LICHEN)
	for hand: float in [-1,1]:
		s.box(pos(0,-1.55,hand*6.77),Vector3(PIER*2-.04,6.25,4.13),INK)
		s.dressed(pos(0,4.72,hand*6.81),Vector3(7.87,.36,4.47),.071,RIM)
		for side: float in [-1,1]:
			var hook := Vector3(side*(PIER+.38),3.51,hand*3.86)
			if hand<0:
				s.stick(hook,hook+Vector3.DOWN*.82,.026,RAIL)
				Goods._lantern(s,pos(hook.x,2.27,hook.z),.315,"ffad58")
				_light(self,hook+Vector3.DOWN,Color("ffb967"),3.6,1.43)
	_put(self,s,_solid,true,false)
	_masonry()
	var drip := Shape.new()
	drip.stick(Vector3.ZERO,Vector3.DOWN*.121,.012,Shape.of("d5ede8",Shape.DEW))
	for i in 23:
		drops.append(_put(self,drip,_solid,false,false))


func _masonry() -> void:
	var material := ShaderMaterial.new()
	material.shader=preload("quarry.gdshader")
	material.set_shader_parameter("cloud",Weather.cloud())
	var wall := Shape.new()
	var course_y := [-1.27,-.18,.54,1.22,1.76,4.18,4.72]
	for row in course_y.size()-1:
		var xs := [-PIER,-1.92,.62,2.42,PIER] if row%2 else [-PIER,-2.91,-.58,1.54,PIER]
		if row==4:
			xs=[-PIER,-2.91,2.91,PIER]
		for i in xs.size()-1:
			var lintel := row==4 and i==1
			var shade := Color("384645") if lintel else Color("53605e").darkened(.038*((3*row+i)%4))
			var depth := 4.30 if lintel else 4.22+.044*sin(row*1.6+i*3.49)
			var size := Vector3(xs[i+1]-xs[i]-.012,course_y[row+1]-course_y[row]-.013,depth)
			for hand: float in [-1,1]:
				wall.dressed(pos((xs[i]+xs[i+1])*.5,course_y[row],hand*6.81),size,.052,shade)
	_put(self,wall,material,true,false).layers|=16
	var signboard := Foundry.new()
	signboard.cast_sign()
	var badge := _put(self,signboard,material,true,false)
	badge.position=Vector3(0,2.772,8.96)
	badge.layers|=16
	amber.position=Vector3(-2.67,4.98,10.76)
	amber.light_color=Color("ffbd75")
	pearl_light.position=Vector3(2.46,4.73,11.37)
	pearl_light.light_color=Color("d9edff")
	for lamp: OmniLight3D in [amber,pearl_light]:
		lamp.light_cull_mask=16
		lamp.omni_range=7.32
		lamp.shadow_enabled=true
		lamp.shadow_normal_bias=.24
		lamp.shadow_bias=.024
		lamp.light_volumetric_fog_energy=0.
		add_child(lamp)


static func course(t: float,back: bool) -> float:
	var x := lerpf(-16.,16.,smoothstep(6.,16.,t))
	return -x+10.6*(1.-smoothstep(.63,3.75,t)) if back else x-10.6*(1.-smoothstep(.63,3.97,t))


func _waves(t: float,back: bool) -> void:
	# Retarded positions, so the wake survives deceleration, seeks and skipped frames.
	var dir := -1. if back else 1.
	var offset := 2.26 if back else 0.
	for i in trail.size():
		var age := (i+.5)*.095
		var at := t-age
		var speed := absf(course(at+.05,back)-course(at-.05,back))/.48
		trail[i]=Vector4(course(at,back)+offset,age*1.57,speed*exp(-age*1.22),dir)
	var kick := TOUCH if t<11. else PUSH-.09
	weather.water_paint.set_shader_parameter("trail",trail)
	weather.water_paint.set_shader_parameter("impact",Vector3(course(kick,back)+1.13,t-kick,1. if t<11. else .65))
	weather.water.position=Vector3(snappedf(ferry.position.x,.08),TIDE,0)


func pose(eye: Camera3D,t: float,back: bool,boat: Transform3D) -> void:
	var x := boat.origin.x
	var in_mall := (t>=11) != back
	var under := 1.-smoothstep(3.,7.4,absf(x))
	var crossing := smoothstep(10.48,11.52,t)
	var cool := 1.-crossing if back else crossing
	market.visible = not in_mall
	mall.visible = in_mall
	if lift_stop:
		weather.sun.light_energy=.72 if in_mall else sun_energy
		weather.far.visible=not in_mall
		weather.fog.visible=not in_mall
		if in_mall:
			# The canal camera intersects the ground plane; a front-on lift
			# shot is horizontal. Reflect across the lobby tile instead.
			eye.cull_mask &= ~Mirror.TWIN
			weather.mirror.render_target_update_mode=SubViewport.UPDATE_DISABLED
			if eye.size>2.4:
				weather.mirror.follow(eye)
				weather.mirror.eye.position.y+=2.*LAND
		else:
			weather.follow(eye,0)
			weather.mirror.render_target_update_mode=SubViewport.UPDATE_DISABLED
		weather.fog_paint.set_shader_parameter("harbor",0. if in_mall else 1.)
		weather.fog_paint.set_shader_parameter("focus",Vector2(17.13 if in_mall else -14.87,-3.4))
		weather.fog_paint.set_shader_parameter("ahead",Vector2(0,-1))
		return
	amber.light_energy=lerpf(14.5,.54,cool)
	pearl_light.light_energy=lerpf(.38,13.,cool)
	ferry.transform=boat
	if back:
		ferry.position.x+=2.26
	bow_lamp.rotation.z=.056*sin(3*t)+.023*sin(5.17*t)-boat.basis.x.y*1.4
	var grazing := smoothstep(9.16,9.71,t)*(1.-smoothstep(10.27,10.73,t))
	var emerging := smoothstep(11.41,12.1,t)*(1.-smoothstep(12.48,13.7,t))
	glint.light_color=Color("ffdbab") if not in_mall else Color("edf4ff")
	glint.light_energy=43.*grazing+18.*emerging
	for i in leaves.size():
		leaves[i].position.x = -14.87+(1 if i else -1)*(.55+1.06*smoothstep(.65,1.69,t))
	if loop:
		loop.rotation.x=-.23+.27*exp(-maxf(0.,t-.61)*5)*sin(t*8.8)
		loop.rotation.z=.22*smoothstep(.66,1.24,t)
	for i in drops.size():
		var z := 2.68*sin(i*2.47)
		var phase := fposmod(t*.793+i*.613,1.)
		drops[i].position=Vector3(PIER*(1 if i%2 else -1),TIDE+3.65*sqrt(1.-z*z/22.28)*(1.-phase*phase),z)
	weather.sun.light_energy=lerpf(sun_energy if not in_mall else .84,.33,under)
	weather.follow(eye,0)
	_waves(t,back)
	weather.far.visible=not in_mall
	weather.water_paint.set_shader_parameter("age",t)
	weather.water_paint.set_shader_parameter("boat",Vector2(ferry.position.x,boat.origin.z))
	weather.water_paint.set_shader_parameter("inside",under)
	weather.water_paint.set_shader_parameter("mall",float(in_mall))
	weather.fog_paint.set_shader_parameter("harbor",0. if in_mall else 1.)
	weather.fog_paint.set_shader_parameter("ahead",Vector2(-eye.basis.z.x,-eye.basis.z.z).normalized())
	weather.fog_paint.set_shader_parameter("focus",Vector2((16 if back else -16) if t<3.8 else x,0))
	shop_paint.set_shader_parameter("glow_power",1.16+.19*sin(t*2.132))
