extends RefCounted
## Assist owns a heading offset and a bounded increment to the existing lunge.
const ACTOR_RADIUS := 0.27
const PITCH := 32.0 * PI / 180.0

static func candidate(root: Vector3, aim: Vector3, targets: Dictionary, radius: float, p: Dictionary, space: PhysicsDirectSpaceState3D) -> Dictionary:
	var best := INF
	var chosen := {}
	var cone := deg_to_rad(float(p.get("assist_cone_deg", 0.0)))
	if cone <= 0.0:
		return chosen
	var ids := targets.keys()
	ids.sort()
	for id in ids:
		var pos: Vector3 = targets[id]
		var offset := pos - root
		offset.y = 0.0
		var distance := offset.length()
		if distance < 0.40 or distance > float(p.reach) + float(p.lunge) + radius + float(p.strike_width) + 0.18:
			continue
		var yaw := aim.signed_angle_to(offset.normalized(), Vector3.UP)
		if absf(yaw) > cone:
			continue
		var height := Vector3.UP * 0.55
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(root + height, pos + height, 1)).is_empty():
			continue
		var score := absf(yaw) / cone + distance * 0.12
		if score < best:
			best = score
			chosen = {"id":id,"position":pos,"yaw":yaw,"distance":distance}
	return chosen

static func width(p: Dictionary, dir: Vector3, target_radius: float, camera_forward: Vector3) -> float:
	var extra := float(p.get("tolerance_m", 0.0))
	# A ground-axis stroke is foreshortened in camera depth. Compensate
	# only the incremental tolerance; the already approved width is fixed.
	var depth := absf(dir.dot(camera_forward))
	var projection := sqrt(1.0 - depth * depth * cos(PITCH) * cos(PITCH))
	return float(p.strike_width) + minf(extra * 1.25, extra / maxf(projection, 0.53)) * clampf(target_radius / 0.32, 0.65, 1.15)

static func safe_extra(root: Vector3, dir: Vector3, targets: Dictionary, radius: float) -> float:
	var result := INF
	var separation := ACTOR_RADIUS + radius + 0.025
	for pos: Vector3 in targets.values():
		var delta := pos - root
		delta.y = 0.0
		var forward := delta.dot(dir)
		if forward < 0.0:
			continue
		var lateral_sq := maxf(0.0, delta.length_squared() - forward * forward)
		if lateral_sq < separation * separation:
			result = minf(result, maxf(0.0, forward - sqrt(separation * separation - lateral_sq)))
	return result
