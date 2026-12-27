extends RefCounted
## 读取仓库 production 里现成的模型，或拼出占位模型。
## 这些模型还没有通过正式验收，所以只在测试房里读取，不复制进 turkon/。

const MUYE := "action_graybox/sandbox/graybox_action/muye_r09/muye_r09.glb"
const BAO := "enemies/jiao_pilot/lab/dough/CR_Bao.glb"
const JIAO := "enemies/jiao_pilot/lab/jiao/Jiao.glb"
const MARKET := "enemies/jiao_pilot/lab/"
const CHOC := "enemies/mall_four/chocolate/"
const ICE := "enemies/mall_four/ice_cream_r2/"
const LOAF := "enemies/jiao_pilot/lab/shared/baguette.glb"

const Wear = preload("../../characters/muye/wear.gd")

static var _cache := {}


## 测试房总是以 --path turkon 启动，production 就在工程目录旁边。
static func production() -> String:
	return ProjectSettings.globalize_path("res://").path_join("../production/").simplify_path() + "/"


static func read(path: String) -> Node3D:
	if not _cache.has(path):
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if document.append_from_file((production() + path).simplify_path(), state) != OK:
			push_warning("找不到模型 %s，改用占位外形。" % path)
			return null
		var scene: Node3D = document.generate_scene(state)
		for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			for i in mesh.mesh.get_surface_count():
				var material := mesh.mesh.surface_get_material(i) as BaseMaterial3D
				if material != null and mesh.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR:
					material.vertex_color_use_as_albedo = true
					material.roughness = 0.62
		_cache[path] = scene
	return _cache[path].duplicate()


static func forget() -> void:
	for scene: Node3D in _cache.values():
		scene.free()
	_cache.clear()
	Wear.forget()


static func paint(color: Color, roughness := 0.6, glow := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	return material


static func part(mesh: Mesh, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	return node


static func ball(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	return mesh


static func baguette() -> Node3D:
	var model := Wear.baguette()
	if model == null:
		model = read(LOAF)
	if model != null:
		return model
	var root := Node3D.new()
	var loaf := CapsuleMesh.new()
	loaf.radius = 0.075
	loaf.height = 1.3
	var node := part(loaf, paint(Color("c98a45")), Vector3(0, 0, 0.65))
	node.rotation.x = PI * 0.5
	root.add_child(node)
	return root


## 紫糯玉米：棒芯加一圈圈玉米粒，尾部两片苞叶。
static func corn() -> Node3D:
	var root := Node3D.new()
	var kernels := MultiMesh.new()
	kernels.transform_format = MultiMesh.TRANSFORM_3D
	kernels.use_colors = true
	kernels.mesh = ball(0.026)
	var paint_kernel := paint(Color.WHITE, 0.28)
	paint_kernel.vertex_color_use_as_albedo = true
	var rows := 15
	var around := 11
	kernels.instance_count = rows * around
	for i in rows:
		var z := 0.14 + 0.60 * i / (rows - 1.0)
		var radius := 0.078 * sqrt(clampf(1.0 - pow(maxf(z - 0.42, 0.0) / 0.37, 2.4), 0.04, 1.0))
		for j in around:
			var turn := TAU * (j + 0.5 * (i % 2)) / around
			kernels.set_instance_transform(i * around + j, Transform3D(Basis.IDENTITY, Vector3(cos(turn) * radius, sin(turn) * radius, z)))
			kernels.set_instance_color(i * around + j, Color("5b2a6e").lerp(Color("efe3ee"), 0.85 if (i * 7 + j * 5) % 9 == 0 else 0.08 * ((i + j) % 3)))
	var cob := MultiMeshInstance3D.new()
	cob.multimesh = kernels
	cob.material_override = paint_kernel
	root.add_child(cob)
	var core := CapsuleMesh.new()
	core.radius = 0.072
	core.height = 0.62
	var inner := part(core, paint(Color("3c1c49")), Vector3(0, 0, 0.42))
	inner.rotation.x = PI * 0.5
	root.add_child(inner)
	for side: float in [-1.0, 1.0]:
		var husk := PrismMesh.new()
		husk.size = Vector3(0.11, 0.34, 0.02)
		var leaf := part(husk, paint(Color("8fae5c"), 0.7), Vector3(side * 0.085, 0, 0.08))
		leaf.rotation = Vector3(-PI * 0.5, 0, side * 0.5)
		root.add_child(leaf)
	return root


## 木桩：一根扎在地上的桩子，缠两圈草绳，顶上一块靶心。
static func dummy(radius: float) -> Node3D:
	var root := Node3D.new()
	var wood := paint(Color("a57a4c"), 0.8)
	for piece: Array in [[radius * 0.62, 1.15, 0.575, wood], [radius * 0.72, 0.16, 0.42, paint(Color("e2cf9a"), 0.9)],
			[radius * 0.72, 0.16, 0.86, paint(Color("e2cf9a"), 0.9)], [radius, 0.10, 0.05, paint(Color("7b5a38"), 0.9)], [radius * 0.40, 0.03, 1.165, paint(Color("c4513a"), 0.6)]]:
		var log := CylinderMesh.new()
		log.top_radius = piece[0]
		log.bottom_radius = piece[0]
		log.height = piece[1]
		root.add_child(part(log, piece[3], Vector3.UP * piece[2]))
	var arm := CylinderMesh.new()
	arm.top_radius = radius * 0.2
	arm.bottom_radius = radius * 0.2
	arm.height = radius * 3.6
	var bar := part(arm, wood, Vector3.UP * 0.66)
	bar.rotation.z = PI * 0.5
	root.add_child(bar)
	return root


static func popcorn(radius: float) -> Node3D:
	var root := Node3D.new()
	var cream := paint(Color("fbf3dc"), 0.75)
	for i in 6:
		var turn := TAU * i / 6.0
		var offset := Vector3(cos(turn), sin(turn * 2.0) * 0.6, sin(turn)) * radius * 0.5
		root.add_child(part(ball(radius * (0.5 + 0.12 * (i % 3))), cream, offset))
	root.add_child(part(ball(radius * 0.42), paint(Color("6b3a7d"), 0.4), Vector3(0, radius * 0.35, 0)))
	return root
