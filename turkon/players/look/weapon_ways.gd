extends RefCounted
## 分段招式里武器的走法。名字与 SegmentDef.weapon 相同。
## 返回 [根部, 指向尖端的方向]，都在人的局部坐标里：x 右、y 上、-z 前。只影响画面。

## u 是这种走法走了多少，hit 是离下一次打击还有多远（到 1 就是打中，之后继续涨到 1.5），side 是从哪边起。
static func hold(way: String, u: float, hit: float, length: float, reach: float, side: float) -> PackedVector3Array:
	match way:
		"plant":
			# 先提起来，再斜着往身前地上一撑。
			var aim := Vector3(-0.06, -0.80, -0.60).lerp(Vector3(-0.10, -0.95, -0.24), smoothstep(0.40, 0.85, u)).normalized()
			var tip := Vector3(0.16, 0.55, -1.05).lerp(Vector3(0.10, 0.03, -0.92), pow(smoothstep(0.35, 0.72, u), 1.5))
			return PackedVector3Array([tip - aim * length, aim])
		"wheel":
			return PackedVector3Array([Vector3(0.34, 0.88, 0.10), Vector3(-0.08, 0.96, 0.26).normalized()])
		"chop":
			# 从头顶后方一直劈到贴地，越落越快。
			var fall := pow(minf(hit, 1.0), 2.2)
			var pitch := lerpf(2.25, -0.03, fall)
			var out := Vector3(0.05, 1.50, 0.05).lerp(Vector3(0.05, 0.30, -(reach - length)), fall)
			return PackedVector3Array([out, Vector3(0.0, sin(pitch), -cos(pitch)).normalized()])
		"sheath":
			# 横在左腰侧，尖朝后。
			return PackedVector3Array([Vector3(-0.30, 0.66, -0.36), Vector3(-0.30, -0.10, 0.95).normalized()])
		"draw":
			# 一抹就指到正前方，然后几乎停住。浮在指尖外面一截，手碰不到它。
			var turn := lerpf(2.30, -0.22, 1.0 - pow(1.0 - clampf(u * 3.2, 0.0, 1.0), 2.5)) - 0.10 * u
			var flat := Vector3(0, 0, -1).rotated(Vector3.UP, turn)
			return PackedVector3Array([flat * lerpf(0.55, 0.86, smoothstep(0.0, 0.3, u)) + Vector3(0.10, lerpf(0.80, 0.90, u), 0.0), (flat + Vector3.UP * lerpf(0.02, 0.10, u)).normalized()])
		"sweep":
			# 人从敌人身边穿过去，武器贴着身子横掠一圈。
			var turn := lerpf(2.0, -2.2, smoothstep(0.0, 0.85, u)) * side
			var flat := Vector3(0, 0, -1).rotated(Vector3.UP, turn)
			return PackedVector3Array([flat * 0.40 + Vector3.UP * 0.86, (flat + Vector3.UP * 0.05).normalized()])
		"rise":
			# 由身侧低处往前上方一挑。
			var up := smoothstep(0.45, 1.40, hit)
			var pitch := lerpf(-0.42, 1.35, up)
			var turn := lerpf(-0.95, 0.35, up)
			var flat := Vector3(0, 0, -1).rotated(Vector3.UP, turn)
			return PackedVector3Array([flat * lerpf(0.42, 0.55, up) + Vector3.UP * lerpf(0.42, 1.05, up), (flat * cos(pitch) + Vector3.UP * sin(pitch)).normalized()])
	return PackedVector3Array([Vector3(0.50, 0.80, 0.12), Vector3(0.18, 0.95, -0.42).normalized()])
