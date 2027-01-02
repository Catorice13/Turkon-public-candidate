extends "res://floors/floor_world.gd"
## 仅用于两间生产样板。碰撞和破碎状态随本层重置，不改图纸或其他房间的战斗目标。
const Fragile = preload("fragile.gd")
const Path = preload("res://combat/weapon_path.gd")
signal melee_contact(at: Vector3, power: float)
signal piece_broken(piece: Piece, breaker: int)
signal props_restored

class Piece:
	var shape: CollisionShape3D
	var broken_at := -1
	var center: Vector3
	var radius: float
	var impulse := Vector3.ZERO
	var contact := Vector3.ZERO
	var power := 1.0

var parts := {}
var _building := {}


func _raise(i: int) -> void:
	if i < plan.rooms.size():
		for prop in sheet.fittings[i].props:
			if prop is Fragile:
				_building[prop.at] = prop
	super._raise(i)
	_building.clear()


func _box(body: StaticBody3D, at: Vector3, size: Vector3, turn: float) -> void:
	var group: Fragile = _building.get(Vector2(at.x, at.z))
	if group == null or size != group.def.size:
		super._box(body, at, size, turn)
		return
	var pieces: Array[Piece] = []
	size.x /= group.count
	for i in group.count:
		var offset := Vector3.RIGHT.rotated(Vector3.UP, turn) * size.x * (i - (group.count - 1) * 0.5)
		super._box(body, at + offset, size, turn)
		var piece := Piece.new()
		piece.shape = body.get_child(-1)
		piece.center = solid(group.at) + offset
		piece.radius = minf(size.x, size.z) * 0.5
		pieces.append(piece)
	parts[group] = pieces


func restore() -> void:
	super.restore()
	for group: Array in parts.values():
		for piece: Piece in group:
			piece.broken_at = -1
			piece.shape.disabled = false
	props_restored.emit()


func resolve_props(battle: Battle) -> void:
	if parts.is_empty():
		return
	# 弹丸和光束沿用战斗的首个挡点。寿命耗尽、打中敌人和敌方射击均不算。
	for event in battle.events:
		if event.kind == &"shot_end" and not event.hit and event.shot.team == &"crew":
			var shot: Battle.Shot = event.shot
			var end := shot.at + shot.flight.normalized() * shot.def.radius
			_impact(end, shot.flight.normalized(), battle.ticks, shot.owner)
		elif event.kind == &"wall_bounce" and event.shot.team == &"crew":
			# 折回去之前也结实撞了一下。
			_impact(event.wall, event.way, battle.ticks, event.shot.owner)
	for beam in battle.beams:
		if beam.blocked and beam.run.owner.team == &"crew":
			_impact(beam.to, beam.from.direction_to(beam.to), battle.ticks, beam.run.owner)
	for fighter in battle.living():
		var run := fighter.run
		if run == null or not run.committed:
			continue
		for strike in run.def.strikes:
			if strike.beam != null or strike.shape == Battle.StrikeDef.Shape.SHOT:
				continue
			if run.clock < strike.open_tick or run.clock > strike.close_tick:
				continue
			var origin := fighter.global_position
			var a := Path.phase(strike, run.clock - 1)
			var b := Path.phase(strike, run.clock)
			for group: Array in parts.values():
				for piece: Piece in group:
					if piece.broken_at >= 0 or not Path.touches(origin, fighter.facing, strike, a, b, piece.center, piece.radius):
						continue
					var hit := battle._wall_hit(origin + Battle.CHEST, piece.center + Battle.CHEST)
					if not hit.is_empty() and hit.collider.shape_owner_get_owner(hit.collider.shape_find_owner(hit.shape)) == piece.shape:
						var push := origin.direction_to(piece.center)
						if strike.shape == Battle.StrikeDef.Shape.ARC or strike.shape == Battle.StrikeDef.Shape.RING:
							push = (push + Vector3.UP.cross(push) * strike.side * 0.58).normalized()
						_break(piece, battle.ticks, push, hit.position, clampf(run.power, 1.0, 1.55), fighter)
						melee_contact.emit(piece.contact, piece.power)


func _impact(point: Vector3, heading: Vector3, tick: int, source: Node3D = null) -> void:
	for group: Array in parts.values():
		for piece: Piece in group:
			if piece.broken_at >= 0:
				continue
			var local := piece.shape.transform.affine_inverse() * (point + Battle.CHEST)
			var half: Vector3 = piece.shape.shape.size * 0.5
			if absf(maxf(absf(local.x) - half.x, absf(local.z) - half.z)) < 0.002:
				_break(piece, tick, heading, point + Battle.CHEST, 0.85, source)
				return


func _break(piece: Piece, tick: int, heading: Vector3, point: Vector3, force: float, source: Node3D = null) -> void:
	if piece.broken_at >= 0:
		return
	piece.impulse = heading
	piece.contact = point
	piece.power = force
	piece.broken_at = tick
	piece.shape.disabled = true
	piece_broken.emit(piece, source.slot if source is Battle.Fighter else -1)
