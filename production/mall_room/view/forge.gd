extends RefCounted
## 商场的拼模工具：把许多小件拼成一个网格，颜色、粗糙度、金属度、发光和虚化后的残留都写在顶点上，一处场景只画一次。
## 顶点格式见 ../see_through/surface.gdshaderinc。方块带倒角，边沿能接到高光，不会像纸盒。

const Coat = preload("coat.gd")
const PartyFrame = preload("res://combat/party_frame.gd")

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _tints := PackedColorArray()
var _a := PackedVector2Array()
var _b := PackedVector2Array()


## 沿 axis 的两头，离镜头远的在前。可能虚化的东西都要从远到近搭：背面的配件、本体、正面的配件。
## 不虚化时有深度，先后无所谓；一虚化就只看先后，背面的配件后搭就会透到正面来。
static func far_first(axis: Vector3) -> Array[float]:
	var out: Array[float] = [-1.0, 1.0]
	if axis.dot(PartyFrame.ahead()) > 0.0:
		out.reverse()
	return out


func empty() -> bool:
	return _points.is_empty()


func count() -> int:
	return _points.size() / 3


func corner(at: Vector3, normal: Vector3, coat: Coat) -> void:
	_points.append(at)
	_normals.append(normal)
	_tints.append(coat.color)
	_a.append(coat.a)
	_b.append(coat.b)


## 平面多边形（凸），outward 决定朝向，点的顺逆不用管。
func face(shape: Array, outward: Vector3, coat: Coat) -> void:
	var normal: Vector3 = (shape[2] - shape[0]).cross(shape[1] - shape[0]).normalized()
	var flip := normal.dot(outward) < 0.0
	if flip:
		normal = -normal
	for i in range(1, shape.size() - 1):
		corner(shape[0], normal, coat)
		corner(shape[i + 1] if flip else shape[i], normal, coat)
		corner(shape[i] if flip else shape[i + 1], normal, coat)


## at 是底面中心。镜头永远在上方，底面不画。
func box(at: Transform3D, size: Vector3, coat: Coat, bevel := 0.0) -> void:
	var h := size * 0.5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.9)
	var middle := at * Vector3(0, h.y, 0)
	var spin := at.basis
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for side: float in [-1.0, 1.0]:
			if axis == 1 and side < 0.0:
				continue
			var shape := []
			for turn: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := Vector3.ZERO
				p[axis] = side * h[axis]
				p[u] = turn.x * (h[u] - b)
				p[v] = turn.y * (h[v] - b)
				shape.append(middle + spin * p)
			var n := Vector3.ZERO
			n[axis] = side
			face(shape, spin * n, coat)
	if b <= 0.0:
		return
	# 十二条棱。底下四条不画。
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for su: float in [-1.0, 1.0]:
			for sv: float in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[u] = su
				n[v] = sv
				if n.y < 0.0:
					continue
				var shape := []
				for turn: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
					var p := Vector3.ZERO
					p[axis] = turn.x * (h[axis] - b)
					p[u] = su * (h[u] - (b if turn.y > 0.5 else 0.0))
					p[v] = sv * (h[v] - (0.0 if turn.y > 0.5 else b))
					shape.append(middle + spin * p)
				face(shape, spin * n, coat)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			face([middle + spin * Vector3(sx * h.x, h.y - b, sz * (h.z - b)), middle + spin * Vector3(sx * (h.x - b), h.y, sz * (h.z - b)),
				middle + spin * Vector3(sx * (h.x - b), h.y - b, sz * h.z)], spin * Vector3(sx, 1, sz), coat)


## 套在方块外面的一圈：踢脚、灯圈。只做朝镜头的两面和它们上沿露出来的一条，不做整块方盒，
## 因为方盒藏在里面的顶面在虚化时会盖住主体。inner 是里面那块的长和宽。
func belt(at: Transform3D, size: Vector3, inner: Vector2, coat: Coat) -> void:
	var h := size * 0.5
	for axis: int in [0, 2]:
		var out: float = far_first(at.basis[axis])[1]
		var other := 2 - axis
		var gap: float = (size[axis] - inner[0 if axis == 0 else 1]) * 0.5
		var spot := func(depth: float, side: float, y: float) -> Vector3:
			var p := Vector3(0, y, 0)
			p[axis] = out * depth
			p[other] = side * h[other]
			return at * p
		face([spot.call(h[axis], -1.0, 0.0), spot.call(h[axis], 1.0, 0.0), spot.call(h[axis], 1.0, size.y), spot.call(h[axis], -1.0, size.y)], at.basis[axis] * out, coat)
		face([spot.call(h[axis], -1.0, size.y), spot.call(h[axis], 1.0, size.y), spot.call(h[axis] - gap, 1.0, size.y), spot.call(h[axis] - gap, -1.0, size.y)], at.basis.y, coat)


## 两点之间的方杆，across 是截面宽和高。
func bar(from: Vector3, to: Vector3, across: Vector2, coat: Coat, bevel := 0.0) -> void:
	var along := to - from
	var x := along.normalized()
	var z := x.cross(Vector3.UP)
	z = z.normalized() if z.length() > 0.01 else Vector3.BACK
	var y := z.cross(x)
	box(Transform3D(Basis(x, y, z), (from + to) * 0.5 - y * across.y * 0.5), Vector3(along.length(), across.y, across.x), coat, bevel)


## 旋转体。profile 从下到上依次是（半径，高度），法线沿轮廓平滑；两个点重合处折成硬边。
func lathe(at: Transform3D, profile: PackedVector2Array, coat: Coat, sides := 20) -> void:
	var slopes: Array[Vector2] = []
	for i in profile.size() - 1:
		var d := profile[i + 1] - profile[i]
		slopes.append(Vector2(d.y, -d.x).normalized() if d.length() > 0.0001 else Vector2.ZERO)
	for i in profile.size() - 1:
		if slopes[i] == Vector2.ZERO:
			continue
		var low := slopes[i]
		var high := slopes[i]
		if i > 0 and slopes[i - 1] != Vector2.ZERO:
			low = (slopes[i] + slopes[i - 1]).normalized()
		if i < slopes.size() - 1 and slopes[i + 1] != Vector2.ZERO:
			high = (slopes[i] + slopes[i + 1]).normalized()
		for k in sides:
			var a := Vector3(cos(TAU * k / sides), 0, sin(TAU * k / sides))
			var b := Vector3(cos(TAU * (k + 1) / sides), 0, sin(TAU * (k + 1) / sides))
			var row := [[a, profile[i], low], [b, profile[i], low], [b, profile[i + 1], high], [a, profile[i + 1], high]]
			for n: int in [0, 1, 2, 0, 2, 3]:
				var item: Array = row[n]
				corner(at * (item[0] * item[1].x + Vector3.UP * item[1].y), (at.basis * (item[0] * item[2].x + Vector3.UP * item[2].y)).normalized(), coat)


## 圆柱或圆台，at 是底面中心，上沿带一圈小倒角。
func tube(at: Transform3D, bottom: float, top: float, height: float, coat: Coat, sides := 18, bevel := 0.0) -> void:
	if bevel <= 0.0:
		lathe(at, PackedVector2Array([Vector2(bottom, 0), Vector2(top, height), Vector2(top, height), Vector2(0, height)]), coat, sides)
	else:
		lathe(at, PackedVector2Array([Vector2(bottom, 0), Vector2(top, height - bevel), Vector2(top, height - bevel), Vector2(top - bevel, height), Vector2(top - bevel, height), Vector2(0, height)]), coat, sides)


func ball(at: Transform3D, radius: Vector3, coat: Coat, sides := 16) -> void:
	var profile := PackedVector2Array()
	for i in sides / 2 + 1:
		var turn := -PI * 0.5 + PI * i / (sides / 2)
		profile.append(Vector2(cos(turn), sin(turn)))
	lathe(at * Transform3D(Basis.from_scale(radius), Vector3.ZERO), profile, coat, sides)


## 一片向外弯的叶子，两面都看得见。
func leaf(at: Vector3, out: Vector3, long: float, wide: float, droop: float, coat: Coat, tip: Coat) -> void:
	var side := out.cross(Vector3.UP).normalized()
	var last: Array = []
	for i in 5:
		var t := i / 4.0
		var spine := at + out * long * t * (1.0 - droop * 0.25 * t) + Vector3.UP * long * (t * 0.9 - droop * t * t)
		var half := side * wide * sin(PI * clampf(t * 0.86 + 0.12, 0.0, 1.0)) * 0.5
		var fold := Vector3.UP * wide * 0.16
		var row := [spine - half + fold, spine, spine + half + fold]
		if i > 0:
			for k in 2:
				var shape := [last[k], last[k + 1], row[k + 1], row[k]]
				face(shape, Vector3.UP, coat if i < 3 else tip)
				face(shape, Vector3.DOWN, coat)
		last = row


## 立体字。at 的 +z 朝向看字的人，原点是整行字的中心。
func words(text: String, tall: float, at: Transform3D, front: Coat, side: Coat, depth := 0.08) -> void:
	var mesh := TextMesh.new()
	mesh.font = font()
	mesh.text = text
	# 雅黑粗体有几个字在某些字号下拆不出面，字上会缺一块：80 号只有“奖”不行，64 号只有“吃”不行。
	mesh.font_size = 64 if "奖" in text else 80
	mesh.pixel_size = tall / mesh.font_size
	mesh.curve_step = 1.7
	mesh.depth = depth
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for n in order:
			if normals[n].z < -0.5:
				continue
			corner(at * points[n], (at.basis * normals[n]).normalized(), front if normals[n].z > 0.5 else side)


static var _font: SystemFont


static func font() -> Font:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["Microsoft YaHei", "Microsoft YaHei UI", "SimHei", "Noto Sans CJK SC"])
		_font.font_weight = 700
	return _font


## 把另一份拼进来，整体挪动 by。
func join(other: RefCounted, by: Vector3) -> void:
	for point: Vector3 in other._points:
		_points.append(point + by)
	_normals.append_array(other._normals)
	_tints.append_array(other._tints)
	_a.append_array(other._a)
	_b.append_array(other._b)


## 沿平面切成两份：[平面背后的, 平面前面的]。一件东西半截在墙里时，两份分别排在墙的前后。
func cut(by: Plane) -> Array[RefCounted]:
	var out: Array[RefCounted] = [new(), new()]
	for i in range(0, _points.size(), 3):
		for k in 2:
			var side := -1.0 if k == 0 else 1.0
			var shape := PackedVector3Array()
			for j in 3:
				var a := _points[i + j]
				var b := _points[i + (j + 1) % 3]
				var from := by.distance_to(a) * side
				var to := by.distance_to(b) * side
				if from >= 0.0:
					shape.append(a)
				if from * to < 0.0:
					shape.append(a.lerp(b, from / (from - to)))
			for j in range(1, shape.size() - 1):
				for point: Vector3 in [shape[0], shape[j], shape[j + 1]]:
					out[k]._points.append(point)
					out[k]._normals.append(_normals[i])
					out[k]._tints.append(_tints[i])
					out[k]._a.append(_a[i])
					out[k]._b.append(_b[i])
	return out


func mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _tints
	arrays[Mesh.ARRAY_TEX_UV] = _a
	arrays[Mesh.ARRAY_TEX_UV2] = _b
	var out := ArrayMesh.new()
	if not _points.is_empty():
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
