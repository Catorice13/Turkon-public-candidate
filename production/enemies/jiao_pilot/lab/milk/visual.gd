extends Node3D
## The approved export supplies the bottle, seal, face and feet. The straight straw is articulated here.
const ASSET = preload("res://milk/Milk.glb")
const Slosh = preload("res://soy/slosh.gd")
var shell: MeshInstance3D
var seal: MeshInstance3D
var feet: Array[MeshInstance3D] = []
var eyes: Array[Dictionary] = []
var body := Node3D.new()
var straw := Node3D.new()
var milk := MeshInstance3D.new()
var milk_shape := CylinderMesh.new()
var bottle_paint := ShaderMaterial.new()
var wave := Slosh.new()
var phase := 0.
var gait := 0.
var pose_time := 0.
const STRAW_LENGTH := .326

func _ready() -> void:
	add_child(body)
	var imported := ASSET.instantiate()
	body.add_child(imported)
	bottle_paint.shader = preload("res://milk/bottle.gdshader")
	for part: MeshInstance3D in imported.find_children("*", "MeshInstance3D", true, false):
		var tag := str(part.name)
		if tag.contains("Straw") or tag.contains("Mouthpiece"):
			part.hide()
			continue
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://jiao/wash.gdshader")
		paint.set_shader_parameter("finish",3. if tag.contains("Eye") or tag.contains("Spark") else 1.)
		part.material_override = paint
		if tag.contains("Bottle") and not tag.contains("Ink"):
			shell = part
			part.material_override = bottle_paint
		elif tag.contains("Cap"):
			seal = part
		elif tag.contains("Foot"):
			part.reparent(self,false)
			feet.append(part)
		elif tag.contains("Eye") or tag.contains("Spark"):
			eyes.append({"part":part,"home":part.position})
	body.add_child(straw)
	straw.position = Vector3(0.,1.215,0.)
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://milk/straw.gdshader")
	var tube := CylinderMesh.new()
	tube.height = STRAW_LENGTH
	tube.top_radius = .056
	tube.bottom_radius = .056
	tube.cap_top = false
	tube.cap_bottom = false
	put_mesh(straw,tube,glass,STRAW_LENGTH*.5)
	var teal := pigment(Color("518683"))
	for height in [.021,.076,STRAW_LENGTH-.008]:
		var rim := TorusMesh.new()
		rim.inner_radius = .035
		rim.outer_radius = .058
		rim.rings = 18
		rim.ring_segments = 8
		put_mesh(straw,rim,teal,height)
	milk_shape.top_radius = .040
	milk_shape.bottom_radius = .040
	milk.mesh = milk_shape
	milk.material_override = pigment(Color("fff5d7"))
	straw.add_child(milk)
	milk.hide()

func pigment(color: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = color
	return paint

func put_mesh(parent: Node3D, mesh: Mesh, material: Material, height: float) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position.y = height
	parent.add_child(node)

func muzzle() -> Vector3:
	return straw.to_global(Vector3.UP*STRAW_LENGTH)

func pose(dt: float, motion: Vector3, ready: float, fill: float, spraying: bool, death: float) -> void:
	pose_time += dt
	phase += motion.length()*TAU/.83
	gait = move_toward(gait,clampf(motion.length()/(dt*1.35),0.,1.),dt*8.)
	body.position.y = .026*absf(sin(phase))*gait
	body.rotation = Vector3(-.085*ready+.027*sin(phase*2.)*gait,0.,.065*sin(phase)*gait)
	for i in feet.size():
		var angle := phase+PI*i
		feet[i].position = Vector3(0.,.10*maxf(0.,sin(angle))*gait,-.127*cos(angle)*gait)
		feet[i].rotation.x = -.24*sin(angle)*gait
	for eye in eyes:
		eye.part.position = eye.home + Vector3.UP*.013*ready
	straw.rotation.x = .07+.49*ready+.014*sin(phase*3.)*gait
	milk.visible = fill > .002 and death < .1
	if milk.visible:
		milk_shape.height = maxf(.002,STRAW_LENGTH * clampf(fill,0.,1.))
		milk.position.y = milk_shape.height*.5
	if spraying: straw.rotation.x += .025*sin(pose_time*45.)
	wave.advance(dt,motion,body.global_basis)
	bottle_paint.set_shader_parameter("tilt",(wave.tilt+wave.ripple*.45).limit_length(.12))
	scale = Vector3(1.+.10*death,maxf(.04,1.-death),1.+.10*death)
