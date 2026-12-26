extends RefCounted
## 接住势头：一个量（位置或转角）从旧来源换到新来源时，把两者的差和差的变化速度记下来，
## 在 span 秒里平滑消到零。换的那一刻位置和速度都不断，时间一到就完全等于新来源。
## 不关心是哪一招，也不关心换之前是不是还在过渡。

var _gap := Vector3.ZERO
var _speed := Vector3.ZERO
var _age := 0.0
var _span := 0.0


## gap 是上一帧“实际画出来的”减“新来源在上一帧的样子”，speed 是它当时的变化速度。
func start(gap: Vector3, speed: Vector3, span: float) -> void:
	_gap = gap
	_speed = speed
	_span = span
	_age = 0.0


func done() -> bool:
	return _age >= _span


func step(delta: float) -> Vector3:
	_age += delta
	if done():
		return Vector3.ZERO
	var s := _age / _span
	var fade := pow(1.0 - s, 3.0)
	return _gap * fade * (1.0 + 3.0 * s) + _speed * _span * s * fade


## 从 b 转到 a 要转多少，写成“轴 × 角”。
static func between(a: Quaternion, b: Quaternion) -> Vector3:
	var turn := (a * b.inverse()).normalized()
	if turn.w < 0.0:
		turn = -turn
	var axis := Vector3(turn.x, turn.y, turn.z)
	var size := axis.length()
	return axis * (2.0 if size < 0.00001 else 2.0 * atan2(size, turn.w) / size)


static func turned(by: Vector3, base: Quaternion) -> Quaternion:
	var angle := by.length()
	return base if angle < 0.00001 else Quaternion(by / angle, angle) * base
