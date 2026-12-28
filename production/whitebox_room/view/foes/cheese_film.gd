extends MeshInstance3D
## 折成 U 形的奶酪薄层，两排撕边起初重合，掀饼后各自缩回。
const COLS := 36
const ROWS := 4
const STRIDE := ROWS + 1
const HALF_SIZE := (COLS + 1) * STRIDE
static var _indices := PackedInt32Array()
var _surface := ArrayMesh.new()
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _lip := PackedVector3Array()
var _breaks := PackedFloat32Array()
var _thin := PackedFloat32Array()
var _resting := false
var _base := 0.


func setup(layer: int, paint: Material) -> void:
	set_meta(&"skip_edge", true)
	mesh = _surface
	material_override = paint
	_base = -.096 if layer == 0 else -.105
	_points.resize(2*HALF_SIZE)
	_normals.resize(_points.size())
	# The two torn lips share the same grid but have opposite winding.
	if _indices.is_empty():
		for side in 2:
			for j in COLS:
				for r in ROWS:
					var k := side*HALF_SIZE+j*STRIDE+r
					var a := k+side
					var b := k+1-side
					_indices.append_array([a,b,b+STRIDE,a,b+STRIDE,a+STRIDE])
	# 中段贴在前缘，两端绕到侧面。每层错开薄处，撕口不会排成拉链。
	for j in COLS+1:
		var u := j / float(COLS)
		var angle := lerpf(-2.04, 2.04, u)
		var wobble := .016*sin(u*26.+layer*1.5) + .009*cos(u*43.-layer)
		var corner := pow(pow(sin(angle),6.) + pow(cos(angle),6.), -1./6.)
		_lip.append(Vector3((.498+wobble)*sin(angle), 0., (.343+wobble)*cos(angle)) * corner)
		_breaks.append(2.9 + 2.2*sin(u*19.3+layer*.83) + 1.27*cos(u*31.-layer*.72))
		var weak := .5+.5*cos(u*25.5+layer*1.37)
		_thin.append(pow(maxf(0., (weak-.36)/.64), 1.35) * (.41+.12*sin(u*12.+layer)))
	hide()


func stretch(upper: Transform3D, lift: float, age: float) -> void:
	visible = age < 11.
	if not visible:
		return
	var idle := lift == 0. and age < 0.
	if _resting and idle:
		return
	_resting = idle
	var tension := smoothstep(.03, .89, upper.origin.length())
	var stress := smoothstep(.47, 1., lift) if age < 0. else 1.
	for side in 2:
		for j in COLS+1:
			var lip := _lip[j]
			var bottom := lip + Vector3.UP * _base
			var top := upper * (lip + Vector3.UP * (-.012 + lift*(.115*pow(.5+lip.z,2.)+.043*lip.x)))
			var opening := lerpf(_thin[j]*stress, 1., smoothstep(_breaks[j], _breaks[j]+4.5, age))
			var seam := .5 + .059*sin(.52*j) + .035*cos(.83*j)
			var edge := lerpf(seam, float(side), opening)
			var outward := lip.normalized()
			var ridge := .013*sin(.93*j) + .009*sin(1.7*j)
			for r in ROWS+1:
				var t := lerpf(float(side), edge, float(r)/ROWS)
				var bow := sin(PI*t)
				var p := bottom.lerp(top, t)
				p += outward * bow * (ridge - .006 - .067*stress - .053*tension)
				p.y -= bow * (.038 + ridge) * tension
				p.y += (.012 if side == 0 else -.012) * sin(PI*opening) * float(r)/ROWS
				_points[side*HALF_SIZE+j*STRIDE+r] = p
		_normal_half(side)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_INDEX] = _indices
	_surface.clear_surfaces()
	_surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)


func _normal_half(side: int) -> void:
	for j in COLS+1:
		for r in ROWS+1:
			var k := side*HALF_SIZE+j*STRIDE+r
			var across := _points[k+STRIDE if j<COLS else k] - _points[k-STRIDE if j>0 else k]
			var along := _points[k+1 if r<ROWS else k] - _points[k-1 if r>0 else k]
			var normal := across.cross(along).normalized()
			_normals[k] = normal if side == 0 else -normal
