extends Node3D
const T = preload("tide.gd")
const Props = preload("../../rewards/morning_scale/props.gd")
const Shape = Props.Shape
const Models = preload("../../whitebox_room/view/models.gd")
const Edge = preload("../../whitebox_room/view/foe_edge.gd")
const Mark = preload("../seat_mark.gd")
const TEA := Color("d89a4d",Shape.BAMBOO)
const HONEY := Color("efbc71",Shape.BAMBOO)
const MOCHA := Color("86502b",Shape.WOOD)
const INK := Color("27172a",Shape.GLAZE)
const PEACH := Color("ff7561",Shape.CLOTH)
const DEW := Color("fffbdf",Shape.GLOW)
const SILK := Color("bc3026",Shape.CLOTH)
const EMERALD := Color("207974",Shape.GLAZE)

class EmptyBasket extends Node3D:
	var edge := Edge.new()
	var cap: MeshInstance3D

var solid: ShaderMaterial
var wet := ShaderMaterial.new()
var real := Node3D.new()
var empties: Array[EmptyBasket] = []
var edge := Edge.new()
var cap: MeshInstance3D
var features := Node3D.new()
var eyes: MeshInstance3D
var squint: MeshInstance3D
var glove: MeshInstance3D
var bait: MeshInstance3D
var stars: Array[MeshInstance3D] = []
var bumps: MeshInstance3D
var breakfast: Array[MeshInstance3D] = []
var rack: MeshInstance3D
var lit: Array[MeshInstance3D] = []


func _piece(parent: Node3D,s: Shape,outline: Edge=null) -> MeshInstance3D:
	return _part_mesh(parent,s.mesh(),outline)


func _part_mesh(parent: Node3D,mesh: Mesh,outline: Edge=null) -> MeshInstance3D:
	var part := Models.part(mesh,solid)
	part.layers = 2
	parent.add_child(part)
	var immersed := Models.part(part.mesh,wet)
	immersed.layers = 8
	immersed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.add_child(immersed)
	if outline:
		outline.register_surface(part)
		for shell in outline.shells:
			shell.layers = 2
	return part


func _bamboo() -> Shape:
	var s := Shape.new()
	s.lathe(Transform3D.IDENTITY,PackedVector2Array([Vector2(0,0),Vector2(0.69,0.01),
		Vector2(0.76,0.08),Vector2(0.789,0.21),Vector2(0.8,0.84),Vector2(0.76,0.89),
		Vector2(0.71,0.85),Vector2(0.69,0.71),Vector2(0,0.70)]),HONEY,48,true)
	for h: float in [0.09,0.76]:
		s.lathe(Props._at(0,h,0),PackedVector2Array([Vector2(0.769,0),Vector2(0.813,0.027),
			Vector2(0.812,0.09),Vector2(0.79,0.11),Vector2(0.765,0.112)]),TEA,48,true)
		s.lathe(Props._at(0,h+0.024,0),PackedVector2Array([Vector2(0.814,0),Vector2(0.814,0.023)]),MOCHA,48)
		for k in 16:
			var tr := Props._at(0,h+0.042,0,TAU*(k+0.5)/16)
			s.dressed(tr.translated_local(Vector3(0,0,0.809)),Vector3(0.043,0.051,0.022),0.008,Props.MILK)
	return s


func _cover() -> Shape:
	var s := Shape.new()
	# All points are relative to the rear hinge.
	var tr := Props._at(0,0,0.74)
	s.tube(tr,0.831,0.818,0.082,MOCHA,48)
	s.lathe(tr,PackedVector2Array([Vector2(0.83,0.034),Vector2(0.852,0.067),Vector2(0.85,0.132),
		Vector2(0.809,0.16),Vector2(0.746,0.17),Vector2(0.743,0.092)]),HONEY,48,true)
	for k in range(-7,8):
		var x := k*0.099
		var length := sqrt(0.574-x*x)
		var strip := func(u: float,v: float) -> Vector3:
			var a := x+0.094*(u-0.5)
			var b := length*(v*2-1)
			var h := 0.142+0.103*(1.0-(a*a+b*b)/0.574)+0.019*cos(PI*(k+b/0.099))
			return tr*Vector3(a,h,b)
		for j in 2:
			var row := func(u: float,v: float) -> Vector3:
				var p: Vector3 = strip.call(u,v)
				if j==1:
					p = Vector3(p.z-0.74,p.y,0.74-p.x)
					p.y -= 0.038*cos(PI*(k+p.x/0.099))
				return p
			s.sheet(row,func(_u,_v): return HONEY if j else TEA,1,34)
	for i in 14:
		var handle := func(t: float) -> Vector3:
			return tr*Vector3(0.222*cos(t),0.212+0.194*sin(t),0)
		s.stick(handle.call(i*PI/14),handle.call((i+1)*PI/14),0.048,MOCHA if i in [0,1,12,13] else SILK,9)
	s.ball(tr*Vector3(0.25,0.271,0),0.089,EMERALD,14,8)
	for k in 2:
		s.stick(tr*Vector3(0.26,0.24,0),tr*Vector3(0.58,0.183,0.12-0.28*k),0.034,SILK)
	return s


func _face() -> void:
	var open := Shape.new()
	var hurt := Shape.new()
	var cheeks := Shape.new()
	for d: float in [-1,1]:
		var p := Vector3(d*0.299,0.496,0.735)
		open.ball(p,0.142,INK,20,12)
		open.ball(p+Vector3(-0.035,0.062,0.119),0.047,DEW)
		open.ball(p+Vector3(0.043,-0.02,0.132),0.021,DEW)
		for up: float in [-1,1]:
			hurt.stick(p+Vector3(-0.089*d,0,0.045),p+Vector3(0.117*d,up*0.101,0),0.031,INK,9)
		var cheek := Props._at(0,0.357,0,d*0.604)
		cheek.basis = cheek.basis.scaled_local(Vector3(1.32,0.63,1))
		cheeks.lathe(cheek.translated_local(Vector3(0,0,0.778)),PackedVector2Array([
			Vector2(0,-0.077),Vector2(0.089,-0.049),Vector2(0.113,0),Vector2(0.091,0.052),Vector2(0,0.077)]),PEACH,16,true)
		cheeks.ball(Vector3(d*0.785,0.47,0.0),0.154,EMERALD)
		for i in 6:
			var smile := func(k: float) -> Vector3:
				return Vector3(d*k*0.11,0.421-0.051*sin(PI*k),0.801)
			cheeks.stick(smile.call(i/6.0),smile.call((i+1)/6.0),0.019,INK)
	cheeks.ball(Vector3(0.051,0.339,0.784),0.051,SILK)
	_piece(features,cheeks)
	eyes = _piece(features,open)
	squint = _piece(features,hurt)


func _dizzy() -> void:
	var s := Shape.new()
	var star := PackedVector2Array()
	for i in 10:
		star.append(Vector2.from_angle(i*TAU/10)*(0.178 if i%2==0 else 0.079))
	var points := Geometry2D.triangulate_polygon(star)
	for side: float in [-1,1]:
		for k in points:
			var q := star[k]
			s._corner(Vector3(q.x,q.y,0),Vector3.BACK*side,Color("ffb523",Shape.GLOW))
		points.reverse()
	for i in 3:
		stars.append(_piece(real,s))
	var knots := Shape.new()
	for i in 3:
		var p := Vector3(-0.48+0.053*i,0.171+0.136*i,0.89)
		knots.ball(p,0.199-0.027*i,TEA if i<2 else PEACH,16,10)
	knots.stick(Vector3(-0.524,0.46,1.02),Vector3(-0.283,0.524,0.99),0.039,Props.MILK)
	bumps = _piece(cap,knots)


func build(paint: ShaderMaterial,seats: int) -> void:
	solid = paint
	wet.shader = preload("submerged.gdshader")
	add_child(real)
	real.add_child(features)
	var food := Props.new()
	var bowl := _bamboo()
	var blank := bowl.mesh()
	var cover := _cover().mesh()
	for i in 2:
		var empty := EmptyBasket.new()
		add_child(empty)
		empties.append(empty)
		_part_mesh(empty,blank,empty.edge)
		empty.cap = _part_mesh(empty,cover,empty.edge)
		empty.cap.position = Vector3(0,0.88,-0.74)
	for j in 5:
		var a := j*TAU/5
		food._bun(bowl,Props._at(0.453*cos(a),0.71,0.453*sin(a)),0.209,a)
	_piece(real,bowl,edge)
	cap = _part_mesh(real,cover,edge)
	cap.position = Vector3(0,0.88,-0.74)
	_face()
	_dizzy()
	var mitt := Shape.new()
	mitt.ball(Vector3.ZERO,0.174,Props.MILK,16,10)
	mitt.ball(Vector3(-0.112,0.091,0.03),0.086,Props.MILK)
	mitt.tube(Props._at(0,-0.18,0),0.138,0.151,0.092,SILK,16)
	glove = _piece(features,mitt)
	_piece(features,mitt).position = Vector3(-0.861,0.43,0.19)
	var bun := Shape.new()
	food._bun(bun,Transform3D.IDENTITY,0.283,0)
	bun.lathe(Transform3D.IDENTITY,PackedVector2Array([Vector2(0,-0.037),Vector2(0.183,-0.029),
		Vector2(0.242,0.001),Vector2(0.25,0.022)]),Color("f6ddb4",Shape.CLOTH),18,true)
	bait = _piece(real,bun)
	for i in 5:
		breakfast.append(_piece(self,bun))
	if seats>1:
		_stamps(seats)


func _stamps(seats: int) -> void:
	# One lacquer setting per player. The empty seats keep their coloured rims.
	var settings := Shape.new()
	for i in seats:
		var x := (i-(seats-1)*0.5)*0.355
		var at := Props._at(x,0,0)
		settings.tube(at,0.179,0.173,0.047,Props.TAR,20)
		settings.tube(at.translated_local(Vector3.UP*0.048),0.153,0.15,0.022,Color(Mark.PAINT[i],Shape.GLAZE),20)
		settings.tube(at.translated_local(Vector3.UP*0.071),0.105,0.103,0.014,INK,20)
	rack = Models.part(settings.mesh(),solid)
	rack.rotation.x = PI*0.5-deg_to_rad(42.0)
	rack.layers = 2
	rack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rack)
	for i in seats:
		var x := (i-(seats-1)*0.5)*0.355
		var jewel := Models.part(Models.ball(0.133),Models.paint(Mark.PAINT[i],0.22,1.33),Vector3(x,0.097,0))
		var glint := Models.part(Models.ball(0.046),Models.paint(Color.WHITE,0.15,1.3),Vector3(-0.029,0.111,-0.041))
		jewel.layers = 2
		glint.layers = 2
		jewel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jewel.add_child(glint)
		rack.add_child(jewel)
		lit.append(jewel)


func _reach(t: T,p: Vector2) -> int:
	for f in t.fighters:
		if f.state==T.Fighter.State.DODGE or not t.hunt.needs(f.slot):
			continue
		var run := f.run
		var action := f.grown(f.weapon.step_action(f.weapon.combo_index,0)) if not run else run.def
		var clock := run.clock if run else 0
		var aim := f.aim if clock<action.first_open() else f.facing
		for strike in action.strikes:
			if clock<strike.close_tick and T.WeaponPath.touches(f.global_position,aim,strike,
					T.WeaponPath.phase(strike,clock),1.0,T.point(p),T.Chase.RADIUS):
				return Edge.NEAR
	return Edge.FAR


func show_hunt(t: T) -> void:
	visible = t.phase==T.PLAY
	if not visible:
		return
	var h := t.hunt
	var elapsed := h.elapsed()
	var time := t.ticks*T.DT
	var finale := h.finale()
	var up := h.height()
	# Tuck both mittens and the face away during the blind crossing, then peek.
	var peek_out := smoothstep(-13,18,elapsed) if not h.decoys.is_empty() else 1.0
	if elapsed>T.Chase.RISE:
		peek_out = smoothstep(0.06,0.59,up)
	features.visible = peek_out>0.01
	features.scale = Vector3(0.57+0.43*peek_out,1.0,0.74+0.26*peek_out)
	var hurt := h.clock-h.caught if h.caught>=0 else 999
	var pulse := h.clock-h.touched if h.touched>=0 else 999
	var bonk := sin(0.30*pulse)*exp(-0.084*pulse)*(1.0 if h.caught>=0 else 0.46)
	var wobble := sin(6.3*time)
	var big := up if finale else 0.0
	var swell := 1.0+0.79*big+0.077*up*wobble
	var size := lerpf(0.66,1.0,up)*swell
	var stretch := 1.0-0.42*bonk+0.18*sin(PI*up)
	real.scale = Vector3(1/sqrt(stretch),stretch,1/sqrt(stretch))*size
	real.position = Vector3(h.pos.x,lerpf(-1.33,-0.047,up)+0.07*wobble*up,h.pos.y-0.83*(1-up))
	real.rotation = Vector3(-0.38+0.09*wobble,0.22*sin(3.7*time),0.095*sin(5.7*time)+bonk*0.36)
	var reach := smoothstep(T.Chase.RISE,T.Chase.RISE+h.base_window(),elapsed) if not finale else 0.0
	var peek := 0.21+0.13*sin(9.0*time)+0.29*sin(PI*reach)
	cap.rotation.x = -maxf(0.0,up*(peek+0.76*absf(bonk)+0.26*big))
	cap.rotation.z = 0.052*sin(time*6.0)+bonk*0.22
	eyes.visible = hurt>T.Chase.STUN and pulse>6 and (not finale or h.rank()==0)
	eyes.scale.y = 1.0-0.9*smoothstep(0.977,1,sin(time*4.1))
	eyes.position.y = 0.49*(1.0-eyes.scale.y)
	squint.visible = not eyes.visible
	glove.position = Vector3(0.86+0.18*sin(PI*reach),0.52+0.45*reach+0.06*wobble,0.18+0.19*reach)
	bait.visible = not finale and elapsed>=10
	bait.position = glove.position+Vector3(0,0.07,0.03)
	if hurt<40:
		var arc := hurt/40.0
		bait.position += Vector3(0.32*arc,1.14*sin(PI*arc),0.41*arc)
		bait.scale = Vector3.ONE*maxf(0.001,1.0-arc*arc)
	else:
		bait.scale = Vector3.ONE*maxf(0.001,up if h.caught<0 else 0.0)
	for i in stars.size():
		var a := time*3.83+i*TAU/3
		stars[i].visible = (finale and elapsed>24 and h.rank()>0) or hurt<T.Chase.STUN+6
		stars[i].position = Vector3(0.92*cos(a),1.77+0.12*wobble,0.64*sin(a))
		stars[i].rotation = Vector3(-0.35,0,time*1.28+i)
	bumps.visible = finale and h.rank()>0
	edge.set_edge(_reach(t,h.pos) if h.open() else Edge.NONE)
	if rack:
		rack.visible = (h.open() and h.hands!=0) or hurt<17
		rack.position = Vector3(h.pos.x,2.04+0.044*wobble,h.pos.y)
		rack.scale = Vector3.ONE*maxf(0.01,1.0-smoothstep(7,17,hurt)) if hurt<20 else Vector3.ONE
		for i in lit.size():
			lit[i].visible = not h.needs(i)
	for i in empties.size():
		var empty := empties[i]
		empty.visible = i<h.decoys.size()
		if not empty.visible: continue
		var d := h.decoys[i]
		var p := d.pos
		var rise := h.height(i+1)
		var tilt := sin(PI*clampf((h.clock-d.fooled)/49.0,0,1)) if d.fooled>=0 else 0.0
		var surface := lerpf(-1.33,-0.047,rise)+0.07*wobble*rise
		# Separate submerged meshes along the camera axis at crossings.
		var dive := (1.0-rise)*0.18*(i+1)
		empty.position = Vector3(p.x,surface-dive,p.y-0.83*(1-rise)-dive/tan(deg_to_rad(42.0)))
		empty.rotation = Vector3(-0.38+0.09*wobble+tilt*0.59,0.22*sin(3.7*time),0.095*sin(5.7*time))
		var show := smoothstep(0,14,h.clock) if d.entering else 1.0
		if d.fooled>=0:
			show *= 1.0-smoothstep(40,58,h.clock-d.fooled)
		elif h.turn==T.Chase.ROUNDS-1:
			var fall := hurt-T.Chase.STUN if h.caught>=0 else elapsed-T.Chase.RISE-h.window
			show *= 1.0-smoothstep(20,T.Chase.FALL,fall)
		empty.scale = Vector3.ONE*maxf(0.001,show*lerpf(0.66,1,rise)*(1.0+0.077*rise*wobble))
		empty.cap.rotation.x = -rise*(0.085+0.071*sin(9.0*time+i)+1.02*tilt)
		empty.edge.set_edge(_reach(t,p) if h.available(i+1) else Edge.NONE)
	for i in breakfast.size():
		var bun := breakfast[i]
		var progress := clampf((elapsed-67-6*i)/53.0,0,1)
		bun.visible = finale and progress>0 and h.rank()>0
		if bun.visible:
			var end := Vector3.RIGHT.rotated(Vector3.UP,-0.31-i*0.63)*2.49
			bun.position = Vector3.UP*(1.86*(1-progress)+1.58*sin(PI*progress))+end*progress
			bun.rotation.x = TAU*progress
			bun.scale = Vector3.ONE*maxf(0.001,1.26-1.26*smoothstep(148,183,elapsed))
