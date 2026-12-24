extends Node3D
## The controller supplies the physical wavefront. The curled lip and beads are paint only.
var film := ShaderMaterial.new()
var beads := ShaderMaterial.new()
var drops := MultiMeshInstance3D.new()
var radius := 0.
var seed_angle := 0.
var small := false

func setup(reach: float, friendly: bool, angle: float) -> void:
	radius = reach
	small = friendly
	seed_angle = angle
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE*radius*2.
	var layer := MeshInstance3D.new()
	layer.mesh = quad
	film.shader = preload("res://stick/oil_film.gdshader")
	film.set_shader_parameter("friendly",friendly)
	film.set_shader_parameter("phase",angle)
	film.render_priority = -3 if friendly else -4
	layer.position.y = .054 if friendly else .046
	layer.material_override = film
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(layer)
	var ball := SphereMesh.new()
	ball.radius = 1.
	ball.height = 2.
	ball.radial_segments = 12
	ball.rings = 6
	drops.multimesh = MultiMesh.new()
	drops.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	drops.multimesh.mesh = ball
	drops.multimesh.instance_count = 11 if friendly else 15
	beads.shader = preload("res://stick/droplet.gdshader")
	beads.set_shader_parameter("friendly",friendly)
	drops.material_override = beads
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drops.hide()
	add_child(drops)

func paint(front: float, tail: float) -> void:
	var fade := smoothstep(0.,.32,tail)
	film.set_shader_parameter("front",front)
	film.set_shader_parameter("fade",fade)
	if front < .9999: return
	drops.show()
	beads.set_shader_parameter("opacity",1.-smoothstep(.18,.37,tail))
	for i in drops.multimesh.instance_count:
		var u := clampf(tail/(.27+.11*sin(i*8.+seed_angle)),0.,1.)
		var a := i*2.4+seed_angle+.1*sin(i*19.)
		var axis := Vector3(sin(a),0.,cos(a))
		var size := (.036+.015*sin(i*16.3))*(1.-u*u)
		var tip := axis*radius*(.82+.1*sin(i*4.)+.17*u)
		tip.y = .044+4.*u*(1.-u)*(.25+.14*cos(a*4.))
		var b := Basis(Vector3.UP,a)*Basis(Vector3.RIGHT,u*1.7-.68)
		drops.multimesh.set_instance_transform(i,Transform3D(b.scaled_local(Vector3(1.,1.66,.86)*size),tip))
