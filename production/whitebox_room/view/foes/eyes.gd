extends Node3D
## 青团的一双眼睛：又黑又亮的眼珠陷在皮里，上下眼皮也是糯米皮，平平地盖下来。不皱眉、不鼓包，看着沉，但不凶。
## 位置按球面上的朝向取，走和身子同一套变形，所以搓成长条、压扁、裂开时都贴在皮上。
## 眼皮的几种样子做成形变，开合、眯、瞪、垂各是一个数，随便混着用都连续。

const Dough = preload("dough.gd")
const Models = preload("../models.gd")
const EYE = preload("eye.gdshader")

## 眼珠三个方向的半径，埋多深；眼皮边多厚；眼窝伸到多远。都按眼睛的一份算，SIZE 是一份多少米；APART 是两眼各离中线多远，按球面半径算一份。
const BALL := Vector3(0.88, 1.0, 0.40)
const DEEP := 0.18
const RIM := 0.05
const MOUND := Vector2(1.36, 1.40)
const SIZE := 0.155
const APART := 0.30
## 眼皮的几种样子：上眼皮边在中间多高，下眼皮边在中间多低，往外挑多少，眼皮多鼓，上、下两条边有多弯（越小越弯得开）。
## 上缘别压平：上面一条直线、下面一个半圆，远看就是一张咧开的嘴。
const LIDS := {
	&"bean": [0.90, 0.94, -0.03, 0.03, 0.52, 0.55],
	&"drowsy": [0.42, 0.90, -0.12, 0.05, 0.60, 0.62],
	&"pinch": [-0.02, 0.44, -0.10, 0.07, 0.75, 0.90],
	&"droop": [0.02, 0.62, -0.24, 0.05, 0.75, 0.80],
	&"shut": [-0.60, 0.68, -0.06, 0.05, 0.95, 0.95],
}
## 平时停在哪一种：芝麻豆眼 bean、半睁 drowsy、眯眯眼 pinch。设计者还没挑定，换一种只改这一个词。
## 三种是同一双眼睛，不管平时停在哪种，盯上人、出手前都睁成豆眼，使劲、累了都眯成缝。
static var rest := &"drowsy"
## 眼皮网格带的形变，各是哪种样子。
const SHAPES := {&"wide": &"bean", &"squint": &"pinch", &"droop": &"droop", &"shut": &"shut"}
const ACROSS := 22
## 量皮的走向时往两边各看多少弧度。
const STEP := 0.05
## 从镜头那边看眼睛是歪的，转回来几成。
const LEVEL := 0.75
## 从眼皮里侧到鼓包外沿分几行。前三行是眼皮边的厚度。
const ROWS := [-1.0, -0.5, 0.0, 0.05, 0.11, 0.18, 0.27, 0.38, 0.50, 0.63, 0.76, 0.88, 1.0]

static var _meshes := {}

## 左右各一只：{hold, ball, lids, paint}。
var pair: Array[Dictionary] = []
## 身子的皮。眼窝边上不留油斑，身子和眼皮按同一条线让开，要告诉它眼睛在哪。
var coat: ShaderMaterial


func _init() -> void:
	name = "Eyes"
	for side: float in [-1.0, 1.0]:
		var hold := Node3D.new()
		var paint := ShaderMaterial.new()
		paint.shader = EYE
		var ball := Models.part(_ball(), paint, Vector3(0, 0, -DEEP))
		ball.name = "Eye_%d" % side
		ball.scale = BALL
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var skin := Dough.skin()
		skin.set_shader_parameter("lid", 1.0)
		skin.set_shader_parameter("ball", Vector4(BALL.x, BALL.y, BALL.z, DEEP))
		var lids := Models.part(_lids(side), skin)
		lids.name = "Lid_%d" % side
		ball.set_meta(&"skip_overlay", true)
		lids.set_meta(&"skip_overlay", true)
		hold.add_child(ball)
		hold.add_child(lids)
		add_child(hold)
		pair.append({"side": side, "hold": hold, "ball": ball, "lids": lids, "paint": paint, "skin": skin})


## 摆到皮上。point(朝向) 给出那一点在哪；high 是从正前方往头顶抬多少弧度，抬过头顶也连续；
## turn 是整张脸偏向一侧多少，near 是两眼往中间收到几成，grow 是放大几成。
func place(point: Callable, high: float, turn := 0.0, near := 1.0, grow := 1.0) -> void:
	var apart := asin(APART * near)
	var seats := PackedVector3Array()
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
		# 眼睛自己的横和竖，在皮上各是往哪边。
		var along := Vector2.from_angle(roll) * per
		var across := Vector2.from_angle(roll + PI * 0.5) * per
		# 量一量四边的皮弯下去多少，眼皮照着弯，边上就和身子接得上。
		var bend := Vector4.ZERO
		for k in 4:
			var far: float = [1.45, -1.45, 1.2, -1.2][k]
			var step := (along if k < 2 else across) * far
			var other: Vector3 = point.call(_way(aside + step.x, high + step.y, turn))
			var off := (other - at) * hold / wide
			if k < 2:
				bend[k] = clampf(-off.z / maxf(off.x * off.x, 0.3), -0.1, 0.8)
			else:
				# 弦转过的角度是弧的一半。
				var half := atan2(-off.z, absf(off.y))
				if off.y * far < 0.0:
					half = PI - half
				bend[k] = 2.0 * sin(half) / maxf(Vector2(off.y, off.z).length(), 0.3)
		var seat := [_way(aside, high, turn), _slope(aside, high, turn, along), _slope(aside, high, turn, across)]
		seats.append_array(PackedVector3Array(seat))
		eye.skin.set_shader_parameter("seat", seat[0])
		eye.skin.set_shader_parameter("seat_right", seat[1])
		eye.skin.set_shader_parameter("seat_up", seat[2])
		eye.skin.set_shader_parameter("bend", bend)
	for paint: ShaderMaterial in [coat, pair[0].skin, pair[1].skin]:
		if paint != null:
			paint.set_shader_parameter("eyes_at", seats)


## 从 (aside, high) 往 along 那边挪，朝向变得多快。
static func _slope(aside: float, high: float, turn: float, along: Vector2) -> Vector3:
	return (_way(aside + along.x * 0.2, high + along.y * 0.2, turn) - _way(aside - along.x * 0.2, high - along.y * 0.2, turn)) / 0.4


## 从镜头那边看，这只眼睛歪了多少，就转回来大半。身子是圆的，侧过去时靠边那只眼会往里压，看着凶。
## 贴到边上快看不见时不再管它。节点不在场景里时不转。
func _level(right: Vector3, up: Vector3, out: Vector3) -> float:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null:
		return 0.0
	var seen := camera.global_basis.inverse() * global_basis.orthonormalized() * Basis(right, up, out)
	return clampf(-atan2(seen.x.y, maxf(seen.x.x, 0.2)) * LEVEL, -0.6, 0.6) * smoothstep(-0.05, 0.5, seen.z.z)


## 照 mood.gd 算好的神情摆眼皮和眼神。glow 是瞳光最亮多少，0 是没有。
func wear(mood: RefCounted, glow: float, flash := false) -> void:
	for i in pair.size():
		show_lids(i, mood.lids(i))
		pair[i].skin.set_shader_parameter("flash", 0.42 if flash else 0.0)
	look(mood.gaze(), maxf(mood.shown[mood.LIT], 0.0) * glow, clampf(mood.shown[mood.LOOSE], 0.0, 1.0))


## 第几只眼的眼皮。looks 是 {样子: 几成}。
func show_lids(index: int, looks: Dictionary) -> void:
	var lids: MeshInstance3D = pair[index].lids
	for i in lids.get_blend_shape_count():
		lids.set_blend_shape_value(i, looks.get(lids.mesh.get_blend_shape_name(i), 0.0))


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
	if not _meshes.has(0.0):
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		ball.radial_segments = 28
		ball.rings = 14
		_meshes[0.0] = ball
	return _meshes[0.0]


## 眼珠表面在 (x, y) 处多高。
static func _over(x: float, y: float) -> float:
	return BALL.z * sqrt(maxf(1.0 - pow(x / BALL.x, 2.0) - pow(y / BALL.y, 2.0), 0.0)) - DEEP


## 上下两片合成一张网格，按眼睛半宽 1 米写，朝 +Z。
static func _lids(side: float) -> ArrayMesh:
	var tag := [side, rest]
	if _meshes.has(tag):
		return _meshes[tag]
	var row := ACROSS + 1
	var indices := PackedInt32Array()
	for half in 2:
		var first := half * ROWS.size() * row
		for i in ROWS.size() - 1:
			for j in ACROSS:
				var a := first + i * row + j
				if (half == 0) == (side > 0.0):
					indices.append_array([a, a + row, a + 1, a + 1, a + row, a + row + 1])
				else:
					indices.append_array([a, a + 1, a + row, a + 1, a + row + 1, a + row])
	var arrays := _sheet(side, LIDS[rest], indices)
	var uv := PackedVector2Array()
	for half in 2:
		for i in ROWS.size():
			for j in row:
				uv.append(Vector2(0.25 + 0.05 * side + 0.06 * (float(j) / ACROSS - 0.5), 0.40 + 0.03 * i / ROWS.size() * (1.0 if half == 1 else -1.0)))
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var colors := PackedColorArray()
	for half in 2:
		for t: float in ROWS:
			for j in row:
				# 绿：眼皮边那一圈薄皮，透亮一点。
				colors.append(Color(clampf(t + 1.0, 0.0, 1.0), exp(-pow((t - 0.03) / 0.09, 2.0)) if t > -0.6 else 0.0, 1))
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var out := ArrayMesh.new()
	out.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var shapes: Array[Array] = []
	for key: StringName in SHAPES:
		out.add_blend_shape(key)
		shapes.append(_sheet(side, LIDS[SHAPES[key]], indices))
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
	_meshes[tag] = out
	return out


static func _sheet(side: float, lid: Array, indices: PackedInt32Array) -> Array:
	var points := PackedVector3Array()
	for half in 2:
		var way := 1.0 if half == 0 else -1.0
		for t: float in ROWS:
			for j in ACROSS + 1:
				# 眼角处密一点。outer 从内眼角 -1 到外眼角 1。
				var outer := -cos(PI * j / ACROSS)
				var arc := sqrt(maxf(1.0 - outer * outer, 0.0))
				var edge := Vector2(outer * BALL.x, ((lid[0] * pow(arc, lid[4]) if half == 0 else -lid[1] * pow(arc, lid[5])) + lid[2] * outer) * BALL.y)
				var rim := Vector2(MOUND.x * outer, way * MOUND.y * arc)
				var on_ball := maxf(_over(edge.x, edge.y), -0.02)
				var at := edge.lerp(rim, maxf(t, 0.0))
				var high := on_ball + RIM
				if t < -0.75:
					high = on_ball - 0.06
				elif t < 0.0:
					# 眼皮边往眼里探一点，边是圆的。
					at.y -= way * 0.025 * arc
					high = on_ball + RIM * 0.55
				else:
					# 越往外越平，最后贴着圆身子没进皮里，看不出接缝。
					var fall := 1.0 - pow(1.0 - t, 2.2)
					high = lerpf(high, -0.03, fall)
					# 上面鼓成眉骨，紧挨着眼皮边有一道褶；下面只有浅浅一条卧蚕。
					var bulge: float = lid[3] if half == 0 else lid[3] * 0.5
					high += bulge * pow(sin(PI * pow(t, 0.62)), 2.0) * lerpf(0.55, 1.0, arc)
					if half == 0:
						high -= 0.02 * arc * exp(-pow((t - 0.11) / 0.05, 2.0))
					# 眼皮总在眼珠外面，闭着时也包得住。
					high = maxf(high, _over(at.x, at.y) + 0.045)
				points.append(Vector3(at.x * side, at.y, high))
	var normals := Dough.lean(points, indices)
	# 眼角两片接在一起的那条线，法线合成一个方向。
	var row := ACROSS + 1
	var second := ROWS.size() * row
	for i in ROWS.size():
		for j: int in [0, ACROSS]:
			var both := normals[i * row + j] + normals[second + i * row + j]
			normals[i * row + j] = both
			normals[second + i * row + j] = both
	for i in normals.size():
		normals[i] = normals[i].normalized() if normals[i].length_squared() > 1e-12 else Vector3.BACK
		# 最外几行渐渐朝向正前方，也就是和身子的皮同一个方向，光影接得上。
		var t: float = ROWS[(i / row) % ROWS.size()]
		normals[i] = normals[i].lerp(Vector3.BACK, smoothstep(0.55, 0.95, t)).normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	return arrays
