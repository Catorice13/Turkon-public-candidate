extends Node3D
## A working version of the breakfast street's draw well. The winding gear
## sits on the rear chord so the forward half of the lip stays clear.
const Scenery = preload("scenery.gd")
const Quay = preload("../morning_room/view/quay.gd")
const Shape = Scenery.Shape
const Pantry = Scenery.Pantry
const ROCK := Color("798786",Shape.STONE)
const PALE := Color("afafa0",Shape.STONE)
const WET := Color("465d58",Shape.STONE)
const IRON := Color("374446",Shape.GLAZE)
const BEAM := Color("6b4733",Shape.WOOD)
const END := Color("a97a4f",Shape.WOOD)
const ROPE := Color("c9a56c",Shape.BAMBOO)
var water := ShaderMaterial.new()
var crank: MeshInstance3D
var droplets: Array[MeshInstance3D]=[]


static func at(x: float,y: float,z: float,turn := 0.) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,turn),Vector3(x,y,z))


func _paving(river: Scenery) -> void:
	var s := Shape.new()
	# A recessed bed and a wet inner sleeve behind the jointed stone courses.
	s.box(at(0,-.34,0),Vector3(26,.27,21),WET)
	for j in range(-6,10):
		for k in range(-8,9):
			var p := at(k*1.28+.64*(j%2),-.13,.82*j)
			s.block(p,Vector3(1.274,.13,.814),.006,ROCK.lightened(.046+.065*sin(k*3.57+j*2.37)))
	var paving := river._solid.duplicate() as ShaderMaterial
	paving.shader=preload("yard.gdshader")
	paving.set_shader_parameter("cloud",Scenery.Weather.cloud())
	river._put(self,s,paving,false,true)


func build(river: Quay,cinematic:=true) -> void:
	if cinematic:
		_paving(river)
	var s := Shape.new()
	s.lathe(Transform3D.IDENTITY,PackedVector2Array([Vector2(.972,0),Vector2(.972,.74),
		Vector2(.722,.74),Vector2(.722,-4.8),Vector2(0,-4.8)]),WET.darkened(.6),80)
	var y := 0.
	for j in 15:
		var h := .32+.038*sin(j*4.2)
		y-=h
		_course(s,10,y,h-.003,.69+.013*sin(j*1.71),.88,j*.281,WET.darkened(.52*smoothstep(.0,3.,-y)))
	_course(s,12,0.,.132,.711,1.18,.03,ROCK)
	_course(s,12,.13,.252,.711,1.036,.21,ROCK)
	_course(s,12,.383,.247,.711,1.02,.0,ROCK.lightened(.071))
	_course(s,9,.632,.183,.68,1.114,.32,PALE)
	_frame(s,river)
	var supplies := Pantry.new()
	supplies._pail(s,at(1.54,0,.57,-.53),.269)
	supplies._pail(s,at(1.89,0,.24,.64),.196)
	for i in 4:
		s.lathe(at(1.64,.01+i*.027,-.14),PackedVector2Array([Vector2(.18,.0),Vector2(.219,.017),
			Vector2(.211,.034),Vector2(.181,.023)]),ROPE,25)
	for i in range(22):
		var a := .59+i*.244
		if absf(sin(a))<.53:
			continue
		var bed := at(0,0,0,a)*at(0,.014,1.16)
		_growth(s,bed,i)
		if i%4==1:
			_growth(s,bed*at(0,.59,-.03),i+1)
	for j in 9:
		var pot := at(1.83+.57*sin(j*1.48),0,-.92+.481*cos(j*2.35),.3*j)
		s.dressed(pot,Vector3(.41,.128,.28),.11,WET)
		_growth(s,pot*at(0,.106,0),j)
	river._put(self,s,river._solid,true,false)
	var pool := Shape.new()
	pool.lathe(at(0,.223,0),PackedVector2Array([Vector2(.723,0),Vector2.ZERO]),WET,80)
	water.shader=preload("spring.gdshader")
	water.set_shader_parameter("cloud",Scenery.Weather.cloud())
	river._put(self,pool,water,false,false)
	var bead := Shape.new()
	bead.ball(Vector3.ZERO,.023,Color("b9d9d6",Shape.DEW),8,5)
	for i in 18:
		droplets.append(river._put(self,bead,river._solid,false,false))
	if cinematic:
		river._light(self,Vector3(-1.77,2.37,1.67),Color("ffdb9b"),3.9,1.74)
	else:
		river._glow(self,Vector3(-1.77,2.37,1.67),.92)


func _course(s: Shape,n: int,y: float,h: float,inside: float,outside: float,offset: float,stone: Color) -> void:
	for i in n:
		var shade := stone.lightened(.054*sin(i*7.9+y*7.))
		var r := outside+.008*sin(i*1.83)
		var top := y+h+.002*cos(i*2.46)
		var ring := [Vector2(inside,y),Vector2(r-.018,y),Vector2(r,y+.023),Vector2(r,top-.027),
			Vector2(r-.024,top),Vector2(inside+.019,top),Vector2(inside,top-.023),Vector2(inside,y)]
		for j in 8:
			var a := offset+TAU*(i+j/8.)/n+.005
			var b := offset+TAU*(i+(j+1)/8.)/n-.005
			if j>0:
				a-=.005
			if j<7:
				b+=.005
			var lo := Vector3(cos(a),0,sin(a))
			var hi := Vector3(cos(b),0,sin(b))
			for k in range(1,ring.size()):
				var v: Vector2=ring[k-1]
				var w: Vector2=ring[k]
				s.quad(lo*v.x+Vector3.UP*v.y,hi*v.x+Vector3.UP*v.y,hi*w.x+Vector3.UP*w.y,lo*w.x+Vector3.UP*w.y,
					shade.lightened(.098) if k==4 else (WET if k==7 and y>=0. else shade))
			if j==0 or j==7:
				var axis := lo if j==0 else hi
				var p := axis*inside+Vector3.UP*y
				var q := axis*r+Vector3.UP*y
				var up := Vector3.UP*(h-.024)
				s.quad(p,q,q+up,p+up,WET)
				s.quad(q,p,p+up,q+up,WET)


func _growth(s: Shape,bed: Transform3D,k: int) -> void:
	for j in 6:
		var rot := bed*at(0,0,0,j*2.4+k)
		var l := .18+.108*sin(k+j*.81)
		var point := rot*Vector3(0,l*.73,l)
		var mid := rot*Vector3(.012,l*.65,l*.52)
		var w := rot.basis.x*.049
		var tip := Pantry.LEAF.lerp(Pantry.TIP,.43+.28*sin(k*2.7+j))
		s.quad(rot.origin,mid-w,point,mid+w,tip)
		s.quad(rot.origin,mid+w,point,mid-w,tip.darkened(.08))
		s.stick(rot.origin,mid+Vector3.UP*.006,.003,Pantry.TIP,4)
	if k%3==0:
		var bud := bed*Vector3(.12,.26,.08)
		s.stick(bed.origin,bud,.006,Pantry.LEAF)
		for j in 5:
			s.ball(bud+Vector3(sin(j*1.257),.24,cos(j*1.257))*.029,.024,Pantry.FLOUR,7,4)
		s.ball(bud+Vector3.UP*.023,.021,ROPE,7,4)


func _frame(s: Shape,river: Quay) -> void:
	for sign_x: float in [-1,1]:
		var foot := at(sign_x*1.083,0,-.715)
		s.dressed(foot,Vector3(.416,.214,.451),.092,ROCK)
		s.dressed(foot*at(0,.191,0),Vector3(.291,.14,.32),.041,PALE)
		s.dressed(foot*at(0,.294,0),Vector3(.197,2.42,.21),.031,BEAM)
		s.block(foot*at(0,2.67,0),Vector3(.248,.081,.264),.022,END)
		s.block(foot*at(0,2.746,0),Vector3(.154,.048,.178),.013,BEAM)
		for h in [.34,.42,2.23,2.59]:
			s.dressed(foot*at(0,h,0),Vector3(.216,.049,.224),.022,IRON)
		for j in 6:
			s.tube(foot*at(0,1.827+.037*j,0),.147,.146,.033,ROPE,10)
		s.stick(foot*Vector3(0,.21,-.67),foot*Vector3(0,1.14,0),.081,BEAM,8)
		s.stick(foot*Vector3(0,.198,-.687),foot*Vector3(0,.198,.12),.087,END,8)
		for j in 3:
			s.ball(foot*Vector3(0,.39+.721*j,.111),.028,IRON)
	var shaft := Shape.new()
	shaft.stick(Vector3(-1.34,0,0),Vector3(1.38,0,0),.096,END,24)
	for j in range(2):
		var x := -.965+j*1.86
		shaft.stick(Vector3(x-.051,0,0),Vector3(x+.046,0,0),.162,IRON,24)
		shaft.stick(Vector3(x-.017,0,0),Vector3(x+.014,0,0),.169,ROPE,24)
	for j in 23:
		var roll := at(-.812+.046*j,0,0).rotated_local(Vector3.BACK,-PI*.5)
		shaft.tube(roll,.132,.137,.043,ROPE.darkened(.06*(j%4)),22)
	shaft.stick(Vector3(1.319,0,0),Vector3(1.319,-.32,.157),.065,BEAM,10)
	shaft.stick(Vector3(1.285,-.32,.157),Vector3(1.611,-.32,.157),.052,END,12)
	shaft.ball(Vector3(1.612,-.32,.157),.061,IRON)
	crank=river._put(self,shaft,river._solid,true,false)
	crank.position=Vector3(0,2.427,-.715)
	var last := Vector3(-.593,2.423,-.586)
	for j in range(1,32):
		var u := j/31.
		var end := Vector3(-.593,2.423,-.586).bezier_interpolate(Vector3(-.665,.62,-.43),
			Vector3(-.98,.57,-.49),Vector3(-1.05,1.09,-.693),u)
		s.stick(last,end,.023,ROPE,10)
		last=end
	for j in 3:
		s.tube(at(-1.083,1.038+j*.034,-.715),.148,.148,.031,ROPE,12)


func move(phase: float,age: float) -> void:
	var u := clampf(phase,0.,1.15)
	crank.rotation.x=-.45+.15*sin(u*5.05)*exp(-u*3.)+.021*sin(age*2.1)
	water.set_shader_parameter("age",age)
	water.set_shader_parameter("splash",phase)
	for i in droplets.size():
		var d := droplets[i]
		var t := (phase-.012*(i%5))/(.53+.16*cos(i*3.17))
		d.visible=t>0. and t<1.
		if not d.visible:
			continue
		var a := i*2.4
		var r := .21+t*(.31+.103*sin(i*1.52))
		d.position=Vector3(sin(a)*r,.223+4.*t*(1.-t)*(.58+.28*sin(i*.711)),cos(a)*r)
		d.scale=Vector3(.72,1.17,.72)*sin(t*PI)
