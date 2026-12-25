extends "../whitebox_room/play_log.gd"
## 整层地牢的试玩日志：在白盒日志上加每层的种子、房间清单、走过的路线和过场用时。
## 照着某一层的种子用 seed=N 启动，得到的就是同一张图。

const Plan = preload("res://floors/floor_plan.gd")

var _route: Array[int] = []
var _floor_began := 0


func _init() -> void:
	folder = "dungeon_floor/logs"
	title = "整层地牢试玩日志"


func floor_ready(depth: int, plan: Plan) -> void:
	_floor_began = Time.get_ticks_msec()
	_route = [plan.start]
	line("== 第 %d 层，种子 %d，共 %d 间，首领最近是第 %d 间" % [depth, plan.seed_used, plan.rooms.size(), plan.boss_order()])
	line("  房间（甲乙是两个地块）：" + plan.summary())
	var lanes := PackedStringArray()
	for link in plan.links:
		lanes.append("%d%s%d" % [link.a + 1, {Plan.Way.OPEN: "—", Plan.Way.ONE_WAY: "→单向→", Plan.Way.SECRET: "—暗门—"}[link.way], link.b + 1])
	line("  走廊：" + "，".join(lanes))
	line("  节点 %d 个，内存 %.0f MB" % [Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])


## 路线随时可能中断，走一间记一间，离开时再写一行完整的。
func _write_route(how: String) -> void:
	if _route.is_empty():
		return
	line("%s，这一层玩了 %.0f 秒，路线：%s" % [how, (Time.get_ticks_msec() - _floor_began) / 1000.0, " → ".join(_route.map(func(i: int) -> String: return str(i + 1)))])


func step(events: Array, logic_ms: float) -> void:
	super.step(events, logic_ms)
	for e: Dictionary in events:
		match e.kind:
			&"room_entered":
				_route.append(e.room)
				line("%dP 走进 %d 号房（%s）" % [e.fighter.slot + 1, e.room + 1, Plan.LABELS[room.dungeon.world.plan.rooms[e.room].kind]])
			&"one_way_passed":
				line("全队过了单向门")
			&"secret_found":
				line("%dP 找到暗门" % (e.fighter.slot + 1))
			&"exit_open":
				line("首领倒下，出口打开")
			&"floor_left":
				_write_sheet("离开第 %d 层前" % e.depth)
				_write_route("走完第 %d 层" % e.depth)
			&"restarted":
				_write_route("回到本层起点")
				_route = [room.dungeon.world.plan.start]


func _exit_tree() -> void:
	_write_route("结束")
	super._exit_tree()
