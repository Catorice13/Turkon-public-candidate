extends RefCounted
## 青团画在地上的提示。跳跃碾压画落点圈和带波的细环；拉丝弹射画糯米丝、粘点和丝底下的一条；搓条横扫画长条底下的一条和转向。
## 位置、粗细和时刻全部读规则，这里只管浮现、淡出和跟随时的一点拖尾。

const Foe = preload("res://combat/foe.gd")
const Models = preload("../models.gd")
const Ground = preload("../ground.gd")
const WARNING = preload("../warning.gdshader")
const WAVE = preload("../wave.gdshader")
const SPAN = preload("../span.gdshader")
const SWEEP = preload("../sweep.gdshader")
const STRAND = preload("../strand.gdshader")

const DT := 1.0 / 60.0
const FADE := 1.0 / 7.0
## 跟人时的拖尾，约四分之一秒贴准。
const CATCH_UP := 16.0
## 糯米从甩出去到粘在地上要几步。
const TOSS := 7
const DOUGH := Color("b9cf9f")

var spot: MeshInstance3D
var halo: MeshInstance3D
var strip: MeshInstance3D
var fan: MeshInstance3D
var strand: MeshInstance3D
var blob: MeshInstance3D

var _glow := {}
var _halo_power := 0.0
## 现在标的是哪一次、标在哪、比真正的位置落后多少。
var _marked: Array = []
var _goal := Vector3.ZERO
var _lag := Vector3.ZERO
var _here := Vector3.ZERO
## 丝和长条底下那条的两端，丝自己的两端，都是场地坐标。淡出时留在原地。
var _span := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var _line := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
## 两端各自的半宽。
var _half := Vector2(0.6, 0.6)
var _tight := 0.0
var _middle := Vector3.ZERO
var _rolling := 0


func build() -> Array[MeshInstance3D]:
	spot = Ground.plane(WARNING)
	halo = Ground.plane(WAVE)
	halo.material_override.set_shader_parameter("open", Ground.all_open())
	strip = Ground.plane(SPAN)
	fan = Ground.plane(SWEEP)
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
	return [spot, halo, strip, fan, strand, blob]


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


# --- 跳跃碾压 -----------------------------------------------------------

## 落点圈：压扁时跟着人走，只有红边；离地锁死后从里往外填满，填满就砸。
## 带波的那一跳，外面多一圈往外荡的细环；砸完到放波之间，细环收到出波的位置上亮起来。
func _hop(foe: Foe, hops: Array) -> void:
	var hop: RefCounted
	if foe.state == Foe.State.ATTACK:
		for each: RefCounted in hops:
			if foe.run.clock >= each.squash and foe.run.clock <= maxi(each.land + 2, each.wave - 1):
				hop = each
	_fade(spot, hop != null and foe.run.clock <= hop.land + 2)
	if hop == null and foe.battle.waves.any(func(wave: RefCounted) -> bool: return wave.owner == foe and wave.radius < wave.def.start + 0.2):
		# 真的波已经从这里出去了，由它接着往外走。
		_glow[halo] = 0.0
	_fade(halo, hop != null and hop.wave >= 0, _halo_power)
	if hop == null:
		# 圈留在原地淡掉，不跟着团子走。
		for node: MeshInstance3D in [spot, halo]:
			node.position += _here - foe.global_position
		return
	var at := foe.run.clock
	var middle := _follow(foe.landing, [foe.run.id, hop.land]) - foe.global_position
	spot.transform = Transform3D(Basis.from_scale(Vector3.ONE * hop.reach * 2.0), middle + Vector3.UP * 0.034)
	spot.material_override.set_shader_parameter("progress", clampf(float(at - hop.takeoff + 1) / (hop.land - hop.takeoff), 0.0, 1.0))
	if hop.wave < 0:
		return
	var radius: float
	if at < hop.land:
		var beat := fposmod(at - hop.squash, 40.0) / 40.0
		radius = hop.reach + 0.12 + 0.7 * beat
		_halo_power = 0.75 * sin(beat * PI)
	else:
		var near := clampf(float(at - hop.land) / (hop.wave - hop.land), 0.0, 1.0)
		radius = lerpf(hop.reach + 0.12, hop.wave_def.start, smoothstep(0.0, 1.0, near))
		_halo_power = lerpf(0.25, 1.0, near)
	var thin := 0.1 if at < hop.land else lerpf(0.1, hop.wave_def.band, float(at - hop.land) / (hop.wave - hop.land))
	var paint: ShaderMaterial = halo.material_override
	var half := radius + 0.4
	halo.transform = Transform3D(Basis.from_scale(Vector3(half * 2.0, 1, half * 2.0)), middle + Vector3.UP * 0.036)
	paint.set_shader_parameter("half_size", half)
	paint.set_shader_parameter("radius", radius)
	paint.set_shader_parameter("band", thin)
	paint.set_shader_parameter("strength", _halo_power * _glow[halo])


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


## 跟人时稍微拖一点，看着是滑过去的；锁定后很快贴准。
func _follow(goal: Vector3, key: Array) -> Vector3:
	if _marked != key:
		_marked = key
		_lag = Vector3.ZERO
	else:
		_lag = (_lag + _goal - goal) * exp(-CATCH_UP * DT)
	_goal = goal
	return goal + _lag


func _fade(node: MeshInstance3D, on: bool, power := 1.0) -> void:
	_glow[node] = move_toward(_glow.get(node, 0.0), 1.0 if on else 0.0, FADE)
	node.visible = _glow[node] > 0.0
	if node in [spot, strip]:
		node.material_override.set_shader_parameter("presence", _glow[node] * power)
	elif node in [halo, fan]:
		node.material_override.set_shader_parameter("strength", _glow[node] * power)
