extends RefCounted
## 记住身体最近半秒多的位置和朝向，墨披风越靠下的地方读越早的那一份。
## 一律按秒取，不按帧取：每秒 60 帧和 300 帧，拖后的时间一样长。

## 最多记多久（秒）、隔多久存一份、量速度时往回看多久。
const SPAN := 0.7
const STEP := 1.0 / 120.0
const LOOK_BACK := 1.0 / 30.0
## 风跟上速度的快慢，越大越跟手。
const WIND_RATE := 6.8

var now := 0.0
var center := Vector3.ZERO
var yaw := 0.0
var wind := Vector3.ZERO
## 身体的水平速度和转身速度，都是最近一小段时间的平均。
var velocity := Vector3.ZERO
var spin := 0.0

var _want := Vector3.ZERO
var _times := PackedFloat64Array()
var _centers := PackedVector3Array()
var _yaws := PackedFloat32Array()
var _winds := PackedVector3Array()


func reset(at: Vector3, facing: float) -> void:
	_times.clear()
	_centers.clear()
	_yaws.clear()
	_winds.clear()
	center = at
	yaw = facing
	wind = Vector3.ZERO
	_want = Vector3.ZERO
	velocity = Vector3.ZERO
	spin = 0.0
	_keep()


## 一帧太长时拆成几小步，低帧率也走同样的过程。
func push(delta: float, at: Vector3, facing: float) -> void:
	var parts := maxi(ceili(delta * 60.0 - 0.01), 1)
	var from := center
	var turned := yaw
	var whole := angle_difference(yaw, facing)
	for i in parts:
		var share := (i + 1.0) / parts
		_push(delta / parts, from.lerp(at, share), turned + whole * share)


func _push(delta: float, at: Vector3, facing: float) -> void:
	now += delta
	center = at
	# 朝向连续累加，转过半圈也不会跳。
	yaw += angle_difference(yaw, facing)
	var before := sample(LOOK_BACK)
	velocity = (center - before.center) / LOOK_BACK
	spin = (yaw - before.yaw) / LOOK_BACK
	var side := Vector3(cos(yaw), 0.0, -sin(yaw))
	var back := -Vector3(sin(yaw), 0.0, cos(yaw))
	# 迎着跑的方向往后飘，转身时往外甩。
	var want := (-velocity * 0.25 + side * clampf(spin * 0.12, -0.66, 0.66)).limit_length(1.1)
	want += back * minf(0.18, absf(spin) * 0.04)
	# 取这一步起点和终点的平均，帧率低时也不偏。
	wind = wind.lerp((_want + want) * 0.5, 1.0 - exp(-delta * WIND_RATE))
	_want = want
	if now - _times[-1] >= STEP - 0.00001:
		_keep()


## ago 秒以前的样子。
func sample(ago: float) -> Dictionary:
	var at := now - ago
	var i := _times.bsearch(at, false) - 1
	if i < 0:
		return {"center": _centers[0], "yaw": _yaws[0], "wind": _winds[0]}
	if i == _times.size() - 1:
		var part := clampf((at - _times[i]) / maxf(now - _times[i], 0.000001), 0.0, 1.0)
		return {"center": _centers[i].lerp(center, part), "yaw": lerpf(_yaws[i], yaw, part), "wind": _winds[i].lerp(wind, part)}
	var share := (at - _times[i]) / (_times[i + 1] - _times[i])
	return {"center": _centers[i].lerp(_centers[i + 1], share), "yaw": lerpf(_yaws[i], _yaws[i + 1], share), "wind": _winds[i].lerp(_winds[i + 1], share)}


func _keep() -> void:
	_times.append(now)
	_centers.append(center)
	_yaws.append(yaw)
	_winds.append(wind)
	while _times.size() > 2 and _times[1] < now - SPAN:
		_times.remove_at(0)
		_centers.remove_at(0)
		_yaws.remove_at(0)
		_winds.remove_at(0)
