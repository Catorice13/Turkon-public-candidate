extends Node3D
## Reuse the market bun in both worlds. Deform its expression around the eyes,
## not the GLB origin on the floor.
const Stage = preload("stage.gd")
const Shape = Stage.Shape
const Draw = Stage.Draw
const Encounter = Stage.Encounter
const Frame = Stage.Frame
const Models = Stage.Models
const Edge = preload("../../whitebox_room/view/foe_edge.gd")
const WARNING = preload("../../whitebox_room/view/warning.gdshader")
const MIST = preload("../../whitebox_room/view/mist.gdshader")
const WIDTH := 1.228593
const DOUGH = preload("dough.gdshader")
const Interlude = preload("interlude.gd")

var body := Models.read(Models.BAO)
var edge := Edge.new()
var keyline: MeshInstance3D
var eyes: Array[Node3D] = []
var brows := Node3D.new()
var act := Interlude.new()
var steam: Array[Node3D] = []
var warning: MeshInstance3D
var paint := ShaderMaterial.new()
var dough := ShaderMaterial.new()
var punch_from := Vector3.FORWARD
var clock := 0.0


func setup(stage: Stage) -> void:
	add_child(body)
	add_child(act)
	act.setup(stage)
	for node: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if "Eye" in node.name or "Spark" in node.name:
			eyes.append(node)
		if "Dough" in node.name:
			dough.shader = DOUGH
			node.material_override = dough
			edge.register_surface(node)
			# A hairline under the shared white edge keeps it legible against the mist.
			keyline = edge.shells[0].duplicate() as MeshInstance3D
			var under := keyline.material_override.duplicate() as ShaderMaterial
			under.render_priority = 2
			under.set_shader_parameter("pigment",Color("46575397"))
			under.set_shader_parameter("line_px",4.5)
			keyline.material_override = under
			node.add_child(keyline)
	body.add_child(brows)
	var face := Shape.new()
	for i: float in [-1.0, 1.0]:
		var dark := Shape.of("481f1c", Shape.GLAZE)
		var a := Vector3(i*0.132,0.482,0.597)
		var b := Vector3(i*0.302,0.561,0.485)
		face.stick(a,b,0.024,dark,12)
		face.ball(a,0.024,dark)
		face.ball(b,0.024,dark)
		var cheek := Models.part(Models.ball(1.0), Models.paint(Color("f79d83")),Vector3(i*0.35,0.301,0.487))
		cheek.rotation.y = i*0.56
		cheek.scale = Vector3(0.078,0.04,0.025)
		brows.add_child(cheek)
		var material := ShaderMaterial.new()
		material.shader = MIST
		material.set_shader_parameter("round_edge",1.0)
		material.set_shader_parameter("strength",0.85)
		material.set_shader_parameter("scale",2.8)
		var plume := Models.part(QuadMesh.new(),material)
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(plume)
		steam.append(plume)
	stage._part(brows,face)
	paint.shader = WARNING
	paint.render_priority = 2
	warning = Models.part(PlaneMesh.new(),paint)
	warning.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(warning)


func present(world: Encounter, stage: Stage, flip: Node3D) -> void:
	var draw := world.draw
	var elite := draw.outcome == Draw.ELITE
	var busy := draw.phase == Draw.REVEALING
	var age := float(draw.age)
	var big := world.foes[0] as Encounter.Champion if world.below and not world.foes.is_empty() else null
	var emerging: bool = draw.phase == Draw.DIVE and flip.stage == flip.Stage.TURN and flip._age > 0.49
	var flee := not elite and draw.phase == Draw.FIGHT and age < Encounter.ARRIVAL
	visible = emerging or is_instance_valid(world.idol) or big != null or flee or (elite and draw.phase == Draw.FIGHT)
	warning.hide()
	act.present(world)
	if not visible:
		edge.set_edge(Edge.NONE)
		return
	if big == null or big.frozen == 0:
		clock += 1.0/60.0
	var t := age/60.0
	var yaw := Frame.YAW-0.12
	var roll := 0.0
	var tilt := 0.0
	var height := 1.0+0.032*sin(clock*2.94)
	var lift := 0.035
	var size := draw.diameter/WIDTH
	var blink := 1.0-0.98*pow(maxf(0,sin(clock*3.2)),52.0)
	var mad := elite and (world.below or emerging or (draw.phase == Draw.CAMEO and age >= 76))
	transform = Transform3D.IDENTITY
	dough.set_shader_parameter("flash",1.0 if big != null and big.flash > 0 else 0.0)
	dough.set_shader_parameter("frozen",1.0 if big != null and big.frozen > 0 else 0.0)
	dough.set_shader_parameter("dent",0.0)
	dough.set_shader_parameter("twist",0.0)
	if draw.phase == Draw.READY:
		blink *= 1.0-0.97*smoothstep(1.0,1.4,t)*(1.0-smoothstep(2.3,2.7,t)) if draw.used == 0 else 1.0
	if busy:
		if draw.age == 0:
			for e in world.events:
				if e.kind == &"knock":
					punch_from = e.at.normalized().rotated(Vector3.UP,-yaw)
		var punch := exp(-2.9*t)*sin(t*15.1)*(1.0-smoothstep(0.95,1.24,t))
		dough.set_shader_parameter("hit_from",Vector2(punch_from.x,punch_from.z))
		dough.set_shader_parameter("dent",punch*1.18)
		dough.set_shader_parameter("twist",signf(punch_from.x)*1.78*sin(t*8.15)*exp(-2.1*t))
		height -= 0.46*punch
		roll = 0.15*punch*signf(world.drop.dot(Frame.right()))
		yaw += 0.36*sin(t*12.0)*exp(-t*2.4)
		blink *= maxf(0.035,smoothstep(0.19,0.45,t))
		var pondering := smoothstep(63,91,age)*(1.0-smoothstep(151,176,age))
		tilt = -0.14*pondering
		yaw += 0.38*pondering
		roll += (0.155-0.27*smoothstep(110,132,age))*pondering
		blink *= 1.0-0.55*pondering
		height -= 0.12*sin(PI*smoothstep(159,187,age))
		height += 0.095*sin(PI*smoothstep(187,210,age))
		if not draw.locked() and draw.used == 3:
			var pop := smoothstep(Draw.REVEAL-26,Draw.REVEAL-9,age)
			lift += 0.52*pop
			size *= 1.0-pop
	elif draw.phase == Draw.PREP:
		var glance := sin(age*0.055)*smoothstep(0,35,age)*(1.0-smoothstep(168,223,age))
		yaw += 0.61*glance
		roll += 0.075*glance
		height += 0.065*absf(sin(age*PI/60.0))
		if not elite:
			var fall := smoothstep(231,274,age)
			tilt = 0.23*sin(PI*smoothstep(161,209,age))+fall*1.44
			lift += 0.93*sin(PI*smoothstep(207,257,age)) - 0.69*fall
			size *= 1.0-fall
			yaw += fall*2.2
	elif draw.phase == Draw.CAMEO:
		for i in 2:
			var beat := age-48-i*21
			var squash := sin(PI*smoothstep(0,16,beat))
			height -= 0.17*squash
			roll += (1.0-i*2.0)*0.12*squash
			blink *= 1.0-0.95*squash
			size *= 1.0+0.058*smoothstep(3,15,beat)
		yaw += 0.12*smoothstep(15,70,age)
		tilt = -0.13*sin(PI*smoothstep(69,101,age))
		height -= 0.22*sin(PI*smoothstep(85,108,age))
		lift += 0.91*sin(PI*smoothstep(103,131,age))
		height -= 0.34*sin(PI*smoothstep(127,145,age))
		size *= 1.0-smoothstep(135,149,age)
	elif emerging:
		transform = stage.back.transform * Stage.at(Encounter.ARENA if elite else Encounter.ARENA+Frame.ahead()*2.1)
		if not elite:
			yaw += PI
		size *= smoothstep(0.49,0.72,flip._age)
	elif flee:
		position = Encounter.ARENA + Frame.ahead()*(2.1+age*0.126)
		yaw += PI
		lift += 1.1*absf(sin(age*PI/26.0))
		size *= 1.0-smoothstep(28,54,age)
	elif world.below:
		position = Encounter.ARENA if big == null else big.global_position
		if big != null:
			yaw = atan2(big.facing.x,big.facing.z)
			if big.run != null:
				var k := float(big.run.clock)
				var open := big.run.def.first_open()
				var airborne := smoothstep(open-19,open,k)
				height -= 0.26*smoothstep(0,31,k)*(1.0-smoothstep(31,36,k))
				height += 0.14*sin(PI*airborne) - 0.34*sin(PI*smoothstep(open-1,open+12,k))
				lift += 1.72*sin(PI*airborne)
				warning.visible = k < open
				warning.global_position = big.landing+Vector3.UP*0.094
				warning.scale = Vector3.ONE * big.run.def.strikes[0].reach
				paint.set_shader_parameter("progress",k/open)
	if big != null:
		edge.present(big)
	elif draw.phase == Draw.READY:
		edge.present(world.idol)
		if edge.current == Edge.NEAR:
			# Keep the shared reach and colour, but compensate for the four-metre silhouette.
			edge.shells[0].material_override.set_shader_parameter("line_px",3.35)
			edge.shells[0].material_override.set_shader_parameter("pigment",Color(1.58,1.56,1.46,0.99))
	else:
		edge.set_edge(Edge.NONE)
	keyline.visible = draw.phase == Draw.READY and edge.current == Edge.NEAR
	var wide := 1.0/sqrt(height)
	body.basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,tilt)*Basis(Vector3.BACK,roll)*Basis.from_scale(Vector3(wide,height,wide)*maxf(size,0.001))
	body.position = Vector3.UP*lift
	brows.visible = mad
	for eye in eyes:
		eye.scale.y = blink
		eye.position.y = (1.0-blink)*0.386
	for i in 2:
		var flow := fposmod(clock*1.56+i*0.53,1.0)
		steam[i].visible = mad
		steam[i].position = Vector3((i*2-1)*(0.16+flow*0.11),0.76+flow*0.64,0.08)
		steam[i].scale = Vector3(0.42,0.74,1.0)*sin(flow*PI)
