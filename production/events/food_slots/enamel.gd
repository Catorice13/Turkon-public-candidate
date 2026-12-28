extends RefCounted
## Raised enamel badges. +Z faces the customer; dimensions are in metres.
const F = preload("../../mall_room/view/forge.gd")
const C = F.Coat
const M = preload("machine.gd")
const CHOCOLATE := 6
const SOLID = preload("../../mall_room/see_through/solid.gdshader")
const GLASS = preload("../../mall_room/view/glass.gdshader")
static var red := C.new(Color("ee4538"),0.21,0.13)
static var berry := C.new(Color("fd315b"),0.20,0.05,0.42)
static var ruby := C.new(Color("8e152b"),0.29,0.19)
static var jade := C.new(Color("008d89"),0.24,0.32)
static var ink := C.new(Color("102b3a"),0.22,0.38)
static var mint := C.lamp(Color("66ffe1"),2.1)
static var brass := C.new(Color("ffb350"),0.21,0.69)
static var gold := C.new(Color("ffc044"),0.24,0.25,0.46)
static var butter := C.lamp(Color("ffdb85"),2.8)
static var milk := C.new(Color("fff5de"),0.24,0.04,0.52)
static var glaze := C.new(Color("fff1d4"),0.22,0.14)
static var cocoa := C.new(Color("482033"),0.27)
static var pink := C.new(Color("ff839f"),0.22,0.0,0.23)
static var solid := ShaderMaterial.new()
static var glass := ShaderMaterial.new()


static func at(x := 0.0,y := 0.0,z := 0.0) -> Transform3D:
	return Transform3D(Basis.IDENTITY,Vector3(x,y,z))


static func attach(parent: Node3D, f: F, pose := Transform3D.IDENTITY, clear := false) -> MeshInstance3D:
	if solid.shader == null:
		solid.shader = SOLID
		glass.shader = GLASS
	var node := MeshInstance3D.new()
	node.mesh = f.mesh()
	node.material_override = glass if clear else solid
	if clear:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.transform = pose
	return node


static func disc(f: F, t: Transform3D, r: float, depth: float, coat: C, sides := 24) -> void:
	f.tube(t.rotated_local(Vector3.RIGHT,PI/2),r,r,depth,coat,sides,minf(0.009,depth*0.32))


# A continuous rolled edge catches both the skylight and nearby shop lights.
static func plate(f: F, t: Transform3D, w: float, h: float, r: float, depth: float, coat: C) -> void:
	var lip := minf(0.028,minf(depth*0.45,r*0.5))
	var face := []
	var outer := []
	var normals := []
	for i in 4:
		var center := Vector3((1 if i in [0,3] else -1)*(w*0.5-r),(1 if i < 2 else -1)*(h*0.5-r),0)
		for j in 7:
			var angle := (i+j/6.0)*PI*0.5
			var dir := Vector3(cos(angle),sin(angle),0)
			outer.append(t*(center+dir*r))
			face.append(t*(center+dir*(r-lip)+Vector3.BACK*depth))
			normals.append(t.basis*dir)
	f.face(face,t.basis.z,coat)
	for i in face.size():
		var a: Vector3 = outer[i-1]+t.basis.z*(depth-lip)
		var b: Vector3 = outer[i]+t.basis.z*(depth-lip)
		var n: Vector3 = normals[i-1]+normals[i]
		f.face([outer[i-1],outer[i],b,a],n,coat)
		f.face([a,b,face[i],face[i-1]],n+t.basis.z*2.0,coat)


static func badge(f: F,t: Transform3D,kind: int) -> void:
	match kind:
		CHOCOLATE:
			t = t.rotated_local(Vector3.BACK,-0.32).rotated_local(Vector3.UP,-0.23)
			plate(f,t,0.456,0.663,0.035,0.089,cocoa)
			for i in 6:
				var spot := t*at((i%2-0.5)*0.217,(i/2-1)*0.209,0.089)
				plate(f,spot,0.206,0.2,0.025,0.062,C.new(Color("8d402c"),0.27))
				plate(f,spot*at(0,0,0.062),0.124,0.119,0.019,0.017,C.new(Color("ac5736"),0.23))
			plate(f,t*at(0,-0.198,0.151),0.479,0.285,0.022,0.028,red)
			plate(f,t*at(0,-0.067,0.18),0.481,0.043,0.012,0.018,gold)
			disc(f,t*at(0,-0.2,0.183),0.084,0.016,milk,14)
			plate(f,(t*at(0,-0.2,0.20)).rotated_local(Vector3.BACK,PI/4),0.082,0.082,0.015,0.011,brass)
		M.CONE:
			t = t.rotated_local(Vector3.BACK,-0.19)
			f.tube(t*at(0,-0.355,0.01),0.022,0.183,0.404,brass,16)
			for i in 4:
				var r := 0.056+i*0.032
				f.tube(t*at(0,-0.284+i*0.078,0.008),r,r+0.008,0.021,gold,16)
			f.tube(t*at(0,-0.012,0.008),0.184,0.19,0.057,ruby)
			for i in 3:
				var x := 0.01 if i%2 == 0 else -0.02
				f.ball(t*at(x,0.074+0.088*i,0.018),Vector3(0.234-i*0.044,0.098,0.165-i*0.025),pink if i == 1 else milk)
			f.ball((t*at(0.047,0.302,0.015)).rotated_local(Vector3.BACK,0.5),Vector3(0.068,0.095,0.079),milk,12)
			f.ball(t*at(-0.105,0.262,0.095),Vector3.ONE*0.065,berry)
		M.LASAGNA:
			t = t.rotated_local(Vector3.RIGHT,0.27).rotated_local(Vector3.UP,-0.37)
			f.ball(t*at(0,-0.218,0),Vector3(0.39,0.054,0.264),jade,20)
			for i in 3:
				var layer := (t*at(0,i*0.132-0.19,0)).rotated_local(Vector3.UP,sin(i*2.0)*0.11)
				f.box(layer,Vector3(0.51,0.13,0.304),ruby,0.036)
				f.box(layer*at(0,0.059,0),Vector3(0.55,0.052,0.33),red,0.022)
				f.box(layer*at(0,0.097,0),Vector3(0.57,0.057,0.364),gold,0.026)
				f.ball(layer*at(0.094*cos(i*2.4),0.095,0.171),Vector3(0.047,0.063,0.018),gold,10)
			for side: float in [-1,1]:
				f.ball((t*at(side*0.056,0.261,0)).rotated_local(Vector3.BACK,side*0.47),Vector3(0.087,0.042,0.042),C.leaf,10)
		M.TEA:
			t = t.rotated_local(Vector3.BACK,0.13)
			f.tube(t*at(0,-0.30,0),0.151,0.205,0.48,C.new(Color("de854a"),0.20,0.05,0.22))
			f.tube(t*at(0,-0.307,0),0.154,0.16,0.041,cocoa)
			for i in 7:
				var x := (i%3-1)*0.102
				f.ball(t*at(x,-0.215+floorf(i/3.0)*0.098,0.158-absf(x)*0.23),Vector3.ONE*0.048,cocoa,10)
			f.tube((t*at(0.067,0.186,0)).rotated_local(Vector3.BACK,-0.22),0.037,0.037,0.21,berry,12)
			f.ball(t*at(0,0.16,0),Vector3(0.204,0.105,0.191),milk)
			f.tube(t*at(0,0.124,0),0.228,0.229,0.068,jade,20,0.016)
		M.HEART:
			for side: float in [-1,1]:
				f.ball((t*at(0.097*side,0,0)).rotated_local(Vector3.BACK,-side*0.60),Vector3(0.201,0.345,0.111),berry,24)
			f.ball((t*at(-0.18,0.157,0.089)).rotated_local(Vector3.BACK,-0.74),Vector3(0.029,0.062,0.022),milk)
		M.T,M.SEVEN:
			var symbol := "7" if kind == M.SEVEN else "T"
			f.words(symbol,0.91,t*at(0,-0.003,0.053),ruby if kind == M.SEVEN else ink,brass,0.055)
			f.words(symbol,0.91,t*at(0,0.02,0.096),red if kind == M.SEVEN else jade,brass,0.036)
