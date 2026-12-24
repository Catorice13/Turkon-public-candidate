extends RefCounted
## Presentation-only. Commands are relative to the shoulder girdle, so an
## arm can hold its shape while the character moves, turns or changes support.
const HOLD_S := 0.50
const HALF_S := 0.80
const TOTAL_S := 1.0
const ABORT_S := 0.21

var phase := "Relaxed"
var progress := 1.0
var elapsed := 0.0
var action := -1
var _start_t := 0.0
var _settle_tick := -1
var _last: Array = []
var _source: Array = []
var _finish: Array = []
var _released := false
var _was_attacking := false
var _was_dodging := false


func reset() -> void:
	phase = "Relaxed"
	progress = 1.0
	elapsed = 0.0
	action = -1
	_settle_tick = -1
	_last = []
	_source = []
	_finish = []
	_released = false
	_was_attacking = false
	_was_dodging = false


func sample(s: Dictionary, authored: Array, relaxed: Array, visible_source: Array) -> Array:
	var t := float(s.get("t", -1.0))
	var clock := float(s.get("logic_t", t))
	var attacking := t >= 0.0
	var dodging := str(s.get("phase", "")) == "Dodge"
	var tick := int(s.get("tick", 0))
	var id := int(s.get("attack_id", -1))
	var recipe: Dictionary = s.get("recipe", {})
	var marks: Dictionary = recipe.get("markers", {})
	var release := float(marks.get("Release", 0.10))
	var follow := float(marks.get("FollowThrough", release + 0.14))
	var windows: Array = recipe.get("strike_windows", [])
	if not windows.is_empty():
		# Do not hold between successive contacts. Save the pose just after
		# the final forward drive, before the prototype's full wrist retraction.
		var last_window: Array = windows.back()
		follow = minf(follow, float(last_window[1]) + 0.025)
	if attacking and (id != action or not _was_attacking):
		action = id
		_start_t = t
		_settle_tick = -1
		_released = false
		_source = visible_source if not visible_source.is_empty() else relaxed
		_finish = []
	if (dodging and not _was_dodging) or (not attacking and _was_attacking and not _released):
		_finish = _last if not _last.is_empty() else relaxed
		_settle_tick = tick
		phase = "Interrupted"
	elif attacking:
		_released = _released or clock >= release
		if t < follow and _finish.is_empty():
			phase = "Attack"
			elapsed = 0.0
			progress = 0.0
			var join := smoothstep(_start_t, maxf(_start_t + 0.023, release), t)
			_last = _mix(_source, authored, join, false)
		elif _finish.is_empty():
			_finish = authored
			_settle_tick = tick
			phase = "Hold"
	elif _was_attacking and _released and _finish.is_empty():
		# A normal movement recovery can take control before the display
		# reaches FollowThrough. Preserve the last displayed stroke instead.
		_finish = _last
		_settle_tick = tick
		phase = "Hold"
	_was_attacking = attacking
	_was_dodging = dodging
	if not _finish.is_empty():
		elapsed = maxf(0.0, float(tick - _settle_tick) / Engine.physics_ticks_per_second)
		if phase == "Interrupted":
			progress = smoothstep(0.0, ABORT_S, elapsed)
			_last = _mix(_finish, relaxed, progress, true)
		elif elapsed < HOLD_S:
			phase = "Hold"
			progress = 0.0
			_last = _finish
		else:
			progress = return_progress(elapsed)
			phase = "Return" if progress < 1.0 else "Relaxed"
			_last = _mix(_finish, relaxed, progress, true)
	elif not attacking:
		phase = "Relaxed"
		progress = 1.0
		elapsed = 0.0
		_last = relaxed
	return _last if not _last.is_empty() else relaxed


func capture_finish(shown: Array) -> void:
	# First Hold tick: retain the speed-limited result, not the unreachable
	# source pose that the original prototype would evaluate on this tick.
	if phase == "Hold" and elapsed == 0.0:
		_finish = shown
		_last = shown


func last_commands(fallback: Array) -> Array:
	return _last if not _last.is_empty() else fallback


static func return_progress(age: float) -> float:
	# The hold is inside the one-second envelope. Match the slope at
	# half travel, then brake to zero at the moving waist target.
	var slow := HALF_S - HOLD_S
	if age <= HALF_S:
		return 0.5 * pow(maxf(age - HOLD_S, 0.0) / slow, 2.0)
	var u := clampf((age - HALF_S) / (TOTAL_S - HALF_S), 0.0, 1.0)
	return 0.5 + 0.5 * u * u * (3.0 - 2.0 * u) + (TOTAL_S - HALF_S) / slow * u * (1.0 - u) * (1.0 - u)


static func _mix(a: Array, b: Array, u: float, returning: bool) -> Array:
	var blend := []
	for i in range(b.size()):
		var from: Dictionary = a[i]
		var to: Dictionary = b[i]
		var start: Vector3 = from.wrist
		var end: Vector3 = to.wrist
		var wrist := start.lerp(end, u)
		if returning:
			# Fold the elbow as the palm drops and draws in. This is a small
			# local arc, with zero offset/slope at each end, not a linear slide.
			var sign_ := 1.0 if i == 0 else -1.0
			var bend := sin(PI * u)
			var across := smoothstep(0.0, 0.15, -start.x * sign_)
			wrist += Vector3(sign_ * 0.020, 0.009, 0.026 + 0.102 * across) * bend * bend
		var dir: Vector3 = from.lift
		var pole: Vector3 = from.pole
		var roll: Basis = from.hand
		blend.append({"wrist":wrist, "lift":dir.lerp(to.lift, u).normalized(),
			"pole":pole.lerp(to.pole, u).normalized(), "hand":roll.slerp(to.hand, u),
			"lead":lerpf(float(from.lead), float(to.lead), u)})
	return blend
