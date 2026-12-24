extends RefCounted
## Pure, planar Strike shape sampled by gameplay and presentation.
static func point(origin: Vector3, facing: Vector3, p: Dictionary, phase: float) -> Vector3:
	if p.module == "LineThrust":
		return origin + facing * float(p.reach) * lerpf(0.37, 1.0, smoothstep(0.0, 0.62, phase))
	if p.module == "Slam":
		return origin + facing * float(p.reach) * lerpf(0.66, 1.0, smoothstep(0.0, 0.60, phase))
	if p.module in ["Projectile", "Boomerang"]:
		return origin + facing * float(p.reach)
	var arc: float = p.arc
	return origin + facing.rotated(Vector3.UP, lerpf(-arc * 0.5, arc * 0.5, phase)) * float(p.reach)

static func segment_start(origin: Vector3, tip: Vector3, p: Dictionary) -> Vector3:
	if p.module == "Orbit":
		return origin + origin.direction_to(tip) * float(p.orbit_inner_m)
	if p.module == "Slam":
		return tip
	return origin

static func phase_at(t: float, p: Dictionary) -> float:
	if p.has("strike_windows"):
		var windows: Array = p.strike_windows
		var a: Array = windows[0]
		var b: Array = windows[1]
		if t < float(a[2]):
			return clampf((t - float(a[0])) / (float(a[2]) - float(a[0])), 0.0, 1.0)
		if t < float(b[0]):
			return 1.0 - smoothstep(float(a[2]), float(b[0]), t)
		return clampf((t - float(b[0])) / (float(b[2]) - float(b[0])), 0.0, 1.0)
	return clampf((t - float(p.markers.ContactOpen)) / (float(p.markers.ContactClose) - float(p.markers.ContactOpen)), 0.0, 1.0)

static func outline(origin: Vector3, facing: Vector3, p: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	if p.module in ["Projectile", "Boomerang"]:
		return out
	if p.module == "Slam":
		var tip := point(origin, facing, p, 1.0)
		for i in range(25):
			out.append(tip + facing.rotated(Vector3.UP, TAU * i / 24.0) * float(p.strike_width))
		return out
	if p.module == "Orbit":
		for i in range(33):
			out.append(point(origin, facing, p, i / 32.0))
		for i in range(32, -1, -1):
			out.append(segment_start(origin, point(origin, facing, p, i / 32.0), p))
		out.append(out[0])
		return out
	if p.module == "LineThrust":
		var right := facing.cross(Vector3.UP) * float(p.strike_width)
		var tip := origin + facing * float(p.reach)
		return PackedVector3Array([origin - right, tip - right, tip + right, origin + right, origin - right])
	out.append(origin)
	for i in range(25):
		out.append(point(origin, facing, p, i / 24.0))
	out.append(origin)
	return out

static func overlaps(target: Vector3, radius: float, origin: Vector3, facing: Vector3, p: Dictionary, from_phase: float, to_phase: float) -> bool:
	var tolerance: float = radius + float(p.strike_width)
	var steps := maxi(1, ceili(absf(to_phase - from_phase) * 28.0))
	for i in range(steps + 1):
		var tip := point(origin, facing, p, lerpf(from_phase, to_phase, float(i) / steps))
		var closest := Geometry3D.get_closest_point_to_segment(target, segment_start(origin, tip, p), tip)
		if target.distance_squared_to(closest) <= tolerance * tolerance:
			return true
	return false
