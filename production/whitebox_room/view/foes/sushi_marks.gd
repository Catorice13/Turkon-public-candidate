extends "hop_marks.gd"
## 寿司出手前画在地上的红色提示：跳压的落点圈、直线、扇面和安可的圈。位置、宽窄和时刻全部读规则。
## 只在出手前播；出手那一步起，留在原地五步收掉。

const SushiDef = preload("res://combat/data/sushi_def.gd")

## 三条直线够甩头飞片用；冲锋用一条，滚核用两条（第二条是弹回来的那一段）。
const LANES := 3
## 弹回来的那一段画多长。
const BOUNCE := 5.0

var lanes: Array[MeshInstance3D] = []
var fan: MeshInstance3D
var ring: MeshInstance3D

var _gaps := PackedFloat32Array()


func build() -> Array[MeshInstance3D]:
	var out := super()
	for i in LANES:
		var lane := Ground.plane(WARNING)
		lane.material_override.set_shader_parameter("lane", true)
		lanes.append(lane)
	fan = Ground.plane(WARNING)
	ring = Ground.plane(WAVE)
	for node: MeshInstance3D in lanes + [fan]:
		_dial[node] = &"presence"
	_dial[ring] = &"strength"
	_gaps.resize(Ground.RAYS)
	out.append_array(lanes)
	out.append_array([fan, ring])
	return out


func show_off() -> void:
	for node: MeshInstance3D in lanes + [fan, spot]:
		node.show()
		node.scale = Vector3(1.5, 1, 1.5)
	for node: MeshInstance3D in [halo, ring]:
		node.show()
		node.material_override.set_shader_parameter("open", Ground.all_open())


func present(foe: Foe, hops: Array) -> void:
	# 淡出的东西留在原地。圈和细环由上一层自己挪，这里只管多出来的几样。
	for node: MeshInstance3D in lanes + [fan, ring]:
		node.position += _here - foe.global_position
	_hop(foe, hops.filter(func(hop: RefCounted) -> bool: return hop.reach > 0.0))
	var used := 0
	var fanned := false
	var ringed := false
	if foe.state == Foe.State.ATTACK and foe.run != null:
		var at: int = foe.run.clock
		var open: int = foe.run.def.first_open()
		var t := float(at) / maxi(open, 1)
		match foe.run.def.id:
			&"slices":
				if at < open:
					for way: Vector3 in foe.slice_ways():
						_lane(used, foe, foe.global_position, way, minf(foe.def.slice_reach, foe.counter.edge(foe.global_position, way, 0.0)), foe.def.slice.radius * 2.0, t)
						used += 1
			&"charge", &"charge_again":
				if at < open:
					_lane(0, foe, foe.global_position, foe.facing, minf(foe.lane_long, foe.counter.edge(foe.global_position, foe.facing, 0.0)), foe.run.def.strikes[0].width, t)
					used = 1
			&"bowl":
				used = _bowl(foe, at)
			&"string":
				fanned = at < open
				if fanned:
					_wedge(foe.global_position, foe, foe.facing, 2.0, 0.62, t)
			&"slam":
				# 月牙往哪边溅：落地到溅开之间转过来对着人。
				var burst: int = foe.run.def.strikes[1].open_tick
				var land: int = foe.run.def.strikes[0].open_tick
				fanned = at >= land and at < burst
				if fanned:
					_wedge(foe.global_position, foe, foe.facing, 3.4, deg_to_rad(foe.run.def.strikes[1].wave.arc_deg) * 0.5, float(at - land) / (burst - land))
			&"shades":
				fanned = _stars(foe)
			&"duel":
				fanned = foe.wind > 0 and foe.wind < 30 and foe.run.segment_index() == foe.run.def.segments.size() - 1 and not (is_instance_valid(foe.pit) and not foe.pit.leaving)
				if fanned:
					_wedge(foe.global_position, foe, foe.facing, 2.6, 0.24, 1.0 - foe.wind / 30.0)
			&"throw":
				if at < open:
					fanned = true
					var wide: float = foe.run.def.strikes[0].shot.blast_radius
					_wedge(foe.landing, foe, Vector3.FORWARD, wide, 3.2, t)
			&"encore":
				ringed = at < open
				if ringed:
					_spread(foe, t)
	for i in LANES:
		_fade(lanes[i], i < used)
	_fade(fan, fanned)
	_fade(ring, ringed, 0.75)
	_here = foe.global_position


func _lane(i: int, foe: Foe, from: Vector3, way: Vector3, long: float, wide: float, t: float) -> void:
	long = maxf(long, 0.01)
	lanes[i].transform = Transform3D(Basis(way.cross(Vector3.UP), Vector3.UP, -way).scaled_local(Vector3(wide, 1, long)), from - foe.global_position + way * long * 0.5 + Vector3.UP * (0.035 + 0.001 * i))
	lanes[i].material_override.set_shader_parameter("progress", clampf(t, 0.0, 1.0))


## 一把扇面；half 到 3.2 就是整圆。
func _wedge(from: Vector3, foe: Foe, way: Vector3, reach: float, half: float, t: float) -> void:
	fan.transform = Transform3D(Basis(way.cross(Vector3.UP), Vector3.UP, -way).scaled_local(Vector3(reach * 2.0, 1, reach * 2.0)), from - foe.global_position + Vector3.UP * 0.036)
	fan.material_override.set_shader_parameter("half_angle", half)
	fan.material_override.set_shader_parameter("progress", clampf(t, 0.0, 1.0))


## 滚核：正要滚的这一颗走哪条线，碰到场边以后往哪弹。
func _bowl(foe: Foe, at: int) -> int:
	if foe.bowl_way == Vector3.ZERO:
		return 0
	var from := 0
	for strike in foe.run.def.strikes:
		if at < strike.open_tick:
			var t := float(at - from) / (strike.open_tick - from)
			var body: float = foe.def.pit.radius
			var long: float = foe.counter.edge(foe.global_position, foe.bowl_way, body)
			_lane(0, foe, foe.global_position, foe.bowl_way, long, body * 2.0, t)
			var hit: Vector3 = foe.global_position + foe.bowl_way * long
			var back: Vector3 = foe.bowl_way.bounce(foe.counter.edge_normal(foe.global_position, foe.bowl_way, body))
			_lane(1, foe, hit, back, minf(BOUNCE, foe.counter.edge(hit, back, body)), body * 2.0, t - 1.0)
			return 2
		from = strike.open_tick
	return 0


## 三个身子轮着甩，扇面从正要甩的那个身上张开。第一次打错以后，真身对着那个人张一把大的。
func _stars(foe: Foe) -> bool:
	if foe.grudge != null and is_instance_valid(foe.grudge):
		_wedge(foe.global_position, foe, foe.facing, 5.5, deg_to_rad(foe.def.rage_spread) * 0.5, 1.0 - float(foe.grudge_left) / foe.def.rage_warn)
		return true
	if foe.thrower == null or not is_instance_valid(foe.thrower) or foe.target == null:
		return false
	var way: Vector3 = foe.target.global_position - foe.thrower.global_position
	way.y = 0.0
	if way.length() < 0.05:
		return false
	_wedge(foe.thrower.global_position, foe, way.normalized(), 2.6, deg_to_rad(foe.def.star_spread) * 0.5 + 0.08, 1.0 - float(foe.throw_left) / foe.def.star_warn)
	return true


## 安可开场：圈会往外荡，缺口在哪，先用细圈走三遍。
func _spread(foe: Foe, t: float) -> void:
	var beat := fposmod(t * 3.0, 1.0)
	var radius := lerpf(foe.def.ring.x, foe.def.ring.y, beat)
	var half := radius + 0.5
	ring.transform = Transform3D(Basis.from_scale(Vector3(half * 2.0, 1, half * 2.0)), Vector3.UP * 0.036)
	var paint: ShaderMaterial = ring.material_override
	paint.set_shader_parameter("half_size", half)
	paint.set_shader_parameter("radius", radius)
	paint.set_shader_parameter("band", 0.3)
	paint.set_shader_parameter("open", gap_mask(foe, _gaps))


## 缺口的方向上什么都不画。
static func gap_mask(foe: Foe, out: PackedFloat32Array) -> PackedFloat32Array:
	for i in Ground.RAYS:
		var turn := TAU * i / Ground.RAYS
		out[i] = 0.0 if foe.in_gap(Vector3(cos(turn), 0, sin(turn))) else 1000.0
	return out
