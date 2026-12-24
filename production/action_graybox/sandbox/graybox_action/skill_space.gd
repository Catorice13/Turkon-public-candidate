extends RefCounted
## Deterministic space abilities. This component proposes motion; the actor's
## existing velocity composer still owns the one CharacterBody move each step.

const DT := 1.0 / 60.0
const SKIN := 0.003
const EPS := 0.00001
const BODY_RADIUS := 0.27
const AXIAL_KINDS := ["Lunge", "PierceDash", "Relocate", "PerfectDodge", "PoleVaultPlant"]
const AIR_KINDS := ["VerticalJump", "AirHang", "SlamDown", "PoleVaultPlant"]

var recipe: Dictionary = {}
var kind := ""
var age := 0
var duration := 1
var origin := Vector3.ZERO
var heading := Vector3.FORWARD
var finish_point := Vector3.ZERO
var center := Vector3.ZERO
var radius := 0.0
var direction := 1.0
var swept_angle := 0.0
var height := 0.0
var last_clear := Vector3.ZERO
var active := false
var deferred_end := ""
var recovery_pending := false
var path_ready := false
var vault_anchor := Vector3.ZERO
var vault_ready := false
var stop_horizontal := false
var bypass_at := Vector3.ZERO


func start(spec: Dictionary, root: Vector3, facing: Vector3) -> void:
	recipe = spec.duplicate(true)
	kind = str(spec.get("kind", "Lunge"))
	age = 0
	swept_angle = 0.0
	height = maxf(0.0, float(spec.get("start_height", 0.0)))
	origin = flat(root)
	last_clear = origin
	heading = flat(facing).normalized()
	if heading.is_zero_approx():
		heading = Vector3.FORWARD
	radius = maxf(0.10, float(spec.get("radius", 0.75)))
	direction = -1.0 if float(spec.get("direction", 1.0)) < 0.0 else 1.0
	center = origin - heading.cross(Vector3.UP) * (radius * direction)
	var destination: Vector3 = spec.get("destination", origin + heading * float(spec.get("distance", 0.0)))
	finish_point = flat(destination)
	duration = maxi(1, int(spec.get("ticks", _vertical_duration())))
	deferred_end = ""
	recovery_pending = false
	path_ready = false
	vault_anchor = flat(spec.get("plant_point", origin + heading * 0.43))
	vault_ready = false
	stop_horizontal = false
	bypass_at = Vector3.ZERO
	active = true


func clear() -> void:
	active = false
	stop_horizontal = true


func interrupt() -> void:
	# The owner can flush the pending attack windows immediately. A phase dash
	# finishing a step inside a proxy must still walk its corridor to safety;
	# an interruption can also hand off an existing airborne height.
	deferred_end = "interrupted"


static func flat(point: Vector3) -> Vector3:
	return Vector3(point.x, 0.0, point.z)


static func target_pos(target: Variant) -> Vector3:
	return flat(target if target is Vector3 else target.get("pos", Vector3.ZERO))


static func target_alive(target: Variant) -> bool:
	return target is Vector3 or (bool(target.get("alive", true)) and bool(target.get("body", true)))


static func target_radius(target: Variant) -> float:
	return 0.27 if target is Vector3 else maxf(0.0, float(target.get("radius", 0.27)))


static func wall_clear(body: CharacterBody3D, a: Vector3, b: Vector3, sample_y := 0.62) -> bool:
	if body == null or not body.is_inside_tree():
		return true
	var query := PhysicsRayQueryParameters3D.create(flat(a) + Vector3.UP * sample_y, flat(b) + Vector3.UP * sample_y, body.collision_mask)
	query.exclude = [body.get_rid()]
	query.hit_from_inside = true
	return body.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


static func _wall_travel(body: CharacterBody3D, root: Vector3, delta: Vector3) -> Vector3:
	if body == null or not body.is_inside_tree() or delta.length_squared() <= EPS * EPS:
		return delta
	var collision := KinematicCollision3D.new()
	var initial := body.global_transform
	initial.origin += flat(root) - flat(initial.origin)
	# Height rules do not soften the wall footprint. The body's XZ collider
	# remains at the ground datum even when the display and hurt band rise.
	if not body.test_move(initial, delta, collision, SKIN):
		return delta
	var length := delta.length()
	var travel := flat(collision.get_travel()).dot(delta / length)
	return delta * (clampf(travel - SKIN, 0.0, length) / length)


static func _enemy_at(point: Vector3, targets: Dictionary, body_radius: float) -> String:
	var ids := targets.keys()
	ids.sort_custom(func(a, b): return str(a) < str(b))
	for id in ids:
		var target: Variant = targets[id]
		if target_alive(target) and point.distance_squared_to(target_pos(target)) < pow(body_radius + target_radius(target) + SKIN, 2.0):
			return str(id)
	return ""


static func landing_safe(body: CharacterBody3D, point: Vector3, targets: Dictionary, body_radius := BODY_RADIUS) -> bool:
	if not _enemy_at(flat(point), targets, body_radius).is_empty():
		return false
	if body == null or not body.is_inside_tree():
		return true
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = body_radius
	shape.height = maxf(body_radius * 2.0, 1.48)
	query.shape = shape
	query.transform.origin = flat(point) + Vector3.UP * 0.74
	query.exclude = [body.get_rid()]
	query.collision_mask = body.collision_mask
	return body.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


static func _enemy_entry(start_point: Vector3, delta: Vector3, target: Variant, body_radius: float) -> float:
	var center_to_start := start_point - target_pos(target)
	var enlarged := target_radius(target) + body_radius + SKIN
	var a := delta.length_squared()
	if a <= EPS * EPS:
		return INF
	var c := center_to_start.length_squared() - enlarged * enlarged
	var b := center_to_start.dot(delta)
	# Escape an existing overlap if already directed outward. It is never
	# legal to move farther inward under a blocking policy.
	if c <= 0.0:
		return 0.0 if b < -EPS else INF
	var disc := b * b - a * c
	if disc < 0.0 or b >= 0.0:
		return INF
	var u := (-b - sqrt(disc)) / a
	return u if u >= 0.0 and u < 1.0 else INF


static func _enemy_clip(start_point: Vector3, delta: Vector3, targets: Dictionary, body_radius: float, phasing: bool) -> Dictionary:
	var earliest := 1.0
	var blocker := ""
	var crossings: Array[Dictionary] = []
	var ids := targets.keys()
	ids.sort_custom(func(a, b): return str(a) < str(b))
	for id in ids:
		var target: Variant = targets[id]
		if not target_alive(target):
			continue
		var entry := _enemy_entry(start_point, delta, target, body_radius)
		if not is_finite(entry):
			continue
		if phasing and (target is Vector3 or bool(target.get("phaseable", true))):
			crossings.append({"time":entry, "id":str(id)})
		elif entry < earliest:
			earliest = entry
			blocker = str(id)
	if earliest < 1.0:
		earliest = maxf(0.0, earliest - SKIN / maxf(EPS, delta.length()))
	crossings.sort_custom(func(a, b): return a.time < b.time if a.time != b.time else a.id < b.id)
	var crossed: Array[String] = []
	for candidate in crossings:
		if candidate.time < earliest:
			crossed.append(candidate.id)
	return {"delta":delta * earliest, "blocker":blocker, "crossed":crossed}


static func _safe_endpoint(from: Vector3, to: Vector3, targets: Dictionary, body_radius: float) -> Vector3:
	# Search backward on the validated path; the step sampler crosses through
	# eligible enemies, but restores the ordinary occupancy at the endpoint.
	var delta := to - from
	if delta.is_zero_approx():
		return from
	var steps := maxi(1, ceili(delta.length() / 0.015))
	for i in range(steps, -1, -1):
		var point := from + delta * (float(i) / float(steps))
		if _enemy_at(point, targets, body_radius).is_empty():
			return point
	return from


static func _bypass_at(from: Vector3, to: Vector3, bend: Vector3, phase: float) -> Vector3:
	# Forward travel has zero slope at each end; the route leaves and arrives
	# along its side tangent. Time easing also makes both endpoint speeds zero.
	return from.lerp(to, smoothstep(0.0, 1.0, phase)) + bend * sin(PI * phase)


func _choose_bypass(body: CharacterBody3D, targets: Dictionary, body_radius: float) -> Vector3:
	if not landing_safe(body, finish_point, targets, body_radius):
		return Vector3.ZERO
	var travel := finish_point - origin
	var side := travel.normalized().cross(Vector3.UP)
	if float(recipe.get("bypass_side", 1.0)) < 0.0:
		side = -side
	var maximum := maxf(0.0, float(recipe.get("bypass_max_offset_m", 1.45)))
	# No reactive corner cutting. Select once, after sweeping the whole
	# candidate including a dense set of chords and the real step chords.
	for fraction in [0.34, 0.48, 0.62, 0.80, 1.0]:
		for sign_value in [1.0, -1.0]:
			var bend: Vector3 = side * (maximum * float(fraction) * float(sign_value))
			var safe := true
			for count: int in [maxi(48, duration * 2), duration]:
				var from := origin
				for n in range(1, count + 1):
					var t := smoothstep(0.0, 1.0, float(n) / float(count))
					var point := _bypass_at(origin, finish_point, bend, t)
					var delta := point - from
					if not _wall_travel(body, from, delta).is_equal_approx(delta) or _enemy_clip(from, delta, targets, body_radius, false).blocker != "":
						safe = false
						break
					from = point
				if not safe:
					break
			if safe:
				return bend
	return Vector3.ZERO


func _egress(root: Vector3, targets: Dictionary, body: CharacterBody3D, body_radius: float) -> Vector3:
	var limit := float(recipe.get("egress_m_per_step", 0.14))
	var back := last_clear - root
	if not back.is_zero_approx() and landing_safe(body, last_clear, targets, body_radius):
		if _wall_travel(body, root, back).is_equal_approx(back):
			return back.limit_length(limit)
	# A proxy can move into last_clear while we are phased. Search nearby
	# points in fixed axis order, using the same wall test throughout.
	var side := heading.cross(Vector3.UP)
	for step in range(1, 26):
		for axis in [-heading, heading, side, -side]:
			var offset: Vector3 = axis * (float(step) * 0.10)
			if landing_safe(body, root + offset, targets, body_radius) and _wall_travel(body, root, offset).is_equal_approx(offset):
				return offset.limit_length(limit)
	return Vector3.ZERO


func _vertical_duration() -> int:
	var rise := maxi(1, int(recipe.get("rise", 12)))
	var hold := maxi(0, int(recipe.get("hold", 26)))
	var fall := maxi(1, int(recipe.get("fall", 10)))
	var land := maxi(0, int(recipe.get("landing", 10)))
	match kind:
		"VerticalJump": return rise + hold + fall + land
		"AirHang": return maxi(1, hold)
		"SlamDown": return fall + land
		"PoleVaultPlant": return maxi(1, int(recipe.get("plant", 4))) + rise + hold + fall + land
	return 1


func _vertical(next: int) -> Dictionary:
	var rise := maxi(1, int(recipe.get("rise", 12)))
	var hold := maxi(0, int(recipe.get("hold", 26)))
	var fall := maxi(1, int(recipe.get("fall", 10)))
	var start_height := maxf(0.0, float(recipe.get("start_height", 0.0)))
	var apex := maxf(0.0, float(recipe.get("height", 1.0)))
	if kind == "AirHang":
		return {"height":start_height, "phase":"Hanging"}
	if kind == "SlamDown":
		return {"height":start_height * (1.0 - pow(clampf(float(next) / float(fall), 0.0, 1.0), 2.0)), "phase":"Falling" if next < fall else "Landing"}
	if kind == "PoleVaultPlant":
		var plant := maxi(1, int(recipe.get("plant", 4)))
		if not vault_ready or next <= plant:
			return {"height":0.0, "phase":"VaultPlant"}
		next -= plant
	if kind in ["VerticalJump", "PoleVaultPlant"]:
		if next <= rise:
			return {"height":lerpf(start_height, apex, sin(PI * 0.5 * float(next) / float(rise))), "phase":"Rising"}
		if next <= rise + hold:
			return {"height":apex, "phase":"Hanging"}
		if next < rise + hold + fall:
			return {"height":apex * (1.0 - pow(float(next - rise - hold) / float(fall), 2.0)), "phase":"Falling"}
		return {"height":0.0, "phase":"Landing"}
	return {"height":start_height, "phase":"Ground" if start_height <= EPS else "Falling"}


static func _angle_mix(u: float, incoming: float, outgoing: float) -> float:
	# Hermite interpolation permits matching the two circle speeds at same
	# tangent even when the radii or fixed-step durations differ.
	return (-2.0 * u + 3.0) * u * u + (u * u - 2.0 * u + 1.0) * u * incoming + (u * u - u) * u * outgoing


func _nominal_delta(root: Vector3) -> Vector3:
	var u := clampf(float(age + 1) / float(duration), 0.0, 1.0)
	if kind == "Orbit":
		var angle := deg_to_rad(absf(float(recipe.get("degrees", 360.0))))
		var nominal_mps := radius * angle / (float(duration) * DT)
		var at_start := clampf(float(recipe.get("entry_mps", nominal_mps)) / maxf(0.001, nominal_mps), 0.0, 2.0)
		var at_end := clampf(float(recipe.get("exit_mps", nominal_mps)) / maxf(0.001, nominal_mps), 0.0, 2.0)
		var displacement := (origin - center).rotated(Vector3.UP, angle * _angle_mix(u, at_start, at_end) * direction)
		return center + displacement - root
	if kind in AXIAL_KINDS and not stop_horizontal:
		if kind == "PoleVaultPlant":
			var plant := maxi(1, int(recipe.get("plant", 4)))
			var land := maxi(0, int(recipe.get("landing", 10)))
			u = clampf(float(age + 1 - plant) / float(maxi(1, duration - plant - land)), 0.0, 1.0)
		var before := clampf(float(age) / float(duration), 0.0, 1.0)
		if kind == "Relocate" and not bypass_at.is_zero_approx():
			var a := _bypass_at(origin, finish_point, bypass_at, smoothstep(0.0, 1.0, before))
			var b := _bypass_at(origin, finish_point, bypass_at, smoothstep(0.0, 1.0, u))
			return b - a
		match str(recipe.get("curve", "")):
			"Linear": return (finish_point - origin) * (u - before)
			"EaseOut": return (finish_point - origin) * (sin(PI * 0.5 * u) - sin(PI * 0.5 * before))
			_:
				if kind == "PoleVaultPlant":
					return origin.lerp(finish_point, smoothstep(0.0, 1.0, u)) - root
				return (finish_point - origin) * (smoothstep(0.0, 1.0, u) - smoothstep(0.0, 1.0, before))
	return Vector3.ZERO


func plan(root: Vector3, targets: Dictionary, body: CharacterBody3D, extra_delta := Vector3.ZERO) -> Dictionary:
	root = flat(root)
	var body_radius := maxf(0.05, float(recipe.get("body_radius", BODY_RADIUS)))
	var phasing := kind == "PierceDash" or (kind == "PerfectDodge" and bool(recipe.get("phase_enemies", false)))
	if not path_ready and active:
		path_ready = true
		if kind == "PoleVaultPlant":
			var minimum := float(recipe.get("plant_reach_min", 0.20))
			var maximum := float(recipe.get("plant_reach_max", 0.85))
			var distance := origin.distance_to(vault_anchor)
			vault_ready = distance >= minimum and distance <= maximum and (vault_anchor - origin).dot(heading) >= minimum \
				and landing_safe(body, vault_anchor, targets, 0.07) and wall_clear(body, origin, vault_anchor)
			if not vault_ready:
				deferred_end = "vault_plant_unavailable"
		if phasing or kind == "Relocate":
			var direct := finish_point - origin
			var travel := _wall_travel(body, origin, direct)
			var terminal := _safe_endpoint(origin, origin + travel, targets, body_radius)
			if travel.length() + EPS < direct.length():
				deferred_end = "wall"
			elif terminal.distance_squared_to(finish_point) > EPS * EPS:
				deferred_end = "arrival_occupied"
			elif kind == "Relocate" and bool(recipe.get("bypass_enemies", false)) and _enemy_clip(origin, direct, targets, body_radius, false).blocker != "":
				bypass_at = _choose_bypass(body, targets, body_radius)
			finish_point = terminal
	var must_end := deferred_end in ["vault_plant_unavailable", "interrupted"]
	if _enemy_at(root, targets, body_radius).is_empty():
		last_clear = root
	if must_end and phasing and not _enemy_at(root, targets, body_radius).is_empty():
		recovery_pending = true
	var raw_delta := Vector3.ZERO if must_end or not active else _nominal_delta(root)
	if recovery_pending:
		raw_delta = _egress(root, targets, body, body_radius)
		# Do not let a new input pull a terminal correction farther inside.
		extra_delta = Vector3.ZERO
	var requested := raw_delta + flat(extra_delta)
	var wall_step := _wall_travel(body, root, requested)
	var wall_hit := wall_step.distance_squared_to(requested) > EPS * EPS
	var enemy := _enemy_clip(root, wall_step, targets, body_radius, phasing)
	var reason := "wall" if wall_hit else ("enemy:" + str(enemy.blocker) if enemy.blocker != "" else "")
	var safe_delta: Vector3 = enemy.delta
	var next := age + 1
	if phasing and next >= duration and not recovery_pending and not _enemy_at(root + safe_delta, targets, body_radius).is_empty():
		# A dynamic occupant may enter after preflight. If we have already
		# crossed the entry, egress along the last known clear corridor.
		if not _enemy_at(root, targets, body_radius).is_empty():
			recovery_pending = true
			safe_delta = _egress(root, targets, body, body_radius)
		else:
			safe_delta = _safe_endpoint(root, root + safe_delta, targets, body_radius) - root
		reason = "arrival_occupied"
	var vertical := _vertical(next) if active and not must_end else {"height":height, "phase":"Aborted"}
	var next_height: float = vertical.height
	var iframes: Array = recipe.get("iframes", [0, 0])
	var invulnerable := active and kind == "PerfectDodge" and not must_end and next >= int(iframes[0]) and next < int(iframes[1])
	var tangent := Vector3.UP.cross(root - center).normalized() * direction if kind == "Orbit" else heading
	return {"kind":kind, "tick":next, "requested_delta":requested, "delta":safe_delta, "height":next_height, "previous_height":height,
		"grounded":next_height <= EPS, "phase":vertical.phase, "center":center, "radius":radius, "tangent":tangent,
		"blocked":not reason.is_empty(), "reason":reason, "end_reason":deferred_end, "complete_requested":must_end,
		"bypass_offset":bypass_at,
		"invulnerable":invulnerable, "invuln_mask":recipe.get("invuln_mask", ["ground", "air", "any"]),
		"phase_enemies":phasing, "crossed":enemy.crossed, "recovery_pending":recovery_pending, "body_radius":body_radius,
		"vault_anchor":vault_anchor, "vault_ready":vault_ready, "targets":targets}


func after_move(from: Vector3, to: Vector3, step: Dictionary) -> Dictionary:
	from = flat(from)
	to = flat(to)
	var actual_delta := to - from
	var collided := actual_delta.distance_squared_to(step.delta) > 0.000025
	var blocked: bool = step.blocked or collided
	var reason: String = "collision_residual" if collided and step.reason == "" else step.reason
	var angle_delta := 0.0
	if active and kind == "Orbit":
		angle_delta = maxf(0.0, (from - center).signed_angle_to(to - center, Vector3.UP) * direction)
		swept_angle += angle_delta
	var was_airborne := height > EPS
	height = float(step.height)
	var landed := was_airborne and height <= EPS
	age += 1
	var done := age >= duration or bool(step.complete_requested)
	if blocked:
		if kind in AIR_KINDS:
			stop_horizontal = true
			if deferred_end.is_empty():
				deferred_end = reason
		else:
			done = true
		if bool(step.phase_enemies) and not _enemy_at(to, step.targets, float(step.body_radius)).is_empty():
			recovery_pending = true
			if deferred_end.is_empty():
				deferred_end = reason
	if recovery_pending:
		var in_enemy := not _enemy_at(to, step.targets, float(step.body_radius)).is_empty()
		done = not in_enemy
		if done:
			recovery_pending = false
		elif deferred_end.is_empty():
			deferred_end = "arrival_occupied"
	if done:
		active = false
		if reason.is_empty():
			reason = deferred_end
	var output := step.duplicate()
	output.erase("targets")
	output.merge({"finished":done, "actual_delta":actual_delta, "blocked":blocked or (done and not reason.is_empty()),
		"reason":reason, "angle_delta":angle_delta, "total_angle":swept_angle, "landed":landed, "recovery_pending":recovery_pending}, true)
	return output


static func hit_rejection(incoming: Dictionary, state: Dictionary) -> String:
	var mode := str(incoming.get("height_mode", "any"))
	var actor_height := float(state.get("height", 0.0))
	var low := float(incoming.get("min_y", 0.50 if mode == "air" else -INF))
	var high := float(incoming.get("max_y", 0.30 if mode == "ground" else INF))
	if actor_height < low or actor_height > high:
		return "height"
	if bool(state.get("invulnerable", false)) and not bool(incoming.get("unavoidable", false)) and mode in state.get("invuln_mask", []):
		return "iframes"
	return ""
