extends Node3D
## Local stage business only. All props follow the draw clock; none can be targeted.
const Stage = preload("stage.gd")
const Frame = Stage.Frame
const Draw = Stage.Draw
const Models = Stage.Models
const Shape = Stage.Shape
const GUARD = preload("guard.gdshader")

var glass := ShaderMaterial.new()
var dome: MeshInstance3D
var clasp := Node3D.new()
var thought := Node3D.new()
var ideas: Array[Node3D] = []
var little: Array[Node3D] = []
var guarded := 0.0
var pulse := 0.0


func setup(stage: Stage) -> void:
	rotation.y = Frame.YAW
	glass.shader = GUARD
	glass.render_priority = 1
	glass.set_shader_parameter("cloud", Stage.Weather.cloud())
	var bubble := SphereMesh.new()
	bubble.radius = 1.0
	bubble.height = 2.0
	bubble.radial_segments = 72
	bubble.rings = 40
	dome = Models.part(bubble,glass)
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dome)
	add_child(clasp)
	var lock := Shape.new()
	var keyhole := Shape.of("193c43",Shape.GLAZE)
	lock.dressed(Stage.at(Vector3(0,-0.14,0)),Vector3(0.42,0.31,0.13),0.05,Stage.GOLD)
	lock.dressed(Stage.at(Vector3(0,-0.10,0.052)),Vector3(0.35,0.23,0.055),0.03,Stage.INK)
	lock.ball(Vector3(0,0.042,0.10),0.052,Stage.GOLD)
	lock.block(Stage.at(Vector3(0,-0.065,0.104)),Vector3(0.052,0.12,0.024),0.004,Stage.GOLD)
	for i in 14:
		var a := PI*i/14
		var b := PI*(i+1)/14
		lock.stick(Vector3(cos(a)*0.122,0.166+sin(a)*0.175,0),Vector3(cos(b)*0.122,0.166+sin(b)*0.175,0),0.035,Stage.GOLD,10)
	for side in [-1,1]:
		lock.ball(Vector3(side*0.12,0.02,0.094),0.025,keyhole)
	stage._part(clasp,lock)
	add_child(thought)
	var puff := Shape.new()
	for bead: Vector3 in [Vector3(-0.77,-0.46,0.078),Vector3(-0.55,-0.32,0.128),Vector3(-0.26,0.04,0.365),Vector3(0.06,0.16,0.46),Vector3(0.43,0.06,0.324),Vector3(0.155,-0.10,0.34)]:
		puff.ball(Vector3(bead.x,bead.y,0),bead.z,Stage.PAPER,24,16)
	var cloud := stage._part(thought,puff)
	cloud.material_override = Models.paint(Color("fff3da"),0.98,0.30)
	cloud.scale.z = 0.27
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for source in [stage.basket,stage.chest]:
		var idea := source.duplicate() as Node3D
		thought.add_child(idea)
		ideas.append(idea)
		for mesh in idea.find_children("*","MeshInstance3D",true,false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 2:
		var bun := Models.read(Models.BAO)
		little.append(bun)
		add_child(bun)
	hide()


func present(world: Stage.Encounter) -> void:
	var draw := world.draw
	var age := float(draw.age)
	var r := draw.diameter*0.5
	visible = draw.phase in [Draw.READY,Draw.REVEALING,Draw.PRIZE,Draw.PREP,Draw.CAMEO] and is_instance_valid(world.idol)
	if not visible:
		guarded = 0.0
		return
	var sealed := draw.phase == Draw.PRIZE or (draw.phase == Draw.REVEALING and draw.age >= Draw.REBOUND)
	if draw.phase == Draw.REVEALING and draw.used == 3 and not draw.locked() and age >= Draw.DECIDE:
		sealed = false
	guarded = move_toward(guarded,1.0 if sealed else 0.0,0.036 if sealed else 0.085)
	if draw.phase == Draw.READY:
		guarded = 0.0
	pulse = maxf(0.0,pulse-0.064)
	for e in world.events:
		if e.kind == &"hit" and e.target == world.idol and guarded > 0.7:
			pulse = 1.0
	dome.visible = guarded > 0.0
	dome.position.y = r*0.49
	dome.scale = Vector3(1.16,1.22,1.16)*r*(1.0+0.018*pulse)
	glass.set_shader_parameter("close",guarded)
	glass.set_shader_parameter("pulse",pulse)
	clasp.visible = guarded > 0.23
	clasp.position = Vector3(0,r*0.30,r*1.165)
	clasp.scale = Vector3.ONE*(0.001+1.28*smoothstep(0.23,0.68,guarded))
	clasp.rotation.z = 0.15*pulse*sin(age*0.95)
	thought.visible = draw.phase == Draw.REVEALING and age >= 68 and age < Draw.DECIDE
	if thought.visible:
		var size := smoothstep(68,86,age)*(1.0-smoothstep(157,Draw.DECIDE,age))
		thought.scale = Vector3.ONE*maxf(0.001,size)
		thought.position = Vector3(r*0.92,r*1.51+0.16+0.065*sin(age*0.11),0.6)
		for i in 2:
			var show_idea := smoothstep(80+i*41,94+i*41,age)*(1.0-smoothstep(115+i*41,124+i*41,age))
			var idea := ideas[1-i if draw.used%2 == 1 else i]
			idea.visible = show_idea > 0.01
			idea.position = Vector3(0.095,-0.155,0.39)
			idea.rotation = Vector3(0.1,0.28*sin(age*0.09),0.10*sin(age*0.14))
			idea.scale = Vector3.ONE*(0.001+0.68*show_idea)
	for i in 2:
		var bun := little[i]
		bun.visible = draw.phase in [Draw.PREP,Draw.CAMEO]
		if not bun.visible:
			continue
		var side := i*2.0-1.0
		var prep := draw.phase == Draw.PREP
		var hop := age if prep else age+Draw.PREPARE
		var show_up := smoothstep(i*18,i*18+34,hop)
		var leap := 0.0
		if not prep:
			leap = smoothstep(18+i*21,55+i*21,age)
		elif draw.outcome == Draw.MOB:
			leap = smoothstep(158+i*23,208+i*23,age)
		var arc := sin(PI*leap)
		var bounce := absf(sin((hop-i*16)*PI/60))
		var scale_by := show_up*(1.0-smoothstep(0.66,1,leap))
		bun.visible = scale_by > 0.001
		var x := (r+1.04)*lerpf(0.45,1.0,show_up)
		var y := 0.06+0.40*bounce+1.9*sin(PI*show_up)
		if prep:
			x *= 1.0+0.085*arc
			y += 0.67*arc-0.50*leap
		else:
			x *= 1.0-leap
			y += 1.1*arc+leap*r*1.43
		bun.position = Vector3(x*side,y,0.12+0.47*show_up+0.42*sin(hop*0.026+i))
		bun.rotation = Vector3(0,-side*(0.27+0.45*bounce),side*(0.12*bounce-0.54*arc))
		bun.scale = Vector3(1.02-0.06*bounce,0.84+0.21*bounce,1.0)*maxf(0.001,0.84*scale_by)
