extends Node3D
const Room = preload("encounter.gd")
const Layout = Room.Layout
const P = preload("props.gd")
const S = P.Shape
const Models = preload("../../whitebox_room/view/models.gd")
const PIN := Vector3(0,1.91,-2.8)
const LACQUER := Color("891f20",S.GLAZE)
const DARK := Color("3b2120",S.WOOD)
const RUSSET := Color("b47839",S.BAMBOO)
const WICK := Color("ffb24b",S.GLOW)
const STRING := Color("732a22",S.CLOTH)
var finish: ShaderMaterial
var bar: MeshInstance3D
var crate: MeshInstance3D
var lid: MeshInstance3D
var parcel: MeshInstance3D
var pendants: Array[MeshInstance3D] = []
var pans: Array[MeshInstance3D] = []
var centers: Array[Vector3] = []
var sails: Array[MeshInstance3D] = []
var _swing := -0.042
var _speed := 0.0
var _depth := [0.0,0.0,0.0,0.0]


func _part(parent: Node3D, s: S, pos := Vector3.ZERO) -> MeshInstance3D:
	var obj := Models.part(s.mesh(),finish,pos)
	parent.add_child(obj)
	return obj


func build(layout: Layout, paint: ShaderMaterial) -> void:
	rotation.y = Room.PartyFrame.YAW
	finish = paint
	_frame()
	_yoke()
	_hangers()
	_box()
	for i in layout.pads.size():
		var q := layout.pads[i]
		var height := 0.048 if layout.index == Layout.CROSS else 0.008
		var center := Vector3(q.x,height,q.y)
		centers.append(center)
		_pan(center,i/2)
		var flag := S.new()
		flag.tube(P._at(0,0,0),0.11,0.072,0.24,WICK,18)
		flag.ball(Vector3.UP*0.24,0.055,P.GOLD)
		var lamp := _part(self,flag,center)
		lamp.hide()
		sails.append(lamp)


func _frame() -> void:
	var s := S.new()
	s.dressed(P._at(0,0,-2.90),Vector3(5.02,0.155,0.98),0.119,P.TAR)
	s.dressed(P._at(0,0.155,-2.90),Vector3(4.97,0.058,0.96),0.048,P.BARK)
	for z: float in [-3.29,-2.51]:
		s.dressed(P._at(0,0.212,z),Vector3(4.74,0.009,0.024),0.003,RUSSET)
	for d: float in [-1,1]:
		for x: float in [0.51,1.59,2.26]:
			s.dressed(P._at(d*x,0.06,-2.413),Vector3(0.124,0.162,0.053),0.023,P.GOLD)
		s.stick(Vector3(d*0.48,0.2,-2.86),PIN+Vector3(0,0,-0.1),0.092,P.BARK,12)
		s.stick(Vector3(d*0.5,0.21,-2.86),Vector3(d*0.475,0.36,-2.86),0.12,P.GOLD,12)
		s.stick(Vector3(d*0.39,0.55,-2.87),Vector3(d*0.20,0.67,-2.55),0.042,RUSSET)
	s.dressed(P._at(0,0.59,-2.68),Vector3(0.91,0.106,0.4),0.036,P.TAR)
	# Glazed pivot with a raised plum boss and two red silk tails.
	var pin := Transform3D(Basis(Vector3.RIGHT,PI/2),PIN+Vector3(0,0,-0.19))
	s.tube(pin,0.203,0.203,0.39,P.TAR,32)
	s.tube(pin.translated_local(Vector3.UP*0.394),0.178,0.154,0.045,P.GOLD,32)
	s.tube(pin.translated_local(Vector3.UP*0.44),0.137,0.133,0.02,LACQUER,24)
	s.ball(PIN+Vector3(0,0,0.282),0.066,P.HEMP)
	for i in 5:
		var k := i*TAU/5
		s.ball(PIN+Vector3(sin(k)*0.094,cos(k)*0.094,0.27),0.026,P.HEMP)
	for side: float in [-1,1]:
		var tail := func(u: float,v: float) -> Vector3:
			return PIN+Vector3(side*(0.06+v*0.34)+(u-0.5)*0.098,-0.09-v*(0.63+side*0.11),0.18+sin(8*v)*0.044)
		s.sheet(tail,func(_u,v): return P.GOLD if v>0.82 and v<0.92 else STRING,2,12)
	P._lantern(s,P._at(0,0.79,-2.616),0.227,"ff9d43")
	s.stick(Vector3(0,1.115,-2.616),PIN,0.018,DARK)
	_part(self,s)


static func _rail(x: float) -> Vector3:
	return Vector3(x,0.066*x*x,0)


func _yoke() -> void:
	var s := S.new()
	for i in 42:
		var a := _rail((i-21)*0.121)
		var b := _rail((i-20)*0.121)
		s.stick(a,b,0.091,P.HEMP,14)
		s.stick(a+Vector3(0,-0.073,0),b+Vector3(0,-0.073,0),0.055,RUSSET,12)
		s.stick(a+Vector3(0,0.018,0.089),b+Vector3(0,0.018,0.089),0.014,P.TAR)
		if i%5 == 1:
			s.stick(a,a.lerp(b,0.35),0.103,RUSSET,14)
	for side: float in [-1,1]:
		for x: float in [0.27,2.13,2.40]:
			for i in 4:
				var r := x+0.031*i
				s.stick(_rail(side*r),_rail(side*(r+0.029)),0.137,P.TAR if i%3 else P.GOLD,16)
		for i in 16:
			var at := _rail(side*(0.46+i*0.095))+Vector3(0,0.032,0.088)
			s.stick(at,at-Vector3.UP*(0.078 if i%4 == 0 else 0.041),0.008,DARK)
		var end := _rail(side*2.54)
		s.ball(end,0.127,P.TAR,16,10)
		s.stick(end,end-Vector3.UP*0.22,0.012,STRING)
		s.ball(end-Vector3.UP*0.244,0.064,P.ROSE)
		s.tube(Transform3D(Basis.IDENTITY,end-Vector3.UP*0.55),0.078,0.028,0.25,STRING,12)
	bar = _part(self,s,PIN)


func _hangers() -> void:
	for j in 2:
		var s := S.new()
		for k in 16:
			var a := Vector3(0,cos(k*TAU/16)*0.159,sin(k*TAU/16)*0.159)
			var b := Vector3(0,cos((k+1)*TAU/16)*0.159,sin((k+1)*TAU/16)*0.159)
			s.stick(a,b,0.024,P.GOLD)
		s.ball(Vector3.DOWN*0.184,0.062,LACQUER)
		for d: float in [-1,1]:
			var shoulder := Vector3(d*0.53,-0.32,0)
			s.stick(Vector3.DOWN*0.18,shoulder,0.022,P.HEMP,8)
			s.stick(shoulder,shoulder-Vector3.UP*0.81,0.026,P.HEMP,8)
			s.ball(shoulder,0.049,P.ROSE)
			s.stick(shoulder-Vector3.UP*0.66,shoulder-Vector3.UP*0.81,0.039,STRING)
		s.dressed(P._at(0,-1.205,0),Vector3(1.12,0.087,0.87),0.055,P.BARK)
		s.dressed(P._at(0,-1.12,0),Vector3(1.135,0.037,0.877),0.03,P.GOLD)
		if j == 0:
			for i in 7:
				var r := 0.33+0.021*i
				s.lathe(P._at(0,-1.078+0.069*i,0),PackedVector2Array([Vector2(r,0),Vector2(r+0.035,0.042),
					Vector2(r+0.02,0.071),Vector2(r-0.005,0.071),Vector2(r-0.021,0)]),P.HEMP if i%2 else RUSSET,36)
			for i in 18:
				var axis := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/18)
				s.stick(axis*0.355+Vector3.DOWN*1.074,axis*0.49+Vector3.DOWN*0.61,0.016,P.BARK)
			s.tube(P._at(0,-1.081,0),0.334,0.34,0.045,P.BARK,24)
			s.ring(Vector3.DOWN*0.59,0.442,0.503,40,P.TAR)
		pendants.append(_part(self,s))


func _box() -> void:
	var s := S.new()
	for i in 2:
		var y := 0.194*i
		s.dressed(P._at(0,y,0),Vector3(0.89,0.197,0.674),0.071,LACQUER)
		s.dressed(P._at(0,y+0.161,0),Vector3(0.912,0.037,0.689),0.032,P.TAR)
		s.dressed(P._at(0,y+0.159,0),Vector3(0.916,0.013,0.692),0.01,P.GOLD)
	for d: float in [-1,1]:
		s.dressed(P._at(d*0.316,0,0.011),Vector3(0.066,0.39,0.69),0.012,P.GOLD)
	s.dressed(P._at(0,0.231,0.348,0),Vector3(0.192,0.162,0.041),0.017,P.GOLD)
	s.ball(Vector3(0,0.298,0.379),0.044,P.JADE)
	s.dressed(P._at(0,0.391,0),Vector3(0.785,0.009,0.546),0.007,DARK)
	for i in 3:
		var dumpling := P._at(0.226*(i-1),0.401,0.032*cos(i*PI))
		s.tube(dumpling,0.092,0.094,0.007,P.MILK,20)
	crate = _part(self,s)
	var cap := S.new()
	cap.dressed(P._at(0,0,0.35),Vector3(0.958,0.116,0.724),0.077,P.TAR)
	cap.dressed(P._at(0,0.11,0.35),Vector3(0.856,0.052,0.616),0.039,P.ROSE)
	var lining := Transform3D(Basis(Vector3.RIGHT,PI),Vector3(0,0.004,0.35))
	cap.dressed(lining,Vector3(0.885,0.011,0.65),0.036,P.BARK)
	cap.dressed(lining.translated_local(Vector3.UP*0.011),Vector3(0.76,0.009,0.52),0.024,LACQUER)
	for x: float in [-0.31,0.31]:
		cap.dressed(P._at(x,0.154,0.35),Vector3(0.038,0.018,0.51),0.01,P.GOLD)
	for i in 12:
		var a := PI*i/12
		var b := PI*(i+1)/12
		cap.stick(Vector3(0.213*cos(a),0.154+0.146*sin(a),0.35),Vector3(0.213*cos(b),0.154+0.146*sin(b),0.35),0.026,P.GOLD,8)
	lid = _part(crate,cap,Vector3(0,0.393,-0.35))
	var sweet := S.new()
	sweet.ball(Vector3.ZERO,0.142,WICK,20,12)
	for i in 6:
		sweet.ball(Vector3.RIGHT.rotated(Vector3.UP,TAU*i/6)*0.153,0.085,P.MILK)
	parcel = _part(self,sweet)
	parcel.hide()


func _pan(at: Vector3, pattern: int) -> void:
	var shell := S.new()
	var sides := 64 if not pattern else 8
	var frame := P._at(0,0,0,PI/8)
	shell.lathe(frame,PackedVector2Array([Vector2(0.807,0),Vector2(0.819,0.025),Vector2(0.795,0.062),
		Vector2(0.704,0.062),Vector2(0.693,0.012),Vector2(0,0.012)]),P.TAR,sides)
	shell.ring(Vector3.UP*0.064,0.756,0.777,sides,P.GOLD,PI/8)
	for i in 8:
		var n := Vector3.RIGHT.rotated(Vector3.UP,PI*i/4+PI/8)
		shell.ball(n*0.758+Vector3.UP*0.069,0.034,P.HEMP)
	_part(self,shell,at)
	var plate := S.new()
	var glaze := P.ROSE if pattern else P.JADE
	plate.lathe(frame,PackedVector2Array([Vector2(0.637,-0.15),Vector2(0.682,-0.034),Vector2(0.662,0),
		Vector2(0.42,-0.012),Vector2(0,-0.016)]),glaze,sides)
	plate.ring(Vector3.UP*0.002,0.588,0.635,sides,P.MILK,PI/8)
	plate.ring(Vector3.UP*0.003,0.548,0.56,sides,P.GOLD,PI/8)
	var count := 8 if pattern else 5
	for i in count:
		var angle := TAU*i/count
		var petal := func(u: float,v: float) -> Vector3:
			var width := 0.109 if pattern else 0.147
			return Vector3(0.104+0.36*v,0.006,2*(0.5-u)*sin(PI*v)*width).rotated(Vector3.UP,angle+v*0.24)
		plate.sheet(petal,func(_u,_v): return P.MILK,2,9,false)
		plate.stick(Vector3.RIGHT.rotated(Vector3.UP,angle)*0.105+Vector3.UP*0.009,
			Vector3.RIGHT.rotated(Vector3.UP,angle+0.143)*0.32+Vector3.UP*0.009,0.015,glaze)
	plate.tube(P._at(0,-0.012,0),0.133,0.102,0.025,P.GOLD,32)
	pans.append(_part(self,plate,at+Vector3.UP*0.12))


func present(w: Room) -> void:
	var tilt := 0.0
	for i in pans.size():
		var fixed := bool(w.locked & (1 << (i/2)))
		var pressed := bool(w.weight & (1 << i))
		var depth := 1.0 if fixed or pressed else 0.0
		_depth[i] = lerpf(_depth[i],depth,0.25)
		pans[i].position.y = centers[i].y+0.128-0.102*_depth[i]
		if not fixed:
			tilt += _depth[i]*(1 if i%2 == 0 else -1)
		var t := float(w.age)
		sails[i].visible = t >= 0 and t < 58
		if sails[i].visible:
			var flight := smoothstep(0,58,t)
			sails[i].position = centers[i].lerp(PIN,flight)+Vector3.UP*(0.15+sin(PI*flight)*1.1)
			sails[i].scale = Vector3.ONE*maxf(0.001,sin(PI*flight)*0.54)
	var rest := -0.042 if w.age < 0 and w.locked == 0 else 0.0
	var want := clampf(rest+tilt*0.143,-0.178,0.178)
	_speed += (want-_swing)*0.052-_speed*0.26
	_swing += _speed
	bar.rotation.z = _swing
	for i in 2:
		var slide := smoothstep(20,53,w.age)*(1.0-smoothstep(79,118,w.age))
		var x := -1.885 if i == 0 else lerpf(1.885,1.023,slide)
		pendants[i].position = bar.transform*_rail(x)
		pendants[i].rotation.z = -_speed*2.1+sin(0.041*w.ticks+i)*0.019
	_deliver(w)


func _deliver(w: Room) -> void:
	var rack := pendants[1].transform
	var t := smoothstep(51,Room.DELIVERY,w.age)
	var floor_y := 0.012
	if w.layout.index in [Layout.FERRY,Layout.CROSS]:
		floor_y = 0.056
	var dest := Vector3(w.layout.landing.x,floor_y,w.layout.landing.y)
	crate.position = (rack*Vector3(0,-1.079,0)).lerp(dest,t)+Vector3.UP*sin(PI*t)*0.72
	crate.rotation = Vector3(0.0,-t*0.188,pendants[1].rotation.z*(1-t)+0.21*sin(TAU*t))
	var bounce := maxf(0,w.age-Room.DELIVERY)
	crate.position.y += absf(sin(bounce*0.27))*0.146*exp(-0.15*bounce)
	var open := smoothstep(0,23,w.taken)
	lid.rotation.x = -1.99*open
	parcel.visible = w.taken >= 6 and w.taken < 52
	if parcel.visible:
		var to := Room.flat(w.fighters[w.claimant].global_position)
		var fly := smoothstep(12,52,w.taken)
		parcel.position = (dest+Vector3.UP*0.42).lerp(Vector3(to.x,1.04,to.y),fly)+Vector3.UP*sin(PI*fly)*0.89
		parcel.scale = Vector3.ONE*maxf(0.001,open*(1-smoothstep(33,52,w.taken)))
		parcel.rotation.y = w.taken*0.163
