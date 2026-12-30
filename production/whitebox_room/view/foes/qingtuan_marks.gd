extends "hop_marks.gd"
## 青团画在地上的提示。跳跃碾压画落点圈和带波的细环；拉丝弹射画糯米丝、粘点和丝底下的一条；搓条横扫画长条底下的一条和转向。
## 位置、粗细和时刻全部读规则，这里只管浮现、淡出和跟随时的一点拖尾。

const Models = preload("../models.gd")
const SPAN = preload("../span.gdshader")
const SWEEP = preload("../sweep.gdshader")
const STRAND = preload("../strand.gdshader")

## 糯米从甩出去到粘在地上要几步。
const TOSS := 7
const DOUGH := Color("b9cf9f")

var strip: MeshInstance3D
var fan: MeshInstance3D
var strand: MeshInstance3D
var blob: MeshInstance3D

## 丝和长条底下那条的两端，丝自己的两端，都是场地坐标。淡出时留在原地。
var _span := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var _line := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
## 两端各自的半宽。
var _half := Vector2(0.6, 0.6)
var _tight := 0.0
var _middle := Vector3.ZERO
var _rolling := 0


func build() -> Array[MeshInstance3D]:
	var out := super()
	strip = Ground.plane(SPAN)
	fan = Ground.plane(SWEEP)
	_dial[strip] = &"presence"
	_dial[fan] = &"strength"
	fan.material_override.set_shader_parameter("open", Ground.all_open())
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 8
	tube.rings = 24
	tube.cap_top = false
	tube.cap_bottom = false
	var long := ArrayMesh.new()
	var arrays := tube.get_mesh_arrays()
	# 圆柱本来竖着，放倒到 Z 方向。
	for key: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		var points: PackedVector3Array = arrays[key]
		for i in points.size():
			points[i] = Vector3(points[i].x, -points[i].z, points[i].y)
		arrays[key] = points
	arrays[Mesh.ARRAY_TANGENT] = null
	long.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var paint := ShaderMaterial.new()
	paint.shader = STRAND
	strand = Models.part(long, paint)
	strand.custom_aabb = AABB(Vector3(-2, -2, -1), Vector3(4, 4, 16))
	strand.hide()
	blob = Models.part(Models.ball(0.26), Models.paint(DOUGH, 0.42))
	blob.hide()
	out.append_array([strip, fan, strand, blob])
	return out


func show_off() -> void:
	for node: MeshInstance3D in [spot, halo, strip, fan, strand, blob]:
		node.show()
		node.transform = Transform3D(Basis.from_scale(Vector3(2, 1, 2)), Vector3.UP * 0.04)


## front 是丝从身上哪里拉出来，场地坐标。
func present(foe: Foe, hops: Array, front: Vector3) -> void:
	_hop(foe, hops)
	var slinging := _sling(foe, front)
	var rolling := _roll(foe)
	_fade(strip, slinging or rolling)
	_lay(foe)
	_here = foe.global_position


# --- 拉丝弹射 -----------------------------------------------------------

## 瞄准时地上那条跟着人走，只有红边；糯米甩出去就锁死。丝粘住以后越绷越直、越红，地上从团子填到粘点，填满就弹。
func _sling(foe: Foe, front: Vector3) -> bool:
	var part: String = foe.slinging()
	var clock := foe.run.segment_clock() if part != "" else 0
	var ticks := foe.run.segment_ticks() if part != "" else 1
	var step := ["lob", "draw", "thrust"].find(part)
	_fade(strand, step > 0)
	_fade(blob, step > 0)
	if step < 0:
		return false
	var lane: PackedVector3Array = foe.lane()
	_span[0] = lane[0]
	_span[1] = _follow(lane[1], [foe.run.id, foe.run.segment_index() - step])
	_half = foe.lane_widths() * 0.5
	_paint_strip([0.0, clampf(float(clock) / ticks, 0.0, 1.0), 1.0][step])
	if step == 0:
		return true
	var tossed := clampf(float(clock) / TOSS, 0.0, 1.0) if part == "draw" else 1.0
	_tight = clampf(float(clock - TOSS) / (ticks - TOSS), 0.0, 1.0) if part == "draw" else 1.0
	_line[0] = front
	_line[1] = front.lerp(foe.landing + Vector3.UP * 0.1, tossed) + Vector3.UP * 4.4 * tossed * (1.0 - tossed)
	return true


func _paint_strip(progress: float, from_middle := false) -> void:
	var paint: ShaderMaterial = strip.material_override
	paint.set_shader_parameter("progress", progress)
	paint.set_shader_parameter("from_middle", from_middle)


# --- 搓条横扫 -----------------------------------------------------------

## 长条底下那条就是判定，两头伸到哪里就画到哪里。外面一圈跟着它走，是够得到的范围；转得越快，残影越长、圈越红。
func _roll(foe: Foe) -> bool:
	var on: bool = foe.rolling() and foe.run.clock > 0
	var strikes: Array = foe.run.def.strikes if on else []
	_rolling = -1
	for i in strikes.size():
		if foe.run.clock <= strikes[i].close_tick:
			_rolling = i
			break
	on = on and _rolling >= 0
	_fade(fan, on)
	if not on:
		return false
	var clock := foe.run.clock
	var strike: Resource = strikes[_rolling]
	var ready := clampf(float(clock) / strike.open_tick, 0.0, 1.0)
	_span = foe.bar()
	_half = Vector2.ONE * strike.width * 0.5
	_paint_strip(ready, true)
	var paint: ShaderMaterial = fan.material_override
	if clock == 1 or _middle.distance_to(foe.global_position) > 0.2:
		_middle = foe.global_position
		paint.set_shader_parameter("open", Ground.open_ways(foe.battle, _middle, strike.reach + 1.0))
	var arm := Vector3.UP.cross(foe.facing)
	paint.set_shader_parameter("radius", strike.reach)
	paint.set_shader_parameter("half_size", strike.reach + 0.3)
	paint.set_shader_parameter("heading", atan2(arm.z, arm.x))
	# 场地里绕着竖轴往正方向转，地面平面上的角度是变小的。
	paint.set_shader_parameter("turn", -float(strike.side))
	paint.set_shader_parameter("lead", 0.95 * smoothstep(0.0, 1.0, ready) * clampf(1.0 - float(clock - strike.open_tick) / 20.0, 0.0, 1.0))
	paint.set_shader_parameter("trail", minf(deg_to_rad(foe.spin) * 9.0 * DT, 2.4))
	paint.set_shader_parameter("heat", foe.heat())
	fan.transform = Transform3D(Basis.from_scale(Vector3(2, 0, 2) * (strike.reach + 0.3) + Vector3.UP), Vector3.UP * 0.03)
	return true


# --- 共用 ---------------------------------------------------------------

## 把条和丝摆到场地坐标上，淡出的时候也不跟着团子走。
func _lay(foe: Foe) -> void:
	if fan.visible and _rolling < 0:
		fan.position += _here - foe.global_position
	if strip.visible:
		var center := (_span[0] + _span[1]) * 0.5
		var half := (_span[1] - _span[0]).abs() * 0.5 + Vector3.ONE * (maxf(_half.x, _half.y) + 0.1)
		var paint: ShaderMaterial = strip.material_override
		strip.transform = Transform3D(Basis.from_scale(Vector3(half.x * 2.0, 1, half.z * 2.0)), center - foe.global_position + Vector3.UP * 0.034)
		paint.set_shader_parameter("half_size", Vector2(half.x, half.z))
		paint.set_shader_parameter("from", Vector2(_span[0].x - center.x, _span[0].z - center.z))
		paint.set_shader_parameter("to", Vector2(_span[1].x - center.x, _span[1].z - center.z))
		paint.set_shader_parameter("half_widths", _half)
	if blob.visible:
		blob.transform = Transform3D(Basis.from_scale(Vector3(1.25, 0.6, 1.25) * _glow[blob]), _line[1] - foe.global_position)
	if strand.visible:
		var way := _line[1] - _line[0]
		var long := way.length()
		strand.visible = long > 0.1
		if strand.visible:
			var paint: ShaderMaterial = strand.material_override
			strand.transform = Transform3D(Basis.looking_at(way, Vector3.UP, true), _line[0] - foe.global_position)
			paint.set_shader_parameter("reach", long)
			paint.set_shader_parameter("thick", lerpf(0.15, 0.065, _tight) * _glow[strand])
			paint.set_shader_parameter("sag", long * 0.09 * pow(1.0 - _tight, 2.0))
			paint.set_shader_parameter("buzz", 0.05 * _tight * sin(foe.battle.ticks * 2.3))
			paint.set_shader_parameter("tight", smoothstep(0.0, 1.0, _tight))
