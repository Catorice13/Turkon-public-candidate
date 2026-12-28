extends "../../morning_room/view/goods.gd"
const Layout = preload("layout.gd")
const HEMP := Color("e4bb79",B)
const BARK := Color("71402c",W)
const JADE := Color("27776d",G)
const GOLD := Color("df9c43",G)
const ROSE := Color("ba412e",G)
const MILK := Color("ece3c7",G)
const TAR := Color("243f40",W)


func make(index: int, side: int) -> Mesh:
	var s := Shape.new()
	if index == Layout.RAIN:
		_rack(s,side)
	else:
		var tea := index == Layout.TEA
		var size := Vector3(1.90,0.12,1.35) if tea else Vector3(1.46,0.12,1.28)
		var y := 0.47 if tea else 0.30
		for x: float in [-1,1]:
			for z: float in [-1,1]:
				s.dressed(_at(x*(size.x*0.5-0.15),0,z*(size.z*0.5-0.15)),Vector3(0.13,y,0.13),0.018,BARK)
			s.block(_at(0,y-0.15,x*(size.z*0.5-0.15)),Vector3(size.x-0.22,0.12,0.08),0.021,TAR)
		s.dressed(_at(0,y-0.12,0),size,0.058,BARK)
		s.dressed(_at(0,y,0),Vector3(size.x-0.04,0.027,size.z-0.04),0.02,HEMP)
		if tea:
			_tea(s,y+0.028)
		else:
			_steamer(s,_at(-0.33,0.33,-0.23),0.335,3,false)
			_steamer(s,_at(0.35,0.33,-0.14),0.32,2,true)
			_bowl(s,_at(0.04,0.33,0.37),0.206,"d1e1ca","9a432d")
	return s.mesh()


func _tea(s: Shape, y: float) -> void:
	s.dressed(_at(-0.17,y+0.004,0,0.09),Vector3(1.27,0.033,0.82),0.025,TAR)
	y += 0.037
	var center := Vector3(-0.28,y,-0.12)
	s.lathe(Transform3D(Basis.IDENTITY,center),PackedVector2Array([Vector2(0.14,0),Vector2(0.247,0.098),
		Vector2(0.243,0.225),Vector2(0.144,0.294),Vector2(0.14,0.313),Vector2(0,0.32)]),JADE,24,true)
	s.tube(_at(-0.28,y+0.322,-0.12),0.158,0.08,0.048,MILK,24)
	s.ball(center+Vector3.UP*0.39,0.049,JADE)
	s.stick(center+Vector3(-0.18,0.105,0),center+Vector3(-0.4,0.306,0),0.055,JADE,12)
	for i in 14:
		var a := PI*i/14
		var b := PI*(i+1)/14
		s.stick(center+Vector3(0.231*cos(a),0.22+0.34*sin(a),0),
			center+Vector3(0.231*cos(b),0.22+0.34*sin(b),0),0.018,HEMP)
	for p: Vector2 in [Vector2(-0.55,0.23),Vector2(-0.09,0.235),Vector2(0.207,-0.064)]:
		s.tube(_at(p.x,y,p.y),0.14,0.172,0.024,JADE,16)
		_bowl(s,_at(p.x,y+0.024,p.y),0.124,"efe4c9","9e5629")
	_steamer(s,_at(0.66,y-0.037,0.27),0.202,1,true)


func _rack(s: Shape, side: int) -> void:
	s.dressed(_at(0,0,0),Vector3(3.36,0.19,0.67),0.053,TAR)
	for d: float in [-1,1]:
		s.dressed(_at(0,0.18,d*0.25),Vector3(3.32,0.082,0.096),0.034,HEMP)
	for i in 5:
		var x := (i-2)*0.68
		var spread := side == 0 and i == 1 or side == 1 and i == 2
		var h := 1.85 if side == 0 else 1.14
		var color := _c(["b54930","e5bd71","5c9081","c54d33","dfce9b"][(i+side*3)%5],Shape.CANVAS)
		var top := Vector3(x,h if spread else 0.8+0.113*sin(i*5),0)
		s.stick(Vector3(x,0.19,0),top+Vector3.UP*0.085,0.026,BARK)
		var width := (0.91 if side == 0 else 0.56) if spread else 0.158
		var depth := 0.31 if spread else 0.49
		var fabric := func(u: float,v: float) -> Vector3:
			var axis := Vector3(cos(TAU*u),0,sin(TAU*u))
			return top+axis*v*width*(0.966+0.034*cos(16*TAU*u))-Vector3.UP*(depth*v*(1.18-0.18*v))
		s.sheet(fabric,func(u,v): return MILK if v>0.84 and v<0.945 else color.darkened(0.06*(int(32*u)%2)),32,12)
		for k in 16:
			s.stick(top,fabric.call(k/16.0,1.0),0.009,HEMP,4)
		if not spread:
			s.tube(_at(x,top.y-0.32,0),0.116,0.094,0.058,TAR,16)
		s.ball(top+Vector3.UP*0.054,0.057,GOLD)


func skiff() -> Mesh:
	var s := Shape.new()
	for i in 7:
		s.block(_at((i-3)*0.237,-0.24,0),Vector3(0.232,0.242,5.64),0.01,_c("a8784b" if i%2 else "92623b",W))
	for side: float in [-1,1]:
		s.block(_at(side*0.796,-0.54,0),Vector3(0.067,0.58,5.71),0.023,TAR)
		for z: float in [-2.7,2.7]:
			s.tube(_at(side*0.702,-0.04,z),0.078,0.075,0.23,BARK)
			s.tube(_at(side*0.702,0.074,z),0.087,0.087,0.052,HEMP)
		for i in 9:
			var a := Vector3(0.802*cos(PI*i/9),0,side*(2.83+0.33*sin(PI*i/9)))
			var b := Vector3(0.802*cos(PI*(i+1)/9),0,side*(2.83+0.33*sin(PI*(i+1)/9)))
			s.quad(a,b,b-Vector3.UP*0.68,a-Vector3.UP*0.68,TAR)
			s.stick(a,b,0.052,HEMP)
	return s.mesh()


func bridge(s: Shape, z: float) -> void:
	for d: float in [-1,1]:
		s.block(_at(0,-0.21,z+d*0.49),Vector3(2.28,0.182,0.12),0.02,TAR)
	for i in 8:
		var x := (i-3.5)*0.277
		s.dressed(_at(x,0.011,z),Vector3(0.267,0.043,1.30),0.022,_c("b58c56" if i%3 else "cca56c",B))
		for d: float in [-1,1]:
			s.ball(Vector3(x,0.052,z+d*0.51),0.026,BARK)


func tray(s: Shape) -> void:
	s.dressed(_at(0,0,0.4),Vector3(5.82,0.026,5.59),0.32,BARK)
	for i in 26:
		s.dressed(_at((i-12.5)*0.216,0.026,0.4),Vector3(0.201,0.016,5.34),0.008,
			_c("60776b" if i%3 else "4c635b",W))
	for d: float in [-1,1]:
		for e: float in [-1,1]:
			var p := Vector3(d*2.37,0.045,0.4+e*2.18)
			s.ring(p,0.232,0.26,36,HEMP)
			s.ring(p,0.113,0.13,36,GOLD)
