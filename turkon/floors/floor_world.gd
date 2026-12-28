extends Node3D
## 一层的实体：墙和摆设的碰撞、战斗房、单向门、暗门、互动点。只有规则需要的东西，外观由主题另搭。
## 图纸算好后，按 jobs() 一小块一小块搭起来，不会让过场动画停住。

const Battle = preload("res://combat/battle.gd")
const BattleRoom = preload("res://rooms/battle_room.gd")
const Blueprint = preload("floor_blueprint.gd")
const Plan = preload("floor_plan.gd")
const Walls = preload("floor_walls.gd")
const Spot = preload("floor_spot.gd")
## 碰撞墙统一这么高，弹丸不会从矮墙上飞过去。
const TALL := 3.0
## 单向门的挡板单独占一层：过了线的人才会被它挡住，见 dungeon_session.gd。
const ONE_WAY_LAYER := 8
const SPOT_SIZE := Vector3(1.3, 1.0, 1.0)
const SPOTS := {Plan.Kind.REST: &"stove", Plan.Kind.REWARD: &"chest", Plan.Kind.EVENT: &"shrine"}

var sheet: Blueprint
var plan: Plan
var rooms: Array[BattleRoom] = []
## 房间编号 → 战斗房。非战斗房不在里面。
var battle_rooms := {}
var spots: Array[Spot] = []
var secret_spots: Array[Spot] = []
var secret_open := false
var start_points: Array[Vector3] = []
var dummy_at := Vector3.ZERO
## 首领房打完后，下一层的入口开在这里。
var exit_at := Vector3.ZERO

var _plugs: Array[StaticBody3D] = []


static func solid(p: Vector2) -> Vector3:
	return Vector3(p.x, 0.0, p.y)


## 搭建步骤：[名称, 要做的事]。节点要先放进场景树再执行。
func jobs(from: Blueprint) -> Array[Array]:
	sheet = from
	plan = from.plan
	var out: Array[Array] = []
	for i in from.walls.size():
		out.append(["墙 %d" % (i + 1), _raise.bind(i)])
	for room in plan.rooms:
		out.append(["房间 %d" % (room.index + 1), _fit.bind(room)])
	out.append(["单向门和暗门", _fit_passages])
	return out


func boss_room() -> BattleRoom:
	return battle_rooms.get(plan.boss)


## 首领房的 BattleRoom.id 之类用这个名字，日志里和小地图上对得上。
static func room_id(index: int) -> StringName:
	return StringName("%d" % (index + 1))


func _raise(i: int) -> void:
	var body := _body()
	for wall: Walls.Wall in sheet.walls[i]:
		var along := wall.from.direction_to(wall.to)
		_box(body, solid((wall.from + wall.to) * 0.5) + Vector3.UP * TALL * 0.5, Vector3(wall.from.distance_to(wall.to), TALL, Walls.THICK), atan2(-along.y, along.x))
	if i < plan.rooms.size():
		for prop in sheet.fittings[i].props:
			_box(body, solid(prop.at) + Vector3.UP * prop.def.size.y * 0.5, prop.def.size, prop.turn)


func _fit(room: Plan.Room) -> void:
	var fitting := sheet.fittings[room.index]
	if SPOTS.has(room.kind):
		var spot := Spot.new(SPOTS[room.kind], solid(fitting.center), room.index)
		spots.append(spot)
		_box(_body(), spot.at + Vector3.UP * SPOT_SIZE.y * 0.5, SPOT_SIZE, 0.0)
	if room.kind == Plan.Kind.REST:
		for at in fitting.starts:
			start_points.append(solid(at))
		dummy_at = solid(fitting.dummy)
	if fitting.encounter == null:
		return
	var arena := BattleRoom.new()
	arena.id = room_id(room.index)
	arena.floor_shape = room.outline
	for wave in fitting.encounter.waves:
		arena.waves.append(wave.foes)
	add_child(arena)
	rooms.append(arena)
	battle_rooms[room.index] = arena
	for i in room.links:
		var door := plan.links[i].door(room.index)
		arena.add_door(door_at(door), solid(door[1]), plan.door_width, TALL, Walls.THICK)
	if room.index == plan.boss:
		exit_at = solid(fitting.center)


## 门洞中心，落在墙厚的正中。
static func door_at(door: Array[Vector2]) -> Vector3:
	return solid(door[0] - door[1] * Walls.THICK * 0.5)


func _fit_passages() -> void:
	var pass_way := plan.one_way()
	var line := pass_way.along(one_way_line())
	var bar := _body()
	bar.collision_layer = ONE_WAY_LAYER
	_box(bar, solid(line[0]) + Vector3.UP * TALL * 0.5, Vector3(pass_way.width, TALL, Walls.THICK), atan2(line[1].x, line[1].y))
	var secret := plan.secret()
	for room: int in [secret.a, secret.b]:
		var door := secret.door(room)
		var plug := _body()
		_box(plug, door_at(door) + Vector3.UP * TALL * 0.5, Vector3(plan.door_width, TALL, Walls.THICK), atan2(door[1].x, door[1].y))
		_plugs.append(plug)
		# Both ends block travel, but discovery belongs to the second plot only.
		if plan.rooms[room].plot == 1:
			secret_spots.append(Spot.new(&"secret", door_at(door) + solid(door[1]) * 0.5, secret.index))


## 单向门的界线在走廊里多远处：第一段直路的正中，过了线还要走一截才到下一间。
func one_way_line() -> float:
	var points := plan.one_way().points
	return points[0].distance_to(points[1]) * 0.5


func open_secret() -> void:
	secret_open = true
	for plug in _plugs:
		plug.collision_layer = 0
	for spot in secret_spots:
		spot.used = true


## 全员倒下后重来：这一层回到刚进来的样子。
func restore() -> void:
	secret_open = false
	for plug in _plugs:
		plug.collision_layer = Battle.WALL
	for spot in spots + secret_spots:
		spot.restore()


func _body() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Battle.WALL
	body.collision_mask = 0
	add_child(body)
	return body


func _box(body: StaticBody3D, at: Vector3, size: Vector3, turn: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = Transform3D(Basis(Vector3.UP, turn), at)
	body.add_child(collider)
