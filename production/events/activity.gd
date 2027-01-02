extends Node3D
## Rules and local collision only. Standalone tests own a host; the journey lends its host.
const Host = preload("event_battle.gd")
const Fighter = Host.Fighter
const Foe = Host.Foe
const FoeDef = Host.FoeDef
const PartyFrame = Host.PartyFrame
const InputFrame = Host.InputFrame
const AttackRun = Host.AttackRun
const StrikeDef = Host.StrikeDef
const WeaponPath = Host.WeaponPath
const DT = Host.DT
const WALL = Host.WALL
var battle: Host
var standalone := false
var originals := {}
var _actions := {}
var fighters: Array[Fighter]:
	get: return battle.fighters
var foes: Array[Foe]:
	get: return battle.foes
var shots: Array[Host.Shot]:
	get: return battle.shots
var events: Array[Dictionary]:
	get: return battle.events
var triggers: Host.TriggerHub:
	get: return battle.triggers
var ticks: int:
	get: return battle.ticks


func _init(host: Host = null) -> void:
	standalone = host == null
	battle = _preview_host() if standalone else host
	if standalone:
		add_child(battle)
	battle.activity = self


func _preview_host() -> Host:
	return Host.new()


func add_fighter(f: Fighter, at: Vector3) -> void:
	battle.add_fighter(f, at)


func add_foe(def: FoeDef, at: Vector3) -> Foe:
	return battle.add_foe(def, at)


func living() -> Array[Fighter]:
	return battle.living()


func enemies_left() -> int:
	return battle.enemies_left()


func note(kind: StringName, data := {}) -> void:
	battle.note(kind, data)


func step(frames: Array) -> void:
	battle.step(frames)
	if not _actions.is_empty():
		var active := {}
		for f in fighters:
			if f.run:
				active[f.run.id] = true
		for id in originals.keys():
			var shot: Host.Shot = originals[id]
			if shot.over or shot not in shots:
				originals.erase(id)
			else:
				active[shot.action_id] = true
		for id in _actions.keys():
			if not active.has(id):
				_actions.erase(id)


func travel(body: CharacterBody3D, motion: Vector3) -> void:
	battle.move_body(body, motion)


func accepts_input(_owner: Fighter) -> bool:
	return false


func register_attack(run: AttackRun) -> void:
	var hero := run.owner as Fighter
	if not hero or not hero in fighters or not hero.alive() or hero.run != run or not run.committed \
			or not hero.weapon or run.weapon_id != hero.weapon.id or not run.deed \
			or run.deed.weapon != run.weapon_id or triggers.cause or not accepts_input(hero):
		return
	var recipe := hero.weapon.recipe()
	if run.kind == &"charge" and run.def.origin() == recipe.charge:
		_actions[run.id] = run
	elif run.kind == &"combo" and (run.def.origin() in recipe.combo or hero.weapon.cells().any(
			func(cell): return cell.full_action == run.def.origin())):
		_actions[run.id] = run


func forget_attacks() -> void:
	originals.clear()
	_actions.clear()


func accepts(run: AttackRun) -> bool:
	return run != null and _actions.get(run.id) == run and run.owner.alive() and not triggers.cause


func direct_shot(shot: Host.Shot) -> bool:
	if not shot or shot.over or shot.cause or shot.returned or shot.team != &"crew" \
			or shot.warning > 0 or shot.def.arc_height > 0 or originals.get(shot.id) != shot:
		return false
	var run: AttackRun = _actions.get(shot.action_id)
	return accepts(run) and shot.owner == run.owner and shot.deed == run.deed and shot.weapon_id == run.weapon_id


func direct_hit(info: Dictionary) -> bool:
	var run: AttackRun = _actions.get(info.get("action", 0))
	if not accepts(run) or info.get("by", &"") != &"" or info.get("transferred", false) \
			or info.get("owner") != run.owner or info.get("deed") != run.deed \
			or info.get("weapon") != run.weapon_id or info.get("source") != run.source:
		return false
	if info.has("shot"):
		return direct_shot(originals.get(info.shot))
	var index: int = info.get("strike", -1)
	return run.owner.run == run and index >= 0 and index < run.def.strikes.size() \
			and run.def.strikes[index].place == StrikeDef.Place.FRONT


func touches(run: AttackRun, index: int, at: Vector3, radius: float) -> bool:
	var strike := run.def.strikes[index]
	var origin := run.owner.global_position
	if strike.beam:
		# A full-stack combo replaces the regular swing. Use the actual beam
		# endpoint after wall clipping, and only its damage beats.
		if battle.beams.is_empty() or (run.clock - strike.open_tick) % strike.beam.every_ticks != 0:
			return false
		var ray := battle.beams[-1]
		return ray.run == run and ray.strike == strike and battle.clear_line(origin, at) \
				and Geometry3D.get_closest_point_to_segment(at, origin, ray.to).distance_to(at) <= strike.beam.radius + radius
	if strike.shape in [StrikeDef.Shape.SHOT, StrikeDef.Shape.CONTACT]:
		return false
	return WeaponPath.touches(origin, run.owner.facing, strike, WeaponPath.phase(strike, run.clock - 1),
			WeaponPath.phase(strike, run.clock), at, radius) and battle.clear_line(origin, at)


func blade(_run: AttackRun, _index: int) -> void:
	pass


func before_shots() -> void:
	pass


func after_motion() -> void:
	pass
