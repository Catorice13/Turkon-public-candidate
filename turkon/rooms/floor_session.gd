extends Node3D
## 一层的规则主循环：战斗世界、各战斗房、进房裁决、全员倒地。
## 调用方每个物理步给一次全队输入，联机时只有主机调用它。

const Battle = preload("res://combat/battle.gd")
const Fighter = preload("res://combat/fighter.gd")
const BattleRoom = preload("battle_room.gd")
const RoomGate = preload("room_gate.gd")
const WIPE_TICKS := 150

var battle: Battle
var rooms: Array[BattleRoom] = []
var gate := RoomGate.new()
var current: BattleRoom
var start_points: Array[Vector3] = []
var wiped_ticks := -1
## Standalone trials restart here. A run owner can instead take the party home.
var on_wipe: Callable


func _init(host: Battle = null) -> void:
	battle = host if host else Battle.new()
	add_child(battle)


func fighting() -> bool:
	return current != null


func add_room(room: BattleRoom) -> void:
	rooms.append(room)
	add_child(room)


func step(frames: Array) -> void:
	battle.engaged = current != null
	battle.step(frames)
	# 等人自己站起来的时候，门、波次和清场也都停着。
	if battle.held:
		return
	if wiped_ticks >= 0:
		check_wipe()
		return
	if current == null:
		_watch_doors()
	else:
		current.step(battle)
		if current.phase == BattleRoom.Phase.CLEARED:
			current = null
			gate.reset()
	check_wipe()


func check_wipe() -> void:
	if wiped_ticks >= 0:
		wiped_ticks += 1
		if wiped_ticks == WIPE_TICKS:
			if on_wipe.is_valid():
				on_wipe.call()
			else:
				restart()
	elif not battle.fighters.is_empty() and battle.living().is_empty() and battle.rising < 0 and not battle.can_rise():
		wiped_ticks = 0
		battle.note(&"wiped")


func _watch_doors() -> void:
	var where: Array[StringName] = []
	for fighter in battle.fighters:
		var inside: StringName = &""
		if fighter.alive():
			for room in rooms:
				if room.phase == BattleRoom.Phase.IDLE and room.contains(fighter.global_position, BattleRoom.ENTER_DEPTH):
					inside = room.id
		where.append(inside)
	var chosen := gate.step(where)
	if chosen == &"":
		return
	for room in rooms:
		if room.id == chosen:
			current = room
	current.open_fight(battle)


func restart() -> void:
	battle.reset()
	current = null
	wiped_ticks = -1
	gate.reset()
	for room in rooms:
		room.restore()
	for fighter in battle.fighters:
		fighter.revive(1.0, 60)
		fighter.new_run()
		fighter.relocate(start_points[fighter.slot], 60)
	battle.note(&"restarted")


## 中途加入的落点：贴着房主找一处不隔墙、也没有站人的空位。战斗中加入也不会被关在门外。
func join_spot() -> Vector3:
	if battle.fighters.is_empty():
		return start_points[0]
	var host := battle.fighters[0].global_position
	for ring: float in [1.1, 0.8, 1.6]:
		for turn in 12:
			var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * turn / 12.0)
			var at := host + way * ring
			var taken := battle.fighters.any(func(f: Node3D) -> bool: return f.global_position.distance_to(at) < 0.6)
			if not taken and battle.open_path(host, way, ring + 0.3):
				return at
	return host
