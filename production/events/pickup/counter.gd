extends Node3D
## The back straight runs inside the kitchen. Only its two curved ends emerge.
const W = preload("service.gd")
const E = preload("../food_slots/enamel.gd")
const F = E.F
const C = E.C
const Light = preload("../../mall_room/view/light.gd")
const Court = preload("../../mall_room/view/food_court.gd")
const Dining = preload("../../mall_room/view/dining.gd")
const TILE = preload("../../mall_room/view/tile.gdshader")
const TINT := [Color("fc486d"),Color("ff8b22"),Color("06b3a4"),Color("987aff")]
const DARK := [Color("91264b"),Color("a33b19"),Color("006264"),Color("513266")]
const BADGES := [0,1,2,E.CHOCOLATE]
const TOP := 0.72
var card: W.Card
var lamps: Array[MeshInstance3D] = []
var blips: Array[MeshInstance3D] = []
var flaps: Array[MeshInstance3D] = []
var washes: Array[OmniLight3D] = []
var belt := MultiMesh.new()
var bell: MeshInstance3D
var board: MeshInstance3D
var tally: MeshInstance3D
var digits: Array[MeshInstance3D] = []
var chasers: Array[MeshInstance3D] = []
var beacons: Array[MeshInstance3D] = []
var motors: Array[OmniLight3D] = []


func build(order: W.Card) -> void:
	card = order
	rotation.y = W.PartyFrame.YAW
	get_parent().add_child(Light.new())
	_mall()
	var f := F.new()
	_header(f)
	_track(f)
	for i in card.ports:
		_port(f,i)
	board = E.attach(self,f)
	_pad()
	_tally()


func _light(at: Vector3,tint: Color,power: float,reach: float) -> OmniLight3D:
	var bulb := OmniLight3D.new()
	bulb.position = at
	bulb.omni_range = reach
	bulb.light_color = tint
	bulb.light_energy = power
	bulb.light_specular = 0.27
	add_child(bulb)
	return bulb


func _mall() -> void:
	var tiles := F.new()
	tiles.face([Vector3(-25,0,-8),Vector3(25,0,-8),Vector3(25,0,32),Vector3(-25,0,32)],Vector3.UP,C.white)
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = TILE
	E.attach(self,tiles).material_override = floor_mat
	var f := F.new()
	f.box(E.at(0,0,-5.05),Vector3(52,13,0.26),E.ink)
	f.box(E.at(0,0,-3.82),Vector3(11.5,7.6,1.86),C.new(Color("163541")))
	for i in 66:
		f.box(E.at((i-32.5)*0.17,1,-2.85),Vector3(0.085,6,0.16),E.ink,0.026)
	for side: float in [-1,1]:
		var neighbor := Court.new()
		var kind := Court.SODA if side < 0 else Court.COCOA
		neighbor.build(kind,1)
		var place := E.at(side*7.68,0,-2.55)
		for part: F in [neighbor.f,neighbor.letters,neighbor.motion,neighbor.glass]:
			if not part.empty():
				E.attach(self,part,place.translated_local(neighbor.pivot) if part == neighbor.motion else place,part == neighbor.glass)
		_light(Vector3(side*7.6,2.32,-1.72),Court.LIGHT[kind],1.86,4.6)
		f.box(E.at(side*5.56,0,-2.29),Vector3(0.34,5.65,0.82),C.dark_steel,0.08)
		f.box(E.at(side*5.56,0,-1.87),Vector3(0.058,5.65,0.05),C.warm)
		for i in 2:
			f.box(E.at(side*(9.94+i*5.1),0,-3.09),Vector3(5.1,8,0.55),C.stone)
		Dining.planter(f,E.at(side*7.69,0,1.54).rotated_local(Vector3.UP,-side*0.31))
		for i in 3:
			var p := E.at(side*7.15,0,2.85+i*1.65)
			f.tube(p,0.23,0.196,0.058,C.steel,24,0.02)
			f.tube(p,0.045,0.036,0.89,C.steel)
			f.tube(p*E.at(0,0.84,0),0.086,0.086,0.18,E.ink,20,0.016)
			f.tube(p*E.at(0,1,0),0.088,0.084,0.03,E.brass)
			if i < 2:
				f.box(p*E.at(0,0.88,0.825),Vector3(0.034,0.083,1.65),E.ruby)
	f.box(E.at(0,4.27,-3.11),Vector3(38,2.47,1.46),C.stone)
	f.box(E.at(0,4.32,-2.34),Vector3(38,0.065,0.15),C.warm)
	E.attach(self,f)
	_light(Vector3(-1.6,4.62,3.15),Color("fff0dd"),2.35,8.1)


func _header(f: F) -> void:
	f.box(E.at(0,2.31,-2.01),Vector3(10.65,1.84,1.28),E.jade,0.14)
	E.plate(f,E.at(0,3.26,-1.46),10.82,1.97,0.46,0.18,E.brass)
	E.plate(f,E.at(0,3.26,-1.30),10.69,1.86,0.42,0.14,E.ink)
	E.plate(f,E.at(0,4.07,-1.15),3.1,0.95,0.46,0.16,E.brass)
	E.plate(f,E.at(0,4.07,-1.02),2.98,0.83,0.4,0.11,E.red)
	f.words("请取餐",0.611,E.at(0,4.08,-0.88),C.lamp(Color("fff3ce"),2.18),E.ruby,0.07)
	for side: float in [-1,1]:
		for j in 3:
			E.plate(f,E.at(side*(1.86-0.046*j),4.16-j*0.1,-1.15),0.47-j*0.095,0.043,0.02,0.052,E.butter)
	var glow := F.new()
	glow.ball(E.at(),Vector3(0.137,0.137,0.054),E.butter)
	for i in card.total:
		var index := i-(card.total-1)*0.5
		var j := absf(index)-0.5
		var x := signf(index)*(2.52+0.61*j if card.ports == 3 else 2.45+0.495*j)
		var p := E.at(x,3.93,-1.14)
		E.disc(f,p,0.192,0.06,E.brass)
		E.disc(f,p*E.at(0,0,0.05),0.158,0.05,C.black)
		E.disc(f,p*E.at(0,0,0.10),0.124,0.03,C.new(Color("68443b"),0.26))
		lamps.append(E.attach(self,glow,p*E.at(0,0,0.142)))
	for side: float in [-1,1]:
		for j in 2:
			var x := side*(5.12-0.11*j)
			E.plate(f,E.at(x,3.05,-1.14),0.06,0.77-0.2*j,0.03,0.046,E.mint)


func _port(f: F,i: int) -> void:
	var x := card.window_x(i)
	var compact := card.ports == 4
	var tone := C.new(TINT[i],0.26,0.15)
	var enamel := C.new(DARK[i],0.29,0.13)
	var strip := C.lamp(TINT[i].lerp(Color.WHITE,0.22),1.95)
	var p := E.at(x,0,0)
	# Service tunnel, steel sill and two returns in the lining.
	f.box(p*E.at(0,0,-2.66),Vector3(card.pitch,2.45,0.2),C.rubber)
	f.box(p*E.at(0,0,-1.69),Vector3(card.pitch-0.02,0.7,1.82),enamel,0.06)
	var post := card.pitch*0.5-1.055
	var ribs := 2 if compact else 5
	for side: float in [-1,1]:
		f.box(p*E.at(side*(1.055+post*0.5),0.65,-1.83),Vector3(post,1.87,1.47),enamel,0.068 if compact else 0.11)
		for j in ribs:
			f.box(p*E.at(side*(1.055+post*(j+1)/(ribs+1)),0.73,-1.09),Vector3(0.045,1.6,0.061),tone,0.02)
		f.box(p*E.at(side*1.044,0.77,-1.17),Vector3(0.083,1.58,0.15),E.brass,0.033)
		f.box(p*E.at(side*0.989,0.78,-1.161),Vector3(0.045,1.54,0.08),strip,0.02)
		f.box(p*E.at(side*W.GATE,0.715,-1.195),Vector3(0.075,0.092,1.23),C.steel,0.021)
		f.box(p*E.at(side*W.GATE,0.726,0),Vector3(0.067,0.015,1.18),strip)
	f.box(p*E.at(0,0.62,-1.45),Vector3(2.02,0.1,1.81),C.steel,0.021)
	for j in 9:
		f.box(p*E.at(0,0.723,-0.64-j*0.172),Vector3(1.63,0.036,0.149),C.dark_steel if j%2 else C.steel,0.014)
	f.box(p*E.at(0,2.27,-1.6),Vector3(2.14,0.08,0.29),C.warm)
	var shutter := F.new()
	for j in 9:
		shutter.box(E.at(0,-(j+1)*0.17,0),Vector3(1.94,0.172,0.087),C.new(Color("294052"),0.28,0.56),0.022)
	shutter.box(E.at(0,-1.52,0.05),Vector3(1.98,0.04,0.077),strip)
	flaps.append(E.attach(self,shutter,p*E.at(0,2.3,-1.32)))
	# The enamel food on the fascia is the same model as on its moving plate.
	var plaque := p*E.at(0,2.97,-1.15)
	var width := 2.5 if compact else 3.16
	var icon := plaque*E.at(-0.69 if compact else -0.87,0,0)
	var radius := 0.49 if compact else 0.589
	E.plate(f,plaque,width,1.145,0.28,0.13,tone)
	E.plate(f,plaque*E.at(0,0,0.119),width-0.12,1.036,0.25,0.077,enamel)
	E.disc(f,icon*E.at(0,0,0.191),radius,0.056,E.brass,48)
	E.disc(f,icon*E.at(0,0,0.24),radius-0.055,0.044,E.ink,48)
	E.badge(f,(icon*E.at(0,0,0.315)).scaled_local(Vector3.ONE*(1.05 if compact else 1.25)),BADGES[i])
	f.words(["甜筒","千层面","奶茶","巧克力"][i],0.411 if compact else 0.514,
			plaque*E.at(0.45 if compact else 0.56,0,0.24),C.lamp(Color("fff4de"),1.64),E.cocoa,0.056)
	var trim := F.new()
	E.plate(trim,E.at(),W.GATE*2,0.081,0.034,0.037,strip)
	blips.append(E.attach(self,trim,p*E.at(0,0.595,0.626)))
	washes.append(_light(Vector3(x,1.67,-0.36),TINT[i].lerp(Color.WHITE,0.43),0.92,3.38))


func _track(f: F) -> void:
	# Straight body with two round end caps. The steel slats all share a mesh.
	for i in 4:
		var r: float = W.TURN+[0.514,0.58,0.602,0.58][i]
		var y: float = [0.0,0.12,0.46,0.51][i]
		var h: float = [0.14,0.35,0.055,0.147][i]
		var coat: C = [C.rubber,E.jade,E.brass,E.ink][i]
		f.box(E.at(0,y,-W.TURN),Vector3(2*W.HALF,h,2*r),coat)
		for side: float in [-1,1]:
			f.tube(E.at(side*W.HALF,y,-W.TURN),r,r,h-0.002,coat,64,0.024)
	f.box(E.at(0,0.13,0.58),Vector3(10.81,0.045,0.042),E.mint,0.01)
	for i in 52:
		f.box(E.at((i-25.5)*0.206,0.22,0.572),Vector3(0.086,0.166,0.016),C.new(Color("036662")),0.008)
	for j in card.ports+1:
		var x := clampf((j-card.ports*0.5)*card.pitch,-5.1,5.1)
		for k in 3:
			var chevron := F.new()
			for side: float in [-1,1]:
				chevron.bar(Vector3(-0.08,side*0.087,0),Vector3(0.02,0,0),Vector2(0.029,0.032),E.butter)
			chasers.append(E.attach(self,chevron,E.at(x+(k-1)*0.205,0.3,0.592)))
	var link := F.new()
	link.box(E.at(),Vector3(0.182,0.063,1.086),C.new(Color("364356"),0.34,0.27),0.02)
	for side: float in [-1,1]:
		link.box(E.at(0,0.02,side*0.498),Vector3(0.182,0.047,0.092),C.steel,0.013)
	belt.transform_format = MultiMesh.TRANSFORM_3D
	belt.mesh = link.mesh()
	belt.instance_count = W.LAP/4
	var carrier := MultiMeshInstance3D.new()
	carrier.multimesh = belt
	carrier.material_override = E.solid
	add_child(carrier)
	for side: float in [-1,1]:
		var hood := E.at(side*5.50,0,-1.90)
		f.box(hood*E.at(0,0.64,0.74),Vector3(0.88,1.48,0.21),E.ink,0.08)
		f.box(hood*E.at(0,0.64,-0.62),Vector3(0.88,1.48,0.16),E.ink,0.054)
		f.box(hood*E.at(0,2.0,0.065),Vector3(1.15,0.22,1.65),E.jade,0.092)
		f.box(hood*E.at(0,1.972,0.85),Vector3(0.95,0.056,0.066),C.warm)
		for j in 6:
			E.plate(f,hood*E.at(0,0.91+j*0.108,0.85),0.47,0.043,0.019,0.028,C.dark_steel)
		E.disc(f,hood*E.at(0,1.73,0.85),0.135,0.035,E.brass)
		E.disc(f,hood*E.at(0,1.73,0.884),0.091,0.025,E.ink)
		var lens := F.new()
		lens.ball(E.at(),Vector3(0.101,0.101,0.06),E.butter)
		beacons.append(E.attach(self,lens,hood*E.at(0,1.73,0.91)))
		motors.append(_light(Vector3(side*5.50,1.78,-0.69),Color("ffad43"),0.0,2.63))


func _pad() -> void:
	var f := F.new()
	for i in 4:
		f.tube(E.at(),W.PAD_R+0.046-i*0.073,W.PAD_R+0.043-i*0.073,0.026+i*0.009,
				[E.ink,E.brass,E.milk,E.jade][i],64,0.007)
	var face := E.at(0,0.061,0).rotated_local(Vector3.RIGHT,-PI/2)
	E.plate(f,face*E.at(0,-0.37,0),1.56,0.14,0.07,0.017,E.butter)
	var dome := [Vector3(-0.63,-0.192,0),Vector3(0.63,-0.192,0)]
	for i in 21:
		dome.append(Vector3(0.63*cos(PI*i/20),0.61*sin(PI*i/20)-0.155,0))
	for i in dome.size():
		dome[i] = face*dome[i]
	f.face(dome,Vector3.UP,E.milk)
	E.disc(f,face*E.at(0,0.556,0),0.103,0.012,E.butter)
	bell = E.attach(self,f,E.at(0,0,W.PAD))


func _tally() -> void:
	var signboard := F.new()
	var width := 2.62 if card.ports == 4 else 1.82
	E.plate(signboard,E.at(),width,0.99,0.16,0.064,E.brass)
	E.plate(signboard,E.at(0,0,0.05),width-0.08,0.91,0.133,0.061,E.ink)
	tally = E.attach(self,signboard,E.at(0,1.54,-0.96 if card.ports == 4 else -1.22))
	for n in card.total+1:
		var digit := F.new()
		digit.words("%d / %d" % [n,card.total],0.63,E.at(0,0,0.138),E.mint if card.tier(n) > 0 else E.butter,E.ink,0.036)
		digits.append(E.attach(tally,digit))


func present(w: W) -> void:
	var running := w.phase == W.RUN
	var clock := w.age if running else 0
	var lift := smoothstep(0,30,clock) if running else 0.0
	if w.phase == W.RESULT:
		lift = 1.0-smoothstep(0,34,w.age)
	bell.position.y = -0.092*lift if w.phase != W.TAKEN else -0.092*smoothstep(0,23,w.age)
	bell.visible = w.phase < W.RESULT or w.tier() > 0
	tally.visible = w.phase >= W.RESULT
	if tally.visible:
		tally.scale.y = 1.0 if w.phase == W.TAKEN else maxf(0.001,smoothstep(23,42,w.age))
		for i in digits.size():
			digits[i].visible = i == w.score
	var pulse := sin(PI*w.braking/(W.BRAKE*0.5))**2
	for i in beacons.size():
		var active := i == int(w.direction < 0)
		beacons[i].visible = active or w.braking > 0
		beacons[i].scale = Vector3.ONE*(1.0+pulse*0.64)
		motors[i].light_energy = pulse*3.2+(0.42 if active else 0.0)
	for i in chasers.size():
		var lane := i%3 if w.direction > 0 else 2-i%3
		chasers[i].rotation.z = 0.0 if w.direction > 0 else PI
		chasers[i].visible = pulse > 0.2 if w.braking > 0 else not running or lane <= (clock/6)%4
	for i in belt.instance_count:
		var k := i*4+w.belt_offset
		var p := W.track(k)
		var delta := W.track(k+1)-W.track(k-1)
		belt.set_instance_transform(i,E.at(p.x,TOP-0.064,p.y).rotated_local(Vector3.UP,-delta.angle()))
	for i in lamps.size():
		lamps[i].visible = i < w.score
	for i in card.ports:
		flaps[i].scale.y = maxf(0.001,1.0-lift)
		var lit := 0.0
		for d in w.dishes:
			if d.state == W.BELT and d.pos.y == 0 and absf(d.pos.x-card.window_x(i)) <= W.GATE:
				lit = 1.0
			if d.state == W.SENT and d.gate == i:
				lit = maxf(lit,1.0-smoothstep(16,39,w.ticks-d.sent))
		blips[i].scale.y = 1.0+lit*1.62
		washes[i].light_energy = 0.97+lit*1.48
