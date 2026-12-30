extends RefCounted
## 蹦跳的画面时刻和曲线，青团和青团碗共用。时刻全部从招式数据读，落地和判定一定对得上。

const ActionDef = preload("res://combat/data/action_def.gd")
const StrikeDef = preload("res://combat/data/strike_def.gd")

## 一跳里画面用得到的几个时刻。
class Hop:
	extends RefCounted
	var squash := 0
	var takeoff := 0
	var land := 0
	var lift := 0.0
	var reach := 0.0
	## 不带波时是 -1。
	var wave := -1
	var wave_def: Resource


## 招式里有几跳。
static func read(def: ActionDef) -> Array:
	var out := []
	for i in range(1, def.segments.size()):
		var air := def.segments[i]
		if air.lift <= 0.0:
			continue
		var hop := Hop.new()
		hop.squash = def.segments[i - 1].from_tick
		hop.takeoff = air.from_tick
		hop.land = def.segments[i + 1].from_tick if i + 1 < def.segments.size() else def.total_ticks
		hop.lift = air.lift
		var after := def.total_ticks + 1
		for k in range(i + 1, def.segments.size()):
			if def.segments[k].lift > 0.0:
				after = def.segments[k].from_tick
				break
		for strike in def.strikes:
			if strike.open_tick < hop.land or strike.open_tick >= after:
				continue
			if strike.shape == StrikeDef.Shape.RING:
				hop.reach = strike.reach
			elif strike.shape == StrikeDef.Shape.WAVE:
				hop.wave = strike.open_tick
				hop.wave_def = strike.wave
		out.append(hop)
	return out


## 离地高度：蹿得快，顶上悬一下，砸得更快。
static func arc(t: float) -> float:
	return 1.0 - pow(1.0 - t / 0.55, 2.0) if t < 0.55 else 1.0 - pow((t - 0.55) / 0.45, 2.2)


## 高矮、前后倾、底下坠多少，三条曲线。跳得越高，压得越扁。
## 快慢不靠把整个身子拉长：上升时底下收成一小撮，下坠时底下越来越宽越扁，落地摊成饼，弹回来冲过头再晃两三下。
static func curves(hops: Array) -> Array:
	var tall := [[0, 1.0]]
	var tilt := [[0, 0.0]]
	var low := [[0, 0.0]]
	for hop: Hop in hops:
		var deep := clampf(1.02 - 0.17 * hop.lift, 0.42, 0.75)
		var flat := clampf(0.72 - 0.08 * hop.lift, 0.42, 0.6)
		var ready := hop.squash - 1 + 0.62 * (hop.takeoff - hop.squash)
		var top := hop.takeoff + 0.55 * (hop.land - hop.takeoff)
		var fall := 0.45 * hop.land + 0.55 * top
		tall += [[ready, deep * 1.04], [hop.takeoff - 4, deep], [hop.takeoff + 4, 0.90], [top, 0.92],
			[fall, 0.88], [hop.land - 1, 0.80], [hop.land + 2, flat], [hop.land + 9, 1.02]]
		low += [[ready, 0.35], [hop.takeoff - 4, 0.45], [hop.takeoff + 4, -0.88], [top, -0.45],
			[fall, 0.35], [hop.land - 1, 0.70], [hop.land + 2, 1.40], [hop.land + 9, -0.40]]
		tilt += [[ready, -0.10], [hop.takeoff - 4, -0.12], [hop.takeoff + 4, 0.16], [top, 0.04], [hop.land - 2, -0.06], [hop.land + 4, 0.0]]
	var end: float = tall[-1][0]
	tall += [[end + 6, 0.92], [end + 12, 1.0], [end + 18, 1.0]]
	low += [[end + 6, 0.30], [end + 12, -0.12], [end + 18, 0.0]]
	return [tall, tilt, low]
