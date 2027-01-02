extends RefCounted
## 潜水肉夹馍。上半个馍是上颚，张嘴就是掀开它；尾鳍、侧鳍跟着身子甩。
## 潜跃：蹲下、跳起来、头朝下扎进水里；水下只留一个影子（见 pool.gdshader 和 ghost.gdshader），停住、仰头、张嘴；
## 竖着冲出水面，在最高点合嘴停一停，往后翻，背着地，扑腾几下，再翻过身来站好。
## 每一段多高、第几步合嘴都读规则里的数，画面不自己数时间。

const Rig = preload("more_rig.gd")
const Flow = preload("pose_flow.gd")
const Foe = preload("res://combat/foe.gd")
const Ground = preload("../ground.gd")
const WARNING = preload("../warning.gdshader")
const POOL = preload("../../../enemies/morning_three_more/fx/pool.gdshader")
const GHOST = preload("../../../enemies/morning_three_more/fx/ghost.gdshader")

## 姿势的几条通道：离地多高、往前挪多少、仰头（弧度）、左右歪、原地转、高矮、长短、张嘴几度、尾巴左右甩、上下甩、张开合拢、侧鳍扇、脚步。
enum { HIGH, SHIFT, PITCH, ROLL, YAW, TALL, LONG, JAW, BEND, LIFT, FAN, FLAP, STEP, COUNT }

## 起跳到没顶。
const HOP := {
	HIGH: [[0, 0.0], [11, -0.09], [20, 0.86], [23, 0.80], [30, -1.05]],
	PITCH: [[0, 0.0], [10, 0.20], [17, 0.55], [23, -0.45], [30, -1.45]],
	TALL: [[0, 1.0], [10, 0.74], [15, 1.14], [22, 0.98], [30, 0.92]],
	LONG: [[0, 1.0], [10, 1.10], [15, 0.98], [23, 1.06], [30, 1.20]],
	JAW: [[0, 2.0], [10, 5.0], [18, 22.0], [25, 8.0], [30, 2.0]],
	LIFT: [[0, 0.0], [9, 1.0], [16, -0.9], [24, 0.3], [30, 0.9]],
	FAN: [[0, 0.0], [10, 0.8], [22, 0.2], [30, -0.9]],
	FLAP: [[0, 0.0], [10, -0.5], [18, 0.9], [30, -0.8]],
}
## 连扑两口。往前扑多远由规则挪，这里只有身子的伸缩和嘴。
const BITE := {
	HIGH: [[0, 0.0], [20, -0.05], [25, -0.07], [29, 0.24], [33, 0.0], [42, 0.0], [52, -0.06], [56, 0.20], [60, 0.0], [96, 0.0]],
	SHIFT: [[0, 0.0], [22, -0.20], [25, -0.22], [30, 0.08], [36, 0.0], [51, -0.14], [57, 0.08], [64, 0.0]],
	PITCH: [[0, 0.0], [20, 0.34], [25, 0.38], [30, -0.14], [33, -0.24], [41, 0.10], [51, 0.32], [56, -0.10], [60, -0.24], [70, 0.08], [80, 0.0]],
	TALL: [[0, 1.0], [20, 0.84], [25, 0.82], [29, 1.10], [32, 0.88], [38, 1.03], [51, 0.85], [56, 1.10], [59, 0.88], [66, 1.04], [74, 1.0]],
	LONG: [[0, 1.0], [22, 0.88], [25, 0.86], [29, 1.26], [32, 0.94], [38, 1.0], [51, 0.88], [56, 1.24], [59, 0.94], [68, 1.0]],
	JAW: [[0, 2.0], [12, 16.0], [23, 56.0], [28, 62.0], [31, -2.0], [35, 5.0], [42, 18.0], [51, 54.0], [55, 60.0], [58, -2.0], [62, 4.0], [70, 9.0], [76, 1.0], [82, 6.0], [88, 1.0]],
	LIFT: [[0, 0.0], [20, 0.9], [26, 0.9], [31, -0.9], [40, 0.3], [51, 0.9], [58, -0.9], [70, 0.2], [80, 0.0]],
	FAN: [[0, 0.0], [22, 0.9], [31, -0.6], [42, 0.3], [51, 0.9], [58, -0.5], [72, 0.0]],
	FLAP: [[0, 0.0], [22, 0.9], [30, -0.8], [40, 0.2], [51, 0.9], [57, -0.8], [70, 0.0]],
}
## 在地上扑腾：从第几步跳到第几步，跳多高。最后一下最高，借着它翻过身来。
const FLOPS := [[0, 15, 0.40], [15, 29, 0.30], [32, 45, 0.26], [45, 56, 0.16], [66, 84, 0.66]]
## 馍烤得黄一点，纸是牛皮纸的颜色，和白白的糖三角分得开。
const TINTS := {"Glaze_Soft": Color(0.95, 0.84, 0.68), "Glaze_Paper": Color(0.88, 0.72, 0.52), "Glaze_Sauce": Color(0.84, 0.71, 0.62)}
## 影子画在多大一片水里，面片半边长。
const PATCH := 1.5
const HALF := 2.6

var _rig: Rig
var _flow := Flow.new(_still())
var _token := []
var _flash := 0
var _clock := 0.0
## 冲出水面以后身子朝哪边转，给镜头看侧面。
var _from := 0.0
var _side := 1.0

var _deep: Rig
var _deep_flow := Flow.new(_still())
var _ghost := Node3D.new()
var _skins: Array[ShaderMaterial] = []
var _pool: MeshInstance3D
var _ring: MeshInstance3D
## 自己画的红色提示，warning_test 也看它。
var red: Array[MeshInstance3D] = []
var _lane: MeshInstance3D
var _beat := 0.0
## 水下的影子和水还剩几成没散。
var _seen := 0.0
var _way := Vector3.BACK


static func _still() -> PackedFloat32Array:
	var v := PackedFloat32Array()
	v.resize(COUNT)
	v[TALL] = 1.0
	v[LONG] = 1.0
	v[JAW] = 2.0
	return v


func build() -> Node3D:
	_rig = Rig.new("Roujiamo.glb", TINTS)
	if _rig.body == null:
		return null
	_rig.dizzy(false)
	return _rig.body


## 地上的几样：水和水里的影子，冲出来的红圈，扑咬的红条。
func ground() -> Array[Node]:
	_pool = Ground.plane(POOL)
	_pool.layers = 2
	_pool.material_override.render_priority = -3
	_pool.material_override.set_shader_parameter("half_size", HALF)
	_deep = Rig.new("Roujiamo.glb")
	if _deep.body != null:
		_deep.dizzy(false)
		for first in [true, false]:
			var skin := ShaderMaterial.new()
			skin.shader = GHOST
			skin.render_priority = -2 if first else -1
			skin.set_shader_parameter("only_depth", first)
			_skins.append(skin)
		_skins[0].next_pass = _skins[1]
		for mesh: MeshInstance3D in _deep.body.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = _skins[0]
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.layers = 2
			mesh.extra_cull_margin = 2.0
		_ghost.add_child(_deep.body)
	_ghost.hide()
	_ring = Ground.plane(WARNING)
	_lane = Ground.plane(WARNING)
	_lane.material_override.set_shader_parameter("lane", true)
	red = [_ring, _lane]
	return [_pool, _ghost, _ring, _lane]


func show_off() -> void:
	_ghost.show()
	for node: MeshInstance3D in [_pool, _ring, _lane]:
		node.show()
	_rig.show("EyesDizzy", true)


## 冻着的时候只管把水和红圈收干净。
func still(foe: Foe) -> void:
	_marks(foe)


func pose(foe: Foe, clock: float, gait: float) -> void:
	_clock = clock
	if foe.flash > _flash:
		_flow.kick(-1.6)
	_flash = foe.flash
	var air: int = foe.air_clock()
	var token := [foe.state, foe.run, foe.leaping() and air >= 0]
	var changed := token != _token
	var want := _still()
	var dazed := false
	var bun: Node3D = _rig.part["Bun"]
	bun.visible = not foe.under
	if foe.leaping():
		if air >= 0:
			if changed:
				_face_out(foe)
			_air(foe, air, want)
			dazed = air >= foe.def.land_tick and air < foe.def.land_tick + 84
		elif not foe.under:
			_read(HOP, foe.run.clock, want)
	elif foe.state == Foe.State.ATTACK:
		_read(BITE, foe.run.clock, want)
		want[BEND] = 0.35 * sin(clock * 9.0)
	elif foe.state == Foe.State.STAGGER:
		dazed = true
		want[JAW] = 20.0 + 6.0 * sin(clock * 11.0)
		want[PITCH] = 0.20
		want[ROLL] = 0.10 * sin(clock * 13.0)
		want[LIFT] = -0.5
		want[BEND] = 0.6 * sin(clock * 9.0)
		want[FLAP] = 0.8 * sin(clock * 21.0)
	elif foe.state == Foe.State.ENTER:
		want[JAW] = 24.0
		want[LIFT] = 0.9
		want[FLAP] = 0.9 * sin(clock * 24.0)
		want[TALL] = 1.06
	else:
		_waddle(clock, gait, want)
	if changed:
		if token[2]:
			_flow.snap(want)
		else:
			# 转过整圈的角度先收回来，免得往回倒着转。
			_flow.shown[PITCH] = wrapf(_flow.shown[PITCH], -PI, PI)
			_flow.shown[YAW] = wrapf(_flow.shown[YAW], -PI, PI)
		if not _token.is_empty() and _token[0] == Foe.State.ENTER:
			_flow.kick(-2.6)
	_token = token
	_flow.step(want, changed and not token[2])
	_dress(_rig, _flow.shown, _flow.jelly, Basis.IDENTITY)
	_rig.dizzy(dazed)
	_rig.walk(_flow.shown[STEP], 0.08, 0.08)
	_dive(foe)
	_marks(foe)


## 平时摇摇摆摆地走，尾巴比身子慢半拍。
func _waddle(clock: float, gait: float, want: PackedFloat32Array) -> void:
	want[STEP] = gait
	want[HIGH] = 0.045 * absf(gait)
	want[ROLL] = 0.10 * gait
	want[YAW] = -0.10 * gait
	want[JAW] = 2.5 + 2.0 * sin(clock * 2.6) + 3.0 * absf(gait)
	want[BEND] = 0.45 * sin(clock * 4.4) - 0.5 * gait
	want[LIFT] = 0.25 * sin(clock * 2.6 + 1.0)
	want[FLAP] = 0.30 * sin(clock * 5.2) + 0.3 * gait


static func _read(keys: Dictionary, at: float, want: PackedFloat32Array) -> void:
	for channel: int in keys:
		want[channel] = Flow.along(keys[channel], at)


## 从出水那一步起的整段。
func _air(foe: Foe, a: int, want: PackedFloat32Array) -> void:
	var snap: int = foe.def.snap_tick
	var held: int = snap + foe.def.hang_ticks
	var land: int = foe.def.land_tick
	var top: float = foe.def.leap_height
	var b := a - land
	# 冲得快、越往上越慢，合嘴那一下停住，再往下掉得越来越快。
	want[HIGH] = Flow.along([[0, -0.50], [3, top * 0.30], [9, top * 0.76], [snap, top], [held, top * 0.985]], a)
	if a > held:
		var t := minf(float(a - held) / (land - held), 1.0)
		want[HIGH] = lerpf(top * 0.985, 0.0, t * t * 0.72 + t * 0.28)
	want[PITCH] = Flow.along([[0, 0.80], [snap - 3, 1.08], [snap + 1, 1.62], [held, 1.72], [land, 3.0], [land + 6, PI], [land + 66, PI], [land + 82, TAU]], a)
	want[LONG] = Flow.along([[0, 1.30], [8, 1.20], [snap - 2, 1.06], [snap + 1, 0.86], [snap + 4, 1.03], [held, 1.0], [land - 3, 1.08], [land + 1, 1.0]], a)
	want[TALL] = Flow.along([[0, 0.92], [8, 0.95], [snap - 2, 1.0], [snap + 1, 1.12], [snap + 4, 0.99], [held, 1.0], [land - 3, 0.97], [land + 1, 1.0]], a)
	want[JAW] = Flow.along([[0, 54.0], [snap - 4, 66.0], [snap - 2, 58.0], [snap + 1, -3.0], [snap + 3, 5.0], [snap + 6, 0.0], [held, 0.0], [land - 2, 12.0], [land + 2, 26.0], [land + 8, 12.0]], a)
	want[LIFT] = Flow.along([[0, -0.9], [7, 0.8], [snap, -1.0], [snap + 4, 0.2], [held, 0.1], [land - 6, -0.8], [land, 0.9]], a)
	want[BEND] = 0.9 * sin(a * 0.55) * (1.0 - smoothstep(snap - 4, snap, a)) + 0.5 * sin(a * 0.4) * smoothstep(held, held + 6, a)
	want[FAN] = Flow.along([[0, -0.8], [snap - 3, 0.2], [snap + 1, 1.0], [held, 0.9], [land, 0.4]], a)
	want[FLAP] = Flow.along([[0, -0.9], [10, -0.2], [snap + 1, 1.0], [held, 0.8], [land, -0.6]], a)
	want[YAW] = lerpf(_from, _side, smoothstep(0.0, snap - 3.0, a)) * (1.0 - smoothstep(land + 62.0, land + 82.0, a))
	if b < 0:
		return
	# 背着地：每弹一下换一边歪，尾巴拍地，嘴一张一合。
	if b == 0:
		_flow.kick(-4.2)
	for hop: Array in FLOPS:
		if b >= hop[0] and b < hop[1]:
			var u: float = float(b - hop[0]) / (hop[1] - hop[0])
			want[HIGH] = 4.0 * hop[2] * u * (1.0 - u)
		elif b == hop[1]:
			_flow.kick(-1.2 - 4.0 * hop[2])
	var wild := smoothstep(0.0, 4.0, b) * (1.0 - smoothstep(52.0, 64.0, b))
	want[HIGH] += 0.06 * (1.0 - smoothstep(66.0, 82.0, b))
	want[ROLL] = 0.34 * sin(b * 0.212) * wild
	want[LIFT] = lerpf(0.9 * sin(b * 0.46 + 1.2), want[LIFT], 1.0 - wild) if b < 64 else Flow.along([[64, 0.0], [66, 1.0], [74, -1.0], [84, 0.3], [92, 0.0]], b)
	want[BEND] = 0.9 * sin(b * 0.33) * wild
	want[JAW] = 12.0 + 12.0 * sin(b * 0.42) * wild if b < 84 else Flow.along([[84, 14.0], [92, 2.0]], b)
	want[FLAP] = sin(b * 0.62) * wild
	want[FAN] = 0.6 * sin(b * 0.46 + 0.4) * wild
	if b >= 56 and b < 66:
		# 翻身前先缩一下。
		want[TALL] = 1.0 - 0.20 * sin(PI * (b - 56) / 10.0 * 0.5)
	if b >= 82:
		want[PITCH] = 0.0


## 冲出来时先冲着镜头，边往上蹿边转成侧面，张开的嘴看得最清楚。
func _face_out(foe: Foe) -> void:
	var cam := _rig.body.get_viewport().get_camera_3d() if _rig.body.is_inside_tree() else null
	var facing: Vector3 = foe.facing
	var side := Vector3.UP.cross(facing)
	_from = 0.0
	_side = 0.0
	if cam == null:
		return
	var near := Vector3(cam.global_basis.z.x, 0, cam.global_basis.z.z).normalized()
	var right := cam.global_basis.x
	var aside := (right if facing.dot(right) > 0.0 else -right) - near * 0.30
	_from = atan2(near.dot(side), near.dot(facing))
	_side = atan2(aside.dot(side), aside.dot(facing))
	_side = _from + wrapf(_side - _from, -PI, PI)


static func _dress(rig: Rig, v: PackedFloat32Array, jelly: float, turn: Basis) -> void:
	var bun: Node3D = rig.part["Bun"]
	var tall := maxf(v[TALL] + jelly, 0.45)
	var long := maxf(v[LONG] - jelly * 0.4, 0.6)
	var wide := 1.0 / sqrt(tall * long)
	bun.basis = turn * Basis(Vector3.UP, v[YAW]) * Basis(Vector3.RIGHT, -v[PITCH]) * Basis(Vector3.BACK, v[ROLL]) * Basis.from_scale(Vector3(wide, tall, long))
	bun.position = rig.rest["Bun"] + Vector3(0, v[HIGH] + (tall - 1.0) * 0.40, v[SHIFT])
	rig.part["Jaw"].rotation.x = -deg_to_rad(v[JAW])
	rig.sway("Tail", "BendL", "BendR", v[BEND])
	rig.sway("Tail", "Raise", "Drop", v[LIFT])
	rig.sway("Tail", "Flare", "Close", v[FAN])
	for side: float in [1.0, -1.0]:
		rig.part["FinL" if side > 0.0 else "FinR"].basis = Basis(Vector3.BACK, side * 0.55 * v[FLAP]) * Basis(Vector3.UP, -side * 0.25 * v[FLAP])


# --- 水下 ---------------------------------------------------------------

## 水里的影子：游的时候左右摆，越近越大越清楚；停住以后仰头张嘴，正对着水面上的人。
func _dive(foe: Foe) -> void:
	_beat += Flow.DT
	var under: bool = foe.under
	_seen = move_toward(_seen, 1.0 if under else 0.0, 0.10 if under else 0.16)
	_ghost.visible = under and _deep.body != null
	_pool.visible = _seen > 0.0
	if not _pool.visible:
		return
	var cam := _rig.body.get_viewport().get_camera_3d()
	var lurk: float = clampf(float(foe.run.clock - foe.def.hop_ticks) / foe.def.lurk_ticks, 0.0, 1.0) if under else 0.0
	var near := 0.0
	if under and foe.target != null:
		near = 1.0 - smoothstep(0.6, 5.5, foe.global_position.distance_to(foe.target.global_position))
	var wet := _pool.material_override as ShaderMaterial
	# 脚下本来就映着倒影的房间，只在影子周围压暗一点。
	var mirror := cam != null and cam.cull_mask & 4 == 0
	_pool.transform = Transform3D(Basis.from_scale(Vector3(HALF * 2.0, 1, HALF * 2.0)), Vector3.UP * 0.024)
	if under:
		_way = _way.lerp(foe.heading, 0.2).normalized()
	for pair: Array in [["strength", _seen * (0.72 if mirror else 1.0)], ["beat", _beat], ["radius", lerpf(PATCH * 0.72, PATCH, maxf(near, lurk))], ["way", Vector2(_way.x, _way.z)],
			["wake", 0.0 if foe.lurking or not under else clampf(foe.swum / 20.0, 0.0, 1.0)], ["lurk", lurk]]:
		wet.set_shader_parameter(pair[0], pair[1])
	if not under:
		return
	var want := _still()
	var open := smoothstep(0.10, 0.62, lurk)
	var swim: float = foe.swum * 0.40
	var busy := 1.0 - smoothstep(0.0, 0.3, lurk)
	want[BEND] = 1.1 * sin(swim) * busy
	want[YAW] = 0.24 * sin(swim - 1.1) * busy
	want[ROLL] = 0.12 * sin(swim - 0.6) * busy
	want[FLAP] = 0.6 * sin(swim * 0.5) * busy + 0.8 * open
	want[FAN] = 0.5 * busy
	want[JAW] = 4.0 + 52.0 * open
	want[PITCH] = 0.10 * busy + 0.06 * open
	want[LONG] = 1.10 * busy + 1.0 * (1.0 - busy)
	if foe.swum <= 1:
		_deep_flow.snap(want)
	_deep_flow.step(want, false)
	# 停住以后慢慢转过来，嘴冲着镜头。
	var facing := _way
	var lean := Basis.IDENTITY
	if cam != null:
		var eye := Vector3(cam.global_basis.z.x, 0, cam.global_basis.z.z).normalized()
		facing = facing.rotated(Vector3.UP, facing.signed_angle_to(eye.rotated(Vector3.UP, 0.35), Vector3.UP) * smoothstep(0.0, 0.45, lurk))
		lean = Basis(cam.global_basis.x.normalized(), lerpf(0.55, 0.50, open))
	_dress(_deep, _deep_flow.shown, 0.0, Basis.IDENTITY)
	_deep.walk(0.0, 0.0, 0.0, 0.6)
	var mid: Vector3 = _deep.rest["Bun"]
	# 快冲出来时猛地变大。
	var big := lerpf(0.60, 0.84, near) * lerpf(1.0, 1.15, open) * (1.0 + 0.18 * smoothstep(0.80, 1.0, lurk))
	var turn := lean * Basis(Vector3.UP.cross(facing), Vector3.UP, facing) * Basis.from_scale(Vector3.ONE * big)
	_ghost.transform = Transform3D(turn, -(turn * mid))
	for skin in _skins:
		for pair: Array in [["centre", foe.global_position + Vector3.UP * 0.026], ["beat", _beat], ["clear_by", lerpf(0.50, 0.80, near) + 0.20 * open], ["strength", smoothstep(0.0, 1.0, _seen)], ["radius", PATCH]]:
			skin.set_shader_parameter(pair[0], pair[1])


# --- 红色提示 -----------------------------------------------------------

## 红圈等它在水下停稳才亮，冲出来那一步就没了；两口扑咬各在咬之前画一条，第二条跟着它重新对准。
func _marks(foe: Foe) -> void:
	_ring.hide()
	_lane.hide()
	if foe.state != Foe.State.ATTACK:
		if not foe.under:
			_ghost.hide()
			if foe.frozen > 0:
				_pool.hide()
		return
	var s: Resource = foe.run.def.strikes[0]
	if foe.leaping():
		if foe.lurking and foe.run.clock < s.open_tick:
			_ring.show()
			_ring.transform = Transform3D(Basis.from_scale(Vector3(s.reach, 1, s.reach) * 2.0), Vector3.UP * 0.036)
			_ring.material_override.set_shader_parameter("progress", float(foe.run.clock - foe.def.hop_ticks) / foe.def.lurk_ticks)
	else:
		var from := 0
		if foe.run.clock >= s.close_tick + 2:
			from = s.close_tick + 2
			s = foe.run.def.strikes[1]
		if foe.run.clock >= s.open_tick - 1:
			return
		var facing: Vector3 = foe.facing
		var long: float = maxf(foe.battle.reach_to_wall(foe.global_position, facing, foe.bite_reach()), 0.01)
		_lane.show()
		_lane.transform = Transform3D(Basis(facing.cross(Vector3.UP), Vector3.UP, -facing).scaled_local(Vector3(s.width, 1, long)), facing * long * 0.5 + Vector3.UP * 0.035)
		_lane.material_override.set_shader_parameter("progress", float(foe.run.clock - from) / (s.open_tick - 1 - from))
