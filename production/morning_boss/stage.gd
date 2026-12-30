extends "../whitebox_room/stage.gd"
## 首领房「镜水臼」的场地：和白盒北房一样大，四角斜切，中间没有遮挡；南侧偏西一扇门，门外几级台阶下到水里。
## 只在这里写布局，规则全部来自正式工程。原点在场地正中，以后出口也开在这里。

const Arena = preload("arena.gd")
## 半长、半宽和斜切掉的角。
const HALF := Vector2(12, 10)
const CUT := 4.0
const FLOOR := [Vector2(-8, -10), Vector2(8, -10), Vector2(12, -6), Vector2(12, 6), Vector2(8, 10), Vector2(-8, 10), Vector2(-12, 6), Vector2(-12, -6)]
const GATE := Vector3(-5, 0, 10.2)
## 门外的水道和石台：左右各留多宽，往外多远。
const LANE := 2.1
const LANE_END := 20.0
const APPROACH := [Vector2(-5 - LANE, 10.4), Vector2(-5 + LANE, 10.4), Vector2(-5 + LANE, LANE_END), Vector2(-5 - LANE, LANE_END)]
## 台阶：从这里往外一级比一级高。[从 z 多少起, 高出水面多少]。只做画面，规则仍是平地。
const STEPS := [[13.0, 0.10], [13.55, 0.22], [14.1, 0.34]]
## 开打前青团坐在水池正中，开打时也从这里跳下来。
const SEAT := Vector3.ZERO
## 打赢以后出口开在正中，先留位置，见 README。
const EXIT := Vector3.ZERO


func build(session: Session, duel := "") -> void:
	session.start_points = [Vector3(-5.2, 0, 16.4), Vector3(-4.0, 0, 17.0), Vector3(-6.2, 0, 17.4), Vector3(-5.0, 0, 18.2)] as Array[Vector3]
	stalls = []
	var arena := Arena.new()
	arena.id = &"boss"
	arena.seat = SEAT
	arena.sleeps = arena_boss(duel) == "qingtuan"
	arena.floor_shape = PackedVector2Array(FLOOR)
	arena.waves = [[DUELS[arena_boss(duel)]]] as Array[Array]
	session.add_room(arena)
	arena.add_door(GATE, Vector3.FORWARD, DOOR, TALL, THICK)
	_ring(session, FLOOR, [GATE], false)
	_ring(session, APPROACH, [GATE], false)


static func arena_boss(duel: String) -> String:
	return duel if DUELS.has(duel) else "qingtuan"


## 那里的石面比水面高多少。
static func footing(at: Vector3) -> float:
	var up := 0.0
	if absf(at.x - GATE.x) <= LANE + 0.5:
		for step: Array in STEPS:
			if at.z >= step[0]:
				up = step[1]
	return up


## 离水边还有多远，水里是负数。和 basin.gdshader 里的算法一致。
static func shore(at: Vector2) -> float:
	var q := at.abs()
	var basin := maxf(maxf(q.x - HALF.x, q.y - HALF.y), (q.x + q.y - HALF.x - HALF.y + CUT) / sqrt(2.0))
	var lane := maxf(absf(at.x - GATE.x) - LANE, maxf(9.0 - at.y, at.y - STEPS[0][0]))
	return minf(basin, lane)
