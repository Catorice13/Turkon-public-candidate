extends RefCounted
## Release commits an independent flight. This component never writes the
## player's body, decides damage, or reads any animated hand transform.
const Space = preload("skill_space.gd")
const EPS := 0.00001

var state := "Guided"
var flight_id := 0
var position := Vector3.ZERO
var previous := Vector3.ZERO
var facing := Vector3.FORWARD
var launch_anchor := Vector3.ZERO
var launch_offset := Vector3.ZERO
var previous_receive := Vector3.ZERO
var have_receive := false
var start_tick := 0
var last_tick := -1
var return_tick := -1
var speed_mps := 0.0
var radius := 0.18
var reason := ""
var spec: Dictionary = {}
var shape := SphereShape3D.new()


func reset() -> void:
	state = "Guided"
	position = Vector3.ZERO
	previous = Vector3.ZERO
	facing = Vector3.FORWARD
	start_tick = 0
	last_tick = -1
	return_tick = -1
	have_receive = false
	reason = ""
	spec.clear()


func launch(settings: Dictionary, origin: Vector3, heading: Vector3, tick: int) -> bool:
	if state in ["Away", "Return"]:
		return false
	spec = settings.duplicate(true)
	facing = Space.flat(heading).normalized()
	if facing.is_zero_approx():
		facing = Vector3.FORWARD
	speed_mps = maxf(0.0, float(spec.get("away_mps", 8.0)))
	radius = maxf(0.03, float(spec.get("radius", 0.18)))
	shape.radius = radius
	launch_anchor = origin + Vector3.UP * float(spec.get("y", 0.65))
	launch_offset = facing * float(spec.get("launch_forward_m", 0.0)) + facing.cross(Vector3.UP) * float(spec.get("launch_side_m", 0.0))
	position = launch_anchor
	previous = position
	start_tick = tick
	last_tick = tick - 1
	return_tick = -1
	have_receive = false
	reason = ""
	flight_id += 1
	state = "Away"
	return true


func _cast(body: CharacterBody3D, a: Vector3, b: Vector3) -> float:
	if body == null or not body.is_inside_tree():
		return 1.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = Space.flat(a) + Vector3.UP * float(spec.get("wall_y", 0.62))
	query.collision_mask = body.collision_mask
	query.exclude = [body.get_rid()]
	query.margin = 0.002
	var space := body.get_world_3d().direct_space_state
	if not space.intersect_shape(query, 1).is_empty():
		return 0.0
	query.motion = Space.flat(b - a)
	if query.motion.length_squared() <= EPS * EPS:
		return 1.0
	var cast := space.cast_motion(query)
	return float(cast[0]) if cast.size() > 0 else 1.0


static func _turn(current: Vector3, requested: Vector3, max_turn: float) -> Vector3:
	if requested.is_zero_approx():
		return current
	var wanted := requested.normalized()
	var angle := current.angle_to(wanted)
	if angle <= max_turn:
		return wanted
	var pole := current.cross(wanted).normalized()
	if pole.is_zero_approx():
		pole = Vector3.UP
		if absf(current.dot(pole)) > 0.999:
			pole = Vector3.RIGHT
	return current.rotated(pole, max_turn).normalized()


static func _catch_fraction(a: Vector3, b: Vector3, hand_before: Vector3, hand_now: Vector3, capture_radius: float) -> float:
	# Solve the relative sweep; the actor can move during the same step as
	# the disc. Testing endpoint distance alone misses fast legal catches.
	var initial := a - hand_before
	var delta := (b - a) - (hand_now - hand_before)
	var c := initial.length_squared() - capture_radius * capture_radius
	if c <= 0.0:
		return 0.0
	var delta_sq := delta.length_squared()
	var dot := initial.dot(delta)
	if delta_sq < EPS * EPS or dot >= 0.0:
		return INF
	var disc := dot * dot - delta_sq * c
	if disc < 0.0:
		return INF
	var t := (-dot - sqrt(disc)) / delta_sq
	return t if t >= 0.0 and t <= 1.0 else INF


func _event(name: String, now: int, extra := {}) -> Dictionary:
	var row := {"event":name, "delivery_id":flight_id, "tick":now, "position":position, "reason":reason}
	row.merge(extra, true)
	return row


func _finish(terminal: String, why: String, now: int, emits: Array[Dictionary]) -> void:
	state = terminal
	reason = why
	emits.append(_event("DeliveryCaught" if terminal == "Caught" else "DeliveryExpired", now))


func _sample(a: Vector3, b: Vector3) -> Dictionary:
	if a.distance_squared_to(b) <= EPS * EPS:
		return {}
	return {"from":a, "to":b, "tip":b, "pivot":a, "axis":facing, "plane":Vector3.UP, "radius":radius,
		"enabled":true, "harmful":true, "height_min":minf(a.y,b.y)-radius, "height_max":maxf(a.y,b.y)+radius}


func _result(segment: Dictionary, events: Array[Dictionary], key: String, age: int) -> Dictionary:
	return {"state":state, "position":position, "previous":previous, "direction":facing, "segment":segment,
		"events":events, "key":key, "return_age":age, "reason":reason, "flight_id":flight_id,
		"radius":radius, "visible":state in ["Away", "Return"], "speed_mps":speed_mps}


func step(now: int, body: CharacterBody3D, receive: Vector3, may_catch: bool) -> Dictionary:
	var emits: Array[Dictionary] = []
	var elapsed := now - start_tick
	if now <= last_tick or state not in ["Away", "Return"]:
		return _result({}, emits, "", maxi(0, now - return_tick + 1) if return_tick >= 0 else 0)
	var first := last_tick < start_tick
	last_tick = now
	if first:
		emits.append(_event("DeliveryRelease", now))
		# Moving the initial guide outside the player is also a swept
		# physical segment; a recipe may not spawn the disc through a wall.
		var fraction := _cast(body, launch_anchor, launch_anchor + launch_offset)
		if fraction < 1.0:
			position = launch_anchor + launch_offset * fraction
			_finish("Expired", "wall", now, emits)
			return _result({}, emits, "away", 0)
		position = launch_anchor + launch_offset
	previous = position
	if elapsed >= maxi(1, int(spec.get("max_ticks", 70))):
		_finish("Expired", "timeout", now, emits)
		return _result({}, emits, "", 0)
	if state == "Away" and elapsed >= maxi(1, int(spec.get("away_ticks", 15))):
		state = "Return"
		return_tick = now
		emits.append(_event("DeliveryReturn", now))
	var rev := state == "Return"
	var key := "return" if rev else "away"
	var return_age := now - return_tick + 1 if rev else 0
	var catch_open := maxi(1, int(spec.get("catch_open", 5)))
	var catch_close := maxi(catch_open, int(spec.get("catch_close", 32)))
	if rev and return_age > mini(catch_close, maxi(1, int(spec.get("return_ticks", 38)))):
		_finish("Expired", "missed", now, emits)
		return _result({}, emits, key, return_age)
	var time_step := 1.0 / float(Engine.physics_ticks_per_second)
	var move_span := speed_mps * time_step
	if rev:
		var wanted := receive - position
		facing = _turn(facing, wanted, deg_to_rad(clampf(float(spec.get("turn_deg_per_step", 45.0)), 1.0, 180.0)))
		var return_mps := maxf(0.0, float(spec.get("return_mps", 6.5)))
		var acceleration := maxf(0.01, float(spec.get("acceleration_mps2", 60.0)))
		speed_mps = move_toward(speed_mps, return_mps, acceleration * time_step)
		move_span = minf(speed_mps * time_step, wanted.length())
	var requested := position + facing * move_span
	var wall := _cast(body, position, requested)
	var hit_fraction := INF
	if rev and may_catch and return_age >= catch_open and return_age <= catch_close:
		var hand_a := previous_receive if have_receive else receive
		var u := _catch_fraction(position, requested, hand_a, receive, maxf(0.025, float(spec.get("catch_radius", 0.35))))
		if is_finite(u) and (wall >= 1.0 or u + EPS < wall):
			var intercept := position.lerp(requested, u)
			var hand := hand_a.lerp(receive, u)
			if Space.flat(intercept).distance_squared_to(Space.flat(hand)) <= EPS * EPS or Space.wall_clear(body, intercept, hand, float(spec.get("wall_y", 0.62))):
				hit_fraction = u
	previous_receive = receive
	have_receive = true
	position = previous.lerp(requested, minf(wall, hit_fraction))
	var segment := _sample(previous, position)
	if is_finite(hit_fraction):
		_finish("Caught", "caught", now, emits)
	elif wall < 1.0:
		_finish("Expired", "wall", now, emits)
	return _result(segment, emits, key, return_age)
