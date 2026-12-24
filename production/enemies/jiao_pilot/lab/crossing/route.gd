extends Node3D

const Kit = preload("ink_kit.gd")
const Bank = preload("bank.gd")
const SHORE := 11.2
const FORK := 16.2
const JETTY := 6.6
const SIDE := 18.6
const WIDTH := 6.
const STONES := 19
var kit
var middle
var ends := {}
var spans := {}
var boards: Array[Node3D] = []
var railings: Array[Node3D] = []
var joining := 0.
var opened := false
var battle_side := 1
var tree_side := -1
var gate


func build(market, layout_seed: int) -> void:
	kit = Kit.new(market)
	# Cycle through all four test layouts before repeating.
	battle_side = 1 if layout_seed & 1 else -1
	tree_side = 1 if layout_seed & 2 else -1
	kit.parts.FarLanding.hide()
	kit.parts.Pier.hide()
	gate = kit.parts.Gate
	var wash := ShaderMaterial.new()
	wash.shader = preload("gate.gdshader")
	gate.material_override = wash
	position = gate.position
	rotation.y = -market.AZ
	gate.rotation.y = rotation.y - deg_to_rad(market.layout.Gate[2])
	for i in STONES:
		var board := Node3D.new()
		add_child(board)
		var length := (SHORE+.45)/STONES
		board.position.z = .32-length*(i+.5)
		var stretch := length/.581
		kit.place(board,"Slab", Vector3(0.,0.,12.292*stretch),-PI*.5,Vector3(stretch,1.,.86))
		boards.append(board)
	for edge in [-1,1]:
		for i in 2:
			var railing := Node3D.new()
			add_child(railing)
			railing.position = Vector3(1.38*edge,0.,-SHORE*(.25+.5*i))
			kit.furnish(railing,"Railing")
			railing.rotation.y = PI*.5
			railing.scale.x = SHORE*.5/6.8
			railings.append(railing)
	middle = make_island(Vector3(0.,0.,-FORK),Vector2(JETTY,5.))
	var t := float(tree_side)
	middle.add_piece("Reef",Vector3(-t*5.1,0.,-3.44),.02)
	middle.add_piece("Reef",Vector3(t*4.87,0.,-3.22),.075,Vector3(.74,.82,.73))
	for edge in [-1,1]:
		middle.add_piece("Railing",Vector3(3.83*edge,0.,4.8),.14 if edge < 0 else .21,Vector3(.67,1.,1.))
	middle.add_piece("Willow",Vector3(t*3.77,0.,-2.49),.24,Vector3.ONE*.9)
	middle.add_piece("Frame",Vector3(0.,0.,-2.67),.33)
	middle.add_piece("Cart",Vector3(-t*3.72,0.,-2.45),.44,Vector3.ONE,-t*.29)
	middle.add_piece("Eaves",Vector3(0.,3.36,-2.67),.57)
	for side in [-1,1]:
		var end = make_island(Vector3(SIDE*side,0.,-FORK),Vector2(WIDTH,4.7))
		ends[side] = end
		end.add_piece("Railing",Vector3(0.,0.,4.49),.025,Vector3(1.32,1.,1.))
		end.add_piece("Willow",Vector3(4.92*side,0.,-2.64),.16,Vector3.ONE*.79)
		end.add_piece("Reef",Vector3(-3.87*side,0.,-3.85),.23)
		if side == battle_side:
			end.add_piece("Steam",Vector3(1.4*side,0.,-3.9),.45,Vector3.ONE,-.11*side)
		else:
			end.add_piece("Frame",Vector3(-1.3*side,0.,-2.44),.22)
			end.add_piece("Soy",Vector3(2.02*side,0.,-2.79),.42,Vector3.ONE,.17*side)
			end.add_piece("Eaves",Vector3(-1.3*side,3.36,-2.44),.55)
		var span := Node3D.new()
		add_child(span)
		span.position = Vector3((JETTY+3.)*side,0.,-FORK)
		kit.place(span,"Bridge",Vector3(15.5*6.3/7.,0.,0.),0.,Vector3(6.3/7.,1.,.93))
		spans[side] = span
	advance(Vector3.BACK*8.)


func make_island(at: Vector3, extent: Vector2):
	var island := Bank.new()
	add_child(island)
	island.prepare(kit,at,extent)
	return island


func advance(p: Vector3) -> void:
	var along := -p.z
	var from_gate := Vector2(p.x,maxf(0.,p.z)).length() if along < SHORE else 0.
	joining = 1.-smoothstep(1.1,4.3,from_gate) if opened else 0.
	gate.material_override.set_shader_parameter("recede",smoothstep(1.8,4.15,along))
	for i in boards.size():
		var q := smoothstep(.036*i,.036*i+.27,joining)
		boards[i].visible = q > 0.
		boards[i].rotation.x = (1.-q)*1.51
		boards[i].position.y = (q-1.)*(1.1+.46*cos(i))
	for i in railings.size():
		var q := smoothstep(.12+.31*(i%2),.61+.31*(i%2),joining)
		railings[i].visible = q > 0.
		railings[i].position.y = (q-1.)*1.6
		railings[i].rotation.x = (1.-q)*1.2
	middle.dock(joining)
	var away := maxf(SHORE-along,1.8*(absf(p.x)-JETTY))
	middle.raise_to(inverse_lerp(10.58,1.3,away) if opened else 0.)
	var reveal := smoothstep(SHORE-2.,SHORE,along)
	for side in [-1,1]:
		var end = ends[side]
		var reach: float = p.x*side
		var nearby := maxf(reveal,smoothstep(3.,JETTY,reach) if along >= SHORE else 0.)
		var span: Node3D = spans[side]
		span.visible = nearby > 0.
		span.position.y = -3.*(1.-nearby)
		span.rotation.z = (nearby-1.)*.86*side
		end.visible = nearby > 0.
		end.dock(nearby)
		end.raise_to(inverse_lerp(JETTY-2.,SIDE-WIDTH-1.,reach) if along >= SHORE else 0.)


func clamp_end(p: Vector3, side: int, margin: float) -> Vector3:
	var end = ends[side]
	var here: Vector3 = p - end.berth
	here.x = clampf(here.x,-WIDTH+margin,WIDTH-margin)
	here.z = clampf(here.z,-4.7+margin,4.7-margin)
	# Inset the four clipped corners of the original stone apron.
	var bevel := maxf(0.,absf(here.x)+absf(here.z)-9.04+1.5*margin)
	here.x -= .5*bevel*signf(here.x)
	here.z -= .5*bevel*signf(here.z)
	return end.berth + here


func constrain(p: Vector3, sealed: bool) -> Vector3:
	if sealed: return clamp_end(p,battle_side,.46)
	# Choose the nearest inset apron or span. Overlap only at the actual
	# openings, so a diagonal dash cannot jump across a corner of the void.
	var best := Vector3(clampf(p.x,-.94,.94),0.,maxf(p.z,-FORK))
	var hub := Vector3(clampf(p.x,-JETTY+.45,JETTY-.45),0.,clampf(p.z,-FORK-4.61,-SHORE-.51))
	var bevel := maxf(0.,absf(hub.x)+absf(hub.z+FORK)-9.34)
	hub.x -= .5*bevel*signf(hub.x)
	hub.z -= .5*bevel*signf(hub.z+FORK)
	var span := Vector3(clampf(p.x,-SIDE,SIDE),0.,clampf(p.z,-FORK-1.05,-FORK+1.05))
	var end := clamp_end(p,-1 if p.x < 0. else 1,.51)
	for candidate: Vector3 in [hub, span, end]:
		if p.distance_squared_to(candidate) < p.distance_squared_to(best):
			best = candidate
	return best
