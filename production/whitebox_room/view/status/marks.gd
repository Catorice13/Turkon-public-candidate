extends RefCounted
## 一个身体身上的状态样子：几成、长在哪里、贴在模型外面的那一层。敌人和玩家都用它，新敌人不用单独做。
## 位置全从模型上量：第一次用到时挑几个表面上的点——脚边、上沿、身侧各一圈——以后跟着零件和骨头走。
## 冰晶、热雾、毒雾和漩涡由 layer.gd 照着这里的点一次画完。只读规则。

const Statuses = preload("res://combat/statuses.gd")
const Edge = preload("../foe_edge.gd")
const SKIN = preload("ails.gdshader")
## 霉斑几块，和 ails.gdshader 的 spots 一样多。
const SPOTS := 6
const FEET := 7
const RIM := 5
## 霉斑分别在多高的地方。正前方留空，不盖脸。
const SPOT_HEIGHTS := [0.34, 0.74, 0.50, 0.66, 0.42, 0.80]
## 玩家的脸在上面两成，霉斑只长在衣服上。
const CREW_HEIGHTS := [0.30, 0.60, 0.46, 0.66, 0.36, 0.56]
## 量模型时一共最多看多少个点。
const SAMPLES := 2600
const RISE := 1.0 / 14.0
const FALL := 1.0 / 20.0
## 燃烧和中毒的雾散得慢一些。
const MIST_FALL := 1.0 / 36.0

## 表面上的一个点。有骨头的跟骨头，没有的跟零件。
class Spot:
	var mesh: MeshInstance3D
	var at := Vector3.ZERO
	var rig: Skeleton3D
	var bone := -1
	var bind := Transform3D.IDENTITY

	func world() -> Vector3:
		if rig != null:
			return mesh.global_transform * (rig.get_bone_global_pose(bone) * (bind * at))
		return mesh.global_transform * at

	func seen() -> bool:
		return mesh.is_visible_in_tree()

## 状态名 → 现在画到几成。规则里没了以后也要慢慢退，退到 0 就和没中过一样。
var shown := {}
## 刚挂上、刚跳伤时鼓一下，很快落回 0。
var pop := {}
## 雾散开了几成。快结束时从 0 走到 1，先摊开变薄再没；刚挂上时反过来聚拢。
var loose := {&"burn": 1.0, &"poison": 1.0}
## 雾落在身子后面多远：走动时往后拖，停下再聚回来。
var drag := Vector3.ZERO
## 上一次跳毒伤是画面的什么时刻，雾里跟着鼓一团。
var swelled := -INF
## 贴在模型外面的那一层。
var paint := ShaderMaterial.new()
## 画得多重。玩家轻一些。
var weight := 1.0
## 脚底到头顶、脚边一圈的半宽，按身子自己的尺度。
var box := AABB()
var feet: Array[Spot] = []
var rim: Array[Spot] = []
var sides: Array[Spot] = []
## 每个身体一个编号，花样各不相同。
var seed := 0.0
## 身子现在站在哪、朝哪。压扁、跳起、抬高都算在里面。
var place := Callable()

var _meshes: Array[MeshInstance3D] = []
var _key := ""
var _measured := false
## 雾现在聚在哪，总是慢身子一步。
var _behind := Vector3.INF
## 外形 → 挑好的点，第几个零件上的哪一点。同一种敌人只量一次。
static var _known := {}
static var _made := 0


func _init() -> void:
	paint.shader = SKIN
	for def in Statuses.ALL:
		shown[def.id] = 0.0
		pop[def.id] = 0.0
	_made += 1
	seed = fposmod(_made * 0.618034, 1.0)


## key 相同的两个身体模型也相同。place 返回身子的变换：原点在脚下，+Z 朝前。
func setup(key: String, meshes: Array[MeshInstance3D], where: Callable, heavy := 1.0) -> void:
	_key = key
	place = where
	weight = heavy
	paint.set_shader_parameter("weight", weight)
	for mesh in meshes:
		if mesh.mesh != null and not mesh.mesh is ImmediateMesh and not mesh.get_meta(&"skip_edge", false) and not mesh.get_meta(&"skip_overlay", false) and not Edge.detail(mesh.name):
			_meshes.append(mesh)


## 现在有没有东西要画。
func any() -> bool:
	for id: StringName in shown:
		if shown[id] > 0.0:
			return true
	return false


## 贴在外面的那一层现在用不用得上。
func coated() -> bool:
	return shown[&"frostbite"] > 0.0 or shown[&"burn"] > 0.0 or shown[&"poison"] > 0.0


## 照规则走一步。
func follow(statuses: Statuses, frozen := false) -> void:
	for id: StringName in shown:
		var to := statuses.strength(id)
		if id == &"freeze" and frozen:
			to = 1.0
		var fall := MIST_FALL if loose.has(id) else FALL
		shown[id] = move_toward(shown[id], to, RISE if to > shown[id] else fall)
		pop[id] = maxf(pop[id] - 1.0 / 16.0, 0.0)
	for id: StringName in loose:
		var left: int = statuses.on[id].left if statuses.on.has(id) else 0
		loose[id] = move_toward(loose[id], 1.0 - clampf(left / 24.0, 0.0, 1.0), 1.0 / 14.0)


func clear() -> void:
	for id: StringName in shown:
		shown[id] = 0.0
		pop[id] = 0.0
	for id: StringName in loose:
		loose[id] = 1.0
	swelled = -INF
	_behind = Vector3.INF


## 鼓一下：刚挂上时大，跳伤时小。
func kick(id: StringName, much: float) -> void:
	pop[id] = maxf(pop[id], much)


## 雾跟着身子走一步。瞬移时直接到位，不拉出一长条。
func trail(at: Vector3, delta: float) -> void:
	if shown[&"burn"] <= 0.0 and shown[&"poison"] <= 0.0:
		_behind = Vector3.INF
		drag = Vector3.ZERO
		return
	if not _behind.is_finite() or _behind.distance_to(at) > 2.5:
		_behind = at
	_behind = _behind.lerp(at, 1.0 - exp(-6.0 * delta))
	drag = (_behind - at) * Vector3(1.0, 0.5, 1.0)


## 身子摆到最后的位置以后，把这一刻写给贴着的那一层。
func dress(now: float) -> void:
	if not coated():
		return
	measure()
	var body: Transform3D = place.call()
	paint.set_shader_parameter("foot", body * Vector3(0, box.position.y, 0))
	paint.set_shader_parameter("tall", tall(body))
	paint.set_shader_parameter("ahead", (body.basis.z * Vector3(1, 0, 1)).normalized())
	paint.set_shader_parameter("now", now)
	paint.set_shader_parameter("frost", shown[&"frostbite"])
	paint.set_shader_parameter("burnt", shown[&"burn"])
	var rot: float = shown[&"poison"]
	paint.set_shader_parameter("mould", rot)
	if rot > 0.0:
		var size := girth(body)
		var spots := PackedVector4Array()
		for i in SPOTS:
			var at := Vector3.ZERO
			var wide := 0.0
			if i < sides.size() and sides[i].seen():
				at = sides[i].world()
				wide = size * (0.42 if i % 2 == 0 else 0.31) * (1.0 + 0.10 * pop[&"poison"])
			spots.append(Vector4(at.x, at.y, at.z, wide))
		paint.set_shader_parameter("spots", spots)


## 身子现在多高，米。
func tall(body: Transform3D) -> float:
	return maxf((body.basis * Vector3.UP).length() * box.size.y, 0.05)


## 身子大概多粗，米。高瘦的和矮胖的都取个折中。
func girth(body: Transform3D) -> float:
	var wide := body.basis.x.length() * (box.size.x + box.size.z) * 0.25
	return clampf(sqrt(wide * tall(body) * 0.5), 0.18, 1.6)


# --- 量模型 -------------------------------------------------------------

## 第一次要画时量一次；预热时先量好，打起来不用等。
func measure() -> void:
	if _measured:
		return
	_measured = true
	var kept: Variant = _known.get(_key)
	if kept == null:
		kept = _survey()
		_known[_key] = kept
	box = kept.box
	feet = _pin(kept.feet)
	rim = _pin(kept.rim)
	sides = _pin(kept.sides)


func _pin(list: Array) -> Array[Spot]:
	var out: Array[Spot] = []
	for pair: Array in list:
		out.append(_spot(_meshes[pair[0]], pair[1], pair[2]))
	return out


static func _spot(mesh: MeshInstance3D, at: Vector3, which: int) -> Spot:
	var spot := Spot.new()
	spot.mesh = mesh
	spot.at = at
	if which >= 0:
		spot.rig = mesh.get_node(mesh.skeleton)
		spot.bone = mesh.skin.get_bind_bone(which)
		if spot.bone < 0:
			spot.bone = spot.rig.find_bone(mesh.skin.get_bind_name(which))
		spot.bind = mesh.skin.get_bind_pose(which)
	return spot


## 把模型上的点粗粗看一遍：量出身子的范围，再按方位每一格挑一个最合适的。
func _survey() -> Dictionary:
	var into: Transform3D = place.call().affine_inverse()
	var seen: Array[Array] = []
	var from := Vector3.INF
	var to := -Vector3.INF
	var heights := SPOT_HEIGHTS if weight >= 1.0 else CREW_HEIGHTS
	var parts := _sources()
	for part: Array in parts:
		var mesh := _meshes[part[0]]
		var points: PackedVector3Array = part[1]
		var step := maxi(1, ceili(float(points.size()) * parts.size() / SAMPLES))
		for i in range(0, points.size(), step):
			var which := -1
			if not part[2].is_empty():
				# 认最重的那根骨头。
				var each: int = part[2].size() / points.size()
				which = part[2][i * each]
				var most: float = part[3][i * each]
				for k in range(1, each):
					if part[3][i * each + k] > most:
						most = part[3][i * each + k]
						which = part[2][i * each + k]
			var at := into * _spot(mesh, points[i], which).world()
			seen.append([part[0], points[i], which, at])
			from = from.min(at)
			to = to.max(at)
	if seen.is_empty():
		return {"box": AABB(Vector3(-0.4, 0, -0.4), Vector3(0.8, 1.0, 0.8)), "feet": [], "rim": [], "sides": []}
	var range_box := AABB(from, to - from)
	var high := maxf(range_box.size.y, 0.01)
	var most_wide := 0.01
	for one: Array in seen:
		most_wide = maxf(most_wide, Vector2(one[3].x, one[3].z).length())
	for one: Array in seen:
		# 高低和离中心多远都换成 0 到 1。
		one.append((one[3].y - from.y) / high)
		one.append(Vector2(one[3].x, one[3].z).length() / most_wide)
	return {
		"box": range_box,
		"feet": _ring(seen, FEET, func(h: float, r: float, _i: int) -> float: return r - 1.8 * h if h < 0.30 else -INF),
		"rim": _ring(seen, RIM, func(h: float, r: float, i: int) -> float: return h * (1.0 if i % 2 == 0 else 0.8) + r * 0.62),
		"sides": _ring(seen, SPOTS, func(h: float, r: float, i: int) -> float: return r - 3.2 * absf(h - heights[i])),
	}


## 每个能用的零件：[第几个, 点, 骨头, 分量]。
func _sources() -> Array[Array]:
	var out: Array[Array] = []
	for i in _meshes.size():
		var mesh := _meshes[i]
		if not mesh.is_visible_in_tree():
			continue
		for k in mesh.mesh.get_surface_count():
			var arrays: Array = mesh.mesh.surface_get_arrays(k)
			if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null or arrays[Mesh.ARRAY_VERTEX].is_empty():
				continue
			var boned: bool = mesh.skin != null and arrays[Mesh.ARRAY_BONES] != null and mesh.get_node_or_null(mesh.skeleton) is Skeleton3D
			out.append([i, arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_BONES] if boned else PackedInt32Array(), arrays[Mesh.ARRAY_WEIGHTS] if boned else PackedFloat32Array()])
	return out


## 绕身子分成 count 格，每格挑分数最高的一点。正前方正好落在两格中间。
static func _ring(seen: Array[Array], count: int, score: Callable) -> Array:
	var best := []
	var top := PackedFloat32Array()
	best.resize(count)
	top.resize(count)
	top.fill(-INF)
	for one: Array in seen:
		var at: Vector3 = one[3]
		var i := mini(floori(fposmod(atan2(at.x, at.z), TAU) / TAU * count), count - 1)
		var mark: float = score.call(one[4], one[5], i)
		if mark > top[i]:
			top[i] = mark
			best[i] = [one[0], one[1], one[2]]
	return best.filter(func(pair: Variant) -> bool: return pair != null)
