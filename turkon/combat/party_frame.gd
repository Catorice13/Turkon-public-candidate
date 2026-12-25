extends RefCounted
## 共用镜头的取景规则。镜头按它取景，模拟按它限制出屏，两边不会各算各的。
## 参考画幅固定为 16:9，窗口比例不同也不会改变玩法边界。

const YAW := deg_to_rad(42.0)
const ASPECT := 16.0 / 9.0
const PITCH_CALM := deg_to_rad(13.0)
const PITCH_FIGHT := deg_to_rad(32.0)
const SIZE_CALM := 6.3
const SIZE_FIGHT := 9.15
const SIZE_MAX := 10.4
## 拉远时，玩家与画面边缘之间保留的比例。
const MARGIN := 0.20


static func right() -> Vector3:
	return Vector3(cos(YAW), 0.0, -sin(YAW))


static func ahead() -> Vector3:
	return Vector3(-sin(YAW), 0.0, -cos(YAW))


## 一组位置在镜头两轴上的范围：x、y 为中点，z、w 为跨度。
static func spread(points: Array[Vector3]) -> Vector4:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for p in points:
		var q := Vector2(p.dot(right()), p.dot(ahead()))
		low = low.min(q)
		high = high.max(q)
	return Vector4((low.x + high.x) * 0.5, (low.y + high.y) * 0.5, high.x - low.x, high.y - low.y)


static func size_for(across: float, depth: float, pitch: float, base: float) -> float:
	var fit := 1.0 - MARGIN * 2.0
	return clampf(maxf(across / (ASPECT * fit), depth * sin(pitch) / fit), base, SIZE_MAX)


## 身体中心最多走到画面边缘，因此至少半个身子留在画面里。
## 纵深始终按战斗俯角计算，触发战斗抬高镜头时不会有人突然出屏。
static func limit() -> Vector2:
	return Vector2(SIZE_MAX * ASPECT, SIZE_MAX / sin(PITCH_FIGHT))


## 裁掉会让跨度继续超出上限的位移分量，往回走不受限制。
static func leash(from: Vector3, motion: Vector3, others: Array[Vector3]) -> Vector3:
	if others.is_empty():
		return motion
	var bounds := limit()
	var result := Vector3(0.0, motion.y, 0.0)
	var axes := [right(), ahead()]
	for i in 2:
		var axis: Vector3 = axes[i]
		var at := from.dot(axis)
		var step := motion.dot(axis)
		var low := INF
		var high := -INF
		for p in others:
			low = minf(low, p.dot(axis))
			high = maxf(high, p.dot(axis))
		if step > 0.0:
			step = clampf(low + bounds[i] - at, 0.0, step)
		elif step < 0.0:
			step = -clampf(at - (high - bounds[i]), 0.0, -step)
		result += axis * step
	return result
