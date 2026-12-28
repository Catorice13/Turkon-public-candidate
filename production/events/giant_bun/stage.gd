extends Node3D

const Shape = preload("../../morning_room/view/shape.gd")
const Weather = preload("../../morning_room/view/weather.gd")
const Models = preload("../../whitebox_room/view/models.gd")
const Frame = preload("res://combat/party_frame.gd")
const Encounter = preload("encounter.gd")
const Draw = preload("draw.gd")
const STONE = preload("../../morning_room/view/stone.gdshader")
const SOLID = preload("../../morning_room/view/solid.gdshader")
const POOL = preload("pool.gdshader")
const SHORE := 0.88
const GOLD := Color("edbd66", Shape.GLAZE)
const RED := Color("bf3323", Shape.GLAZE)
const CORD := Color("f2cf85", Shape.BAMBOO)
const INK := Color("174644", Shape.WOOD)
const JADE := Color("328579", Shape.GLAZE)
const PAPER := Color("f5e6bd", Shape.CANVAS)

var front := Node3D.new()
var back := Node3D.new()
var paper := Node3D.new()
var gate := Node3D.new()
var slips: Array[Node3D] = []
var basket := Node3D.new()
var chest := Node3D.new()
var lid := Node3D.new()
var stone := ShaderMaterial.new()
var solid := ShaderMaterial.new()
var port := Marker3D.new()
var prize := Marker3D.new()
var landing := Marker3D.new()
var pool := ShaderMaterial.new()
var ripples: MeshInstance3D
var spring: MeshInstance3D
var _depth := 0.0
var _tilt := 0.0


func _part(parent: Node3D, shape: Shape, at := Vector3.ZERO) -> MeshInstance3D:
	var made := Models.part(shape.mesh(), solid, at)
	parent.add_child(made)
	return made


static func at(p: Vector3, angle := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, angle), p)


func setup(world: Encounter, weather: Weather) -> void:
	front.name = "Octagon"
	back.name = "Steamer"
	for node in [front, back, basket, chest, port, prize, landing]:
		add_child(node)
	port.name = "SOCKET_Pool"
	prize.name = "SOCKET_Prize"
	landing.name = "SOCKET_Landing"
	landing.position = Encounter.entry()
	front.add_child(paper)
	front.add_child(gate)
	solid.shader = SOLID
	solid.set_shader_parameter("cloud", Weather.cloud())
	stone.shader = STONE
	stone.set_shader_parameter("stone", Color("8b9997"))
	stone.set_shader_parameter("soak", 0.43)
	weather.add_wet(stone)
	pool.shader = POOL
	weather.add_wet(pool)
	ripples = Models.part(PlaneMesh.new(),pool)
	ripples.layers = Weather.Mirror.REAL
	ripples.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ripples.hide()
	back.add_child(ripples)
	spring = Models.part(ripples.mesh,pool,Vector3.UP*0.043)
	spring.layers = Weather.Mirror.REAL
	spring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spring.hide()
	front.add_child(spring)
	var mask := Image.create(256, 128, false, Image.FORMAT_L8)
	for y in 128:
		for x in 256:
			var pos := Vector3(x * 0.25 - 16, 0, y * 0.25 - 16)
			if world.on_island(pos) or pos.distance_to(Encounter.ARENA) <= Encounter.RADIUS:
				mask.set_pixel(x, y, Color.WHITE)
	weather.set_ground([mask, Rect2(-16, -16, 64, 32)])
	_island(world.half)
	_steamer()
	_gifts()
	front.show()
	back.hide()
	basket.hide()
	chest.hide()


func _island(h: float) -> void:
	var rim := Shape.new()
	var floor_mesh := Shape.new()
	var base := h / cos(PI / 8.0)
	var profile := PackedVector2Array([Vector2(0,-1.1),Vector2(base - 0.18,-1.1), Vector2(base - 0.15,-0.4),
		Vector2(base,-0.3), Vector2(base,-0.07), Vector2(base - 0.065,-0.008), Vector2(0,-0.008)])
	rim.lathe(at(Vector3.ZERO, PI / 8.0), profile, Shape.of("778985", Shape.STONE), 8)
	for radius in [1.26, base-0.56]:
		rim.lathe(at(Vector3.DOWN*1.11,PI/8.0),PackedVector2Array([Vector2(radius,0),Vector2(radius+0.08,0)]),GOLD,8)
	var outline := PackedVector2Array()
	for i in 8:
		var turn := i * PI / 4.0
		var n := Vector3.RIGHT.rotated(Vector3.UP, turn)
		var line := n.rotated(Vector3.UP, PI / 8.0)
		outline.append(Vector2(line.x, line.z) * (base - 0.23))
		var side := n * (h - 0.13)
		rim.block(at(side - Vector3.UP * 0.035, turn), Vector3(0.235,0.065,0.80*h), 0.025, Shape.of("afbeb1", Shape.STONE))
		rim.block(at(side + Vector3.UP * 0.03, turn), Vector3(0.15,0.008,0.56), 0.004, INK)
		for j in range(-1, 2):
			rim.block(at(side + Vector3.UP * 0.04 + n.cross(Vector3.UP) * j * 0.15, turn + PI * 0.25), Vector3(0.072,0.01,0.072), 0.005, GOLD)
		for signum in [-1, 1]:
			rim.block(at(line * (base - 1.26) + Vector3.UP * 0.002 + line.cross(Vector3.UP) * 0.045 * signum, turn + PI/8.0), Vector3(1.98,0.01,0.018), 0.004, GOLD)
		rim.block(at(line * (base - 1.26), turn + PI/8.0), Vector3(1.97,0.012,0.054), 0.003, INK)
		if i != 4:
			for j in [-1, 1]:
				var pin: Vector3 = n * (h + 0.025) + n.cross(Vector3.UP) * j * h * 0.27
				rim.block(at(pin - Vector3.UP * 0.46, turn), Vector3(0.09,0.44,0.18), 0.02, INK)
				rim.ball(pin + n * 0.04 - Vector3.UP * 0.15, 0.063, GOLD)
	floor_mesh.slab(outline, 0.0, Color.WHITE)
	var wet := Models.part(floor_mesh.mesh(), stone)
	wet.layers = Weather.Mirror.REAL
	front.add_child(wet)
	var r := h - 1.63
	rim.ring(Vector3.UP * 0.014, r, r+0.096, 96, INK)
	rim.ring(Vector3.UP * 0.016, r+0.027, r+0.043, 96, GOLD)
	for j in 6:
		rim.block(at(Vector3(-h - 0.245 - 0.49*j,-0.48,0)), Vector3(0.48,0.47,2.32), 0.045, Shape.of("9caeac", Shape.STONE))
	var bar := Shape.new()
	for j in [-1, 1]:
		var p := Vector3(-h - 0.24, 0, j*1.1)
		rim.dressed(at(p), Vector3(0.25,0.68,0.25), 0.038, INK)
		rim.tube(at(p+Vector3.UP*0.62), 0.19,0.14,0.10, GOLD)
		rim.tube(at(p+Vector3.UP*0.72), 0.11,0.15,0.30, Shape.of("ffae54", Shape.GLOW))
		rim.tube(at(p+Vector3.UP*1.02), 0.20,0.085,0.11, INK)
	bar.stick(Vector3(0,0,-1.1), Vector3(0,0,1.1), 0.048, RED)
	bar.dressed(at(Vector3(0,-0.17,0)), Vector3(0.15,0.34,0.34), 0.025, GOLD)
	_part(gate, bar, Vector3(-h-0.24,0.61,0))
	_part(front, rim)
	var parchment := Shape.new()
	for i in 96:
		var a := Vector3.RIGHT.rotated(Vector3.UP, -TAU*i/96)
		var b := Vector3.RIGHT.rotated(Vector3.UP, -TAU*(i+1)/96)
		var u := float(i%2)
		var v := 1.0-u
		parchment.quad(a*0.01,a*(r-0.23),b*(r-0.23),b*0.01,PAPER)
		parchment.quad(a*(r-0.23),a*(r-0.04+0.036*u)+Vector3.UP*0.055*u,b*(r-0.04+0.036*v)+Vector3.UP*0.055*v,b*(r-0.23),PAPER.darkened(u*0.12))
	_part(paper, parchment, Vector3.UP*0.026)
	for i in 3:
		var pick := Shape.new()
		pick.stick(Vector3.ZERO,Vector3.UP*0.76,0.027,CORD)
		pick.dressed(at(Vector3(0,0.42,0)), Vector3(0.15,0.40,0.06),0.025,RED)
		pick.ball(Vector3(0,0.70,0.036),0.046,GOLD)
		pick.block(at(Vector3(0,0.50,0.034)),Vector3(0.045,0.104,0.009),0.003,PAPER)
		var post := _part(front, pick)
		post.position = (-Frame.ahead()).rotated(Vector3.UP, 0.59 + i*0.19) * (r+0.07)
		slips.append(post)


func _steamer() -> void:
	var wood := Shape.new()
	var p := Encounter.ARENA
	wood.lathe(at(Vector3.ZERO), PackedVector2Array([Vector2(0,-1.0),Vector2(6.76,-1.0),Vector2(7.15,-0.80),
		Vector2(7.15,-0.15),Vector2(7.09,0.08),Vector2(6.53,0.08),Vector2(6.47,-0.09),Vector2(0,-0.09)]),INK,96)
	for y in [-0.67,-0.29,0.025]:
		wood.lathe(at(Vector3.UP*y),PackedVector2Array([Vector2(7.16,0),Vector2(7.17,0.06)]),GOLD,96)
	for k in 2:
		for i in range(-18,19):
			var across := i*0.35
			var span := sqrt(6.52*6.52-across*across)
			var weave := func(u: float, v: float) -> Vector3:
				var x := (u-0.5)*2*span
				var y := -0.038 + 0.022*cos(x*PI/0.35 + PI*(i+k))
				return Vector3(x,y,across+(v-0.5)*0.331).rotated(Vector3.UP, k*PI*0.5)
			var color := Shape.of(["cd9d62","cda972","b38b58","d7ac72"][posmod(i+2*k,4)],Shape.BAMBOO)
			wood.sheet(weave,func(_u,_v): return color, maxi(12,ceili(span*18)), 1, false)
	for i in 8:
		var angle := i*PI/4.0 + PI/8.0
		var n := Vector3.RIGHT.rotated(Vector3.UP, angle)
		wood.block(at(n*3.64-Vector3.UP*0.095,angle),Vector3(6.06,0.104,0.26),0.021,Shape.of("835536",Shape.WOOD))
		for t in [-1,1]:
			wood.block(at(n*3.64 + n.cross(Vector3.UP)*0.088*t+Vector3.UP*0.01,angle),Vector3(6.03,0.01,0.018),0.003,CORD)
		for x in [1.34,4.9,6.72]:
			wood.tube(at(n*x + Vector3.UP*0.018),0.08,0.065,0.045,GOLD)
		for j in 7:
			var yaw := angle + (j - 3)*TAU/56.0
			var point := Vector3.RIGHT.rotated(Vector3.UP,yaw)*6.86
			wood.dressed(at(point,yaw),Vector3(0.49,0.14,0.73),0.045,Shape.of("809993",Shape.STONE))
			if j == 3:
				wood.block(at(point + Vector3.UP*0.14,yaw+PI/4.0),Vector3(0.28,0.032,0.28),0.012,JADE)
	for rad in [0.66,0.85,5.72,6.47]:
		wood.ring(Vector3.UP*0.025,rad-0.06,rad+0.06,96,INK)
		wood.ring(Vector3.UP*0.027,rad-0.015,rad+0.015,96,GOLD)
	wood.tube(at(Vector3.DOWN*0.04),0.65,0.61,0.085,JADE,48)
	_part(back,wood,p).layers = Weather.Mirror.REAL


func _gifts() -> void:
	var weave := Shape.new()
	for i in 6:
		var r := 0.285+i*0.023
		weave.lathe(at(Vector3.UP*0.073*i),PackedVector2Array([Vector2(r,0),Vector2(r+0.025,0.055),Vector2(r+0.017,0.074)]),CORD if i%2 else Shape.of("bd783b", Shape.BAMBOO),32)
	for i in 18:
		var pos := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/18)
		weave.stick(pos*0.291,pos*0.433+Vector3.UP*0.43,0.016,INK)
	for i in 16:
		var a := PI*i/16
		var b := PI*(i+1)/16
		weave.stick(Vector3(0.41*cos(a),0.4+0.56*sin(a),0),Vector3(0.41*cos(b),0.4+0.56*sin(b),0),0.035,CORD)
	for i in 7:
		var v := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/7.0)
		weave.ball(v*0.224+Vector3.UP*(0.44+i%2*0.07),0.15,[RED,JADE,GOLD][i%3],16,10)
		weave.ball(v*0.25+Vector3.UP*(0.575+i%2*0.07),0.054,Shape.of("87ad49",Shape.CLOTH))
	weave.ball(Vector3.UP*0.56,0.156,PAPER)
	_part(basket,weave)
	var box := Shape.new()
	var cap := Shape.new()
	box.dressed(at(Vector3.ZERO),Vector3(1.02,0.54,0.73),0.07,RED)
	cap.dressed(at(Vector3(0,0,0.365)),Vector3(1.04,0.22,0.76),0.06,INK)
	for side in [-1,1]:
		box.block(at(Vector3(side*0.36,0,0)),Vector3(0.083,0.55,0.76),0.015,GOLD)
		cap.block(at(Vector3(side*0.36,0,0.365)),Vector3(0.086,0.24,0.78),0.015,GOLD)
	box.block(at(Vector3(0,0.53,0)),Vector3(0.93,0.024,0.62),0.01,Shape.of("ffb648", Shape.GLOW))
	box.dressed(at(Vector3(0,0.25,0.38)),Vector3(0.24,0.23,0.06),0.025,GOLD)
	box.ball(Vector3(0,0.36,0.415),0.072,JADE)
	_part(chest,box)
	chest.add_child(lid)
	lid.position = Vector3(0,0.55,-0.365)
	_part(lid,cap)


func _water(world: Encounter) -> void:
	var draw := world.draw
	var age := float(draw.age)
	spring.hide()
	if not is_instance_valid(ripples):
		return
	ripples.hide()
	pool.set_shader_parameter("gather", float(draw.together)/Draw.STAND)
	pool.set_shader_parameter("passage", draw.phase != Draw.FIGHT)
	if draw.phase == Draw.FIGHT:
		if world.foes.size() == 1 and world.foes[0] is Encounter.Champion:
			var big := world.foes[0] as Encounter.Champion
			if big.second and big.run != null:
				ripples.show()
				ripples.position = big.landing+Vector3.UP*0.06
				ripples.scale = Vector3.ONE*big.run.def.strikes[0].reach
				pool.set_shader_parameter("spread",SHORE*smoothstep(0,21,big.run.clock)*(1.0-smoothstep(52,64,big.run.clock)))
		return
	var open := 0.0
	if draw.phase == Draw.PREP and draw.outcome == Draw.MOB:
		open = smoothstep(231,274,age)
	elif draw.phase == Draw.CAMEO:
		open = smoothstep(131,150,age)
	elif draw.phase == Draw.BLOOM:
		open = smoothstep(Draw.CLEAR-66,Draw.CLEAR-6,age)
	elif draw.waiting() or draw.phase in [Draw.DIVE, Draw.RETURN]:
		open = 1.0
	if open > 0.0:
		var surface := ripples if world.below else spring
		surface.position = world.pool_center() + Vector3.UP*0.06
		surface.scale = Vector3.ONE * (Encounter.POOL_RADIUS / SHORE)
		pool.set_shader_parameter("spread", SHORE * open)
		surface.show()


func present(world: Encounter) -> void:
	var draw := world.draw
	var age := float(draw.age)
	_water(world)
	gate.visible = draw.locked()
	if draw.phase == Draw.PREP:
		_depth = smoothstep(12,Draw.PREPARE-38,age)
	elif draw.phase in [Draw.POOL,Draw.DIVE,Draw.CAMEO]:
		_depth = 1.0
	else:
		_depth = move_toward(_depth,0.0,0.015)
	stone.set_shader_parameter("basin",Vector4(0,0,lerpf(0.85,Encounter.POOL_RADIUS,_depth),_depth))
	paper.scale = Vector3.ONE * maxf(0.001,1.0-_depth)
	for i in 3:
		var bend := 0.0
		if i < draw.used:
			bend = smoothstep(3.0,21.0,age) if i == draw.used-1 and draw.phase == Draw.REVEALING else 1.0
		if draw.phase == Draw.PREP and i >= draw.used:
			bend = smoothstep(14*i,14*i+21,age)
		elif draw.outcome >= Draw.MOB and draw.phase not in [Draw.REVEALING, Draw.READY, Draw.PREP]:
			bend = 1.0
		slips[i].basis = Basis(Vector3.UP, Frame.YAW) * Basis(Vector3.BACK,lerpf(0.16-i*0.16,-1.48,bend))
	basket.visible = draw.phase == Draw.PRIZE and draw.outcome != Draw.CHEST
	chest.visible = draw.phase == Draw.PRIZE and draw.outcome == Draw.CHEST
	if draw.phase == Draw.PRIZE:
		var node := chest if chest.visible else basket
		prize.position = world.drop
		var t := clampf(age/24.0,0.0,1.0)
		node.position = world.drop * smoothstep(0,1,t) + Vector3.UP*(0.052 + 1.32*sin(PI*t) + (1.0-t)*1.5)
		node.rotation = Vector3(0,Frame.YAW-0.22,0.33*sin(TAU*t))
		node.scale = Vector3.ONE * (1.3 if draw.outcome == Draw.ELITE else 1.0) * (0.22+0.78*smoothstep(0,0.56,t))
		_tilt = move_toward(_tilt,1.0 if draw.opened else 0.0,0.09)
		lid.rotation.x = -1.94*smoothstep(0,1,_tilt)
