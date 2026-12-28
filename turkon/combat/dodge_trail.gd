extends RefCounted
## 一次闪避刚离开的轨迹。攻击落在上面也算完美闪避，每次闪避最多一次。

const Deed = preload("triggers/deed.gd")
const Firing = preload("triggers/firing.gd")
## 0.15 秒。
const KEEP_TICKS := 9

## 这次闪避还能不能算完美。
var open := false
## 这次闪避的账本，完美闪避与闪避算同一次主动行为。
var deed := Deed.new()
## 转换权限只在这一次闪避内共享，不能放在 deed 上形成循环引用。
var volley: Firing
var aimed := {}
var tried := false

var _points: Array[Vector3] = []
var _born: Array[int] = []
var _tail: Array[Vector3] = []
var _until := 0


func start(at: Vector3, tick: int) -> void:
	clear()
	deed = Deed.new()
	open = true
	add(at, tick)


func clear() -> void:
	volley = null
	aimed.clear()
	tried = false
	_points.clear()
	_born.clear()
	_tail.clear()
	_until = 0
	open = false


func active() -> bool:
	return not _points.is_empty() or not _tail.is_empty()


## 只为转弹保留收招时还在的那段轨迹，不延长普通完闪或终点无敌。
func keep_tail(tick: int) -> void:
	_tail.assign(_points)
	_until = tick + KEEP_TICKS


func projectile_path(body_at: Vector3, body_radius: float) -> Array[Vector3]:
	if _tail.is_empty():
		return left_behind(body_at, body_radius)
	return _tail.filter(func(at: Vector3) -> bool: return at.distance_to(body_at) > body_radius * 2.0)


func add(at: Vector3, tick: int) -> void:
	_points.append(at)
	_born.append(tick)


func fade(tick: int) -> void:
	while not _born.is_empty() and tick - _born[0] >= KEEP_TICKS:
		_points.pop_front()
		_born.pop_front()
	if tick > _until:
		_tail.clear()
	if not active() and (open or tried):
		clear()


## 已经离开的位置。身体还压着的不算，否则刚停下时中弹也会算完美。
func left_behind(body_at: Vector3, body_radius: float) -> Array[Vector3]:
	return _points.filter(func(at: Vector3) -> bool: return at.distance_to(body_at) > body_radius * 2.0)
