extends RefCounted
## One floor's claims. The wallet belongs to the run, not to this floor or its meshes.
const Piles = preload("../rewards/mint/piles.gd")
const Props = preload("../room_props/prop_world.gd")
const Dungeon = preload("res://floors/dungeon_session.gd")
const Battle = Dungeon.Battle
const World = Dungeon.World
const Spot = Dungeon.Spot
const Arena = Dungeon.BattleRoom
const Encounters = preload("encounters.gd")
const FLIGHT := 20
const REACH := 1.05

signal chest_placed(spot: Spot)
signal chest_opened(spot: Spot)
signal launched(flight: Flight)
signal landed(flight: Flight, piece: Piles.Piece)
signal removed(piece: Piles.Piece, to: Vector3)

class Chest extends Spot:
	var battle: Battle

	func near(fighter: Fighter) -> bool:
		return super.near(fighter) and battle.clear_line(fighter.global_position, at)


class Flight:
	var room: int
	var owner: int
	var start: Vector3
	var end: Vector3
	var born: int


var wallet: Piles.Wallet
var fields := {}
var chests := {}
var flights: Array[Flight] = []
var _session: Dungeon
var _world: Props
var _battle: Battle
var _enemies := {}
var _parts := {}
var _opened := {}
var _last_tick := -1


func _init(session: Dungeon, funds: Piles.Wallet) -> void:
	_session = session
	_world = session.world
	_battle = session.battle
	wallet = funds
	_world.piece_broken.connect(_broken)
	for room in _world.plan.rooms:
		if room.kind != Dungeon.Plan.Kind.FIGHT:
			continue
		var index := room.index
		var arena: Arena = _world.battle_rooms[index]
		arena.wave_member.connect(_register.bind(index))
		var serial := 0
		for group in _world.sheet.fittings[index].props:
			if not _world.parts.has(group):
				continue
			for piece in _world.parts[group]:
				_parts[piece] = Vector2i(index, serial)
				serial += 1
	_project(false)


static func enemy_amount(id: StringName, roll: int) -> int:
	var tier := Encounters.tier(id)
	if tier == 1:
		return 0 if roll < 8000 else (1 if roll < 9800 else 2)
	if tier == 2:
		return 0 if roll < 7500 else (1 if roll < 9750 else 2)
	return 0


static func chest_amount(roll: int) -> int:
	if roll < 2000:
		return 3
	if roll < 6300:
		return 4
	return 5 if roll < 9000 else 7


func _roll(room: int, source: StringName, ordinal: Variant) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_world.plan.seed_used, _session.depth, room, source, ordinal])
	return rng.randi_range(0, 9999)


func _register(foe: Battle.Foe, wave: int, member: int, room: int) -> void:
	if not foe.def.practice and foe.def.rank == Battle.FoeDef.Rank.NORMAL:
		_enemies[foe.get_instance_id()] = Vector3i(room, wave, member)


func _down(event: Dictionary) -> void:
	var key: int = event.foe.get_instance_id()
	if not _enemies.has(key):
		return
	var seat: Vector3i = _enemies[key]
	_enemies.erase(key)
	var roll := _roll(seat.x, &"enemy", Vector2i(seat.y, seat.z))
	scatter(seat.x, event.at, enemy_amount(event.foe.def.id, roll))


func _broken(piece: Props.Piece, breaker: int) -> void:
	if not _parts.has(piece) or breaker < 0 or breaker >= wallet.break_bonus_bp.size():
		return
	var key: Vector2i = _parts[piece]
	_parts.erase(piece)
	if _roll(key.x, &"fragile", key.y) < clampi(1500 + wallet.break_bonus_bp[breaker], 0, 10000):
		scatter(key.x, piece.center, 1)


func _clear(arena: Arena) -> void:
	var index: int = _world.battle_rooms.find_key(arena)
	if chests.has(index) or _world.plan.rooms[index].kind != Dungeon.Plan.Kind.FIGHT:
		return
	var at := _chest_site(arena)
	var chest := Chest.new(&"chest", at, index)
	chest.battle = _battle
	chests[index] = chest
	_world.spots.append(chest)
	chest_placed.emit(chest)


func _chest_site(arena: Arena) -> Vector3:
	# Stay on the victor's bank, within the camera, even if the room center is water.
	var hero := _battle.living()[0]
	var from := hero.global_position
	var direction := Battle.PartyFrame.right()
	for radius: float in [2.6, 1.6, 3.4, 1.]:
		for turn in [1, 0, 2, -1, -2, 3, 4, 5, 6, -3, -4, -5]:
			var to := from + direction.rotated(Vector3.UP, turn * PI / 6.) * radius
			if arena.contains(to, 1.) and _battle.clear_line(from, to) and arena.spot_is_clear(to, .74):
				return to
	return from


func _open(spot: Spot, fighter: Battle.Fighter) -> void:
	if not spot.used or _opened.has(spot):
		return
	_opened[spot] = true
	if spot is Chest:
		chest_opened.emit(spot)
	# The old reward-room chest has a solid collider. Land on the opener's side.
	var at := spot.at if spot is Chest else fighter.global_position
	scatter(spot.index, at, chest_amount(_roll(spot.index, &"chest", 0)), Piles.SHARED, spot.at + Vector3.UP)


func scatter(room: int, at: Vector3, amount: int, owner := Piles.SHARED, origin := Vector3.INF) -> void:
	if amount <= 0:
		return
	if not fields.has(room):
		var field := Piles.new()
		field.clear_path = _clear_path
		fields[room] = field
	var arena: Arena = _world.battle_rooms.get(room)
	for i in amount:
		var flight := Flight.new()
		flight.room = room
		flight.owner = owner
		flight.born = _battle.ticks
		flight.start = at + Vector3.UP * .43 if origin == Vector3.INF else origin
		flight.end = at
		# The seventh lands in the middle, within merging distance of the ring.
		if i != Piles.LOOSE_LIMIT:
			var way := Battle.PartyFrame.right().rotated(Vector3.UP, TAU * i / mini(6, amount) + .43)
			for radius: float in [.92, .57, .32]:
				var to := at + way * (radius if amount > 2 else radius * .58)
				if _world.plan.room_at(Dungeon.flat(to)) != room or not _battle.clear_line(at, to):
					continue
				if arena and not arena.spot_is_clear(to, .24):
					continue
				flight.end = to
				break
		flights.append(flight)
		launched.emit(flight)


func _clear_path(a: Vector2, b: Vector2) -> bool:
	return _battle.clear_line(World.solid(a), World.solid(b))


func _land(flight: Flight) -> void:
	var field: Piles = fields[flight.room]
	var before := field.pieces.duplicate()
	var piece := field.drop(Dungeon.flat(flight.end), flight.owner)
	for old in before:
		if not field.pieces.has(old):
			removed.emit(old, flight.end + Vector3.UP * .32)
	landed.emit(flight, piece)


func _collect(fighter: Battle.Fighter) -> void:
	var field: Piles = fields.get(_session.room_of(fighter))
	if not field or field.pieces.is_empty() or not fighter.alive():
		return
	var here := Dungeon.flat(fighter.global_position)
	for i in range(field.pieces.size() - 1, -1, -1):
		var piece := field.pieces[i]
		if here.distance_squared_to(piece.at) <= REACH * REACH and _clear_path(here, piece.at):
			if field.take(piece, fighter.slot, wallet):
				removed.emit(piece, fighter.global_position + Vector3.UP * .84)


func _project(show_pickups: bool) -> void:
	for fighter in _battle.fighters:
		var balance := wallet.balance(fighter.slot)
		if show_pickups and balance > fighter.gold:
			_battle.note(&"gold", {"fighter": fighter, "amount": balance - fighter.gold, "at": fighter.global_position})
		fighter.gold = balance


func step() -> void:
	if _last_tick == _battle.ticks or _session.wiped_ticks >= 0 or _session.left:
		return
	_last_tick = _battle.ticks
	for event in _battle.events:
		match event.kind:
			&"foe_down":
				_down(event)
			&"room_cleared":
				_clear(event.room)
			&"spot_used":
				if event.spot.kind == &"chest":
					_open(event.spot, event.fighter)
			&"gold":
				# Legacy trigger pays the fighter directly. Import the receipt once,
				# then replace that integer with the wallet projection below.
				var prior := wallet.balance(event.fighter.slot)
				wallet.credit(event.fighter.slot, event.amount)
				event.amount = wallet.balance(event.fighter.slot) - prior
	_project(false)
	for fighter in _battle.fighters:
		_collect(fighter)
	_project(true)
	while not flights.is_empty() and _battle.ticks - flights[0].born >= FLIGHT:
		_land(flights.pop_front())
