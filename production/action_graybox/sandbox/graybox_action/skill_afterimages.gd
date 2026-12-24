extends RefCounted
## A timed sequence of derived strike sources. This object has no scene nodes,
## target ownership, hit authority or body movement. Slots terminate once,
## including a blocked slot, so downstream semantic gates cannot hang.
const Space = preload("skill_space.gd")

var config := {}
var slots: Array = []
var span := 8
var target_id := ""
var original_anchor := Vector3.ZERO
var anchor := Vector3.ZERO
var facing := Vector3.FORWARD
var frozen := false
var freeze_reason := ""
var active_source := {}
var last_age := 0
var slot_blocked := false
var slot_arm := Vector3.ZERO
var slot_height := 0.0


func reset(settings: Dictionary, first_hit: Dictionary, heading: Vector3) -> void:
	config = settings.duplicate(true)
	slots = config.get("slots", [])
	span = maxi(2, int(config.get("span_ticks", 8)))
	target_id = str(first_hit.get("id", ""))
	original_anchor = Space.flat(first_hit.get("pos", Vector3.ZERO))
	anchor = original_anchor
	facing = Space.flat(heading).normalized()
	if facing.is_zero_approx():
		facing = Vector3.FORWARD
	frozen = false
	freeze_reason = ""
	active_source.clear()
	last_age = 0
	slot_blocked = false
	slot_arm = Vector3.ZERO
	slot_height = 0.0


func last_tick() -> int:
	return slots.size() * span


static func _fits(test: Callable, point: Vector3) -> bool:
	return not test.is_valid() or bool(test.call(point))


func _freeze(reason: String, emits: Array[Dictionary]) -> void:
	frozen = true
	freeze_reason = reason
	emits.append({"event":"AnchorFrozen", "target":target_id, "anchor":anchor, "reason":reason})


func _follow(targets: Dictionary, body: CharacterBody3D, fits: Callable, emits: Array[Dictionary]) -> void:
	if frozen:
		return
	if not targets.has(target_id):
		_freeze("target_missing", emits)
		return
	var target: Variant = targets[target_id]
	if not target is Vector3 and not bool(target.get("alive", true)):
		_freeze("target_dead", emits)
		return
	var wanted := Space.target_pos(target)
	var max_offset := maxf(0.0, float(config.get("max_offset", config.get("offset", 1.20))))
	if wanted.distance_squared_to(original_anchor) > max_offset * max_offset + 0.000001:
		_freeze("target_out_of_range", emits)
		return
	var shift := wanted - anchor
	if not _fits(fits, wanted) or not Space.landing_safe(body, wanted, {}, 0.04) \
		or (shift.length_squared() > 0.000001 and not Space.wall_clear(body, anchor, wanted)):
		_freeze("target_out_of_bounds", emits)
		return
	var speed := maxf(0.0, float(config.get("follow_mps", config.get("max_follow_mps", 4.0))))
	anchor = anchor.move_toward(wanted, speed / float(Engine.physics_ticks_per_second))


func _support(body: CharacterBody3D, p: Vector3, q: Vector3) -> bool:
	var margin := maxf(0.03, float(config.get("shadow_radius", 0.16)))
	# Also probe both sides of the chord. The silhouettes are lightweight
	# samples but their body corridor still cannot squeeze around wall edges.
	var along := Space.flat(q - p)
	if along.length_squared() > 0.000001:
		var side := along.normalized().cross(Vector3.UP) * margin
		if not Space.wall_clear(body, p, q) or not Space.wall_clear(body, p + side, q + side) or not Space.wall_clear(body, p - side, q - side):
			return false
	return Space.landing_safe(body, p, {}, margin) and Space.landing_safe(body, q, {}, margin)


func _begin(index: int, body: CharacterBody3D, fits: Callable, emits: Array[Dictionary]) -> void:
	var item: Dictionary = slots[index]
	slot_blocked = false
	active_source.clear()
	var angle := deg_to_rad(float(item.get("yaw_deg", 0.0)))
	var arm := facing.rotated(Vector3.UP, angle)
	var requested := maxf(0.0, float(item.get("radius", 1.62)))
	var minimum := clampf(float(config.get("min_radius", 0.62)), 0.16, requested)
	var arrival := clampf(float(config.get("arrival_radius", 0.30)), 0.06, minimum)
	slot_height = maxf(0.0, float(item.get("height", 0.72)))
	var end_height := maxf(0.0, float(config.get("arrival_height", 0.18)))
	var found := false
	var distance := requested
	var best_reason := "wall"
	for rank in range(9):
		distance = lerpf(requested, minimum, float(rank) / 8.0)
		var from := anchor + arm * distance + Vector3.UP * slot_height
		var to := anchor + arm * arrival + Vector3.UP * end_height
		if not _fits(fits, from) or not _fits(fits, to):
			best_reason = "offscreen"
			continue
		if not _support(body, from, to) or not Space.wall_clear(body, to, anchor):
			best_reason = "wall"
			continue
		found = true
		break
	var slot := index + 1
	if not found:
		slot_blocked = true
		emits.append({"event":"AfterimageBlocked", "slot":slot, "reason":best_reason, "anchor":anchor})
		return
	slot_arm = arm * distance
	active_source = {"slot":slot, "key":"afterimage_%d" % slot,
		"pos":anchor + slot_arm + Vector3.UP * slot_height, "facing":-arm,
		"strike_active":false, "show":true, "phase":0.0, "anchor":anchor}
	emits.append({"event":"AfterimageSpawn", "slot":slot, "key":active_source.key, "pos":active_source.pos,
		"anchor":anchor, "yaw_deg":rad_to_deg(angle), "radius":distance, "requested_radius":requested})


func _step_one(age: int, targets: Dictionary, body: CharacterBody3D, fits: Callable, emits: Array[Dictionary]) -> void:
	var index := (age - 1) / span
	if index >= slots.size():
		active_source.clear()
		return
	_follow(targets, body, fits, emits)
	var local_tick := (age - 1) % span + 1
	if local_tick == 1:
		_begin(index, body, fits, emits)
	if not slot_blocked:
		var phase := float(local_tick - 1) / float(span - 1)
		var u := smoothstep(0.0, 1.0, phase)
		var arm := slot_arm.normalized()
		var end_radius := clampf(float(config.get("arrival_radius", 0.30)), 0.06, slot_arm.length())
		var end_y := maxf(0.0, float(config.get("arrival_height", 0.18)))
		var position := anchor + slot_arm.lerp(arm * end_radius, u) + Vector3.UP * lerpf(slot_height, end_y, u)
		var old: Vector3 = active_source.pos
		var safe_screen := _fits(fits, position)
		if not safe_screen or not _support(body, old, position) or not Space.wall_clear(body, position, anchor):
			slot_blocked = true
			active_source.show = false
			active_source.strike_active = false
			emits.append({"event":"AfterimageBlocked", "slot":index+1, "reason":"offscreen" if not safe_screen else "wall", "anchor":anchor})
		else:
			active_source.pos = position
			active_source.anchor = anchor
			active_source.phase = phase
			active_source.strike_active = local_tick >= int(config.get("contact_open", 3)) and local_tick <= int(config.get("contact_close", 6))
	if local_tick == span:
		emits.append({"event":"AfterimageEnd", "slot":index+1, "blocked":slot_blocked, "anchor":anchor})
		if not active_source.is_empty():
			active_source.show = false
			active_source.strike_active = false


func step(age: int, targets: Dictionary, body: CharacterBody3D, fits := Callable()) -> Dictionary:
	var emits: Array[Dictionary] = []
	# Normal use is once per physics step. Catching up only advances events
	# not yet consumed; repeated read of the same age never replays a spawn.
	for frame in range(last_age + 1, mini(age, last_tick() + 1) + 1):
		_step_one(frame, targets, body, fits, emits)
	last_age = maxi(last_age, age)
	return {"emits":emits, "source":active_source.duplicate(), "anchor":anchor, "initial_anchor":original_anchor,
		"frozen":frozen, "freeze_reason":freeze_reason, "complete":age >= last_tick()}
