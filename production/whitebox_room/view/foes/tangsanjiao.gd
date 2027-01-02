extends RefCounted
## 烫嘴糖三角。站着像个小胖子，后面那个角当尾巴。两侧的角鼓起来、抽着气，喷一下瘪一点；喷空了整只塌着，再慢慢鼓回来。
## 地上那对括号就是两串糖团要走的路，照规则定下的弧线画，出手那一步收掉。

const Rig = preload("more_rig.gd")
const Flow = preload("pose_flow.gd")
const Foe = preload("res://combat/foe.gd")
const Ground = preload("../ground.gd")
const ARC = preload("../../../enemies/morning_three_more/fx/arc.gdshader")
const WARNING = preload("../warning.gdshader")

## 离地、前后挪、前后仰、左右歪、高矮、鼓肚子、两角往后抽、往外顶、往下耷拉、整个瘪、尾巴、脚步。
enum { HIGH, SHIFT, PITCH, ROLL, TALL, SWELL, PULL, PUSH, SAG, PINCH, TAIL, STEP, COUNT }
const WIND := {
	TALL: [[0, 1.0], [7, 0.93], [20, 1.10], [27, 1.15], [30, 1.08], [33, 0.97]],
	SWELL: [[0, 0.0], [6, 0.0], [22, 1.15], [30, 1.50], [33, 1.1]],
	PULL: [[0, 0.0], [6, 0.15], [20, 0.75], [30, 1.10], [33, 0.0]],
	PINCH: [[0, 0.0], [7, 0.35], [15, 0.0]],
	PITCH: [[0, 0.0], [8, 0.06], [24, -0.13], [30, -0.18], [34, 0.10]],
	SHIFT: [[0, 0.0], [24, -0.07], [30, -0.11], [34, 0.03]],
	HIGH: [[0, 0.0], [22, 0.02], [30, 0.05], [34, 0.0]],
}
const PARTS := ["Dough", "Lip", "Sugar", "Seam"]
const FACE := ["Eyes", "EyeSpark", "EyesDizzy", "EyeArch", "Brow", "Mouth", "Blush"]

var _rig: Rig
var _flow := Flow.new(_still())
var _token := []
var _flash := 0
var _shot := 0
var _arcs: Array[MeshInstance3D] = []
var _spot: MeshInstance3D
## 自己画的红色提示，warning_test 也看它。
var red: Array[MeshInstance3D] = []

static var _sheet: ArrayMesh


static func _still() -> PackedFloat32Array:
	var v := PackedFloat32Array()
	v.resize(COUNT)
	v[TALL] = 1.0
	return v


func build() -> Node3D:
	_rig = Rig.new("Tangsanjiao.glb", {"Glaze_Soft": Color(0.97, 0.92, 0.84)})
	if _rig.body == null:
		return null
	_rig.dizzy(false)
	return _rig.body


func ground() -> Array[Node]:
	for i in 2:
		var node := MeshInstance3D.new()
		node.mesh = _strip()
		node.material_override = ShaderMaterial.new()
		node.material_override.shader = ARC
		node.material_override.render_priority = 2
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.top_level = true
		node.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800))
		node.hide()
		_arcs.append(node)
	_spot = Ground.plane(WARNING)
	_spot.top_level = true
	red.assign(_arcs + [_spot])
	var out: Array[Node] = [_spot]
	out.append_array(_arcs)
	return out


func show_off() -> void:
	for node: MeshInstance3D in _arcs + [_spot]:
		node.show()


func still(foe: Foe) -> void:
	_marks(foe)


static func _read(keys: Dictionary, at: float, want: PackedFloat32Array) -> void:
	for channel: int in keys:
		want[channel] = Flow.along(keys[channel], at)


func pose(foe: Foe, clock: float, gait: float) -> void:
	if foe.flash > _flash:
		_flow.kick(-1.7)
	_flash = foe.flash
	var want := _still()
	var token := [foe.state, foe.run]
	var changed := token != _token
	want[TAIL] = 0.55 * sin(clock * 3.6)
	match foe.state:
		Foe.State.ATTACK:
			var open: int = foe.run.def.first_open()
			if foe.run.clock < open:
				_shot = 0
				_read(WIND, foe.run.clock, want)
				var full := smoothstep(18.0, 30.0, foe.run.clock)
				want[ROLL] = 0.030 * sin(foe.run.clock * 2.3) * full
				want[TAIL] = 0.9 * sin(foe.run.clock * 0.9) * full
			else:
				_spout(foe, want)
		Foe.State.STAGGER:
			want[ROLL] = 0.13 * sin(clock * 12.0)
			want[SAG] = 0.8
			want[PINCH] = 0.7
			want[TAIL] = 0.9 * sin(clock * 9.0)
		Foe.State.ENTER:
			want[TALL] = 1.06
			want[SAG] = -0.0
			want[PUSH] = 0.35
		_:
			want[STEP] = gait
			want[HIGH] = 0.05 * absf(gait)
			want[ROLL] = 0.11 * gait
			want[TAIL] = 0.35 * sin(clock * 3.6) - 0.7 * gait
			want[SWELL] = 0.14 * sin(clock * 2.6)
			want[PUSH] = 0.10 * absf(gait)
			want[SAG] = 0.10 + 0.08 * sin(clock * 2.6 + 1.4)
	if changed and not _token.is_empty() and _token[0] == Foe.State.ENTER:
		_flow.kick(-2.8)
	_token = token
	_flow.step(want, changed)
	var v := _flow.shown
	var tall := maxf(v[TALL] + _flow.jelly, 0.5)
	var wide := 1.0 / sqrt(tall)
	var trunk: Node3D = _rig.part["Body"]
	trunk.basis = Basis(Vector3.RIGHT, v[PITCH]) * Basis(Vector3.BACK, v[ROLL]) * Basis.from_scale(Vector3(wide, tall, wide))
	trunk.position = _rig.rest["Body"] + Vector3(0, v[HIGH], v[SHIFT])
	# 压扁的时候两边的角跟着往下一沉，弹起来时往上翘。
	var droop := clampf(v[SAG] - 1.6 * _flow.jelly, -0.6, 1.3)
	for key: String in PARTS:
		_rig.flex(key, "Pull", v[PULL])
		_rig.flex(key, "Push", v[PUSH])
		_rig.flex(key, "Sag", droop)
		_rig.sway(key, "TailL", "TailR", v[TAIL])
		_rig.flex(key, "Pinch", v[PINCH])
		_rig.flex(key, "Swell", v[SWELL])
	for key: String in FACE:
		_rig.flex(key, "Pinch", v[PINCH])
		_rig.flex(key, "Swell", v[SWELL])
	_rig.walk(v[STEP], 0.08, 0.07)
	_rig.dizzy(foe.state == Foe.State.STAGGER)
	_marks(foe)


## 一口一口往外喷：角往外一顶，身子往后一坐，肚子小一圈。喷完塌下来，抖两下，再鼓回去。
func _spout(foe: Foe, want: PackedFloat32Array) -> void:
	if foe.fired != _shot:
		if foe.fired > _shot:
			_flow.kick(-2.2)
		_shot = foe.fired
	var s: Resource = foe.run.def.strikes[0]
	var since: int = foe.run.clock - s.open_tick
	var last: int = s.close_tick - s.open_tick
	var beat := since % int(s.every_ticks) if since <= last else since - last
	var jet := exp(-beat * 0.28)
	var empty: float = clampf(float(foe.fired) / foe.def.pairs, 0.0, 1.0)
	want[PUSH] = 1.15 * jet
	want[SHIFT] = -0.10 * jet
	want[PITCH] = -0.10 * jet
	want[SWELL] = lerpf(1.1, -0.35, empty)
	want[TALL] = lerpf(1.04, 0.90, empty) - 0.05 * jet
	if since <= last:
		want[PINCH] = 0.55 * empty
		return
	var flat: float = foe.deflated()
	# 前半段塌着喘，后半段分几口鼓起来。
	var gulp := 1.0 - smoothstep(0.10, 0.62, flat) * (1.0 + 0.16 * sin(flat * 26.0))
	want[SAG] = 1.15 * (1.0 - gulp)
	want[PINCH] = 1.0 * (1.0 - gulp)
	want[SWELL] = lerpf(-0.35, 0.15, gulp)
	want[TALL] = lerpf(0.88, 1.0, gulp)
	want[ROLL] = 0.06 * sin(foe.run.clock * 0.24) * (1.0 - gulp)
	want[TAIL] = 0.25 * sin(foe.run.clock * 0.2)


## 地上的一对括号和合拢处的小圈。锁定以前跟着人走，锁定以后不动，出手那一步没有。
func _marks(foe: Foe) -> void:
	var on: bool = foe.charging() and foe.meet.is_finite()
	_spot.visible = on
	for node in _arcs:
		node.visible = on
	if not on:
		return
	var s: Resource = foe.run.def.strikes[0]
	var t: float = float(foe.run.clock) / s.open_tick
	var size: float = s.shot.radius * 2.0
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var out: float = foe.bulges.x if i == 0 else foe.bulges.y
		var paint: ShaderMaterial = _arcs[i].material_override
		var way := PackedVector4Array()
		for k in 17:
			var at: Vector3 = foe.along(side, out, k / 16.0)
			way.append(Vector4(at.x, 0.036, at.z, 0.0))
		paint.set_shader_parameter("way", way)
		paint.set_shader_parameter("wide", size)
		paint.set_shader_parameter("progress", t)
		paint.set_shader_parameter("locked", 1.0 if foe.locked() else 0.0)
	_spot.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * (size + 0.35)), foe.meet + Vector3.UP * 0.038)
	_spot.material_override.set_shader_parameter("progress", t)


static func _strip() -> ArrayMesh:
	if _sheet != null:
		return _sheet
	var points := PackedVector3Array()
	var ups := PackedVector3Array()
	var index := PackedInt32Array()
	for i in 65:
		for j in 2:
			points.append(Vector3(i / 64.0, 0, j - 0.5))
			ups.append(Vector3.UP)
		if i < 64:
			index.append_array([i * 2, i * 2 + 2, i * 2 + 1, i * 2 + 1, i * 2 + 2, i * 2 + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = ups
	arrays[Mesh.ARRAY_INDEX] = index
	_sheet = ArrayMesh.new()
	_sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _sheet
