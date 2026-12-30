extends Node3D
## 水冠：大东西离开或砸进水面时，掀起来的一圈水帘和崩出去的水珠。只是好看，不伤人，所以没有红色，也不盖住地上的提示。
## 全在水面以上，正着的和倒影里的是同一份。

const Models = preload("../../whitebox_room/view/models.gd")
const Toss = preload("../../whitebox_room/view/toss.gd")
const SHADER = preload("crown.gdshader")
const SLICES := 96
const ROWS := 10
## 水帘从起来到塌下去要几秒。
const LIFE := 0.62

var drops: Toss
## [节点, 过了几秒]
var _sheets: Array[Array] = []
var _next := 0


func _init() -> void:
	name = "Crown"
	for i in 2:
		var paint := ShaderMaterial.new()
		paint.shader = SHADER
		var node := Models.part(_curtain(), paint)
		node.name = "Curtain"
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-4, 0, -4), Vector3(8, 4, 8))
		node.hide()
		add_child(node, true)
		_sheets.append([node, INF])
	var bead := SphereMesh.new()
	bead.radius = 1.0
	bead.height = 2.0
	bead.radial_segments = 10
	bead.rings = 5
	drops = Toss.new(bead, 180, {"pale": Color("e4f0f0"), "dark": Color("86aab0"), "gravity": 9.0, "stretch": 0.8, "roughness": 0.05, "glow": 0.06})
	drops.name = "Drops"
	add_child(drops)


static func _curtain() -> ArrayMesh:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var ups := PackedVector3Array()
	var index := PackedInt32Array()
	for i in SLICES + 1:
		for j in ROWS + 1:
			points.append(Vector3.RIGHT.rotated(Vector3.UP, -TAU * i / SLICES) + Vector3.UP * j / ROWS)
			ups.append(Vector3.UP)
			uvs.append(Vector2(float(i) / SLICES, float(j) / ROWS))
			if i < SLICES and j < ROWS:
				var a := i * (ROWS + 1) + j
				index.append_array([a, a + 1, a + ROWS + 1, a + 1, a + ROWS + 2, a + ROWS + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = ups
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## wide 是水帘根部的半径，tall 是最高多高，out 是往外张多少，都是米。
func burst(at: Vector3, wide: float, tall: float, out: float) -> void:
	var sheet := _sheets[_next]
	_next = (_next + 1) % _sheets.size()
	sheet[1] = 0.0
	var node: MeshInstance3D = sheet[0]
	node.position = at
	for pair: Array in [["wide", wide], ["tall", tall], ["spread", out], ["seed", _next * 3.7]]:
		node.material_override.set_shader_parameter(pair[0], pair[1])
	drops.ring(at + Vector3.UP * 0.05, wide, 34, out * 2.0, sqrt(tall) * 4.6, 0.045, 1.6)
	drops.ring(at + Vector3.UP * 0.05, wide * 0.8, 26, out * 3.2, sqrt(tall) * 3.2, 0.030, 1.6)


## 一滴水从 high 米高的地方落到 at，要几秒。
func drip(at: Vector3, high: float, seconds: float) -> void:
	drops.throw(at + Vector3.UP * high, Vector3.UP * (4.5 * seconds - high / seconds), 0.055, seconds + 0.02, 0.35)


## 小水滴落水时弹起来的一小撮。
func plop(at: Vector3) -> void:
	drops.throw(at, Vector3.UP * 2.3, 0.040, 0.7, 0.2)
	drops.ring(at, 0.05, 7, 0.55, 1.5, 0.018, 0.6)


func present(delta: float) -> void:
	drops.present(delta)
	for sheet in _sheets:
		sheet[1] += delta
		var node: MeshInstance3D = sheet[0]
		node.visible = sheet[1] < LIFE
		if node.visible:
			node.material_override.set_shader_parameter("age", sheet[1] / LIFE)


func rest() -> void:
	drops.rest()
	for sheet in _sheets:
		sheet[1] = INF
