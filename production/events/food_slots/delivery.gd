extends Node3D
const Room = preload("encounter.gd")
const E = preload("enamel.gd")
const C = E.C
const F = E.F
const M = Room.M
const WARNING = preload("warning.gdshader")
const Bonbon = preload("bonbon.gd")
const Burst = preload("burst.gd")
var danger := ShaderMaterial.new()
var ring := MeshInstance3D.new()
var bad: Node3D
var good: Bonbon
var chute: Node3D
var spark: Node3D
var helpers := {}
var coins: Array[Node3D] = []
var payment: Node3D
var _from := Vector3.ZERO
var bursts := []
var _rain := -1
var _count := 0


func build() -> void:
	rotation.y = Room.PartyFrame.YAW
	danger.shader = WARNING
	var floor_mark := PlaneMesh.new()
	floor_mark.size = Vector2.ONE*Room.DANGER*2.0
	ring.mesh = floor_mark
	ring.material_override = danger
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	bad = _bad_bomb()
	good = Bonbon.new()
	add_child(good)
	good.build()
	var f := F.new()
	for i in 12:
		var a := TAU*i/12
		var b := TAU*(i+1)/12
		var color := E.red if i%2 == 0 else E.milk
		var u := Vector3(cos(a),0,sin(a))
		var v := Vector3(cos(b),0,sin(b))
		var prev := Vector3.UP*2.04
		var other := prev
		for k in range(1,6):
			var angle := k*0.27
			var base := Vector3.UP*(1.584+0.456*cos(angle))
			var left := base+u*0.727*sin(angle)
			var right := base+v*0.727*sin(angle)
			if k == 1:
				f.face([prev,left,right],Vector3.UP,color)
			else:
				f.face([prev,left,right,other],u+v+Vector3.UP,color)
			prev = left
			other = right
		f.ball(Transform3D(Basis.IDENTITY,(prev+other)*0.5),Vector3(0.197,0.115,0.197),color,10)
		if i%2 == 0:
			f.bar(prev,u*0.321+Vector3.UP*0.232,Vector2.ONE*0.013,E.glaze)
	chute = E.attach(good,f)
	var coin := F.new()
	E.disc(coin,E.at(0,0,-0.029),0.127,0.058,E.gold,16)
	E.disc(coin,E.at(0,0,0.029),0.092,0.009,E.brass,16)
	E.plate(coin,E.at(0,0,0.04),0.04,0.115,0.018,0.018,E.butter)
	var first := E.attach(self,coin)
	first.visible = false
	coins.append(first)
	payment = first.duplicate() as Node3D
	add_child(payment)
	for i in 29:
		var node := first.duplicate() as Node3D
		add_child(node)
		coins.append(node)


func _bad_bomb() -> Node3D:
	var f := F.new()
	var edge := C.lamp(Color("ff481e"),2.25)
	f.ball(E.at(),Vector3(0.353,0.346,0.339),C.stone,26)
	f.tube(E.at(0,-0.082,0),0.362,0.362,0.106,E.ruby,24,0.017)
	f.tube(E.at(0,-0.048,0),0.369,0.369,0.031,edge,24)
	E.plate(f,E.at(0,0.02,0.249),0.592,0.326,0.156,0.095,E.red)
	E.plate(f,E.at(0,0.02,0.336),0.532,0.274,0.132,0.036,C.black)
	for side: float in [-1,1]:
		var eye := E.at(side*0.109,0.043,0.374)
		E.plate(f,eye.rotated_local(Vector3.BACK,side*0.48),0.145,0.052,0.021,0.025,edge)
		f.ball(E.at(0.324*side,0.089,0.028),Vector3(0.074,0.092,0.093),E.brass)
	f.tube(E.at(0,0.289,0),0.151,0.139,0.093,E.brass,18,0.021)
	var last := Vector3(0,0.349,0)
	for i in 7:
		var point := Vector3(i*i*0.005,0.391+i*0.058-i*i*0.006,0.024)
		f.bar(last,point,Vector2.ONE*0.055,E.cocoa if i%2 else E.red)
		last = point
	for side: float in [-1,1]:
		f.bar(Vector3(0.27*side,0.131,0.166),Vector3(0.176*side,0.211,0.204),Vector2.ONE*0.034,edge)
		f.bar(Vector3(0.176*side,0.211,0.204),Vector3(0.202*side,0.283,0.094),Vector2.ONE*0.035,edge)
	var node := E.attach(self,f)
	var flame := F.new()
	for i in 5:
		E.plate(flame,E.at().rotated_local(Vector3.BACK,i*PI/5),0.291,0.025,0.009,0.021,E.butter)
	spark = E.attach(node,flame,E.at(0.184,0.534,0.032))
	return node


func present(w: Room) -> void:
	for e in w.events:
		if e.kind in [&"detonate",&"puff"]:
			var friendly: bool = e.kind == &"puff"
			var blast := Burst.new()
			add_child(blast)
			blast.setup(e.at,e.get("way",Vector3.ZERO),Room.Pet.BLAST_RADIUS if friendly else Room.DANGER,friendly)
			bursts.append(blast)
		elif e.kind == &"receipt" and not w.trial and w.m.refund():
			_rain = 0
			_count = w.m.refund()
		elif e.kind == &"pull":
			_from = to_local(w.payer.global_position)+Vector3.UP*1.11
	for burst: Burst in bursts.duplicate():
		if burst.advance():
			bursts.erase(burst)
			burst.queue_free()
	_money(w)
	var pos := to_local(w.mark)
	ring.visible = w.phase == Room.FUSE
	bad.visible = ring.visible
	good.visible = w.phase == Room.CHUTE
	if ring.visible:
		var t := float(w.age)/Room.FUSE_TICKS
		ring.position = pos+Vector3.UP*0.023
		danger.set_shader_parameter("progress",t)
		var drop := 1.0-pow(minf(1,t*2.6),2.0)
		var bounce := maxf(0,sin((t-0.385)*20.0))*exp(-maxf(0,t-0.385)*10.0)
		bad.position = pos+Vector3.UP*(0.39+drop*3.22+0.341*bounce)
		bad.rotation.z = sin(t*49)*0.118
		bad.scale = Vector3.ONE*(1.0+0.19*t*sin(t*42))
		spark.rotation.z = t*21.0
		spark.scale = Vector3.ONE*(1.2+0.44*sin(t*97))
	if good.visible:
		var t := float(w.age)/Room.DROP_TICKS
		good.position = pos+Vector3(0.22*sin(t*TAU),Bonbon.HEIGHT+2.82*(1-t),0)
		good.rotation.z = 0.125*cos(t*TAU)
		good.pose(w.ticks)
		var open := maxf(0.001,smoothstep(0,0.16,t)*(1.0-smoothstep(0.84,0.99,t)))
		chute.scale = Vector3(open,sqrt(open),open)
		chute.position.y = (1.0-sqrt(open))*1.85
	for pet: Room.Pet in w.pets.values():
		if not helpers.has(pet):
			var node := Bonbon.new()
			add_child(node)
			node.build()
			helpers[pet] = node
		helpers[pet].pose(w.ticks,pet)


func _money(w: Room) -> void:
	payment.visible = not w.trial and w.phase == Room.SPIN and w.age < 18
	if payment.visible:
		var p := smoothstep(0,13,w.age)
		var insert := smoothstep(13,18,w.age)
		payment.position = _from.lerp(Vector3(0.754,0.872,1.493),p)+Vector3.UP*0.56*sin(PI*p)-Vector3.BACK*0.303*insert
		payment.rotation.y = 2.5*PI*p
		payment.scale = Vector3.ONE*(1.0-0.19*p)
	if _rain < 0:
		return
	for i in _count:
		var node := coins[i]
		var p := (_rain-i*(1.43 if _count == 30 else 4.0))/(44.0 if _count == 30 else 25.0)
		node.visible = p > 0 and p < 1
		if node.visible:
			var arc := 4*p*(1-p)
			var start := Vector3(0.75,0.629,1.384)
			var travel := to_local(w.payer.global_position)+Vector3.UP*0.87
			var fling := Vector3(1.67*sin(i*7.1),2.19+1.45*sin(i*4.1),0.71)
			node.position = start.lerp(travel,p)+arc*fling*(1.0 if _count == 30 else 0.37)
			node.rotation = Vector3(p*12.5+i,p*7.74,i)
	_rain += 1
	if _rain > 89:
		_rain = -1
