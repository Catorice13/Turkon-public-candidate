extends Node3D
const Counter = preload("counter.gd")
const W = Counter.W
const E = Counter.E
const F = E.F
const C = E.C
var trays: Array[MeshInstance3D] = []
var tickets: Array[MeshInstance3D] = []
var gloves: Array[MeshInstance3D] = []
var checks: Array[MeshInstance3D] = []
var sparks: Array[MeshInstance3D] = []
var gift: MeshInstance3D
var gift_light := OmniLight3D.new()
var stars: Array[MeshInstance3D] = []
var extras: Array[MeshInstance3D] = []


func build(w: W) -> void:
	rotation.y = W.PartyFrame.YAW
	var hands := _hand()
	var ticket := _ticket()
	var check := F.new()
	check.bar(Vector3(-0.35,0,0),Vector3(-0.093,-0.226,0),Vector2(0.105,0.133),E.mint,0.039)
	check.bar(Vector3(-0.135,-0.226,0),Vector3(0.368,0.274,0),Vector2(0.105,0.133),E.mint,0.039)
	var spark := F.new()
	for i in 4:
		var a := E.at().rotated_local(Vector3.BACK,PI*i*0.5)
		spark.face([a*Vector3(-0.049,0,0),a*Vector3(0,0.21,0),a*Vector3(0.049,0,0)],Vector3.BACK,E.butter)
	var meals := {}
	for i in w.card.ports:
		gloves.append(E.attach(self,hands))
		checks.append(E.attach(self,check))
	for d in w.dishes:
		if not meals.has(d.food):
			meals[d.food] = _tray(d.food)
		trays.append(E.attach(self,meals[d.food]))
		tickets.append(E.attach(self,ticket))
	for i in 10:
		sparks.append(E.attach(self,spark))
	var box := F.new()
	box.box(E.at(),Vector3(1.02,0.68,0.8),E.red,0.069)
	box.box(E.at(0,0.61,0),Vector3(1.11,0.18,0.89),E.ruby,0.046)
	box.box(E.at(0,0.663,0),Vector3(1.12,0.16,0.9),E.berry,0.042)
	box.box(E.at(0,0,0),Vector3(0.18,0.83,0.916),E.gold,0.02)
	box.box(E.at(0,0.81,0),Vector3(1.105,0.026,0.16),E.gold)
	for side: float in [-1,1]:
		box.ball(E.at(side*0.177,0.94,0).rotated_local(Vector3.BACK,side*0.41),Vector3(0.204,0.118,0.092),E.gold)
	box.ball(E.at(0,0.9,0),Vector3.ONE*0.117,E.butter)
	gift = E.attach(self,box)
	for i in 3:
		stars.append(E.attach(gift,spark))
	var token := F.new()
	E.disc(token,E.at(),0.205,0.073,E.brass,32)
	E.disc(token,E.at(0,0,0.069),0.174,0.018,E.gold,32)
	E.plate(token,E.at(0,0,0.087).rotated_local(Vector3.BACK,PI/4),0.148,0.148,0.018,0.014,E.butter)
	for i in 2:
		extras.append(E.attach(gift,token))
	add_child(gift_light)
	gift_light.position = Vector3(0,1.4,W.PAD)
	gift_light.light_color = Color("ffbd52")
	gift_light.omni_range = 3.25


func _tray(kind: int) -> F:
	var f := F.new()
	var rim: int = [0,1,2,3,0,2][kind]
	var shade := C.new(Counter.TINT[rim],0.19,0.12,0.2)
	f.tube(E.at(),0.446,0.575,0.108,shade,40,0.016)
	f.tube(E.at(0,0.1,0),0.573,0.569,0.025,E.milk,40,0.009)
	f.tube(E.at(0,0.121,0),0.505,0.5,0.024,E.glaze,40,0.01)
	if kind == 0:
		f.tube(E.at(0,0.143,0),0.2,0.095,0.188,E.brass,24)
		f.tube(E.at(0,0.314,0),0.121,0.137,0.054,E.ruby,24)
	if kind == 4:
		_cupcake(f)
	elif kind == 5:
		_soda(f)
	else:
		var height: float = [0.61,0.514,0.514,0.622][kind]
		E.badge(f,E.at(0,height,0).scaled_local(Vector3.ONE*1.23),Counter.BADGES[kind])
	return f


func _cupcake(f: F) -> void:
	f.tube(E.at(0,0.145,0),0.182,0.268,0.32,E.berry,24)
	for i in 14:
		var rib := E.at().rotated_local(Vector3.UP,i*TAU/14.0)
		f.bar(rib*Vector3(0,0.16,0.18),rib*Vector3(0,0.46,0.265),Vector2(0.041,0.022),E.pink)
	f.ball(E.at(0,0.466,0),Vector3(0.276,0.125,0.276),E.brass)
	for i in 3:
		var r := 0.28-i*0.055
		f.ball(E.at(0,0.55+i*0.116,0),Vector3(r,0.135,r),E.pink if i == 1 else E.milk)
	for side: float in [-1,1]:
		var wafer := E.at(0.066*side,0.72,-0.04).rotated_local(Vector3.BACK,-0.46*side)
		f.tube(wafer,0.045,0.045,0.365,E.gold,12)
		for i in 3:
			f.tube(wafer*E.at(0,0.165+i*0.077,0),0.046,0.046,0.032,E.cocoa,12)
	f.ball(E.at(0,0.831,0.116),Vector3.ONE*0.081,E.berry)


func _soda(f: F) -> void:
	var orange := C.new(Color("f88c22"),0.18,0.04,0.31)
	var lime := C.new(Color("a8dc24"),0.42,0.0,0.46)
	var grape := C.new(Color("7729b3"),0.38,0.0,0.32)
	f.tube(E.at(0,0.145,0),0.186,0.251,0.581,orange,24,0.016)
	f.tube(E.at(0,0.676,0),0.277,0.277,0.079,lime,24,0.014)
	f.ball(E.at(0,0.744,0),Vector3(0.246,0.111,0.246),E.milk)
	for side: float in [-1,1]:
		var straw := E.at(side*0.073,0.744,0).rotated_local(Vector3.BACK,-side*0.25)
		f.tube(straw,0.036,0.036,0.311,grape,12)
	var wheel := E.at(-0.111,0.481,0.209).rotated_local(Vector3.RIGHT,-0.25)
	E.disc(f,wheel,0.188,0.042,E.gold)
	E.disc(f,wheel*E.at(0,0,0.041),0.159,0.012,E.milk)
	E.disc(f,wheel*E.at(0,0,0.052),0.14,0.011,orange)
	for i in 3:
		E.plate(f,(wheel*E.at(0,0,0.064)).rotated_local(Vector3.BACK,i*PI/3),0.294,0.019,0.009,0.01,E.milk)


func _hand() -> F:
	var f := F.new()
	var glove := C.new(Color("fffbef"),0.47,0.0,0.38)
	var crease := C.new(Color("c0b9aa"),0.49)
	f.box(E.at(0,-0.14,-0.98),Vector3(0.34,0.29,1.74),C.dark_steel,0.09)
	for j in 9:
		E.disc(f,E.at(0,0,-1.63+j*0.16),0.206,0.048,C.steel)
	E.disc(f,E.at(0,0,-0.51),0.283,0.211,E.red)
	E.disc(f,E.at(0,0,-0.338),0.299,0.084,E.gold)
	f.ball(E.at(0,0,-0.225),Vector3(0.35,0.274,0.155),glove)
	f.ball(E.at(0,0.079,0.034),Vector3(0.397,0.36,0.227),glove,24)
	for i in 4:
		var x := (i-1.5)*0.208
		var knuckle := E.at(x,0.443-absf(x)*0.26,0.028).rotated_local(Vector3.BACK,-x*0.81)
		f.ball(knuckle,Vector3(0.108,0.316-absf(x)*0.24,0.139),glove,18)
		f.ball(knuckle*E.at(0,-0.091,0.111),Vector3(0.065,0.017,0.021),crease,10)
	f.ball(E.at(-0.403,0.093,0.14).rotated_local(Vector3.BACK,0.91),Vector3(0.137,0.295,0.154),glove)
	for i in 2:
		f.ball(E.at(0.022,0.077+i*0.06,0.248).rotated_local(Vector3.BACK,0.24),Vector3(0.127,0.017,0.019),crease,10)
	return f


func _ticket() -> F:
	var f := F.new()
	E.plate(f,E.at(),0.592,0.91,0.018,0.021,E.milk)
	for i in 9:
		f.box(E.at(i*0.062-0.249,-0.49,0),Vector3(0.047,0.077,0.018),E.milk)
	for i in 4:
		E.plate(f,E.at(-0.039 if i%2 else 0,-0.201-i*0.057,0.023),0.333 if i%2 else 0.437,0.021,0.008,0.014,E.ink)
	var stamp := E.at(0,0.137,0.028).rotated_local(Vector3.BACK,-0.22)
	E.disc(f,stamp,0.239,0.012,E.red,32)
	E.disc(f,stamp*E.at(0,0,0.011),0.207,0.012,E.milk,32)
	f.words("退",0.334,stamp*E.at(0,0,0.041),E.red,E.ruby,0.02)
	return f


func present(w: W) -> void:
	for i in gloves.size():
		gloves[i].hide()
		checks[i].hide()
	for d in w.dishes:
		var tray := trays[d.id]
		tray.visible = d.state in [W.BELT,W.SENT]
		tickets[d.id].hide()
		if d.state == W.BELT:
			_moving(tray,d,w)
		elif d.state == W.SENT:
			_deliver(tray,d,w.ticks-d.sent,w.card.window_x(d.gate))
	_reward(w)


func _moving(tray: MeshInstance3D,d: W.Dish,w: W) -> void:
	var t := w.ticks
	var p := d.pos
	var bump := maxf(0,1.0-(t-d.bumped)/21.0)
	var rock := sin(t*0.155+d.id)*0.019+sin((t-d.bumped)*0.55)*bump*0.32
	tray.position = Vector3(p.x,Counter.TOP+0.089*bump,p.y)
	tray.rotation = Vector3(0,sin(t*0.072)*0.12,rock)
	tray.scale = Vector3.ONE


func _deliver(tray: MeshInstance3D,d: W.Dish,t: int,x: float) -> void:
	var q := clampf(t/float(W.ARRIVE),0,1)
	var slide := 1.0-pow(1.0-q,2)
	tray.position = Vector3(lerpf(d.pos.x,x,slide),Counter.TOP+0.2*sin(PI*q),-1.68*slide)
	tray.rotation = Vector3(0.16*sin(TAU*q),q*TAU,0.0)
	tray.scale = Vector3.ONE
	if t < W.ARRIVE:
		return
	if d.correct:
		var gone := smoothstep(W.ARRIVE,W.ARRIVE+13,t)
		tray.scale = Vector3.ONE*maxf(0.001,1.0-gone)
		tray.position.z -= gone*0.56
		tray.visible = gone < 1.0
		var check := checks[d.gate]
		check.visible = t < 72
		check.position = Vector3(x,1.42+gone*0.16,-1.018)
		check.scale = Vector3.ONE*maxf(0.001,(gone+0.29*sin(PI*gone))*(1.0-smoothstep(58,72,t)))
		return
	var punch := smoothstep(30,44,t)-smoothstep(60,77,t)
	var hand := gloves[d.gate]
	hand.visible = t >= 27 and t < 77
	hand.position = Vector3(x+0.133*punch,1.19+0.16*punch,-2.97+2.55*punch)
	hand.rotation = Vector3(-0.49*punch,0.09,0.12+0.11*sin(0.34*t))
	var shove := clampf((t-W.RETURN)/24.0,0.0,1.0)
	var sweep := 1.0-pow(1.0-shove,2.6)
	var retreat := smoothstep(57,74,t)
	tray.position = Vector3(x+0.89*sweep,Counter.TOP+0.36*sin(shove*PI)-0.69*retreat,-1.68+sweep*2.48)
	tray.scale = Vector3.ONE*maxf(0.001,1.0-retreat)
	tray.rotation = Vector3(0.2*sin(TAU*shove),-shove*TAU*1.3,-shove*0.46)
	tray.visible = t < 74
	var slip := tickets[d.id]
	slip.visible = t >= W.RETURN
	slip.position = Vector3(x-0.94*sweep,1.12+1.42*sin(PI*shove*0.65)-0.96*retreat,-1.14+2.0*sweep)
	slip.rotation = Vector3(-0.57,0.29*sin(t*0.43),0.24+sin(t*0.33)*0.19)
	slip.scale = Vector3.ONE*maxf(0.001,1.38*smoothstep(0,0.39,shove)*(1.0-smoothstep(68,78,t)))


func _reward(w: W) -> void:
	gift.visible = w.phase >= W.RESULT and w.tier() > 0
	gift_light.visible = gift.visible
	for s in sparks:
		s.hide()
	if not gift.visible:
		return
	var t := w.age
	var collecting := w.phase == W.TAKEN
	var up := 1.0 if collecting else smoothstep(8,38,t)
	var out := smoothstep(0,27,t) if collecting else 0.0
	gift.position = Vector3(0,0.082+1.16*sin(PI*up)+0.041*sin(t*0.12)+out*1.66,W.PAD)
	gift.rotation = Vector3(0.0,(1.0-up+out)*TAU+0.16*sin(t*0.057),0.13*sin(PI*up*3))
	gift.scale = Vector3.ONE*maxf(0.001,up*(1.0-out)*(0.78+0.14*w.tier()))
	for i in 3:
		stars[i].visible = i < w.tier()
		stars[i].position = Vector3((i-(w.tier()-1)*0.5)*0.34,1.48+0.065*sin(t*0.1+i),0)
	for i in extras.size():
		extras[i].visible = i < w.bonus()
		extras[i].position = Vector3(0.722*(1-2*i),0.79+0.096*sin(t*0.091+i*PI),0.176)
		extras[i].rotation = Vector3(-0.44,0.43*sin(t*0.084+i),0)
	gift.visible = out < 1.0
	gift_light.light_energy = 2.16*up*(1.0-out)
	for i in sparks.size():
		var p := (t if collecting else t-22)/45.0-i*0.013
		if p <= 0.0 or p >= 1.0:
			continue
		var s := sparks[i]
		s.show()
		var a := i*2.4
		s.position = Vector3(cos(a)*p*2.2,0.86+sin(p*PI)*(1.1+0.63*sin(i*4)),W.PAD+sin(a)*p*1.86)
		s.rotation = Vector3(-0.47,0,a+p*PI)
		s.scale = Vector3.ONE*sin(p*PI)
