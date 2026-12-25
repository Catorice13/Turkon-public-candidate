extends RefCounted
## 走廊里的一部自动扶梯：两条并排的梯级，从走廊的 a 端往 b 端看，靠右的一条去 b，靠左的一条回 a。
## 只有平面位置参与规则；高度由 lift_at() 给画面用，规则从不读取它。
## 梯级的位置只由时间决定，规则带人的速度和画面里梯级移动的速度是同一个数，所以站着不动时脚和梯级不会错开。

const Plan = preload("res://floors/floor_plan.gd")
## 米/秒。比走路慢，走错了边也能逆着走回来。
const BELT := 1.5
## 一级梯级的进深。
const PITCH := 0.4
## 中间隔板的半宽、两侧扶手占的宽度。
const DIVIDER := 0.18
const RAIL := 0.22
## 两端先平走这么长，再用这么长逐渐变陡，和真扶梯一样。
const LEVEL := 0.9
const EASE := 0.8
## 离开梯级后再滑出这么远，不会停在梯口挡住后面的人。
const RUNOUT := 0.55

var link: Plan.Link
## 从走廊起点算，扶梯从哪里开始、有多长。必须落在走廊的一段直路里。
var from := 0.0
var length := 10.0
## 两端的高度，米。
var a_height := 0.0
var b_height := 0.0

var origin := Vector2.ZERO
var way := Vector2.RIGHT
## 面朝 b 时的右手边。
var right := Vector2.DOWN


func _init(on: Plan.Link, start: float, long: float, a_level: float, b_level: float) -> void:
	link = on
	from = start
	length = long
	a_height = a_level
	b_height = b_level
	var spot := on.along(start)
	origin = spot[0]
	way = spot[1]
	right = -way.orthogonal()


## 平面位置换成：x 是沿扶梯走了多远，y 是偏右多少。
func local(at: Vector2) -> Vector2:
	return Vector2((at - origin).dot(way), (at - origin).dot(right))


func place(along: float, across: float) -> Vector2:
	return origin + way * along + right * across


## 每条梯级占 y 的哪一段（取绝对值）。
func lane() -> Vector2:
	return Vector2(DIVIDER, link.width * 0.5 - RAIL)


## 靠右为 1（去 b），靠左为 -1（回 a），不在梯级的宽度里为 0。
func side_of(across: float) -> float:
	var band := lane()
	return signf(across) if absf(across) > band.x * 0.5 and absf(across) < band.y + 0.1 else 0.0


## 在这个位置会被带着走多快，规则每步读它。
func carry(at: Vector2) -> Vector2:
	var p := local(at)
	var side := side_of(p.y)
	if side == 0.0:
		return Vector2.ZERO
	var gone := p.x if side > 0.0 else length - p.x
	if gone <= 0.0 or gone >= length + RUNOUT:
		return Vector2.ZERO
	var speed := BELT * minf(0.35 + gone * 1.6, 1.0)
	if gone > length:
		speed = BELT * maxf(1.0 - (gone - length) / RUNOUT, 0.15)
	return way * side * speed


func riding(at: Vector2) -> bool:
	var p := local(at)
	return p.x > 0.0 and p.x < length and side_of(p.y) != 0.0


## 从 0 到 1：两端平，中间是匀坡。
func climb(along: float) -> float:
	var s := clampf(along, 0.0, length)
	var run := length - LEVEL * 2.0 - EASE
	if s > length * 0.5:
		return 1.0 - climb(length - s)
	var t := s - LEVEL
	if t <= 0.0:
		return 0.0
	if t < EASE:
		return t * t / (2.0 * EASE) / run
	return (t - EASE * 0.5) / run


## 坡面高度。武器、弹丸和镜头用它，平滑不抖。
func slope_at(at: Vector2) -> float:
	return lerpf(a_height, b_height, climb(local(at).x))


## 第几格梯级、在格子里偏多少（-0.5 到 0.5）。clock 是开局以来的秒数。
static func tread(gone: float, clock: float) -> Vector2:
	var t := gone / PITCH - fposmod(clock * BELT / PITCH, 1.0)
	return Vector2(roundf(t), t - roundf(t))


## 脚踩的高度：同一级梯级上是平的，跨过边沿才抬升。
func step_at(at: Vector2, clock: float) -> float:
	var p := local(at)
	var side := side_of(p.y)
	if side == 0.0 or p.x <= 0.0 or p.x >= length:
		return slope_at(at)
	var gone := p.x if side > 0.0 else length - p.x
	var cell := tread(gone, clock)
	var here := _tread_height(cell.x, clock, side)
	var next := _tread_height(cell.x + signf(cell.y), clock, side)
	return lerpf(here, next, smoothstep(0.32, 0.5, absf(cell.y)) * 0.5)


func _tread_height(index: float, clock: float, side: float) -> float:
	var gone := (index + fposmod(clock * BELT / PITCH, 1.0)) * PITCH
	return lerpf(a_height, b_height, climb(gone if side > 0.0 else length - gone))


## 画面用：这条梯级此刻每一级的中心在哪里。
func treads(side: float, clock: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var band := lane()
	var across := (band.x + band.y) * 0.5 * side
	for i in ceili(length / PITCH) + 1:
		var gone := (i + fposmod(clock * BELT / PITCH, 1.0)) * PITCH
		if gone > length:
			continue
		var along := gone if side > 0.0 else length - gone
		var flat := place(along, across)
		out.append(Vector3(flat.x, lerpf(a_height, b_height, climb(along)), flat.y))
	return out
