extends Node3D
## 青团的一双眼睛：两粒又黑又亮的芝麻贴在皮外面，上面各有一笔墨线当眼皮。墨线抬起来是豆眼，压在上缘是半睁，压到底只剩一道弯线。
## 位置按球面上的朝向取，走和身子同一套变形，所以搓成长条、压扁、裂开时都贴在皮上；自己另有一根弹簧，比身子慢半拍。
## 眼皮的几种样子各是一个数，随便混着用都连续。

const Models = preload("../models.gd")
const EYE = preload("eye.gdshader")

## 芝麻三个方向的半径，正中埋多深。都按眼睛的一份算，SIZE 是一份多少米；APART 是两眼各离中线多远，按球面半径算一份。
const BALL := Vector3(0.86, 1.0, 0.42)
const DEEP := 0.10
const SIZE := 0.178
const APART := 0.36
## 眼皮的几种样子：[墨线正中多高, 线下最多露多少, 两头往下弯多少, 外眼角往上挑多少]，按芝麻的半高算。
## 墨线不往中间压低，那样会凶。
const LIDS := {
	&"bean": [1.10, 2.2, 0.62, -0.03],
	&"drowsy": [0.58, 1.7, 0.36, -0.17],
	&"pinch": [0.00, 0.42, 0.03, -0.12],
	&"droop": [0.06, 0.95, 0.04, -0.16],
	&"shut": [-0.22, 0.0, -0.34, -0.03],
}
## 平时停在哪一种，设计者选的是半睁。盯上人、出手前睁成豆眼，使劲、累了眯成缝。
static var rest := &"drowsy"
## 表情里的几个词各是哪种样子。
const SHAPES := {&"wide": &"bean", &"squint": &"pinch", &"droop": &"droop", &"shut": &"shut"}
## 量皮的走向时往两边各看多少弧度。
const STEP := 0.05
## 从镜头那边看眼睛是歪的，转回来几成。剩一点就会往中间压，看着凶，所以几乎转平。
const LEVEL := 0.95
## 慢半拍的弹簧：多硬、多稳；身子一顿，眼睛往前冲多少；最多挪多少弧度。
const SPRING := Vector2(25.0, 0.30)
const DT := 1.0 / 60.0
const SLIP := 0.32
const MOST := 0.24

static var _meshes := {}

## 左右各一只：{side, hold, ball, lids, paint, skin}。ball 是芝麻，lids 是墨线，paint 和 skin 是它们各自的材质。
var pair: Array[Dictionary] = []

## 弹簧现在让眼睛往上挪了多少弧度。
var _slip := 0.0
var _slip_speed := 0.0
var _height := INF
var _climb := 0.0
var _age := -1


func _init() -> void:
	name = "Eyes"
	for side: float in [-1.0, 1.0]:
		var hold := Node3D.new()
		var parts: Array[MeshInstance3D] = []
		for stroke in 2:
			var paint := ShaderMaterial.new()
			paint.shader = EYE
			paint.set_shader_parameter("stroke", float(stroke))
			paint.set_shader_parameter("side", side)
			paint.set_shader_parameter("size", BALL)
			paint.set_shader_parameter("deep", DEEP)
			var part := Models.part(_line() if stroke == 1 else _ball(), paint)
			part.name = "%s_%d" % ["Lid" if stroke == 1 else "Eye", side]
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part.set_meta(&"skip_overlay", true)
			part.set_meta(&"skip_edge", true)
			hold.add_child(part)
			parts.append(part)
		add_child(hold)
		pair.append({"side": side, "hold": hold, "ball": parts[0], "lids": parts[1], "paint": parts[0].material_override, "skin": parts[1].material_override})
	for i in 2:
		show_lids(i, {})


## 身子每走一步告诉它现在多高。身子猛地一停，眼睛先往前冲一点，再弹回来。age 是规则走过几步，规则停住时眼睛也停。
func ride(height: float, age: int) -> void:
	if age == _age:
		return
	_age = age
	if not is_finite(_height):
		_height = height
	var climb := (height - _height) / DT
	_slip_speed -= clampf((climb - _climb) * SLIP, -4.0, 4.0)
	_height = height
	_climb = climb
	_slip_speed -= (SPRING.x * SPRING.x * _slip + 2.0 * SPRING.y * SPRING.x * _slip_speed) * DT
	_slip = clampf(_slip + _slip_speed * DT, -MOST, MOST)


## 摆到皮上。point(朝向) 给出那一点在哪；high 是从正前方往头顶抬多少弧度，抬过头顶也连续；
## turn 是整张脸偏向一侧多少，near 是两眼往中间收到几成，grow 是放大几成。
func place(point: Callable, high: float, turn := 0.0, near := 1.0, grow := 1.0) -> void:
	var apart := asin(APART * near)
	high += _slip * near
	for eye in pair:
		var aside: float = eye.side * apart
		var at: Vector3 = point.call(_way(aside, high, turn))
		var up: Vector3 = point.call(_way(aside, high + STEP, turn)) - point.call(_way(aside, high - STEP, turn))
		var right: Vector3 = point.call(_way(aside + STEP, high, turn)) - point.call(_way(aside - STEP, high, turn))
		var out := right.cross(up).normalized()
		var wide := SIZE * grow
		# 皮上挪一个眼睛那么宽，朝向要转多少。
		var per := Vector2(right.length(), up.length()) / (STEP * 2.0)
		per = Vector2(wide / maxf(per.x, 0.05), wide / maxf(per.y, 0.05))
		up = (up - out * out.dot(up)).normalized()
		right = up.cross(out)
		var roll := _level(right, up, out)
		var hold := Basis(right, up, out) * Basis(Vector3.BACK, roll)
		eye.hold.transform = Transform3D(hold.scaled_local(Vector3.ONE * wide), at)
		# 量一量四边的皮弯下去多少，墨线的两头照着弯，贴得住。
		var bend := Vector2.ZERO
		for k in 4:
			var step := Vector2.from_angle(roll + PI * 0.5 * k) * per
			var other: Vector3 = point.call(_way(aside + step.x, high + step.y, turn))
			var off := (other - at) * hold / wide
			bend[k % 2] += clampf(-off.z, 0.0, 0.9) * 0.5
		eye.paint.set_shader_parameter("bend", bend)
		eye.skin.set_shader_parameter("bend", bend)


## 从镜头那边看，这只眼睛歪了多少，就转回来大半。身子是圆的，侧过去时靠边那只眼会往里压，看着凶。
## 贴到边上快看不见时不再管它。节点不在场景里时不转。
func _level(right: Vector3, up: Vector3, out: Vector3) -> float:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null:
		return 0.0
	# 身子压扁、拉宽会把墨线带歪，所以连着身子的变形一起看。
	var seen := camera.global_basis.inverse() * global_basis * Basis(right, up, out)
	return clampf(-atan2(seen.x.y, maxf(seen.y.y, 0.15)) * LEVEL, -0.9, 0.9) * smoothstep(-0.05, 0.5, seen.z.normalized().z)


## 照 mood.gd 算好的神情摆眼皮和眼神。glow 是瞳光最亮多少，0 是没有。
func wear(mood: RefCounted, glow: float) -> void:
	for i in pair.size():
		show_lids(i, mood.lids(i))
	look(mood.gaze(), maxf(mood.shown[mood.LIT], 0.0) * glow, clampf(mood.shown[mood.LOOSE], 0.0, 1.0))


## 第几只眼的眼皮。looks 是 {样子: 几成}，没说到的几成停在平时那种。
func show_lids(index: int, looks: Dictionary) -> void:
	var lid := lid_of(looks)
	pair[index].paint.set_shader_parameter("lid", lid)
	pair[index].skin.set_shader_parameter("lid", lid)


static func lid_of(looks: Dictionary) -> Vector4:
	var left := 1.0
	var out := Vector4.ZERO
	for key: StringName in SHAPES:
		var part: float = looks.get(key, 0.0)
		left -= part
		out += _lid(SHAPES[key]) * part
	return out + _lid(rest) * left


static func _lid(key: StringName) -> Vector4:
	var lid: Array = LIDS[key]
	return Vector4(lid[0], lid[1], lid[2], lid[3])


func look(gaze: Vector2, lit := 0.0, loose := 0.0) -> void:
	for eye in pair:
		eye.paint.set_shader_parameter("gaze", gaze)
		eye.paint.set_shader_parameter("lit", lit)
		eye.paint.set_shader_parameter("loose", loose)


## 球面上的朝向：先往旁边偏 aside，再往上抬 high，最后整张脸转 turn。+Z 是正前方。
static func _way(aside: float, high: float, turn: float) -> Vector3:
	var flat := cos(aside) * cos(high)
	return Vector3(sin(aside) * cos(turn) + flat * sin(turn), cos(aside) * sin(high), flat * cos(turn) - sin(aside) * sin(turn))


# --- 模型 ---------------------------------------------------------------

static func _ball() -> Mesh:
	if not _meshes.has(&"ball"):
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		ball.radial_segments = 32
		ball.rings = 22
		_meshes[&"ball"] = ball
	return _meshes[&"ball"]


## 一根沿 X 从 -1 到 1 的细条，横截面是圆。弯成什么样、多粗由着色器按墨线算。
static func _line() -> Mesh:
	if not _meshes.has(&"line"):
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var indices := PackedInt32Array()
		for i in 25:
			for j in 9:
				var spin := TAU * (j % 8) / 8.0
				points.append(Vector3(-cos(PI * i / 24.0), cos(spin), sin(spin)))
				normals.append(Vector3(0, cos(spin), sin(spin)))
		for i in 24:
			for j in 8:
				var a := i * 9 + j
				indices.append_array([a, a + 9, a + 1, a + 1, a + 9, a + 10])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = indices
		var line := ArrayMesh.new()
		line.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_meshes[&"line"] = line
	return _meshes[&"line"]
