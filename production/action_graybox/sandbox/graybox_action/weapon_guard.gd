extends RefCounted
## Inflated capsules over the waist/chest axis. Keep the active front
## endpoint in XZ; reroute or taper the rear rather than moving the hit.
const BODY_RADIUS := 0.235
const CLEARANCE := 0.012

static func margin(a: Vector3, b: Vector3, torso: Array, shaft_radius: float) -> float:
	var result := INF
	for i in range(torso.size() - 1):
		var closest := Geometry3D.get_closest_points_between_segments(a, b, torso[i], torso[i + 1])
		result = minf(result, closest[0].distance_to(closest[1]) - BODY_RADIUS - shaft_radius)
	return result

static func safe_length(tip: Vector3, axis: Vector3, length: float, torso: Array, radius: float) -> float:
	if margin(tip, tip - axis * length, torso, radius) >= CLEARANCE:
		return length
	var lo := 0.0
	var hi := length
	for _i in range(13):
		var mid := (lo + hi) * 0.5
		if margin(tip, tip - axis * mid, torso, radius) >= CLEARANCE:
			lo = mid
		else:
			hi = mid
	return lo
