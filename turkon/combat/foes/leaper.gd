extends "boss.gd"
## 会跳的首领。招式分段里 lift 大于零的一段是一跳，它前面那段压扁蓄力。
## 蓄力时落点跟着人走，离地以后不变；落地那一步的打击和冲击波照常写在招式的 strikes 里。

## 贴墙留的缝。
const GAP := 0.06
## 直着跳不到时，依次试这些偏角，取离目标最近的落点。
const DETOURS: Array[float] = [0.35, -0.35, 0.7, -0.7, 1.1, -1.1]
## 空中位移在这一跳的前几成走完，剩下的时间悬在落点上方往下砸。
const GLIDE := 0.8

## 这一跳砸在哪里。蓄力时每步更新，离地以后不变。
var landing := Vector3.ZERO
var takeoff := Vector3.ZERO

var _segment := -1


## 正在空中。
func airborne() -> bool:
	return state == State.ATTACK and run != null and _lift(run.segment_index()) > 0.0


## 正在压扁或在空中，也就是地上该画落点。
func hopping() -> bool:
	return airborne() or (state == State.ATTACK and _crouching())


func contact_active() -> bool:
	return airborne()


func _begin(action: AttackRun.ActionDef) -> void:
	super(action)
	_segment = -1


## 这一步是不是刚进到新的一段。每步只问一次。
func _fresh() -> bool:
	var fresh := run.segment_index() != _segment
	_segment = run.segment_index()
	return fresh


func _hop(fresh: bool) -> Vector3:
	var motion := Vector3.ZERO
	if airborne():
		if fresh:
			takeoff = global_position
		var t := float(run.segment_clock()) / run.segment_ticks()
		motion = takeoff.lerp(landing, smoothstep(0.0, GLIDE, t)) - global_position
	elif _crouching():
		if fresh:
			landing = global_position
			_mark_prey()
		track(9.0)
		if target != null:
			landing = spot_for(_hop_goal())
	for strike in run.def.strikes:
		if strike.shape == StrikeDef.Shape.RING and run.clock == strike.open_tick:
			battle.note(&"slam", {"foe": self, "at": global_position, "strike": strike})
	return motion


## 想落在哪里。
func _hop_goal() -> Vector3:
	return ahead_of(target, _lead() * _ticks_of(run.segment_index() + 1))


## 这一跳追谁。
func _mark_prey() -> void:
	chase_next()


## 这一跳预判多少：压扁的那一段自己写了就照它，否则照整招的。
func _lead() -> float:
	var own := run.segment().lead
	return own if own >= 0.0 else run.def.lead


## 这一段压扁着，下一段就要起跳。
func _crouching() -> bool:
	return run != null and run.clock > 0 and _lift(run.segment_index()) <= 0.0 and _lift(run.segment_index() + 1) > 0.0


## 第 index 段一共几步。
func _ticks_of(index: int) -> int:
	var parts := run.def.segments
	return (parts[index + 1].from_tick if index + 1 < parts.size() else run.def.total_ticks + 1) - parts[index].from_tick


func _lift(index: int) -> float:
	return run.def.segments[index].lift if index >= 0 and index < run.def.segments.size() else 0.0


## 朝 goal 跳能落到哪里：不超过 aim_reach，整条路上身子都不碰墙和摆设，所以落点一定站得下。
func spot_for(goal: Vector3) -> Vector3:
	var from := global_position
	var way := Vector3(goal.x - from.x, 0.0, goal.z - from.z)
	var length := minf(way.length(), run.def.aim_reach)
	if length < 0.05:
		return from
	way = way.normalized()
	var best := _sweep(from, way * length)
	if best.distance_to(from) >= length - 0.01:
		return best
	for turn in DETOURS:
		var spot := _sweep(from, way.rotated(Vector3.UP, turn) * length)
		if spot.distance_to(goal) < best.distance_to(goal) - 0.05:
			best = spot
	return best


func _sweep(from: Vector3, motion: Vector3) -> Vector3:
	var hit := KinematicCollision3D.new()
	if not test_move(Transform3D(Basis.IDENTITY, from), motion, hit):
		return from + motion
	var free := maxf(Vector3(hit.get_travel().x, 0.0, hit.get_travel().z).length() - GAP, 0.0)
	return from + motion.normalized() * free
