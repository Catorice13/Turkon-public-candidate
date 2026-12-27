extends "../../dungeon_floor/view/sculpt.gd"
## 拼模型的工具：在 sculpt.gd 上加倒角、车削、布面。颜色的透明度不是透明度，而是材质种类，见 solid.gdshader。

const STONE := 1.0
const WOOD := 0.8
const CLOTH := 0.6
const CANVAS := 0.54
const DEW := 0.13
const BAMBOO := 0.4
const GLAZE := 0.2
const GLOW := 0.0


static func of(hex: String, kind: float) -> Color:
	return Color(Color(hex), kind)


## 上沿带倒角的块，at 是底面中心。
func block(at: Transform3D, size: Vector3, bevel: float, color: Color, edge := Color.TRANSPARENT) -> void:
	var rim := edge if edge != Color.TRANSPARENT else color.lightened(0.10)
	rim.a = color.a
	var low: Array[Vector3] = []
	var mid: Array[Vector3] = []
	var top: Array[Vector3] = []
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var x := corner.x * size.x * 0.5
		var z := corner.y * size.z * 0.5
		low.append(at * Vector3(x, 0, z))
		mid.append(at * Vector3(x, size.y - bevel, z))
		top.append(at * Vector3(x - corner.x * bevel, size.y, z - corner.y * bevel))
	for i in 4:
		var j := (i + 1) % 4
		quad(low[i], low[j], mid[j], mid[i], color)
		quad(mid[i], mid[j], top[j], top[i], rim)
	quad(top[0], top[1], top[2], top[3], color)


## 柱、压顶和案板共用的圆角截面。上下两条弧带接住掠射光。
func dressed(at: Transform3D, size: Vector3, radius: float, color: Color) -> void:
	var h := size * 0.5
	var r := minf(radius, minf(h.x, h.z) * 0.95)
	var b := minf(h.y * 0.8, r * 0.6)
	var centers := [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(-1, 0, -1), Vector3(1, 0, -1)]
	var rows := [Vector2(r, 0), Vector2(r, size.y - b), Vector2(r - b * 0.29, size.y - b * 0.29), Vector2(r - b, size.y)]
	var ring: Array[Vector3] = []
	for i in 16:
		var angle := (i / 4 + (i % 4) / 3.0) * PI * 0.5
		var axis := Vector3(cos(angle), 0, sin(angle))
		var center: Vector3 = centers[i / 4] * (h - Vector3.ONE * r)
		for row: Vector2 in rows:
			ring.append(at * (center + axis * row.x + Vector3.UP * row.y))
	for i in 16:
		var a := i * 4
		var b0 := ((i + 1) % 16) * 4
		for j in 3:
			quad(ring[a+j], ring[b0+j], ring[b0+j+1], ring[a+j+1], color)
		for point: Vector3 in [at * (Vector3.UP * size.y), ring[a+3], ring[b0+3]]:
			_corner(point, at.basis.y.normalized(), color)


## 绕竖轴车出来的形状。profile 从下到上，x 是半径，y 是高度。
func lathe(at: Transform3D, profile: PackedVector2Array, color: Color, sides := 12, smooth := false) -> void:
	for k in profile.size() - 1:
		var p := profile[k]
		var q := profile[k + 1]
		var tilt := Vector2(q.y - p.y, p.x - q.x).normalized()
		var lo := tilt
		var hi := tilt
		if smooth and k > 0:
			var prev := p - profile[k-1]
			lo = (tilt + Vector2(prev.y, -prev.x).normalized()).normalized()
		if smooth and k + 2 < profile.size():
			var next := profile[k+2] - q
			hi = (tilt + Vector2(next.y, -next.x).normalized()).normalized()
		for i in sides:
			var a := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
			var b := Vector3(cos(TAU * (i + 1) / sides), 0, sin(TAU * (i + 1) / sides))
			var na := (at.basis * (a * lo.x + Vector3.UP * lo.y)).normalized()
			var nb := (at.basis * (b * lo.x + Vector3.UP * lo.y)).normalized()
			var ha := (at.basis * (a * hi.x + Vector3.UP * hi.y)).normalized()
			var hb := (at.basis * (b * hi.x + Vector3.UP * hi.y)).normalized()
			var low_a := at * (a * p.x + Vector3.UP * p.y)
			var low_b := at * (b * p.x + Vector3.UP * p.y)
			var high_a := at * (a * q.x + Vector3.UP * q.y)
			var high_b := at * (b * q.x + Vector3.UP * q.y)
			if p.x > 0.00001:
				_corner(low_a, na, color)
				_corner(low_b, nb, color)
				_corner(high_b, hb, color)
			if q.x > 0.00001:
				_corner(low_a, na, color)
				_corner(high_b, hb, color)
				_corner(high_a, ha, color)


func ball(at: Vector3, radius: float, color: Color, sides := 10, rings := 6) -> void:
	var profile := PackedVector2Array()
	for i in rings + 1:
		var t := PI * i / rings
		profile.append(Vector2(sin(t) * radius, -cos(t) * radius))
	lathe(Transform3D(Basis.IDENTITY, at), profile, color, sides)


## 两点之间的一根棍。
func stick(from: Vector3, to: Vector3, radius: float, color: Color, sides := 6) -> void:
	var up := from.direction_to(to)
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.BACK).normalized()
	lathe(Transform3D(Basis(side, up, side.cross(up)), from), PackedVector2Array([Vector2(radius, 0), Vector2(radius, from.distance_to(to)), Vector2(0, from.distance_to(to))]), color, sides)


## 曲面。surface 由 (u, v) 给出位置，paint 由 (u, v) 给出颜色。both 时两面都能看见。
func sheet(surface: Callable, paint: Callable, nu: int, nv: int, both := true) -> void:
	var grid: Array[PackedVector3Array] = []
	for i in nu + 1:
		var row := PackedVector3Array()
		for j in nv + 1:
			row.append(surface.call(float(i) / nu, float(j) / nv))
		grid.append(row)
	var normal := func(i: int, j: int) -> Vector3:
		var du := grid[mini(i + 1, nu)][j] - grid[maxi(i - 1, 0)][j]
		var dv := grid[i][mini(j + 1, nv)] - grid[i][maxi(j - 1, 0)]
		return dv.cross(du).normalized()
	for i in nu:
		for j in nv:
			var color: Color = paint.call((i + 0.5) / nu, (j + 0.5) / nv)
			var spots: Array[Vector2i] = [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]
			for s in spots:
				_corner(grid[s.x][s.y], normal.call(s.x, s.y), color)
			if both:
				spots.reverse()
				for s in spots:
					_corner(grid[s.x][s.y], -(normal.call(s.x, s.y) as Vector3), color)
