extends RefCounted
## 把许多小块拼成一个网格，颜色写在顶点上，一处地面只用一次绘制。

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _tints := PackedColorArray()


func empty() -> bool:
	return _points.is_empty()


## 四个角按顺时针给（从看得见的一面看）。
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for p: Vector3 in [a, b, c, a, c, d]:
		_points.append(p)
		_normals.append(normal)
		_tints.append(color)


func _corner(at: Vector3, normal: Vector3, color: Color) -> void:
	_points.append(at)
	_normals.append(normal)
	_tints.append(color)


## at 是底面中心。
func box(at: Transform3D, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			if axis == 1 and side < 0.0:
				continue
			var n := Vector3.ZERO
			n[axis] = side
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := n.cross(u)
			var middle := Vector3.UP * h.y + n * h
			var corner := func(s: float, t: float) -> Vector3: return at * (middle + u * h * s + v * h * t)
			quad(corner.call(-1.0, -1.0), corner.call(-1.0, 1.0), corner.call(1.0, 1.0), corner.call(1.0, -1.0), color)


## 圆台，at 是底面中心。带顶面，不带底面。
func tube(at: Transform3D, bottom: float, top: float, height: float, color: Color, sides := 14) -> void:
	for i in sides:
		var a := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
		var b := Vector3(cos(TAU * (i + 1) / sides), 0, sin(TAU * (i + 1) / sides))
		var na := (at.basis * a).normalized()
		var nb := (at.basis * b).normalized()
		var low_a := at * (a * bottom)
		var low_b := at * (b * bottom)
		var high_a := at * (a * top + Vector3.UP * height)
		var high_b := at * (b * top + Vector3.UP * height)
		for item: Array in [[low_a, na], [low_b, nb], [high_b, nb], [low_a, na], [high_b, nb], [high_a, na]]:
			_corner(item[0], item[1], color)
		var up := at.basis.y.normalized()
		for p: Vector3 in [at * (Vector3.UP * height), high_a, high_b]:
			_corner(p, up, color)


## 平铺在地上的多边形。
func slab(shape: PackedVector2Array, y: float, color: Color) -> void:
	var order := Geometry2D.triangulate_polygon(shape)
	for i in order.size() / 3:
		var a := shape[order[i * 3]]
		var b := shape[order[i * 3 + 1]]
		var c := shape[order[i * 3 + 2]]
		if (b - a).cross(c - a) < 0.0:
			var swap := b
			b = c
			c = swap
		for p: Vector2 in [a, b, c]:
			_corner(Vector3(p.x, y, p.y), Vector3.UP, color)


## 地上的一圈漆，sides 是边数。
func ring(at: Vector3, inner: float, outer: float, sides: int, color: Color, turn := 0.0) -> void:
	for i in sides:
		var a := Vector3(cos(turn + TAU * i / sides), 0, sin(turn + TAU * i / sides))
		var b := Vector3(cos(turn + TAU * (i + 1) / sides), 0, sin(turn + TAU * (i + 1) / sides))
		quad(at + a * inner, at + a * outer, at + b * outer, at + b * inner, color)


func mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _tints
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
