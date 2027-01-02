extends "res://rooms/floor_session.gd"
## 整层地牢的规则主循环。进房、关门、带人、出屏限制和救援沿用 floor_session.gd，
## 这里加上单向门、暗门、互动点、下一层入口，以及走过哪些房间。
## 所有结果都写进 battle.events：
##   floor_entered、room_entered、one_way_passed、secret_found、spot_used、exit_open、floor_left

const World = preload("res://floors/floor_world.gd")
const Plan = preload("res://floors/floor_plan.gd")
const Spot = preload("res://floors/floor_spot.gd")
const Blueprint = preload("res://floors/floor_blueprint.gd")
const AttackRun = preload("res://combat/attack_run.gd")
## 过线这么远，身体才完全离开挡板，从此回不了头。
const PAST := 0.55
## 有人过了单向门，过这么久把还没过来的人一起带过去。与进房触发的延迟相同。
const FOLLOW_TICKS := 30
## 攻击这么近的可疑墙面就算找到暗门。
const KNOCK := 2.6
const SHOT_KNOCK := 1.0
const EXIT_REACH := 2.2
const EXIT_TICKS := 45
const REVIVE_SAFE := 90

var world: World
## 第几层，从 1 开始。
var depth := 0
## 走过的房间和走廊：编号 → true。小地图只看这两份。
var seen_rooms := {}
var seen_links := {}
var exit_open := false
var exit_ticks := 0
## 已经离开这一层，等外面换层。期间规则停下。
var left := false

var _ahead_ticks := 0
## 各玩家此刻所在的房间与走廊，-1 表示不在。
var _room_of := {}
## 各玩家上一次站在哪间房，走廊里不变。换了一间就清掉身上的状态。
var _last_room := {}
var _link_of := {}


## 换上新的一层。倒地的人在这里站起来，活着的人保留当前血量。
func enter(next: World) -> void:
	depth += 1
	world = next
	rooms = next.rooms
	start_points = next.start_points
	left = false
	wiped_ticks = -1
	_forget()
	for fighter in battle.fighters:
		if not fighter.alive():
			fighter.revive(fighter.def.rescue_hp, REVIVE_SAFE)
		fighter.statuses.clear()
		fighter.relocate(start_points[fighter.slot], REVIVE_SAFE)
	battle.note(&"floor_entered", {"world": world, "depth": depth})


## 放开旧的一层，之后就可以释放它。
func leave() -> void:
	battle.clear_foes()
	world = null
	rooms = []
	current = null
	gate.reset()


func _forget() -> void:
	seen_rooms = {}
	seen_links = {}
	exit_open = false
	exit_ticks = 0
	_ahead_ticks = 0
	_room_of.clear()
	_last_room.clear()
	_link_of.clear()
	seen_rooms[world.plan.start] = true


func step(frames: Array) -> void:
	if world == null or left:
		battle.events.clear()
		return
	super.step(frames)
	if wiped_ticks >= 0 or battle.held:
		return
	_track()
	_one_way()
	_secret()
	if not fighting():
		_use_spots()
	_exit()


func restart() -> void:
	world.restore()
	_forget()
	super.restart()


## 后加入的人在休息处时站到自己的出生点，其他时候贴着房主。
func join_spot() -> Vector3:
	var slot := battle.fighters.size()
	if world == null:
		return Vector3.ZERO
	if seen_rooms.size() <= 1 and slot < start_points.size() and (slot == 0 or battle.fighters[0].global_position.distance_to(start_points[0]) < 4.0):
		return start_points[slot]
	return super.join_spot()


# --- 位置 ---------------------------------------------------------------

func room_of(fighter: Fighter) -> int:
	return _room_of.get(fighter.slot, -1)


func link_of(fighter: Fighter) -> int:
	return _link_of.get(fighter.slot, -1)


static func flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _track() -> void:
	for fighter in battle.fighters:
		var at := flat(fighter.global_position)
		var room := world.plan.room_at(at)
		var link := world.plan.link_at(at) if room < 0 else -1
		if room >= 0 and room != _last_room.get(fighter.slot, room):
			fighter.statuses.clear()
		if room >= 0:
			_last_room[fighter.slot] = room
		_room_of[fighter.slot] = room
		_link_of[fighter.slot] = link
		if link >= 0:
			seen_links[link] = true
		# 站进门里才算来过，与进房触发用同样的深度。
		if room >= 0 and not seen_rooms.has(room) and Blueprint.room_to_wall(world.plan.rooms[room], at) >= BattleRoom.ENTER_DEPTH:
			seen_rooms[room] = true
			battle.note(&"room_entered", {"fighter": fighter, "room": room})


## 在单向门的哪一侧，以及过线多远。离开走廊后按所在房间的地块算。
func past_line(fighter: Fighter) -> float:
	var pass_way := world.plan.one_way()
	var room := room_of(fighter)
	if room >= 0:
		return INF if world.plan.rooms[room].plot == 1 else -INF
	var link := link_of(fighter)
	if link == pass_way.index:
		return pass_way.progress(flat(fighter.global_position)) - world.one_way_line()
	if link >= 0 and world.plan.links[link].way == Plan.Way.OPEN:
		return INF if world.plan.rooms[world.plan.links[link].a].plot == 1 else -INF
	return -INF


# --- 单向门 -------------------------------------------------------------

## 挡板只挡已经过线的人，所以只能往前走。
## 一个人过去以后，过半秒把其余的人（包括倒地的）一起带过去：
## 否则留在后面的倒地队友救不到，走在前面的人又受出屏限制走不远，全队就卡死了。
func _one_way() -> void:
	var line := world.plan.one_way()
	var ahead: Array[Fighter] = []
	var behind: Array[Fighter] = []
	var crossed := false
	for fighter in battle.fighters:
		var past := past_line(fighter)
		# 一旦挡住就一直挡到他回到第一地块，否则贴着挡板站会被放回去。
		var barred := past > PAST or (past > 0.0 and fighter.collision_mask & World.ONE_WAY_LAYER)
		fighter.collision_mask = Battle.WALL | (World.ONE_WAY_LAYER if barred else 0)
		if past > PAST:
			ahead.append(fighter)
			crossed = crossed or link_of(fighter) == line.index
		elif link_of(fighter) != world.plan.secret().index:
			behind.append(fighter)
	# 从暗门绕过去的人不会带动别人，暗门可以走回来。
	if ahead.is_empty() or (behind.is_empty() and _ahead_ticks > 0) or (not crossed and _ahead_ticks == 0):
		_ahead_ticks = 0
		return
	_ahead_ticks += 1
	if _ahead_ticks < FOLLOW_TICKS or behind.is_empty():
		return
	_ahead_ticks = 0
	var spot := line.along(world.one_way_line() + 1.4)
	var side := spot[1].orthogonal()
	for i in behind.size():
		var to := World.solid(spot[0] + side * [0.0, 0.9, -0.9][i % 3] + spot[1] * 0.1 * i)
		var from := behind[i].global_position
		behind[i].relocate(to, BattleRoom.ARRIVE_SAFE)
		battle.note(&"pulled", {"fighter": behind[i], "from": from, "to": to})
	battle.note(&"one_way_passed", {"fighter": ahead[0]})


# --- 暗门 ---------------------------------------------------------------

## 打一下可疑的墙，或站在旁边按住互动键，都能发现。打架时乱挥不算，免得还没留意就开了。
func _secret() -> void:
	if world.secret_open or fighting():
		return
	var finder: Fighter
	for spot in world.secret_spots:
		for fighter in battle.fighters:
			if spot.step(fighter):
				finder = fighter
		for e in battle.events:
			if e.kind == &"commit" and e.run.owner is Fighter:
				var who: Fighter = e.run.owner
				var away := spot.at - who.global_position
				if away.length() < KNOCK and (away.length() < 0.6 or away.normalized().dot(who.facing) > 0.4):
					finder = who
			elif (e.kind == &"wall_bounce" or (e.kind == &"shot_end" and not e.hit)) and e.shot.team == &"crew" and e.at.distance_to(spot.at) < SHOT_KNOCK:
				finder = e.shot.owner
	if finder != null:
		world.open_secret()
		battle.note(&"secret_found", {"fighter": finder})


# --- 互动点与出口 -------------------------------------------------------

func _use_spots() -> void:
	for spot in world.spots:
		if spot.used:
			continue
		for fighter in battle.fighters:
			if spot.step(fighter):
				battle.note(&"spot_used", {"spot": spot, "fighter": fighter})
				break


## 首领房清场后出口打开。活着的人都站进去才走，免得有人误踩把全队带走。
func _exit() -> void:
	if not exit_open:
		var boss := world.boss_room()
		if boss.phase == BattleRoom.Phase.CLEARED:
			exit_open = true
			battle.note(&"exit_open", {"at": world.exit_at})
		return
	var all_in := battle.living().all(func(f: Fighter) -> bool: return f.global_position.distance_to(world.exit_at) <= EXIT_REACH)
	exit_ticks = exit_ticks + 1 if all_in and not battle.living().is_empty() else 0
	if exit_ticks >= EXIT_TICKS:
		left = true
		battle.note(&"floor_left", {"depth": depth})


# --- 地图记忆 -----------------------------------------------------------

## 小地图可以画的房间：走过的为 true，只是相邻的为 false。没找到的暗门不会牵出任何房间。
func known_rooms() -> Dictionary:
	var out := {}
	for room: int in seen_rooms:
		out[room] = true
		for i in world.plan.rooms[room].links:
			var link := world.plan.links[i]
			if link.way != Plan.Way.SECRET or world.secret_open:
				out.get_or_add(link.other(room), false)
	return out


## 可以画的走廊：至少有一头的房间走过，暗门要先找到。
func known_links() -> Array[int]:
	var out: Array[int] = []
	for link in world.plan.links:
		if (seen_rooms.has(link.a) or seen_rooms.has(link.b)) and (link.way != Plan.Way.SECRET or world.secret_open):
			out.append(link.index)
	return out
