extends Node3D
## Local origin: cabinet footprint centre. Front points along +Z.
const E = preload("enamel.gd")
const F = E.F
const C = E.C
const Room = preload("encounter.gd")
const M = Room.M
const STEP := TAU/6
const TILT := -0.223
var reels: Array[Node3D] = []
var lamps: Array[Node3D] = []
var stops: Array[Node3D] = []
var signs: Array[Node3D] = []
var prizes: Array[Node3D] = []
var lever: Node3D
var price: Label3D
var carriage: Node3D
var bell: Node3D
var eyes: Node3D
var _ring := 0.0
var _starts := [0.0,-STEP,-2*STEP]
var _travel := [0.0,0.0,0.0]
var _number := 0
var _sign := 0
var _turn := 0.0
var _slide := 0.0
var _lanes := F.new()
var _chase := ShaderMaterial.new()
var _lcd := ShaderMaterial.new()
var _menu_pose: Transform3D
var _labels: MeshInstance3D
var _version := -1
var _scan := 0.0
var _blink := 0.0
var _lap := 0.0
var _bulbs := 0.0
var _outlet: Node3D
var _coin_light: Node3D
var _eject: Node3D
var _reveal := -1


func build(trial := false) -> void:
	var f := F.new()
	f.box(E.at(0,0,0.06),Vector3(3.26,0.21,1.87),C.rubber,0.067)
	f.box(E.at(0,0.15,0.06),Vector3(3.39,0.09,1.96),E.mint,0.028)
	f.box(E.at(0,0.22,0.06),Vector3(3.50,1.18,2.04),E.jade,0.114)
	f.box(E.at(0,0.24,-0.41),Vector3(3.43,2.97,1.03),E.ink,0.15)
	for s: float in [-1,1]:
		f.box(E.at(s*1.602,1.21,0.041),Vector3(0.349,1.91,1.83),E.red,0.13)
		f.box(E.at(s*1.645,0.29,1.065),Vector3(0.105,0.99,0.107),E.brass,0.044)
		for i in 5:
			E.plate(f,E.at(s*1.34,0.417+i*0.104,1.075),0.339,0.052,0.025,0.034,E.ink)
	f.box(E.at(0,1.155,0.07),Vector3(3.66,0.189,2.25),E.brass,0.065)
	f.box(E.at(0,1.216,0.07),Vector3(3.69,0.104,2.31),E.glaze,0.045)
	_window(f)
	_marquee(f)
	_controls(f)
	_arm(f)
	_menu(f,trial)
	E.attach(self,f)
	_chase.shader = preload("chase.gdshader")
	E.attach(self,_lanes).material_override = _chase


func _lens(t: Transform3D, phase: float, size: Vector3) -> void:
	_lanes.ball(t,size,C.new(Color.WHITE,0.24,0,0,phase),12)


func _menu(f: F,trial: bool) -> void:
	var base := E.at(-3.095,0.0,-0.06).rotated_local(Vector3.UP,0.208)
	f.tube(base,0.521,0.478,0.109,E.ink,28,0.034)
	f.tube(base*E.at(0,0.096,0),0.089,0.072,1.244,E.brass)
	var t := (base*E.at(0,1.606,0)).rotated_local(Vector3.RIGHT,-0.149)
	E.plate(f,t,1.764,2.381,0.112,0.124,E.ink)
	E.plate(f,t*E.at(0,0,0.108),1.684,2.295,0.067,0.034,E.mint)
	E.plate(f,t*E.at(0,0,0.142),1.648,2.258,0.052,0.021,C.black)
	_menu_pose = t*E.at(0,0,0.17)
	var screen := MeshInstance3D.new()
	screen.mesh = QuadMesh.new()
	screen.mesh.size = Vector2(1.59,2.18)
	screen.transform = _menu_pose
	_lcd.shader = preload("menu.gdshader")
	screen.material_override = _lcd
	add_child(screen)
	f.words("今日餐单",0.23,_menu_pose*E.at(0,0.912,0.026),E.mint,E.ink,0.01)
	for i in 3:
		var chip := _menu_pose*E.at(-0.588+0.217*i,-0.813,0.024)
		E.plate(f,chip,0.199,0.294,0.038,0.017,E.milk)
		E.badge(f,(chip*E.at(0,0,0.02)).scaled_local(Vector3.ONE*0.329),M.SEVEN)
	if trial:
		f.words("头奖",0.211,_menu_pose*E.at(0.31,-0.806,0.033),E.gold,E.ink,0.01)
		return
	E.disc(f,_menu_pose*E.at(0.464,-0.815,0.028),0.111,0.025,E.gold)
	E.disc(f,_menu_pose*E.at(0.464,-0.815,0.053),0.078,0.012,E.brass)
	f.words("30",0.211,_menu_pose*E.at(0.162,-0.806,0.033),E.gold,E.ink,0.01)


func _refresh(w: Room) -> void:
	_version = w.menu_version
	_scan = 1.0
	var labels := F.new()
	var reel := F.new()
	for k in 6:
		var icon := k
		if k < 3:
			var index := Room.FOODS.find(w.items[k])
			icon = E.CHOCOLATE if index == 3 else index
			var row := _menu_pose*E.at(0,0.501-k*0.439,0.018)
			E.disc(labels,row*E.at(-0.539,0,0),0.184,0.015,E.milk,24)
			E.badge(labels,(row*E.at(-0.539,0,0.027)).scaled_local(Vector3.ONE*0.42),icon)
			var px := 0.183 if w.items[k].label.length() > 4 else 0.20
			labels.words(w.items[k].label,px,row*E.at(0.185,0,0.018),C.lamp(Color("e3fff5"),1.52),E.ink,0.009)
			var food := F.new()
			E.badge(food,E.at(),icon)
			prizes[k].mesh = food.mesh()
		var t := Transform3D(Basis(Vector3.RIGHT,k*STEP),Vector3.ZERO)*E.at(0,0,0.749)
		E.plate(reel,t,0.935,0.913,0.06,0.048,E.milk)
		E.badge(reel,t*E.at(0,0,0.046),icon)
	if not _labels:
		_labels = E.attach(self,labels)
	else:
		_labels.mesh = labels.mesh()
	var drum := reel.mesh()
	for wheel in reels:
		wheel.mesh = drum


func _window(f: F) -> void:
	var mount := E.at(0,1.982,0.082).rotated_local(Vector3.RIGHT,TILT)
	var face := mount*E.at(0,0,0.98)
	E.plate(f,mount*E.at(0,0,0.08),3.50,1.65,0.18,0.13,E.ink)
	for side: float in [-1.0,1.0]:
		E.plate(f,face*E.at(side*1.59,0,-0.33),0.34,1.62,0.145,0.431,E.red)
		E.plate(f,face*E.at(side*1.594,0,0.092),0.208,1.31,0.102,0.057,E.ruby)
		for i in 5:
			var lens := face*E.at(side*1.594,(i-2)*0.245,0.153)
			E.disc(f,lens,0.076,0.022,E.brass,16)
			_lens(lens*E.at(0,0,0.023),0.5+(2-i)*0.028 if side > 0 else (i-2)*0.028,Vector3(0.059,0.059,0.045))
		E.plate(f,face*E.at(0,side*0.647,-0.19),3.02,0.284,0.059,0.287,E.ink)
		E.plate(f,face*E.at(0,side*0.525,0.087),2.926,0.056,0.022,0.034,E.brass)
		E.plate(f,face*E.at(side*0.482,0,-0.021),0.048,1.04,0.02,0.13,E.ink)
	for i in 17:
		var x := (i-8)*0.161
		_lens(face*E.at(x,0.653,0.113),0.084+0.0207*i,Vector3(0.047,0.047,0.03))
		_lens(face*E.at(-x,-0.69,0.116),0.584+0.0207*i,Vector3(0.042,0.042,0.031))
	for i in 3:
		var x := (i-1)*0.966
		var node := MeshInstance3D.new()
		add_child(node)
		node.material_override = E.solid
		node.transform = mount*E.at(x,0,0)
		node.rotation.x = TILT-i*STEP
		node.name = "Reel%d" % i
		reels.append(node)
		var strip := F.new()
		E.plate(strip,E.at(),0.798,0.044,0.018,0.021,E.mint)
		stops.append(E.attach(self,strip,face*E.at(x,-0.588,0.117)))
	var pane := MeshInstance3D.new()
	var glass := ShaderMaterial.new()
	glass.shader = preload("window.gdshader")
	pane.mesh = QuadMesh.new()
	pane.mesh.size = Vector2(2.855,1.02)
	pane.transform = face*E.at(0,0,0.128)
	pane.material_override = glass
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pane)


func _marquee(f: F) -> void:
	var top := E.at(0,3.349,0.53).rotated_local(Vector3.RIGHT,TILT)
	E.plate(f,top*E.at(0,0,-0.786),3.63,0.939,0.427,1.01,E.jade)
	E.plate(f,top*E.at(0,0,0.201),3.57,0.859,0.411,0.078,E.brass)
	E.plate(f,top*E.at(0,0,0.272),3.463,0.765,0.368,0.047,E.ink)
	for side: float in [-1,1]:
		for k in 3:
			E.plate(f,top*E.at(side*(1.30+0.041*k),0.117*(k-1),0.339),0.336+0.095*k,0.065,0.03,0.032,E.butter)
	for i in 3:
		var s := F.new()
		E.plate(s,E.at(0,0,-0.047),2.19,0.693,0.181,0.073,[E.red,E.jade,E.ink][i])
		if i < 2:
			s.words(["食来运转","收摊招待"][i],0.468,E.at(0,0.012,0.067),E.butter if i else C.lamp(Color("fff3bd"),1.93),E.ruby,0.058)
		else:
			s.words("下班啦",0.33,E.at(0,0.115,0.055),E.mint,E.ink,0.033)
			s.words("期待下次光临",0.167,E.at(0,-0.175,0.05),E.milk,E.ink,0.025)
		signs.append(E.attach(self,s,top*E.at(0,0,0.38)))
	# A brass service bell with a smiling porcelain face sits above the hatch.
	f.tube(E.at(0,3.743,0.07),0.556,0.563,0.129,E.brass,40,0.032)
	var dome := F.new()
	var lids := F.new()
	dome.ball(E.at(),Vector3(0.501,0.375,0.483),E.gold,32)
	dome.tube(E.at(0,0.331,0),0.067,0.062,0.114,E.ink)
	dome.ball(E.at(0,0.439,0),Vector3(0.165,0.082,0.161),E.red)
	for s: float in [-1,1]:
		lids.ball(E.at(s*0.149,0,0),Vector3(0.037,0.065,0.026),E.cocoa,12)
		dome.ball(E.at(s*0.247,0.111,0.401),Vector3(0.054,0.027,0.02),E.red,10)
		dome.bar(Vector3(0,0.086,0.486),Vector3(s*0.059,0.118,0.481),Vector2(0.017,0.023),E.cocoa)
		for j in 2:
			E.plate(f,E.at(s*(0.782+0.243*j),3.925+0.093*j,0.13).rotated_local(Vector3.BACK,PI/4),0.113,0.113,0.024,0.077,E.butter)
	bell = E.attach(self,dome,E.at(0,3.829,0.08))
	eyes = E.attach(bell,lids,E.at(0,0.162,0.421))


func _controls(f: F) -> void:
	for i in 5:
		var t := E.at((i-2)*0.44,1.496,1.323).rotated_local(Vector3.RIGHT,TILT)
		E.disc(f,t,0.098,0.038,E.brass)
		E.disc(f,t*E.at(0,0,0.039),0.077,0.018,E.cocoa)
		var bulb := F.new()
		bulb.ball(E.at(),Vector3(0.073,0.073,0.047),E.butter,16)
		lamps.append(E.attach(self,bulb,t*E.at(0,0,0.065)))
	E.plate(f,E.at(0,0.761,1.082),2.216,0.748,0.141,0.074,E.brass)
	E.plate(f,E.at(0,0.761,1.151),2.10,0.651,0.11,0.067,E.ink)
	E.plate(f,E.at(-0.203,0.765,1.219),1.409,0.531,0.084,0.058,C.rubber)
	E.plate(f,E.at(-0.203,1.011,1.284),1.328,0.029,0.014,0.034,E.mint)
	var door := F.new()
	for i in 6:
		E.plate(door,E.at(0,-0.048-i*0.082,0),1.356,0.078,0.023,0.047,C.dark_steel if i < 5 else E.brass)
		E.plate(door,E.at(0,-0.024-i*0.082,0.044),1.326,0.009,0.004,0.008,C.steel)
	E.plate(door,E.at(0,-0.428,0.049),0.421,0.036,0.017,0.018,E.mint)
	_outlet = E.attach(self,door,E.at(-0.203,1.001,1.288))
	E.plate(f,E.at(0.754,0.77,1.215),0.406,0.551,0.063,0.061,C.steel)
	E.disc(f,E.at(0.754,0.872,1.271),0.158,0.032,E.brass)
	E.disc(f,E.at(0.754,0.872,1.302),0.112,0.019,C.dark_steel)
	E.plate(f,E.at(0.754,0.872,1.322),0.055,0.238,0.025,0.022,C.black)
	for side: float in [-1,1]:
		E.plate(f,E.at(0.754+side*0.041,0.872,1.322),0.022,0.239,0.009,0.042,C.steel)
	var light := F.new()
	E.disc(light,E.at(),0.135,0.011,E.mint)
	_coin_light = E.attach(self,light,E.at(0.754,0.872,1.295))
	E.plate(f,E.at(0.754,0.627,1.271),0.293,0.139,0.029,0.041,C.black)
	var lip := F.new()
	E.plate(lip,E.at(0,0,0),0.275,0.069,0.031,0.069,E.red)
	E.plate(lip,E.at(0,0.019,0.068),0.217,0.016,0.006,0.012,E.gold)
	_eject = E.attach(self,lip,E.at(0.754,0.599,1.304))
	f.box(E.at(-0.203,0.404,1.296),Vector3(1.51,0.123,0.542),C.steel,0.046)
	E.plate(f,E.at(1.346,0.891,1.099),0.427,0.37,0.066,0.055,E.ink)
	price = Label3D.new()
	price.font = F.font()
	price.font_size = 72
	price.pixel_size = 0.0025
	price.modulate = Color("ffe180")
	price.outline_size = 0
	price.position = Vector3(1.346,0.891,1.171)
	add_child(price)
	carriage = Node3D.new()
	add_child(carriage)
	var tray := F.new()
	tray.box(E.at(0,0,0),Vector3(1.29,0.074,0.695),E.red,0.031)
	tray.box(E.at(0,0.072,0),Vector3(1.18,0.021,0.62),E.glaze,0.009)
	E.attach(carriage,tray)
	for k in 4:
		var prize := F.new()
		if k == 3:
			prize.tube(E.at(0,-0.322,0),0.158,0.218,0.564,E.berry,20,0.016)
			prize.tube(E.at(0,0.234,0),0.24,0.232,0.073,E.milk,20,0.015)
			prize.tube(E.at(0.061,0.283,0).rotated_local(Vector3.BACK,-0.22),0.026,0.026,0.184,E.jade,12)
			E.badge(prize,Transform3D(Basis.from_scale(Vector3.ONE*0.35),Vector3(0,0,0.197)),M.HEART)
		prizes.append(E.attach(carriage,prize))


func _arm(f: F) -> void:
	var axis := E.at(1.744,1.699,0.571).rotated_local(Vector3.BACK,-PI/2)
	f.tube(axis,0.251,0.237,0.244,C.steel,22)
	f.tube(axis*E.at(0,0.243,0),0.251,0.20,0.158,E.brass,22,0.023)
	var rod := F.new()
	rod.tube(E.at(),0.076,0.049,0.859,C.steel,16)
	for i in 5:
		rod.tube(E.at(0,0.082+i*0.053,0),0.095,0.092,0.041,E.ink,14,0.01)
	rod.tube(E.at(0,0.811,0),0.091,0.093,0.111,E.brass)
	rod.ball(E.at(0,1.02,0),Vector3.ONE*0.212,E.red,26)
	rod.tube(E.at(0,0.989,0),0.215,0.215,0.049,E.gold,26)
	lever = E.attach(self,rod,E.at(2.045,1.704,0.57))
	lever.rotation.z = -0.183


func present(w: Room) -> void:
	if _version != w.menu_version:
		_refresh(w)
	var spinning := w.phase == Room.SPIN
	var age := w.age if spinning else 0
	_lighting(w,spinning)
	if w.age == 0 and not spinning and w.phase != Room.READY:
		_ring = 1.0 if w.m.result in [M.FOOD,M.HEARTS,M.JACKPOT,M.GOOD] else 0.48
	_ring = maxf(0,_ring-0.025)
	var asleep := smoothstep(30,58,w.closing_age)
	var bounce := sin(_ring*TAU*2)*_ring
	bell.rotation.z = 0.21*bounce+0.064*sin(age*0.124)*smoothstep(0,13,age)-0.14*asleep
	bell.scale.y = 1.0-0.12*bounce-0.16*asleep+0.025*sin(w.ticks*0.07)
	bell.position.y = 3.829+0.128*absf(bounce)
	eyes.scale.y = 1.0-0.89*maxf(asleep,1.0-smoothstep(0,5,absf(w.ticks%166-48)))
	if w.m.used != _number:
		_number = w.m.used
		for i in 3:
			_starts[i] = fposmod(reels[i].rotation.x-TILT,TAU)
			_travel[i] = TAU*(2+i)+fposmod(-w.m.faces[i]*STEP-_starts[i],TAU)
	for i in 3:
		var p := clampf(float(age-21)/(Room.STOPS[i]-21),0.0,1.0)
		var u := p*p*(3.0-2.0*p)
		reels[i].rotation.x = TILT+(_starts[i]+_travel[i]*u if spinning else -STEP*w.m.faces[i])
		stops[i].visible = not w.closed() and (not spinning or p == 1.0)
	var down := smoothstep(10,23,age)*(1.0-smoothstep(26,42,age))
	if age >= 42:
		down -= 0.144*sin((age-42)*0.352)*exp(-0.12*(age-42))
	lever.rotation.x = -0.20+1.89*down
	lever.position.x = 2.045-0.68*smoothstep(8,38,w.closing_age)
	for i in 5:
		lamps[i].visible = i < M.LIMIT-w.m.used+int(spinning)
	price.text = "" if w.closed() else "%d金" % (w.m.used+1 if spinning else w.m.price())
	if w.trial:
		price.text = "" if w.closed() else "试抽"
	var show := 2 if w.closing_age >= 13 else (1 if w.m.courtesy() and w.phase == Room.READY else 0)
	if show != _sign:
		_sign = show
		_turn = 1.0
	_turn = move_toward(_turn,0.0,0.042)
	for i in signs.size():
		signs[i].visible = i == _sign
		signs[i].rotation.x = TILT+1.44*_turn*_turn
	var open := w.phase == Room.TRAY
	_slide = move_toward(_slide,1.0 if open else 0.0,1.0/Room.TRAY_TICKS)
	_outlet.scale.y = 1.0-0.946*smoothstep(0,0.46,_slide)
	var push := smoothstep(0.35,0.91,_slide)
	carriage.position = Vector3(-0.203,0.541,0.913+push*0.934+0.046*sin(PI*smoothstep(0.77,1,_slide)))
	_coin_light.visible = not w.closed() and (not spinning or age < 12 or age in [16,17,18,19])
	_eject.rotation.x = -0.72*sin(PI*smoothstep(0,28,_reveal)) if w.m.refund() else 0.0
	for i in prizes.size():
		var node := prizes[i]
		node.visible = open and i == w.m.faces[0] and push > 0
		if node.visible:
			node.scale = Vector3.ONE*(0.38+0.62*push)
			node.position = Vector3(0,0.254+0.292*push+0.04*sin(w.ticks*0.1),0.05)
			node.rotation.y = sin(w.ticks*0.063)*0.34


func _lighting(w: Room, spinning: bool) -> void:
	if _reveal >= 0:
		_reveal += 1
	for e in w.events:
		match e.kind:
			&"pull": _reveal = -1
			&"stop": _blink = 0.93
			&"receipt": _reveal = 0
	var row := -1
	var color := Color("ffcf58")
	if _reveal >= 0:
		match w.m.result:
			M.FOOD: row = w.m.faces[0]
			M.JACKPOT: row = 3
			M.GOOD: color = Color("64ffe4")
			M.BAD: color = Color("ff522c")
			M.HEARTS: color = Color("ff859c")
		if _reveal in [16,32,48] and w.m.result in [M.FOOD,M.HEARTS,M.GOOD,M.JACKPOT]:
			_blink = 0.83
	_scan = maxf(0,_scan-0.031)
	_lcd.set_shader_parameter("clock",w.ticks/60.0)
	_lcd.set_shader_parameter("update",_scan)
	_lcd.set_shader_parameter("prize",row if _reveal < 80 else -1)
	_bulbs = move_toward(_bulbs,float(spinning or _reveal >= 0 and _reveal < 45),0.069)
	_lcd.set_shader_parameter("active",_bulbs)
	_lap += lerpf(0.002,0.017+0.009*smoothstep(65,148,w.age),_bulbs)
	_chase.set_shader_parameter("progress",_lap)
	_chase.set_shader_parameter("power",_bulbs)
	_chase.set_shader_parameter("reward",color)
	_chase.set_shader_parameter("sleep",smoothstep(45,78,w.closing_age))
	_chase.set_shader_parameter("pulse",_blink)
	_blink *= 0.81
