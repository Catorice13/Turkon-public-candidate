extends RefCounted
## 进房裁决：多人同时踏入不同战斗房时，决定唯一触发的那一间。
## 纯逻辑，不接触场景，联机时只在主机上运行。

## 踏入后多久触发。期间退出则取消。
const DELAY_TICKS := 30
## 两间房先后被踏入的差距不超过这个步数，视为同时，房主优先。
const TOGETHER_TICKS := 12
const HOST := 0

var _since := {}


func reset() -> void:
	_since.clear()


## 还差多少步触发；没有等待中的房间时为 -1。
func waiting(room: StringName) -> int:
	return DELAY_TICKS - int(_since[room]) if _since.has(room) else -1


## where 按玩家槽位给出各自所在的未清理战斗房，不在房内为 &""。
## 返回要触发的房间，没有则为 &""。
func step(where: Array[StringName]) -> StringName:
	for room: StringName in _since.keys():
		if not where.has(room):
			_since.erase(room)
	for room in where:
		if room != &"" and not _since.has(room):
			_since[room] = -1
	var ready: StringName = &""
	for room: StringName in _since:
		_since[room] += 1
		if _since[room] >= DELAY_TICKS and (ready == &"" or _since[room] > _since[ready]):
			ready = room
	if ready == &"":
		return ready
	var host_room := where[HOST] if not where.is_empty() else &""
	if host_room != &"" and host_room != ready and _since[ready] - _since[host_room] <= TOGETHER_TICKS:
		ready = host_room
	reset()
	return ready
