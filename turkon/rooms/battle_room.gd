extends Node3D
## 一间战斗房：范围、出入口、波次与锁门。外形由所在场景搭建，这里只管规则。

enum Phase { IDLE, FIGHT, CLEARED }

const Battle = preload("res://combat/battle.gd")
const Fighter = preload("res://combat/fighter.gd")
const FoeDef = preload("res://combat/data/foe_def.gd")
const PartyDef = preload("res://combat/data/sushi_party_def.gd")
## 踏过门线多深才算进房，避免在门口蹭一下就触发。
const ENTER_DEPTH := 0.7
const ARRIVE_DEPTH := 1.6
const ARRIVE_SAFE := 45
const FOE_CLEARANCE := 5.5
const WAVE_GAP := 45

## Only roots placed by the encounter sheet, never summons or secondary bodies.
signal wave_member(foe: Battle.Foe, wave_index: int, member_index: int)

class Door:
	extends RefCounted
	var at := Vector3.ZERO
	## 指向房内的单位向量。
	var inward := Vector3.FORWARD
	var width := 3.0
	var blocker: StaticBody3D

var id: StringName
## 房内地面轮廓，x 对应世界 x，y 对应世界 z。支持任意形状。
var floor_shape := PackedVector2Array()
var doors: Array[Door] = []
## 每一波是一组 FoeDef，或者一场 SushiPartyDef。
var waves: Array[Array] = []
var phase := Phase.IDLE
var wave := 0

var _gap := 0


func add_door(at: Vector3, inward: Vector3, width: float, height := 3.0, thickness := 0.4) -> Door:
	var door := Door.new()
	door.at = at
	door.inward = inward
	door.width = width
	door.blocker = StaticBody3D.new()
	door.blocker.collision_layer = 0
	door.blocker.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, height, thickness)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	door.blocker.add_child(collider)
	add_child(door.blocker)
	door.blocker.global_transform = Transform3D(Basis.looking_at(inward), at + Vector3.UP * height * 0.5)
	doors.append(door)
	return door


func locked() -> bool:
	return phase == Phase.FIGHT


func contains(at: Vector3, depth := 0.0) -> bool:
	if not Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), floor_shape):
		return false
	if depth <= 0.0:
		return true
	for door in doors:
		var away := at - door.at
		if absf(away.dot(door.inward.cross(Vector3.UP))) < door.width * 0.5 + 0.5 and away.dot(door.inward) < depth:
			return false
	return true


## 开战：把所有人带进来，再关门，再放第一波。
func open_fight(battle: Battle) -> void:
	phase = Phase.FIGHT
	wave = 0
	_gap = WAVE_GAP
	_gather(battle)
	# 上一间房带来的状态不跟进这一间。
	for fighter in battle.fighters:
		fighter.statuses.clear()
	_set_blocked(true)
	battle.note(&"room_locked", {"room": self})


func step(battle: Battle) -> void:
	if phase != Phase.FIGHT:
		return
	if battle.enemies_left() > 0:
		return
	_gap -= 1
	if _gap > 0:
		return
	if wave >= waves.size():
		phase = Phase.CLEARED
		_set_blocked(false)
		battle.note(&"room_cleared", {"room": self})
		return
	for index in waves[wave].size():
		var def: Resource = waves[wave][index]
		if def is PartyDef:
			# 几只算一个首领的，谁先上、谁补位由它自己安排。
			battle.open_encounter(def, floor_shape, _foe_spot)
		else:
			var foe := battle.add_foe(def, _foe_spot(battle, def.radius))
			wave_member.emit(foe, wave, index)
	wave += 1
	_gap = WAVE_GAP


func restore() -> void:
	phase = Phase.IDLE
	wave = 0
	_set_blocked(false)


func _set_blocked(blocked: bool) -> void:
	for door in doors:
		door.blocker.collision_layer = Battle.WALL if blocked else 0


# --- 带人进房 -----------------------------------------------------------

func _gather(battle: Battle) -> void:
	var taken: Array[Vector3] = []
	var strays: Array[Fighter] = []
	for fighter in battle.fighters:
		# 已经站稳在房里的人原地不动；还压着门线的也要往里带，免得被门夹住。
		if contains(fighter.global_position, ENTER_DEPTH) and spot_is_clear(fighter.global_position, fighter.radius()):
			taken.append(fighter.global_position)
		else:
			strays.append(fighter)
	for fighter in strays:
		var to := _arrival(fighter, taken)
		taken.append(to)
		var from := fighter.global_position
		fighter.relocate(to, ARRIVE_SAFE)
		battle.note(&"pulled", {"fighter": fighter, "from": from, "to": to})


## 从离他最近的门往里找落脚点：先正中，再两侧，再更深。
func _arrival(fighter: Fighter, taken: Array[Vector3]) -> Vector3:
	var from := fighter.global_position
	var ordered := doors.duplicate()
	ordered.sort_custom(func(a: Door, b: Door) -> bool: return a.at.distance_squared_to(from) < b.at.distance_squared_to(from))
	for door: Door in ordered:
		var sideways := door.inward.cross(Vector3.UP)
		for row in 5:
			for column: float in [0.0, 1.0, -1.0, 2.0, -2.0, 3.0, -3.0]:
				var at := door.at + door.inward * (ARRIVE_DEPTH + row * 0.9) + sideways * column * 0.9
				at.y = 0.0
				if contains(at, ENTER_DEPTH) and spot_is_clear(at, fighter.radius()) and _apart(at, taken, 0.75):
					return at
	push_error("Room %s has no free arrival spot." % id)
	return from


func _apart(at: Vector3, taken: Array[Vector3], gap: float) -> bool:
	for other in taken:
		if at.distance_to(other) < gap:
			return false
	return true


## 用真实碰撞体查询，确认落点没有压在墙或摆设里。
func spot_is_clear(at: Vector3, body_radius: float) -> bool:
	var shape := CylinderShape3D.new()
	shape.radius = body_radius + 0.06
	shape.height = 1.2
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = at + Vector3.UP * 0.8
	query.collision_mask = Battle.WALL
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _foe_spot(battle: Battle, body_radius: float) -> Vector3:
	var bounds := Rect2(floor_shape[0], Vector2.ZERO)
	for p in floor_shape:
		bounds = bounds.expand(p)
	var best := Vector3.INF
	var best_error := INF
	for attempt in 40:
		var at := Vector3(battle.rng.randf_range(bounds.position.x, bounds.end.x), 0.0, battle.rng.randf_range(bounds.position.y, bounds.end.y))
		if not contains(at) or not spot_is_clear(at, body_radius + 0.35):
			continue
		var gap := _spawn_gap(battle, at, body_radius)
		if gap < 0.:
			continue
		# 不要太近，也不要刷在很远的屏幕外。
		if gap >= FOE_CLEARANCE and gap <= FOE_CLEARANCE * 1.7:
			return at
		var error := absf(gap - FOE_CLEARANCE)
		if best == Vector3.INF or error < best_error:
			best_error = error
			best = at
	if best != Vector3.INF:
		return best
	# 窄岸随机点全被挡住时才放宽额外墙距，不能退回世界原点或与同波敌人重叠。
	for z in range(ceili(bounds.position.y), floori(bounds.end.y) + 1):
		for x in range(ceili(bounds.position.x), floori(bounds.end.x) + 1):
			var at := Vector3(x, 0., z)
			if not contains(at):
				continue
			var gap := _spawn_gap(battle, at, body_radius)
			if gap < 0. or not spot_is_clear(at, body_radius):
				continue
			if gap >= FOE_CLEARANCE:
				return at
			if FOE_CLEARANCE - gap < best_error:
				best_error = FOE_CLEARANCE - gap
				best = at
	if best == Vector3.INF:
		push_error("Room %s has no free enemy spawn." % id)
		# 无可用地面的异常图纸仍留在本房门内，不向物理引擎传无穷坐标。
		if not doors.is_empty():
			return doors[0].at + doors[0].inward * ARRIVE_DEPTH
		return Vector3(bounds.get_center().x, 0., bounds.get_center().y)
	return best


func _spawn_gap(battle: Battle, at: Vector3, body_radius: float) -> float:
	var gap := INF
	for fighter in battle.fighters:
		var distance := at.distance_to(fighter.global_position)
		if distance < fighter.radius() + body_radius:
			return -1.
		if fighter.alive():
			gap = minf(gap, distance)
	for foe in battle.foes:
		var distance := at.distance_to(foe.global_position)
		if distance < foe.radius() + body_radius:
			return -1.
		gap = minf(gap, distance + FOE_CLEARANCE * 0.6)
	return gap
