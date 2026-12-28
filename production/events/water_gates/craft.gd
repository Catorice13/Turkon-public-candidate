extends RefCounted
const P = preload("../../rewards/morning_scale/props.gd")
const S = P.Shape
const HOT := Color("ffbc39",S.GLOW)
const PEARL := Color("fff1a2",S.GLOW)
const BLUE := Color("54f4ef",S.GLOW)
const COPPER := Color("a75321",S.GLAZE)


static func gun() -> Mesh:
	var s := S.new()
	var axis := Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3.ZERO)
	s.stick(Vector3(0,-0.22,-0.04),Vector3(0,0,0.14),0.082,P.BARK,12)
	s.lathe(axis,PackedVector2Array([Vector2(0,-0.08),Vector2(0.13,-0.04),Vector2(0.15,0.24),
		Vector2(0.19,0.47),Vector2(0.11,0.59),Vector2(0.17,0.76),Vector2(0,0.77)]),P.JADE,24,true)
	for z: float in [0.02,0.48,0.72]:
		s.tube(axis.translated_local(Vector3.UP*z),0.184,0.19,0.056,P.GOLD,24)
	s.tube(axis.translated_local(Vector3.UP*0.777),0.141,0.126,0.021,P.TAR,24)
	s.tube(axis.translated_local(Vector3.UP*0.8),0.082,0.09,0.01,PEARL,24)
	for d: float in [-1,1]:
		var jar := P._at(0.148*d,-0.09,0.26)
		s.lathe(jar,PackedVector2Array([Vector2(0.08,0),Vector2(0.135,0.12),Vector2(0.12,0.26),
			Vector2(0.053,0.33),Vector2(0.064,0.385)]),BLUE if d<0 else HOT,16,true)
		for h: float in [0.0,0.21,0.36]:
			var r := 0.132 if h==0.21 else 0.09
			s.tube(jar.translated_local(Vector3.UP*h),r,r,0.041,P.GOLD if h else P.TAR,16)
		s.stick(Vector3(d*0.11,0.03,0.12),Vector3(d*0.12,0.06,0.57),0.027,P.MILK)
	return s.mesh()


static func lamp(solar: bool) -> Mesh:
	var s := S.new()
	var t := Transform3D.IDENTITY
	s.tube(t,0.57,0.51,0.095,P.TAR,12)
	s.lathe(t,PackedVector2Array([Vector2(0.47,0.08),Vector2(0.46,0.16),Vector2(0.27,0.24),
		Vector2(0.18,0.31),Vector2(0.31,0.38),Vector2(0.49,0.52),Vector2(0.5,0.63),
		Vector2(0.42,0.61),Vector2(0.33,0.49),Vector2(0,0.49)]),P.JADE if solar else P.ROSE,32,true)
	for h: float in [0.16,0.33,0.56]:
		var r := 0.45 if h<0.2 else (0.272 if h<0.4 else 0.51)
		s.tube(P._at(0,h,0),r,r,0.047,P.GOLD,32)
	s.tube(P._at(0,0.61,0),0.432,0.42,0.017,P.TAR,32)
	for i in 10:
		var petal := func(u: float,v: float) -> Vector3:
			var a := TAU*i/10+0.35*(u-0.5)*sin(PI*v)*2
			var r := 0.24+0.43*v-0.1*pow(2*u-1,2)
			return Vector3(cos(a)*r,0.35+v*(0.4 if solar else 0.32)+0.043*sin(PI*u),sin(a)*r)
		s.sheet(petal,func(u,v): return P.GOLD if v>0.79 or absf(u-0.5)>0.39 else (P.MILK if solar else P.ROSE),5,7)
	if solar:
		s.ball(Vector3.UP*0.77,0.254,P._c("6cacb4",S.DEW),20,12)
	else:
		s.tube(P._at(0,0.62,0),0.075,0.053,0.168,P.HEMP,12)
	return s.mesh()


static func flame() -> Mesh:
	var s := S.new()
	for i in 4:
		var petal := func(u: float,v: float) -> Vector3:
			var a := u*TAU
			var r := (0.206 if i==0 else 0.089)*pow(sin(PI*pow(v,0.71)),0.68)
			var p := Vector3(cos(a)*r,v*(0.84 if i==0 else 0.42+0.043*i),sin(a)*r)
			p.x += (0.0 if i==0 else 0.16)+0.105*sin(v*6.4)*v
			return p.rotated(Vector3.UP,2.094*i)
		s.sheet(petal,func(_u,v): return PEARL if v<0.48 and i>0 else (HOT if v<0.64 else P._c("ff661c",S.GLOW)),14,10,false)
	for i in 8:
		s.ball(Vector3(0.22*sin(i*2.4),0.57+0.12*(i%4),0.22*cos(i*2.4)),0.018+0.011*(i%2),HOT)
	return s.mesh()


static func sun() -> Mesh:
	var s := S.new()
	var center := Vector3.UP*0.78
	s.dressed(P._at(0,0,0),Vector3(1.33,0.21,1.19),0.09,P.TAR)
	s.dressed(P._at(0,0.21,0),Vector3(1.23,0.12,1.07),0.09,P.GOLD)
	var face := Transform3D(Basis(Vector3.RIGHT,1.04),center)
	s.tube(face,0.633,0.62,0.1,P.JADE,32)
	s.tube(face.translated_local(Vector3.UP*0.1),0.55,0.49,0.092,P.GOLD,32)
	for i in 12:
		var ray := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/12)
		s.stick(face*(ray*0.28+Vector3.UP*0.2),face*(ray*0.51+Vector3.UP*0.18),0.03,HOT)
	s.ball(face*(Vector3.UP*0.19),0.271,PEARL,28,12)
	s.stick(Vector3(0.39,0.55,0),Vector3(0.7,0.394,0),0.134,P.GOLD,18)
	return s.mesh()


static func gong_frame() -> Mesh:
	var s := S.new()
	for d: float in [-1,1]:
		var x := 0.72*d
		s.dressed(P._at(x,0,0),Vector3(0.32,0.19,0.81),0.05,P.TAR)
		s.tube(P._at(x,0.18,0),0.099,0.082,1.63,P.ROSE,16)
		s.stick(Vector3(x*0.53,1.66,0),Vector3(x*0.37,1.27,0),0.032,P.HEMP)
		for h: float in [0.2,1.4,1.74]:
			s.tube(P._at(x,h,0),0.12,0.12,0.067,P.GOLD,12)
		s.ball(Vector3(x,1.85,0),0.131,P.GOLD,16)
		s.stick(Vector3(x,1.655,0),Vector3(d,1.735,0),0.091,P.TAR)
		s.stick(Vector3(x,1.69,0.12),Vector3(x,1.19,0.14),0.043,P.HEMP)
	s.dressed(P._at(0,1.57,0),Vector3(1.63,0.168,0.21),0.055,P.TAR)
	s.dressed(P._at(0,1.685,0),Vector3(1.55,0.05,0.235),0.017,P.GOLD)
	return s.mesh()


static func gong() -> Mesh:
	var s := S.new()
	var face := Transform3D(Basis(Vector3.RIGHT,1.30),Vector3.ZERO)
	s.lathe(face,PackedVector2Array([Vector2(0,-0.064),Vector2(0.56,-0.06),Vector2(0.589,0.04),
		Vector2(0.54,0.101),Vector2(0.467,0.06),Vector2(0.425,0.018),Vector2(0.21,0.047),
		Vector2(0.145,0.117),Vector2(0,0.14)]),P.GOLD,40,true)
	for r: float in [0.244,0.391,0.549]:
		s.lathe(face,PackedVector2Array([Vector2(r+0.022,0.054),Vector2(r,0.067)]),COPPER,40)
	for i in 12:
		s.ball(face*Vector3(0.492*cos(i*TAU/12),0.087,0.492*sin(i*TAU/12)),0.031,P.HEMP)
	s.ball(face*Vector3.UP*0.1,0.144,P.ROSE,18)
	return s.mesh()


static func oven() -> Mesh:
	var s := S.new()
	s.lathe(Transform3D.IDENTITY,PackedVector2Array([Vector2(0.58,0),Vector2(0.66,0.13),
		Vector2(0.68,0.52),Vector2(0.62,0.72),Vector2(0.51,0.78),Vector2(0,0.78)]),P.ROSE,24)
	for h: float in [0.08,0.53,0.72]:
		s.tube(P._at(0,h,0),0.691,0.705,0.069,P.TAR,24)
	for i in 9:
		var turn := TAU*i/9
		s.dressed(P._at(0.66*sin(turn),0.23,0.66*cos(turn),turn),Vector3(0.178,0.192,0.048),0.017,HOT)
	s.tube(P._at(0,0.783,0),0.58,0.637,0.059,HOT,32)
	s.tube(P._at(0,0.838,0),0.66,0.738,0.092,P.TAR,32)
	s.tube(P._at(0,0.925,0),0.679,0.668,0.017,COPPER,32)
	for d: float in [-1,1]:
		s.stick(Vector3(d*0.58,0.86,0),Vector3(d*0.918,1.02,0),0.069,P.BARK)
	return s.mesh()


static func cake() -> Mesh:
	var s := S.new()
	s.lathe(Transform3D.IDENTITY,PackedVector2Array([Vector2(0,-0.091),Vector2(0.33,-0.09),
		Vector2(0.409,-0.051),Vector2(0.424,0.016),Vector2(0.392,0.075),Vector2(0.32,0.104),
		Vector2(0,0.124)]),P._c("fdb23e",S.BAMBOO),32,true)
	for i in 55:
		var a := i*0.31
		var r := 0.043+i*0.0056
		s.stick(Vector3(cos(a)*r,0.128-r*0.065,sin(a)*r),
			Vector3(cos(a+0.32)*(r+0.006),0.128-r*0.065,sin(a+0.32)*(r+0.006)),0.019,P._c("aa5416",S.BAMBOO))
	for i in 25:
		var r := 0.31*sqrt(i/25.0)
		s.box(P._at(sin(2.4*i)*r,0.127,cos(2.4*i)*r,i*1.27),Vector3(0.083,0.018,0.042),
			P.MILK if i%3==0 else P._c("659431",S.GLAZE))
	return s.mesh()
