extends RefCounted
## 一次闪避刚离开的轨迹。攻击落在上面也算完美闪避，每次闪避最多一次。

const Deed = preload("triggers/deed.gd")
## 0.15 秒。
const KEEP_TICKS := 9

## 这次闪避还能不能算完美。
var open := false
## 这次闪避的账本，完美闪避与闪避算同一次主动行为。
var deed := Deed.new()

var _points: Array[Vector3] = []
var _born: Array[int] = []


func start(at: Vector3, tick: int) -> void:
	_points.clear()
	_born.clear()
	deed = Deed.new()
	open = true
	add(at, tick)


func add(at: Vector3, tick: int) -> void:
	_points.append(at)
	_born.append(tick)


func fade(tick: int) -> void:
	while not _born.is_empty() and tick - _born[0] >= KEEP_TICKS:
		_points.pop_front()
		_born.pop_front()
	if _points.is_empty():
		open = false


## 已经离开的位置。身体还压着的不算，否则刚停下时中弹也会算完美。
func left_behind(body_at: Vector3, body_radius: float) -> Array[Vector3]:
	return _points.filter(func(at: Vector3) -> bool: return at.distance_to(body_at) > body_radius * 2.0)
