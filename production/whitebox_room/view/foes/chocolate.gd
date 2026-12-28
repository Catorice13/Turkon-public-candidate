extends RefCounted

const Models = preload("../models.gd")
const Look = preload("../../../enemies/mall_four/chocolate/look.gd")
var tip: Node3D
var feet: Array[Node3D]
var flap: Node3D
var hull := PackedVector3Array()


func build() -> Node3D:
	var body := Models.read(Models.CHOC + "Chocolate.glb")
	Look.body(body)
	tip = body.find_child("Tip", true, false)
	flap = body.find_child("Flap", true, false)
	for key in ["Foot_L", "Foot_R"]:
		feet.append(body.find_child(key, true, false))
	for mesh: MeshInstance3D in tip.find_children("*", "MeshInstance3D", true, false):
		if mesh in feet:
			continue
		var box := mesh.get_aabb()
		for i in 8:
			hull.append(mesh.transform * box.get_endpoint(i))
	return body


func pose(foe, time: float, gait: float) -> void:
	var angle := 0.0
	var kick := 0.0
	if foe.run != null:
		var t: float = foe.run.clock - foe.run.def.first_open()
		var back := smoothstep(-40, -14, t) * (1.0 - smoothstep(-13, -5, t))
		var fall := smoothstep(-6, 0, t) * (1.0 - smoothstep(13, 46, t))
		angle = deg_to_rad(-35 * back + 90 * fall)
		kick = deg_to_rad(-12 * back + 55 * fall)
		gait = 0.0
		flap.rotation.z = 0.05 * sin(t * 1.5) * exp(-absf(t) * 0.14)
	else:
		flap.rotation.z = sin(time * 50) * 0.01 * foe.flash
	var pivot := Vector3.BACK * (0.133 if angle > 0 else -0.133)
	tip.rotation.x = angle
	tip.position = pivot - tip.basis * pivot
	var low := INF
	for point in hull:
		low = minf(low, (tip.transform * point).y)
	for i in 2:
		var foot := feet[i] as MeshInstance3D
		foot.rotation.x = kick
		foot.position.y = maxf(0, gait * (-1 if i == 0 else 1)) * 0.09
		low = minf(low, (tip.transform * foot.transform * foot.get_aabb()).position.y)
	tip.position.y -= low


static func ghosts(friendly := false) -> Node3D:
	var root := Node3D.new()
	for i in 4:
		var model := Models.read(Models.CHOC + "ChocolatePhantom.glb")
		Look.phantom(model, Models.production() + Models.CHOC, pow(0.5, i))
		if friendly:
			for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
				mesh.material_override.set_shader_parameter("stain", Color("40bda9"))
				var paint: ShaderMaterial = mesh.material_override.next_pass
				paint.set_shader_parameter("body", Color("086761"))
				paint.set_shader_parameter("wrap", Color("77e7c1"))
				paint.set_shader_parameter("glow", Color("ceffef"))
		model.position.z = i * 0.26
		model.rotation.y = PI
		root.add_child(model)
	return root
