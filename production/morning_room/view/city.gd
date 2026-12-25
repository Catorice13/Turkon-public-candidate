extends RefCounted
## 倒挂的港城。单位长度是最高那栋楼，根部在 y = 0，全部朝下长。左右每隔 WIDTH 重复一次。

const Shape = preload("shape.gd")
const WIDTH := 5.0
const GLASS := ["6f8791", "7c8f93", "5f7a88", "8b9a9b", "74868a"]
const PLASTER := ["b9ab97", "c4b8a6", "a99f92", "b7a58c", "9fa39c", "c2a894"]


## 楼都按正着写，整体转半圈挂起来。
static func mesh() -> ArrayMesh:
	var s := Shape.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var hang := Transform3D(Basis(Vector3.BACK, PI), Vector3.ZERO)
	_hills(s, hang)
	# 三排：远、中、近。
	for row: Array in [[-0.62, 0.26, 46, Vector2(0.30, 0.62)], [-0.32, 0.62, 38, Vector2(0.24, 0.56)], [0.0, 1.0, 30, Vector2(0.16, 0.40)]]:
		for i: int in row[2]:
			var x := -WIDTH * 0.5 + WIDTH * (i + rng.randf_range(0.1, 0.9)) / float(row[2])
			var tall := rng.randf_range(row[3].x, row[3].y) * (1.0 + 0.35 * sin(x * 2.5 + 0.6))
			var wide := rng.randf_range(0.045, 0.085)
			var paint := Color(PLASTER[rng.randi() % PLASTER.size()] if rng.randf() < 0.6 else GLASS[rng.randi() % GLASS.size()])
			_block(s, hang * _at(x, row[0] + rng.randf_range(-0.06, 0.06)), wide, tall, rng.randf_range(0.05, 0.08), Color(paint, row[1]), rng)
	var near := 1.0
	var middle := 0.70
	_twin_crown(s, hang * _at(-0.62, -0.10), 0.115, 0.92, Color("7f969d", near))
	_twin_crown(s, hang * _at(-0.44, -0.16), 0.085, 0.50, Color("8ba0a5", near))
	_shards(s, hang * _at(0.38, -0.12), 0.125, 0.84, Color("6f8c98", near))
	_spire(s, hang * _at(1.05, -0.18), 0.105, 0.80, Color("a69a83", near))
	_taper(s, hang * _at(-1.62, -0.20), 0.130, 1.0, Color("748d97", middle + 0.15))
	_steps(s, hang * _at(0.10, -0.05), 0.150, 0.46, Color("8d9698", near))
	_spire(s, hang * _at(-1.15, -0.22), 0.080, 0.66, Color("8fa1a2", middle))
	_taper(s, hang * _at(1.72, -0.24), 0.100, 0.74, Color("87989a", middle))
	_shards(s, hang * _at(2.18, -0.26), 0.090, 0.60, Color("7f949b", middle))
	_clock(s, hang * _at(0.72, 0.06), Color("a8735a", near))
	_wheel(s, hang * _at(-0.02, 0.10), 0.115, Color("d9dcd8", near))
	_clock(s, hang * _at(-2.12, 0.02), Color("9c7a63", middle))
	return s.mesh()


static func _at(x: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, 0.0, z))


static func _hills(s: Shape, hang: Transform3D) -> void:
	var color := Color("7d9298", 0.05)
	var steps := 90
	var tall := func(i: int) -> float:
		var t := TAU * i / steps
		return 0.36 + 0.11 * sin(t * 2.0 + 0.8) + 0.06 * sin(t * 5.0) + 0.025 * sin(t * 11.0 + 2.0)
	for i in steps:
		var a := -WIDTH * 0.5 + WIDTH * i / steps
		var b := -WIDTH * 0.5 + WIDTH * (i + 1) / steps
		var z := -0.95
		s.quad(hang * Vector3(b, 0, z), hang * Vector3(a, 0, z), hang * Vector3(a, tall.call(i), z), hang * Vector3(b, tall.call(i + 1), z), color)


static func _block(s: Shape, at: Transform3D, wide: float, tall: float, deep: float, color: Color, rng: RandomNumberGenerator) -> void:
	s.box(at, Vector3(wide, tall, deep), color)
	if rng.randf() < 0.55:
		s.box(at.translated_local(Vector3(rng.randf_range(-0.01, 0.01), tall, 0)), Vector3(wide * 0.45, 0.022, deep * 0.5), color.darkened(0.15))
	if rng.randf() < 0.3:
		s.box(at.translated_local(Vector3(wide * 0.2, tall, 0)), Vector3(0.004, 0.07, 0.004), color.darkened(0.3))


## 收分的塔楼，顶上一圈向内合拢的爪。
static func _twin_crown(s: Shape, at: Transform3D, wide: float, tall: float, color: Color) -> void:
	for tier: Array in [[0.0, 0.56, 1.0], [0.56, 0.80, 0.90], [0.80, 0.94, 0.78]]:
		s.box(at.translated_local(Vector3.UP * tall * tier[0]), Vector3(wide * tier[2], tall * (tier[1] - tier[0]), wide * tier[2]), color)
	for i in 5:
		for side: float in [-1.0, 1.0]:
			var x := (i - 2) * wide * 0.17
			s.box(at.translated_local(Vector3(x, tall * 0.94, side * wide * 0.34)), Vector3(wide * 0.07, tall * (0.06 - 0.008 * absf(i - 2)), wide * 0.07), color.lightened(0.25))
			s.box(at.translated_local(Vector3(side * wide * 0.36, tall * 0.94, x)), Vector3(wide * 0.07, tall * (0.055 - 0.008 * absf(i - 2)), wide * 0.07), color.lightened(0.25))


## 四根高低不同的三角柱，面上有交叉的亮线。
static func _shards(s: Shape, at: Transform3D, wide: float, tall: float, color: Color) -> void:
	var h := wide * 0.5
	var corners: Array[Vector3] = [Vector3(-h, 0, -h), Vector3(h, 0, -h), Vector3(h, 0, h), Vector3(-h, 0, h)]
	var tops := [0.52, 1.0, 0.76, 0.40]
	var line := Color("e6ece9", color.a)
	for i in 4:
		var a := corners[i]
		var b := corners[(i + 1) % 4]
		var up: Vector3 = Vector3.UP * tall * tops[i]
		var ridge: Vector3 = Vector3.UP * tall * (tops[i] + 0.10)
		var shade := color.lightened(0.06 * i)
		s.quad(at * a, at * b, at * (b + up), at * (a + up), shade)
		s.quad(at * (a + up), at * (b + up), at * ridge, at * ridge, shade.lightened(0.25))
		s.quad(at * b, at * Vector3.ZERO, at * ridge, at * (b + up), shade.darkened(0.12))
		s.quad(at * Vector3.ZERO, at * a, at * (a + up), at * ridge, shade.darkened(0.12))
		var out := (a + b).normalized() * 0.002
		var tiers := maxi(1, roundi(tops[i] * 4.0))
		for k in tiers:
			var y0: Vector3 = Vector3.UP * tall * tops[i] * k / tiers
			var y1: Vector3 = Vector3.UP * tall * tops[i] * (k + 1) / tiers
			for pair: Array in [[a + y0, b + y1], [b + y0, a + y1]]:
				_line(s, at, pair[0] + out, pair[1] + out, out.normalized(), line)
	for x: float in [-0.2, 0.2]:
		s.box(at.translated_local(Vector3(wide * x * 0.5 + h * 0.4, tall * 1.02, -h * 0.4)), Vector3(0.005, tall * 0.17, 0.005), line)


static func _line(s: Shape, at: Transform3D, from: Vector3, to: Vector3, out: Vector3, color: Color) -> void:
	var side := (to - from).cross(out).normalized() * 0.0035
	s.quad(at * (from + side), at * (from - side), at * (to - side), at * (to + side), color)
	s.quad(at * (from - side), at * (from + side), at * (to + side), at * (to - side), color)


## 尖顶加一根长桅。
static func _spire(s: Shape, at: Transform3D, wide: float, tall: float, color: Color) -> void:
	s.tube(at, wide * 0.58, wide * 0.54, tall * 0.80, color, 6)
	s.tube(at.translated_local(Vector3.UP * tall * 0.80), wide * 0.46, wide * 0.40, tall * 0.045, color.lightened(0.15), 6)
	s.tube(at.translated_local(Vector3.UP * tall * 0.845), wide * 0.40, 0.004, tall * 0.11, Color("d8b46a", color.a), 6)
	s.box(at.translated_local(Vector3.UP * tall * 0.95), Vector3(0.006, tall * 0.17, 0.006), color.lightened(0.3))


static func _taper(s: Shape, at: Transform3D, wide: float, tall: float, color: Color) -> void:
	s.tube(at, wide * 0.66, wide * 0.60, tall * 0.70, color, 8)
	s.tube(at.translated_local(Vector3.UP * tall * 0.70), wide * 0.60, wide * 0.46, tall * 0.27, color, 8)
	for i in 4:
		var turn := Basis(Vector3.UP, i * PI * 0.5)
		s.box(at * Transform3D(turn, turn * Vector3(0, tall * 0.97, wide * 0.36)), Vector3(wide * 0.42, tall * 0.035, 0.006), color.lightened(0.2))


static func _steps(s: Shape, at: Transform3D, wide: float, tall: float, color: Color) -> void:
	for part: Array in [[-0.32, 0.70], [0.0, 1.0], [0.32, 0.84]]:
		s.box(at.translated_local(Vector3(wide * part[0], 0, 0)), Vector3(wide * 0.31, tall * part[1], wide * 0.55), color)
		for k in 4:
			s.box(at.translated_local(Vector3(wide * part[0], tall * part[1] * (0.2 + 0.22 * k), wide * 0.29)), Vector3(wide * 0.31, 0.008, 0.012), color.darkened(0.35))
	for x: float in [-0.49, -0.16, 0.16, 0.49]:
		s.box(at.translated_local(Vector3(wide * x, 0, wide * 0.30)), Vector3(0.010, tall * 0.92, 0.012), color.darkened(0.4))


## 红砖钟楼。
static func _clock(s: Shape, at: Transform3D, color: Color) -> void:
	s.box(at, Vector3(0.046, 0.26, 0.046), color)
	s.box(at.translated_local(Vector3.UP * 0.205), Vector3(0.052, 0.045, 0.052), Color("e4dcc8", color.a))
	s.box(at.translated_local(Vector3.UP * 0.26), Vector3(0.056, 0.008, 0.056), Color("e4dcc8", color.a))
	s.tube(at.translated_local(Vector3.UP * 0.268), 0.022, 0.018, 0.035, color, 8)
	s.tube(at.translated_local(Vector3.UP * 0.303), 0.020, 0.002, 0.030, Color("7f8d8c", color.a), 8)


static func _wheel(s: Shape, at: Transform3D, radius: float, color: Color) -> void:
	var hub := Vector3(0, radius * 1.22, 0)
	var sides := 24
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var p := hub + Vector3(cos(a), sin(a), 0) * radius
		var q := hub + Vector3(cos(b), sin(b), 0) * radius
		_line(s, at, p, q, Vector3.BACK, color)
		if i % 2 == 0:
			_line(s, at, hub, p, Vector3.BACK, color.darkened(0.1))
			s.box(at.translated_local(p - Vector3.UP * 0.008), Vector3(0.012, 0.014, 0.012), Color("c9574a", color.a))
	for x: float in [-1.0, 1.0]:
		_line(s, at, hub, Vector3(x * radius * 0.6, 0, 0), Vector3.BACK, color)
