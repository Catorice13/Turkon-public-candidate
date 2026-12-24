extends Node3D
## Porcelain and face move together. The feet stay articulated beneath the bowl.
const ASSET = preload("res://soy/Soy.glb")
const Slosh = preload("res://soy/slosh.gd")
var shell: MeshInstance3D
var body := Node3D.new()
var sheet: MeshInstance3D
var liquid := ShaderMaterial.new()
var solver := Slosh.new()
var feet: Array[Node3D] = []
var phase := 0.0
var gait := 0.0
var last_center := Vector3.INF
var skin_blend := 1.0
var skin_home_scale := Vector3.ONE

func _ready() -> void:
	add_child(body)
	var model := ASSET.instantiate()
	body.add_child(model)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://jiao/wash.gdshader")
		paint.set_shader_parameter("finish", 3. if part.name.contains("Eye") or part.name.contains("Mouth") or part.name.contains("Spark") else 1.)
		part.material_override = paint
		if part.name.contains("Foot"):
			part.reparent(self,false)
			feet.append(part)
		elif part.name.contains("Porcelain"): shell = part
		elif part.name.contains("BeanSkin"):
			sheet = part
			skin_home_scale = sheet.scale
		elif part.name.contains("Liquid") or part.name.contains("Bubbles"): part.hide()
	var surface := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	plane.subdivide_width = 44
	plane.subdivide_depth = 44
	surface.mesh = plane
	liquid.shader = preload("res://soy/slosh.gdshader")
	surface.material_override = liquid
	surface.custom_aabb = AABB(Vector3(-.62,.64,-.62),Vector3(1.24,.19,1.24))
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(surface)

func launch_height() -> float:
	return (body.to_global(Vector3(0.,.785,.56)) - global_position).y

func pose(dt: float, motion: Vector3, attack_pitch: float, stagger: float, squash: float, skin_visible: bool, throw_progress := 0.) -> void:
	var distance := motion.length()
	phase += distance * TAU / .83
	gait = move_toward(gait, clampf(distance / (1.22 * dt), 0., 1.), dt * 9.)
	body.position.y = .014 * absf(sin(phase)) * gait
	body.rotation = Vector3(attack_pitch + stagger*.10 + sin(phase*2.)*.03*gait, 0., sin(phase)*.062*gait)
	scale = Vector3(1.+.1*squash, maxf(.03,1.-squash), 1.+.1*squash)
	for i in feet.size():
		var angle := phase + i*PI
		feet[i].position = Vector3(0., .11*maxf(0.,sin(angle))*gait, -.13*cos(angle)*gait)
		feet[i].rotation.x = -.24*sin(angle)*gait
	var center := body.to_global(Vector3(0.,.53,0.))
	var displacement := center-last_center if last_center != Vector3.INF and center.distance_to(last_center)<.25 else Vector3.ZERO
	last_center = center
	solver.advance(dt,displacement,body.global_basis)
	liquid.set_shader_parameter("tilt",solver.tilt)
	liquid.set_shader_parameter("ripple",solver.ripple)
	# The floating skin rides the changing surface normal and lags with the fluid.
	var gradient: Vector2 = solver.tilt + solver.ripple*.50
	var slide := smoothstep(.02,1.,throw_progress)
	skin_blend = move_toward(skin_blend, 1. if skin_visible else 0., dt*5.)
	sheet.visible = skin_visible
	sheet.scale = skin_home_scale * lerpf(.56,1.,skin_blend)
	# Off-centre mesh drifts with the slosh, then slides over the lowered lip.
	sheet.position = Vector3(lerpf(gradient.x*.64,.16,slide),lerpf(-.027-gradient.x*.35,.024,slide),lerpf(gradient.y*.70,.49,slide))
	sheet.position += sheet.mesh.get_aabb().get_center()*(skin_home_scale-sheet.scale)
	sheet.rotation = Vector3(lerpf(-gradient.y*.76,-.26,slide),0.,gradient.x*.76)
