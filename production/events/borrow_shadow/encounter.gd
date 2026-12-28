extends "res://combat/battle.gd"
const Scale = preload("../../rewards/morning_scale/encounter.gd")
const Twin = preload("twin.gd")
const START := Vector2i(0,2)
const GOAL := Vector2i(10,2)
const ENTRY := Vector2(-3.45,2.17)
const LAND := Vector2(0.82,1.07)
const UNIT := Vector2(1.25,1.28)
const HALF := Vector2(6.875,3.2)
const SOCKET_RADIUS := 0.57
const PARTY_RADIUS := 1.5
const GATHER_TICKS := 90
const OPEN_TICKS := 72
const FOLD_TICKS := 58
const FLIGHT := 69
enum { WAIT, OPEN, PLAY, FOLD, RISE, READY, TAKEN }
# Authored in the lower plane: # belongs to the reflection, X to the quay.
const MAPS := [
	["....#......", ".##.#.####.", "...X..X..X.", "##.##.#.##.", "......#...."],
	["....#....#.", ".##.#.##...", "..X...X..X.", "#.#.###.#..", "..#.....#.."],
	[".#....#....", ".#.##.#.##.", "...X..X....", ".#.#.###.#.", ".#.#.....#."],
	["...#...#...", ".#.#.#.#.#.", ".X...X...X.", ".###.#.###.", ".....#....."],
	["..#....#...", "..#.#..#.#.", "..X.#..X.#.", ".##.##.#.#.", "....#....#."],
	["..#.....#..", "#.#.###.#.#", "..X..X..X..", ".###.#.###.", ".....#....."]
]
var map: Array
var phase := WAIT
var age := 0
var teams := [[0]]
var starts := [START]
var goals := [GOAL]
var lands := [LAND]
var winners := [-1]
var marked_at := [-1]
var taken_at := [-1]
var extent := HALF
var _gather_ticks := 0
var _held := [false,false,false,false]
var _barriers := StaticBody3D.new()
var _boxes: Array[StaticBody3D] = []


static func point(p: Vector2) -> Vector3:
	return Scale.point(p)


static func flat(p: Vector3) -> Vector2:
	return Scale.flat(p)


static func cell(index: Vector2i) -> Vector2:
	return Vector2(index-Vector2i(5,2))*UNIT


func pair_up(order: Array) -> void:
	assert(order.size() in [2,3,4])
	teams = [[],[]]
	starts.resize(order.size())
	for i in order.size():
		var side := i%2
		teams[side].append(order[i])
		starts[order[i]] = Vector2i(16*side,1 if i < 2 else 5)
	goals = [Vector2i(7,3),Vector2i(9,3)]
	lands = [Vector2(-3.68,1.15),Vector2(3.68,1.15)]
	winners = [-1,-1]
	marked_at = [-1,-1]
	taken_at = [-1,-1]
	extent = Vector2(8.5,3.5)*UNIT
	# The fixed event camera already includes both ends of this wider board.
	shared_view = false


func tile(index: Vector2i) -> Vector2:
	return (Vector2(index)+Vector2.ONE*0.5)*UNIT-extent


func socket() -> Vector2:
	return Vector2.ZERO if teams.size() > 1 else cell(START)


func socket_radius() -> float:
	return PARTY_RADIUS if teams.size() > 1 else SOCKET_RADIUS


func _on_plate(f: Fighter) -> bool:
	return f.state == Fighter.State.FREE and flat(f.global_position).distance_to(socket()) <= socket_radius()


func reflection(slot := 0) -> Vector2:
	var at := flat(fighters[slot].global_position)
	return Vector2(at.x,-at.y)


func setup(index: int) -> void:
	map = Twin.layout(index) if teams.size() > 1 else MAPS[index]
	var edge := StaticBody3D.new()
	for i in teams.size():
		var box := StaticBody3D.new()
		box.collision_layer = 0
		_wall(box,lands[i],Vector2(1.17,0.81))
		_boxes.append(box)
	for body: StaticBody3D in [edge,_barriers]+_boxes:
		add_child(body)
		body.rotation.y = PartyFrame.YAW
		body.collision_mask = 0
	_barriers.collision_layer = 0
	for d: float in [-1,1]:
		_wall(edge,Vector2(d*(extent.x+0.3),0),Vector2(0.6,extent.y*2+1.2))
		_wall(edge,Vector2(0,d*(extent.y+0.3)),Vector2(extent.x*2+1.2,0.6))
	for y in map.size():
		for x in map[y].length():
			if map[y][x] != ".":
				_wall(_barriers,tile(Vector2i(x,y)),UNIT-Vector2.ONE*0.075)


func _wall(body: StaticBody3D, at: Vector2, size: Vector2) -> void:
	var block := BoxShape3D.new()
	block.size = Vector3(size.x,2.0,size.y)
	var part := CollisionShape3D.new()
	part.shape = block
	part.position = Vector3(at.x,0.72,at.y)
	body.add_child(part)


func _enter(next: int) -> void:
	phase = next
	age = 0


func step(frames: Array) -> void:
	var taps := []
	for f in fighters:
		var slot := f.slot
		var pressed: bool = slot < frames.size() and frames[slot] != null and frames[slot].interact_held
		if pressed and not _held[slot]:
			taps.append(slot)
		_held[slot] = pressed
	super.step([] if phase in [OPEN,FOLD] else frames)
	age += 1
	match phase:
		WAIT:
			if fighters.size() != starts.size() or not fighters.all(_on_plate):
				_gather_ticks = 0
				return
			_gather_ticks += 1
			if teams.size() > 1 and _gather_ticks < GATHER_TICKS:
				return
			for f in fighters:
				f.relocate(f.global_position,0)
			_enter(OPEN)
			note(&"engage",{"at":point(socket()) if teams.size() > 1 else fighters[0].global_position})
		OPEN:
			for f in fighters:
				f.relocate(f.global_position.lerp(point(tile(starts[f.slot])),0.16),0)
			if age == OPEN_TICKS:
				_barriers.collision_layer = WALL
				_enter(PLAY)
		PLAY:
			for i in teams.size():
				if winners[i] >= 0:
					continue
				# Same-step ties follow the pre-drawn seat order, not a render callback.
				for slot in teams[i]:
					var f := fighters[slot]
					if f.state == Fighter.State.FREE and flat(f.global_position).distance_to(tile(goals[i])) <= 0.55:
						winners[i] = slot
						marked_at[i] = ticks
						if teams.size() > 1:
							note(&"marked",{"slot":slot,"box":i,"at":f.global_position})
						break
			if not -1 in winners:
				for f in fighters:
					f.relocate(f.global_position,0)
				_enter(FOLD)
				note(&"reached",{"at":fighters[0].global_position if teams.size() == 1 else Vector3.ZERO})
		FOLD:
			if age == FOLD_TICKS:
				_barriers.collision_layer = 0
				_enter(RISE)
				note(&"breach",{"at":Vector3.ZERO})
		RISE:
			if age == FLIGHT:
				_enter(READY)
				note(&"landed",{"at":point(LAND) if teams.size() == 1 else Vector3.ZERO})
		READY:
			for i in teams.size():
				var f := fighters[winners[i]]
				if taken_at[i] < 0 and f.slot in taps and f.state == Fighter.State.FREE and flat(f.global_position).distance_to(lands[i]) < 1.48:
					taken_at[i] = ticks
					note(&"claimed",{"slot":f.slot,"box":i,"at":point(lands[i])})
			if not -1 in taken_at:
				_enter(TAKEN)
	if phase >= READY:
		for i in teams.size():
			if _boxes[i].collision_layer == 0 and fighters.all(func(f): return flat(f.global_position).distance_to(lands[i]) > 1.02):
				_boxes[i].collision_layer = WALL
