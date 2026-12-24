extends RefCounted
## Two damped free-surface modes forced by the bowl's measured acceleration and apparent gravity.
var tilt := Vector2.ZERO
var ripple := Vector2.ZERO
var tilt_rate := Vector2.ZERO
var ripple_rate := Vector2.ZERO
var velocity := Vector3.ZERO
var previous_yaw := 0.0

func advance(dt: float, delta: Vector3, bowl_basis: Basis) -> void:
	var forward := bowl_basis.z.slide(Vector3.UP)
	var yaw := atan2(forward.x,forward.z)
	var rotation := angle_difference(previous_yaw,yaw)
	# Keep the old wave's momentum in world space when the bowl turns.
	tilt = tilt.rotated(rotation)
	tilt_rate = tilt_rate.rotated(rotation)
	ripple = ripple.rotated(rotation)
	ripple_rate = ripple_rate.rotated(rotation)
	previous_yaw = yaw
	var next_speed := delta / dt
	var acceleration := ((next_speed - velocity) / dt).limit_length(19.)
	velocity = next_speed
	var apparent_up := bowl_basis.orthonormalized().inverse() * (Vector3.UP * 9.8 + acceleration * .74)
	var force := -Vector2(apparent_up.x, apparent_up.z) / maxf(apparent_up.y, 6.)
	var target := (force * .24).limit_length(.112)
	tilt_rate += ((target - tilt) * 120. - tilt_rate * 8.5) * dt
	tilt += tilt_rate * dt
	var reflected := (force * .042).limit_length(.024)
	ripple_rate += ((reflected - ripple) * 410. - ripple_rate * 11.) * dt
	ripple += ripple_rate * dt

