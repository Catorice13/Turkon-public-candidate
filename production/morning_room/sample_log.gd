extends "../dungeon_floor/floor_log.gd"
## 早市样板房的试玩日志，格式与整层地牢相同。


func _init() -> void:
	folder = "morning_room/logs"
	title = "早市样板房试玩日志"


func step(events: Array, logic_ms: float) -> void:
	super.step(events, logic_ms)
	for e: Dictionary in events:
		if e.kind == &"flip":
			line("%dP 踩进积水，世界翻转" % (e.fighter.slot + 1))
