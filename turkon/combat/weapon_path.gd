extends RefCounted
## 武器轨迹。判定与画面调用同一组函数，因此看到的弧线就是命中的弧线。

const StrikeDef = preload("data/strike_def.gd")
const HUB := 0.38


static func turned(direction: Vector3, angle: float) -> Vector3:
	return direction.rotated(Vector3.UP, angle)


## 打击窗口内的进度，0 到 1。
static func phase(strike: StrikeDef, clock: float) -> float:
	return clampf((clock - strike.open_tick) / float(maxi(strike.close_tick - strike.open_tick, 1)), 0.0, 1.0)


static func angle(strike: StrikeDef, t: float) -> float:
	match strike.shape:
		StrikeDef.Shape.ARC:
			return deg_to_rad(strike.arc_deg) * (t - 0.5) * strike.side
		StrikeDef.Shape.RING:
			return TAU * t * strike.side
	return 0.0


static func extent(strike: StrikeDef, t: float) -> float:
	if strike.shape == StrikeDef.Shape.LINE:
		return strike.reach * lerpf(0.35, 1.0, minf(t * 1.6, 1.0))
	return strike.reach


## 直刺在离根部 along 处的半宽。带箭头时，靠近尖端先张开再收成锐角。
static func half_width(strike: StrikeDef, along: float, tip: float) -> float:
	var back := tip - along
	if strike.head_length > 0.0 and back <= strike.head_length:
		return strike.head_width * 0.5 * clampf(back / strike.head_length, 0.0, 1.0)
	return strike.width * 0.5


## 返回刀身的根与尖。
static func blade(origin: Vector3, facing: Vector3, strike: StrikeDef, t: float) -> PackedVector3Array:
	var center := origin + facing * strike.forward_offset
	var direction := turned(facing, angle(strike, t))
	return PackedVector3Array([center + direction * HUB, center + direction * extent(strike, t)])


## 目标圆是否落在 t0–t1 扫过的区域。
static func touches(origin: Vector3, facing: Vector3, strike: StrikeDef, t0: float, t1: float, point: Vector3, radius: float) -> bool:
	var away := point - origin - facing * strike.forward_offset
	away.y = 0.0
	if strike.shape == StrikeDef.Shape.BOX:
		var nearest := facing * clampf(away.dot(facing), 0.0, strike.reach)
		var cross := facing.cross(Vector3.UP)
		nearest += cross * clampf(away.dot(cross), -strike.width * 0.5, strike.width * 0.5)
		return nearest.distance_squared_to(away) <= radius * radius
	var distance := away.length()
	if distance > extent(strike, t1) + radius:
		return false
	if distance <= radius + 0.12:
		return true
	if strike.shape == StrikeDef.Shape.LINE:
		var along := away.dot(facing)
		return along > -radius and absf(away.dot(facing.cross(Vector3.UP))) <= radius + half_width(strike, along, extent(strike, t1))
	if strike.shape == StrikeDef.Shape.RING:
		return true
	var here := facing.signed_angle_to(away / distance, Vector3.UP)
	var slack := atan2(radius + strike.width * 0.5, distance)
	var a := angle(strike, t0)
	var b := angle(strike, t1)
	return here >= minf(a, b) - slack and here <= maxf(a, b) + slack
