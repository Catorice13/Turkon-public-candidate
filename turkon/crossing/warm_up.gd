extends RefCounted
## 预热：把下一个场景会出现的东西在幕布后面先各画一遍。
## 显卡第一次画某种材质时要现场编译着色器，配置再高也会顿一下；不预热就会卡在敌人或飞行物第一次出现时。
## 清单从两处自动收集，新主题不用登记：
##   from_data     顺着主题、武器、道具的数据，找出全部敌人、飞行物等定义，再由外观层把每一种摆出来
##   from_scene    走一遍搭好的场景，每种不同的材质和模型格式取一件
## 每件“展品”是 [名称, Callable(架子, 位置)]。同一个对象一直留着用，已经看过的不会再列一遍。

const Crossing = preload("crossing.gd")
const PIPELINES := [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH,
	Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW]
## 连续这么多帧没有新编译才算备齐，最多等这么多帧。
const STEADY := 8
const MOST := 240
const COLUMNS := 5
const STEP := 0.8
## 场景里的材质样品缩到这么大，排得进镜头。
const SAMPLE := 0.6

## 已经画过的种类。
var shown := {}
## 每种材质留一份。引擎在最后一份用完时会把编好的着色器一起扔掉，不留着的话，换一层又要从头编。
var kept := {}
## 上一次每件的用时，供日志使用：[名称, 毫秒]。
var times: Array[Array] = []

var _shelf: Node3D
var _count := 0
var _steady := 0
var _waited := 0


## 顺着数据里的引用，找出所有某种资源，由它派生的也算：不少敌人有自己的一份定义脚本。
static func find(from: Variant, kind: Script, found: Array[Resource] = [], seen := {}) -> Array[Resource]:
	if from is Array:
		for item: Variant in from:
			find(item, kind, found, seen)
	elif from is Resource and not seen.has(from):
		seen[from] = true
		var script: Script = from.get_script()
		while script != null and script != kind:
			script = script.get_base_script()
		if script != null:
			found.append(from)
		for property in from.get_property_list():
			if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.type in [TYPE_OBJECT, TYPE_ARRAY]:
				find(from.get(property.name), kind, found, seen)
	return found


## 第一次见到时返回 true，并记下来。
func once(key: Variant) -> bool:
	if shown.has(key):
		return false
	shown[key] = true
	return true


## makers：资源脚本 → [种类名, Callable(架子, 位置, 定义)]。
func from_data(sources: Array, makers: Dictionary) -> Array[Array]:
	var out: Array[Array] = []
	for kind: Script in makers:
		for def in find(sources, kind):
			if once(def):
				var label: Variant = def.get("label")
				out.append(["%s %s" % [makers[kind][0], label if label else def.get("id")], makers[kind][1].bind(def)])
	return out


## 场景里每种不同的“材质 + 模型格式”取一件。藏起来的、镜头外的都算在内。
func from_scene(root: Node) -> Array[Array]:
	var out: Array[Array] = []
	for node: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if once([signature(node), look_of(node.material_overlay)]):
			out.append(["场景 %s" % node.name, _sample.bind(node)])
	return out


## 决定显卡要不要另编一套的因素：着色器或材质设置、顶点格式、是否投影。
static func signature(node: GeometryInstance3D) -> Array:
	var out := [node.get_class(), node.cast_shadow]
	var mesh: Mesh
	if node is MeshInstance3D:
		mesh = node.mesh
	elif node is MultiMeshInstance3D and node.multimesh != null:
		mesh = node.multimesh.mesh
	elif node is GPUParticles3D:
		mesh = node.draw_pass_1
		out.append(look_of(node.process_material))
	if mesh == null:
		out.append(look_of(node.material_override))
		return out
	for i in mesh.get_surface_count():
		out.append(mesh.surface_get_format(i) if mesh is ArrayMesh else mesh.get_class())
		var paint: Material = node.material_override
		if paint == null and node is MeshInstance3D:
			paint = node.get_surface_override_material(i)
		if paint == null:
			paint = mesh.surface_get_material(i)
		out.append(look_of(paint))
	return out


## 颜色和数值不同的两种材质共用一套着色器，不必各画一遍；开关、选项和有没有贴图不同才算两种。
static func look_of(paint: Material) -> Variant:
	if paint is ShaderMaterial:
		return paint.shader
	if paint is BaseMaterial3D or paint is ParticleProcessMaterial:
		var out := [paint.get_class()]
		for property: Array in _switches(paint):
			var value: Variant = paint.get(property[0])
			out.append(value != null if property[1] else value)
		return out
	return paint


## 一类材质里会影响着色器的属性：[属性名, 是不是贴图]。
static var _switch_names := {}


static func _switches(paint: Material) -> Array:
	var kind := paint.get_class()
	if not _switch_names.has(kind):
		var rows: Array[Array] = []
		for property in paint.get_property_list():
			if property.usage & PROPERTY_USAGE_STORAGE and property.type in [TYPE_BOOL, TYPE_INT, TYPE_OBJECT] and property.name not in ["render_priority", "next_pass", "script"]:
				rows.append([property.name, property.type == TYPE_OBJECT])
		_switch_names[kind] = rows
	return _switch_names[kind]


## 一件东西身上的全部材质。
static func paints(node: GeometryInstance3D) -> Array[Material]:
	var out: Array[Material] = [node.material_override, node.material_overlay]
	var meshes: Array[Mesh] = []
	if node is MeshInstance3D:
		meshes.append(node.mesh)
		for i in node.get_surface_override_material_count():
			out.append(node.get_surface_override_material(i))
	elif node is MultiMeshInstance3D and node.multimesh != null:
		meshes.append(node.multimesh.mesh)
	elif node is GPUParticles3D:
		meshes.append(node.draw_pass_1)
		out.append(node.process_material)
	for mesh in meshes:
		if mesh != null:
			for i in mesh.get_surface_count():
				out.append(mesh.surface_get_material(i))
	return out.filter(func(paint: Material) -> bool: return paint != null)


func _keep(root: Node) -> void:
	for node: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		for paint in paints(node):
			var look: Variant = look_of(paint)
			if not kept.has(look):
				kept[look] = paint


static func _sample(shelf: Node3D, at: Vector3, from: GeometryInstance3D) -> void:
	var copy: GeometryInstance3D = from.duplicate(0)
	shelf.add_child(copy)
	copy.visible = true
	copy.visibility_range_begin = 0.0
	copy.visibility_range_end = 0.0
	var box := copy.get_aabb()
	var scale := SAMPLE / maxf(maxf(box.size.x, box.size.y), maxf(box.size.z, 0.01))
	copy.transform = Transform3D(Basis.from_scale(Vector3.ONE * scale), at - box.get_center() * scale + Vector3.UP * 0.4)


## 交给过场执行的工作：一帧摆一件，全部摆完后等编译停下来，最后收走架子。
## parent 下会临时多一个架子，摆在 at 周围，那里必须在镜头里。
func jobs(parent: Node3D, at: Vector3, exhibits: Array[Array], after := Callable()) -> Array[Array]:
	var out: Array[Array] = []
	times = []
	_count = 0
	_steady = 0
	_waited = 0
	out.append(["架子", func() -> void:
		_shelf = Node3D.new()
		parent.add_child(_shelf)
		_shelf.global_position = at])
	for i in exhibits.size():
		out.append([exhibits[i][0], _show.bind(i, exhibits[i])])
	out.append(["等待编译", _settle])
	out.append(["收起架子", func() -> void:
		if after.is_valid():
			after.call()
		_keep(_shelf)
		_shelf.free()])
	return out


func _show(i: int, exhibit: Array) -> int:
	var began := Time.get_ticks_usec()
	exhibit[1].call(_shelf, Vector3(i % COLUMNS - COLUMNS / 2, 0, (i / COLUMNS) % 3 - 1) * STEP)
	times.append([exhibit[0], (Time.get_ticks_usec() - began) / 1000.0])
	return Crossing.NEXT_FRAME


func _settle() -> int:
	var now := compiled()
	_steady = _steady + 1 if now == _count else 0
	_count = now
	_waited += 1
	return Crossing.DONE if _steady >= STEADY or _waited >= MOST else Crossing.AGAIN


## 到现在为止一共现场编译过多少条管线。
static func compiled() -> int:
	var sum := 0
	for monitor: Performance.Monitor in PIPELINES:
		sum += int(Performance.get_monitor(monitor))
	return sum
