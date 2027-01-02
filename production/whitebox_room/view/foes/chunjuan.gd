extends RefCounted
## 旋风春卷。身上裹着三圈面皮，尾巴拖在背后一小截。出招时先反着拧紧，再一下松开，面皮甩直了跟着转。
## 甩出去的面皮画在规则判定的那条线上；停下以后它是真的软在地上，再一把一把卷回身上。

const Rig = preload("more_rig.gd")
const Flow = preload("pose_flow.gd")
const Foe = preload("res://combat/foe.gd")
const Ground = preload("../ground.gd")
const SASH = preload("../../../enemies/morning_three_more/fx/sash.gdshader")

## 离地多高、往前挪、前后倒、左右倒、原地转、高矮、馅往外倒几成、外面的面皮比身子多拧多少、脚步。
enum { HIGH, SHIFT, PITCH, ROLL, YAW, TALL, SPILL, WRING, STEP, COUNT }
const WIND := {
	TALL: [[0, 1.0], [5, 1.05], [16, 0.84], [21, 0.80], [24, 1.08], [30, 1.02]],
	HIGH: [[0, 0.0], [16, 0.0], [21, 0.0], [24, 0.10], [29, 0.0]],
	PITCH: [[0, 0.0], [14, -0.10], [20, -0.14], [25, 0.06]],
	YAW: [[0, 0.0], [3, 0.10], [18, -1.75], [21, -1.95], [25, 0.0]],
	WRING: [[0, 0.0], [5, 0.0], [20, -0.75], [25, 0.35], [32, 0.0]],
}
## 面皮拆成几个点，平时垂在背后多长、挂在多高多远的地方。
const KNOTS := 14
const HANG := 0.46
const ROOT := Vector3(0.0, 0.50, -0.40)
const DROP := 16.0

var _rig: Rig
var _flow := Flow.new(_still())
var _token := []
var _flash := 0
var _sash := MeshInstance3D.new()
var _paint := ShaderMaterial.new()
var _now := PackedVector3Array()
var _was := PackedVector3Array()
## 面皮现在一共多长。
var _long := HANG
var _clock := 0.0
## 收回来时绕回去几成，接着上一圈往下转。
var _home := 0.0

static var _sheet: ArrayMesh


static func _still() -> PackedFloat32Array:
	var v := PackedFloat32Array()
	v.resize(COUNT)
	v[TALL] = 1.0
	return v


func build() -> Node3D:
	_rig = Rig.new("Chunjuan.glb")
	if _rig.body == null:
		return null
	_rig.dizzy(false)
	return _rig.body


func ground() -> Array[Node]:
	_paint.shader = SASH
	_sash.mesh = _grid()
	_sash.material_override = _paint
	_sash.top_level = true
	_sash.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800))
	_sash.set_meta(&"skip_edge", true)
	return [_sash]


## 红圈照旧用公共的那一个。
var own_warning := false


func show_off() -> void:
	_rig.show("EyesDizzy", true)
	_sash.show()


## 冻住的一刻面皮已经缩回去了，跟着身子一起发蓝。
func still(foe: Foe) -> void:
	_rope(foe, Transform3D(Basis(Vector3.UP.cross(foe.facing), Vector3.UP, foe.facing), foe.global_position), true)
	_paint.set_shader_parameter("ice", smoothstep(0.0, 14.0, foe.frozen))


static func _read(keys: Dictionary, at: float, want: PackedFloat32Array) -> void:
	for channel: int in keys:
		want[channel] = Flow.along(keys[channel], at)


func pose(foe: Foe, clock: float, gait: float) -> void:
	_clock = clock
	if foe.flash > _flash:
		_flow.kick(-1.7)
	_flash = foe.flash
	_paint.set_shader_parameter("flash", 1.0 if foe.flash > 0 else 0.0)
	_paint.set_shader_parameter("ice", 0.0)
	var want := _still()
	var token := [foe.state, foe.run]
	var changed := token != _token
	var dazed := false
	var pace := 0.0
	var side: float = foe.spin
	match foe.state:
		Foe.State.ATTACK:
			var open: int = foe.run.def.first_open()
			var back: float = foe.reeling()
			if foe.run.clock < open:
				_read(WIND, foe.run.clock, want)
				# 拧到头的时候浑身绷着抖。
				want[ROLL] = 0.035 * sin(foe.run.clock * 2.1) * smoothstep(13.0, 20.0, foe.run.clock) * (1.0 - smoothstep(21.0, 24.0, foe.run.clock))
				want[YAW] *= side
				want[WRING] *= side
				want[STEP] = 0.8 * sin(foe.run.clock * 0.55) * (1.0 - smoothstep(12.0, 18.0, foe.run.clock))
			elif foe.whirling():
				_spin(foe, want)
				pace = 1.0
			else:
				dazed = foe.run.clock < foe.run.def.last_close() + foe.def.limp_ticks + 14
				_reel(foe, back, want)
		Foe.State.STAGGER:
			dazed = true
			want[ROLL] = 0.16 * sin(clock * 12.0)
			want[TALL] = 0.94
			want[SPILL] = 0.5
		Foe.State.ENTER:
			want[TALL] = 1.07
			want[SPILL] = -0.25
		_:
			want[STEP] = gait
			want[HIGH] = 0.055 * absf(gait)
			want[ROLL] = 0.10 * gait
			want[YAW] = 0.12 * gait
			want[WRING] = -0.10 * gait
			want[PITCH] = 0.05 * absf(gait) + 0.012 * sin(clock * 2.7)
			want[SPILL] = 0.12 * absf(gait) + 0.05 * sin(clock * 3.1)
	if changed:
		if foe.state != Foe.State.ATTACK:
			_flow.shown[YAW] = wrapf(_flow.shown[YAW], -PI, PI)
		if not _token.is_empty() and _token[0] == Foe.State.ENTER:
			_flow.kick(-2.6)
	_token = token
	_flow.step(want, changed)
	if changed and foe.state == Foe.State.ATTACK:
		_home = 0.0
	var v := _flow.shown
	var tall := maxf(v[TALL] + _flow.jelly, 0.5)
	var wide := 1.0 / sqrt(tall)
	var turn := Basis(Vector3.UP, v[YAW])
	# 倒的方向不跟着自转走，像陀螺：身子转，轴往一边歪。
	var lean := Basis(Vector3.RIGHT, v[PITCH]) * Basis(Vector3.BACK, v[ROLL])
	var trunk: Node3D = _rig.part["Body"]
	trunk.basis = lean * turn * Basis.from_scale(Vector3(wide, tall, wide))
	trunk.position = _rig.rest["Body"] + Vector3(0, v[HIGH], v[SHIFT])
	_wraps(foe, v)
	_stuffing(v, side * pace)
	_feet(v, pace)
	_rig.dizzy(dazed)
	_rope(foe, _rig.body.global_transform if _rig.body.is_inside_tree() else Transform3D(Basis.IDENTITY, foe.global_position), false)


## 甩着皮自转：身子往皮的反方向歪着借力，馅被甩得朝外倒。
func _spin(foe: Foe, want: PackedFloat32Array) -> void:
	var s: Resource = foe.run.def.strikes[0]
	var t: float = float(foe.run.clock - s.open_tick) / (s.close_tick - s.open_tick)
	var hard := smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.84, 1.0, t))
	want[YAW] = foe.turned * foe.spin
	var way: Vector3 = foe.peel_way()
	var facing: Vector3 = foe.facing
	var side := Vector3.UP.cross(facing)
	want[PITCH] = -0.20 * hard * way.dot(facing)
	want[ROLL] = 0.20 * hard * way.dot(side)
	want[TALL] = 1.0 + 0.07 * hard - 0.06 * sin(t * TAU * 2.0) * hard
	want[HIGH] = 0.05 * hard * absf(sin(foe.turned * 2.0))
	want[SPILL] = 1.15 * hard
	want[WRING] = 0.16 * hard * foe.spin


## 刹住、晃两下，再一把一把把皮卷回来：每一把都蹲一下、转一截。
func _reel(foe: Foe, back: float, want: PackedFloat32Array) -> void:
	var after: int = foe.run.clock - foe.run.def.last_close()
	var side: float = foe.spin
	var sway := exp(-after * 0.055)
	var heave := 3.0
	var k := back * heave
	# 三把：每一把前慢后快。
	var pulled := (floorf(k) + smoothstep(0.15, 0.85, fposmod(k, 1.0))) / heave if back < 1.0 else 1.0
	_home = pulled
	want[YAW] = TAU * foe.def.turns * side + side * (0.42 * sin(after * 0.20) * sway) + side * TAU * pulled
	want[ROLL] = 0.20 * sin(after * 0.15 + 0.6) * (1.0 - smoothstep(0.1, 0.5, back))
	want[PITCH] = 0.12 * cos(after * 0.15) * (1.0 - smoothstep(0.1, 0.5, back)) + 0.10 * sin(PI * fposmod(k, 1.0)) * float(back > 0.0 and back < 1.0)
	want[TALL] = 1.0 - 0.08 * sway - 0.07 * sin(PI * fposmod(k, 1.0)) * float(back > 0.0 and back < 1.0)
	want[SPILL] = 0.5 * sway + 0.15 * sin(TAU * fposmod(k, 1.0)) * float(back > 0.0 and back < 1.0)
	want[STEP] = sin(TAU * k) * float(back > 0.0 and back < 1.0)


## 甩出去多少，身上就少裹几圈；外面的面皮拧得比身子多一点。
func _wraps(foe: Foe, v: PackedFloat32Array) -> void:
	var out := clampf((_long - HANG) / (foe.def.peel_full - HANG), 0.0, 1.0)
	for i in 3:
		var wrap: Node3D = _rig.part["Wrap_%d" % i]
		var gone := 0.0 if i == 0 else smoothstep(0.02 + 0.40 * (2 - i), 0.42 + 0.40 * (2 - i), out)
		wrap.visible = gone < 0.98
		wrap.basis = Basis(Vector3.UP, v[WRING] * (1.0 - 0.3 * i)) * Basis.from_scale(Vector3(1.0 - 0.10 * gone, 1.0 - 0.35 * gone, 1.0 - 0.10 * gone))


## 馅一根一根往外倒，前后略错开，转得快的时候往后拖。
func _stuffing(v: PackedFloat32Array, drag: float) -> void:
	for i in 8:
		var key := "Filling_%d" % i
		if not _rig.part.has(key):
			continue
		var at: Vector3 = _rig.rest[key]
		var out := Vector3(at.x, 0, at.z).normalized()
		var tip: float = v[SPILL] * (0.50 + 0.10 * sin(i * 2.1)) + 0.10 * _flow.jelly * sin(i * 1.7) + 0.05 * sin(_clock * 4.0 + i * 1.3)
		_rig.part[key].basis = Basis(Vector3.UP.cross(out).normalized(), tip) * Basis(out, drag * 0.30)


func _feet(v: PackedFloat32Array, pace: float) -> void:
	for side: float in [1.0, -1.0]:
		var key := "FootL" if side > 0.0 else "FootR"
		var foot: Node3D = _rig.part[key]
		var step: float = v[STEP]
		var at: Vector3 = _rig.rest[key]
		var up := 0.085 * maxf(0.0, step * side)
		if pace > 0.0:
			# 转起来两只脚轮着点地。
			up = 0.09 * maxf(0.0, side * sin(v[YAW] * 2.0))
		foot.position = Vector3(at.x, 0, at.z).rotated(Vector3.UP, v[YAW]) + Vector3(0, at.y + up, 0) + Vector3(0, 0, 0.08 * step * side)
		foot.basis = Basis(Vector3.UP, v[YAW])


# --- 面皮 ---------------------------------------------------------------

## 一条软布：甩着的时候钉在判定的那条线上，其余时候自己垂、自己晃。
func _rope(foe: Foe, body: Transform3D, hard: bool) -> void:
	var trunk: Node3D = _rig.part["Body"]
	var hook: Vector3 = body * (trunk.transform * (ROOT - _rig.rest["Body"])) if not hard else body * ROOT
	var low: float = foe.global_position.y + 0.035
	if _now.is_empty() or _now[0].distance_to(hook) > 3.0:
		_now.resize(KNOTS)
		for i in KNOTS:
			_now[i] = hook - body.basis.z * 0.02 * i + Vector3.DOWN * _long / (KNOTS - 1) * i
		_was = _now.duplicate()
	if foe.whirling():
		_long = foe.peel
		var way: Vector3 = foe.peel_way()
		var at: Vector3 = foe.global_position
		for i in KNOTS:
			var s := float(i) / (KNOTS - 1)
			# 中段略往前鼓、梢头拖在后面一点，都不离开判定的那条皮。
			var bent := way.rotated(Vector3.UP, foe.spin * (0.10 * sin(PI * s) - 0.10 * s * s))
			var far := lerpf(0.34, foe.peel, s)
			_was[i] = _now[i]
			_now[i] = at + bent * far + Vector3.UP * (lerpf(0.52, 0.42, s) + 0.07 * sin(s * 7.5 - _clock * 19.0) * s)
		_was[0] = _now[0]
		_send()
		return
	var goal := HANG
	if foe.state == Foe.State.ATTACK and foe.run != null and foe.run.clock > foe.run.def.last_close():
		goal = lerpf(foe.def.peel_full, HANG, _home)
		_long = move_toward(_long, goal, 0.05)
	else:
		# 拧紧的时候裹得更短；被打断时几步就缩回来。
		if foe.state == Foe.State.ATTACK:
			goal = lerpf(HANG, 0.24, smoothstep(8.0, 30.0, foe.run.clock))
		_long = goal if hard else move_toward(_long, goal, 0.42)
	var step := _long / (KNOTS - 1)
	for i in range(1, KNOTS):
		var fall := _now[i] + (_now[i] - _was[i]) * (0.955 if _now[i].y > low + 0.01 else 0.80)
		_was[i] = _now[i]
		_now[i] = fall + Vector3.DOWN * DROP * Flow.DT * Flow.DT
	_now[0] = hook
	var mid: Vector3 = foe.global_position
	for turn in 7:
		for i in range(1, KNOTS):
			var gap := _now[i] - _now[i - 1]
			var off := gap * (1.0 - step / maxf(gap.length(), 0.0001))
			if i == 1:
				_now[i] -= off
			else:
				_now[i - 1] += off * 0.5
				_now[i] -= off * 0.5
			_now[i].y = maxf(_now[i].y, low)
			# 不钻进身子里。
			var away := Vector3(_now[i].x - mid.x, 0, _now[i].z - mid.z)
			if away.length() < 0.45 and i > 1:
				away = away.normalized() * 0.45 if away.length() > 0.01 else -body.basis.z * 0.45
				_now[i].x = mid.x + away.x
				_now[i].z = mid.z + away.z
	_send()


func _send() -> void:
	var spine := PackedVector4Array()
	for i in KNOTS:
		spine.append(Vector4(_now[i].x, _now[i].y, _now[i].z, 0.0))
	_paint.set_shader_parameter("spine", spine)
	_paint.set_shader_parameter("long", _long)


## 一张长条网格，每个点在哪由着色器顺着骨架摆。
static func _grid() -> ArrayMesh:
	if _sheet != null:
		return _sheet
	var points := PackedVector3Array()
	var ups := PackedVector3Array()
	var index := PackedInt32Array()
	const ALONG := 56
	const ACROSS := 8
	for i in ALONG + 1:
		for j in ACROSS + 1:
			points.append(Vector3(float(i) / ALONG, 0, float(j) / ACROSS - 0.5))
			ups.append(Vector3.UP)
			if i < ALONG and j < ACROSS:
				var a := i * (ACROSS + 1) + j
				var b := a + ACROSS + 1
				index.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = ups
	arrays[Mesh.ARRAY_INDEX] = index
	_sheet = ArrayMesh.new()
	_sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _sheet
