extends RefCounted
## 离地和翻圈。只影响画面：规则里人始终在地面上，判定不分高度。
## 相邻几段写了离地高度，就连成一次腾空，按抛物线起落；翻圈只在写了圈数的那一段里转。
## 武器和身体都从这里取数，所以人在空中翻，武器跟着一起翻。

const AttackRun = preload("res://combat/attack_run.gd")
## 翻转时绕着转的高度。
const AXIS := 0.80


static func aloft(run: AttackRun) -> bool:
	return run != null and not run.def.segments.is_empty() and run.segment().lift > 0.0


## 这次腾空走了多少，0 到 1。
static func progress(run: AttackRun) -> float:
	var list := run.def.segments
	var first := run.segment_index()
	var last := first
	while first > 0 and list[first - 1].lift > 0.0:
		first -= 1
	while last + 1 < list.size() and list[last + 1].lift > 0.0:
		last += 1
	var over := list[last + 1].from_tick if last + 1 < list.size() else run.def.total_ticks + 1
	return clampf(float(run.clock - list[first].from_tick + 1) / (over - list[first].from_tick + 1), 0.0, 1.0)


static func height(run: AttackRun) -> float:
	var t := progress(run)
	return 4.0 * run.segment().lift * t * (1.0 - t)


## 已经向前翻了多少弧度。
static func turn(run: AttackRun) -> float:
	var done := 0.0
	for i in run.segment_index():
		done += run.def.segments[i].flips
	var u := float(run.segment_clock()) / run.segment_ticks()
	return TAU * (done + run.segment().flips * lerpf(u, smoothstep(0.0, 1.0, u), 0.5))


## 把站在地上的东西搬到空中：先绕身体中心翻，再抬高。
static func carry(at: Vector3, right: Vector3, lift: float, turned: float) -> Transform3D:
	var middle := at + Vector3.UP * AXIS
	return Transform3D(Basis.IDENTITY, middle + Vector3.UP * lift) * Transform3D(Basis(right, -turned), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -middle)
