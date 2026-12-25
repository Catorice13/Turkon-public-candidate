extends "../whitebox_room/pilot.gd"
## 会走整层地牢的自动玩家：认路、绕开摆设、开宝箱、找暗门、进下一层。打架沿用白盒房那一套。
## 只产生输入，不直接改状态。供无人值守测试和演示使用。

const Dungeon = preload("res://floors/dungeon_session.gd")
const World = preload("res://floors/floor_world.gd")
const Plan = preload("res://floors/floor_plan.gd")
const Spot = preload("res://floors/floor_spot.gd")
## 走最短路线直奔首领、走遍全图再打首领、走遍全图并从暗门折返一次。
enum Style { RUSH, TOUR, SECRET }
const CELL := 0.5
## 身体离墙留出的余量。
const BODY := 0.42


## 整层的走路网格，几名自动玩家共用一份。
class Nav:
	extends RefCounted
	var world: World
	var grid := AStarGrid2D.new()
	var _secret_shut := true

	func _init(target: World) -> void:
		world = target
		var plan := world.plan
		var box := Rect2(plan.rooms[0].bounds)
		for room in plan.rooms:
			box = box.merge(Rect2(room.bounds))
		for link in plan.links:
			for p in link.points:
				box = box.expand(p)
		box = box.grow(3.0)
		grid.region = Rect2i(Vector2i((box.position / CELL).floor()), Vector2i((box.size / CELL).ceil()))
		grid.cell_size = Vector2(CELL, CELL)
		grid.offset = Vector2(CELL, CELL) * 0.5
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()
		grid.fill_solid_region(grid.region, true)
		for room in plan.rooms:
			for rect in Plan.rects_of(room.bounds, room.cuts):
				_fill(Rect2(rect), false)
		for link in plan.links:
			for i in link.points.size() - 1:
				_fill(Rect2(Plan.lane_rect(link, i)), false)
		for group in world.sheet.walls:
			for wall in group:
				_block((wall.from + wall.to) * 0.5, Vector2(wall.from.distance_to(wall.to), 0.4), wall.from.angle_to_point(wall.to))
		for fitting in world.sheet.fittings:
			for prop in fitting.props:
				_block(prop.at, Vector2(prop.def.size.x, prop.def.size.z), -prop.turn)
		for spot in world.spots:
			_block(Vector2(spot.at.x, spot.at.z), Vector2(World.SPOT_SIZE.x, World.SPOT_SIZE.z), 0.0)
		_plugs(true)

	func refresh() -> void:
		if _secret_shut != not world.secret_open:
			_secret_shut = not world.secret_open
			_plugs(_secret_shut)

	func _plugs(shut: bool) -> void:
		var secret := world.plan.secret()
		for room: int in [secret.a, secret.b]:
			var door := secret.door(room)
			var across := door[1].orthogonal().abs() * (world.plan.door_width * 0.5 - BODY)
			var deep := door[1].abs() * 0.7
			_fill(Rect2(door[0] - across - deep, (across + deep) * 2.0), shut)

	func _fill(rect: Rect2, solid: bool) -> void:
		var low := Vector2i((rect.position / CELL).round())
		grid.fill_solid_region(Rect2i(low, Vector2i((rect.end / CELL).round()) - low), solid)

	func _block(at: Vector2, size: Vector2, turn: float) -> void:
		var half := size * 0.5 + Vector2(BODY, BODY)
		var reach := half.length()
		var low := Vector2i(((at - Vector2(reach, reach)) / CELL).floor())
		var high := Vector2i(((at + Vector2(reach, reach)) / CELL).ceil())
		for x in range(low.x, high.x + 1):
			for y in range(low.y, high.y + 1):
				var local := ((Vector2(x, y) + Vector2(0.5, 0.5)) * CELL - at).rotated(-turn).abs()
				if local.x < half.x and local.y < half.y and grid.region.has_point(Vector2i(x, y)):
					grid.set_point_solid(Vector2i(x, y), true)

	func open_cell(at: Vector2) -> Vector2i:
		var cell := Vector2i((at / CELL).floor())
		for ring in 6:
			for x in range(-ring, ring + 1):
				for y in range(-ring, ring + 1):
					var c := cell + Vector2i(x, y)
					if maxi(absi(x), absi(y)) == ring and grid.region.has_point(c) and not grid.is_point_solid(c):
						return c
		return cell

	func path(from: Vector2, to: Vector2) -> PackedVector2Array:
		return grid.get_point_path(open_cell(from), open_cell(to), true)


var style := Style.RUSH
## 0 号自动玩家。其余的人跟着他的目标走。
var lead: RefCounted
var nav: Nav
var target := -1
## 走过的路线，测试和日志里用。
var trail: Array[int] = []

var _path := PackedVector2Array()
var _path_to := Vector2.INF
var _path_age := 0
var _went_back := false


func _init(plays := Style.RUSH, follow: RefCounted = null) -> void:
	style = plays
	lead = follow


func drive(s: Session, f: Fighter, t: int) -> InputFrame:
	var world: World = s.world
	if world == null:
		return InputFrame.new()
	if lead != null:
		nav = lead.nav
	elif nav == null or nav.world != world:
		nav = Nav.new(world)
		trail.clear()
		target = -1
		_went_back = false
	if nav != null:
		nav.refresh()
	var here: int = s.room_of(f)
	if here >= 0 and (trail.is_empty() or trail[-1] != here):
		trail.append(here)
	return super.drive(s, f, t)


# --- 走路 ---------------------------------------------------------------

## 沿网格走向 goal，到了返回 true。
func _go(f: Fighter, frame: InputFrame, goal: Vector2, close := 0.35) -> bool:
	var at := Dungeon.flat(f.global_position)
	if at.distance_to(goal) <= close:
		return true
	_path_age += 1
	if _path.is_empty() or _path_to.distance_to(goal) > 0.3 or _path_age > 20:
		_path = nav.path(at, goal)
		_path_to = goal
		_path_age = 0
	# 往前看几个点，走得直一些。
	while _path.size() > 1 and at.distance_to(_path[0]) < 0.45:
		_path.remove_at(0)
	var next := _path[0] if not _path.is_empty() else goal
	if _path.size() <= 1:
		next = goal
	frame.move = World.solid(at.direction_to(next))
	return false


func _rescue(s: Session, f: Fighter, frame: InputFrame) -> bool:
	for friend in s.battle.fighters:
		if friend != f and not friend.alive() and not s.battle.clear_line(f.global_position, friend.global_position):
			_go(f, frame, Dungeon.flat(friend.global_position), 1.2)
			return true
	return super._rescue(s, f, frame)


func _fight(s: Session, f: Fighter, frame: InputFrame, t: int) -> void:
	var near: Foe
	for foe in s.battle.foes:
		if not foe.def.practice and (near == null or f.global_position.distance_squared_to(foe.global_position) < f.global_position.distance_squared_to(near.global_position)):
			near = foe
	if near != null and not s.battle.clear_line(f.global_position, near.global_position):
		_go(f, frame, Dungeon.flat(near.global_position), 1.2)
		return
	super._fight(s, f, frame, t)


func _walk(s: Session, f: Fighter, frame: InputFrame) -> void:
	var world: World = s.world
	var plan := world.plan
	if lead != null:
		target = lead.target
		if target < 0:
			return
		var first := s.battle.fighters[0]
		# 落得太远就先跟上，不各走各的路，免得互相被出屏限制拽住。
		if s.room_of(first) >= 0 and f.global_position.distance_to(first.global_position) > 5.0:
			target = s.room_of(first)
			if target == s.room_of(f):
				_go(f, frame, Dungeon.flat(first.global_position), 1.5)
				return
		# 后面的人慢半步，不叠在一起。
		if not s.exit_open and s.room_of(f) == s.room_of(first) and f.global_position.distance_to(first.global_position) < 1.2:
			return
	else:
		target = _choose(s, f)
		for friend in s.battle.fighters:
			if friend.global_position.distance_to(f.global_position) > 11.0:
				return
	var here: int = s.room_of(f)
	if here == target:
		_settle_in(s, f, frame)
		return
	var link: Plan.Link
	var to := target
	if here >= 0:
		var way := plan.route(here, target, world.secret_open)
		if way.is_empty():
			return
		link = way[0]
		to = link.other(here)
	else:
		var i: int = s.link_of(f)
		if i < 0:
			return
		link = plan.links[i]
		to = link.b
		# 走廊里往离目标近的一头走。过了单向门的界线就只能往前。
		if link.way != Plan.Way.ONE_WAY or s.past_line(f) <= 0.0:
			var ahead := plan.orders(link.b, world.secret_open)[target]
			var back := plan.orders(link.a, world.secret_open)[target]
			if ahead == 0 or (back > 0 and back < ahead):
				to = link.a
	var door := link.door(to)
	_go(f, frame, door[0] + door[1] * 1.8, 0.2)


## 先去还没去过、又走得到的最近一间；都去过了就去首领房。
func _choose(s: Session, f: Fighter) -> int:
	var world: World = s.world
	var plan := world.plan
	var here: int = s.room_of(f)
	if here < 0:
		return target if target >= 0 else plan.start
	# 进了战斗房就先打完，正在用的东西先用完。
	var arena: BattleRoom = world.battle_rooms.get(here)
	if arena != null and arena.phase == BattleRoom.Phase.IDLE:
		return here
	if style != Style.RUSH:
		for spot in world.spots:
			if spot.index == here and not spot.used:
				return here
	if style == Style.RUSH or s.exit_open:
		return plan.boss
	var plot := plan.rooms[here].plot
	if style == Style.SECRET and plot == 1 and not _went_back:
		# 到了第二地块先去砸开暗门，走回第一地块一趟。
		var secret := plan.secret()
		if not world.secret_open:
			return secret.b
		return secret.a
	if plot == 0 and style == Style.SECRET and world.secret_open:
		_went_back = true
	var orders := plan.orders(here, world.secret_open)
	var best := -1
	for room in plan.rooms:
		if room.index == plan.boss or s.seen_rooms.has(room.index) or orders[room.index] == 0:
			continue
		# 单向门回不了头，先把这一侧走完。
		var cost := orders[room.index] + (100 if room.plot != plot else 0)
		if best < 0 or cost < orders[best] + (100 if plan.rooms[best].plot != plot else 0):
			best = room.index
	return best if best >= 0 else plan.boss


func _settle_in(s: Session, f: Fighter, frame: InputFrame) -> void:
	var world: World = s.world
	if s.exit_open and target == world.plan.boss:
		_go(f, frame, Dungeon.flat(world.exit_at) + Vector2(0.8, 0.0).rotated(f.slot * PI * 0.5), 0.3)
		return
	var arena: BattleRoom = world.battle_rooms.get(target)
	if arena != null and arena.phase == BattleRoom.Phase.IDLE:
		_go(f, frame, world.sheet.fittings[target].center)
		return
	if f.slot > 0:
		return
	for spot in world.spots:
		if spot.index == target and not spot.used:
			if _go(f, frame, Dungeon.flat(spot.at) + Dungeon.flat(spot.at).direction_to(Dungeon.flat(f.global_position)) * 1.4, 0.3) or f.global_position.distance_to(spot.at) < 1.6:
				frame.move = Vector3.ZERO
				frame.interact_held = true
			return
	if style == Style.SECRET and not world.secret_open:
		for i in world.secret_spots.size():
			var door := world.plan.secret().door([world.plan.secret().a, world.plan.secret().b][i])
			if world.plan.room_at(door[0] + door[1]) == target and _go(f, frame, door[0] + door[1] * 1.3, 0.3):
				frame.aim = World.solid(-door[1])
				frame.attack = Engine.get_physics_frames() % 20 == 0
				return
	# 房间已经走到，等 _choose 换下一个目标。
