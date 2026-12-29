extends "res://combat/battle.gd"
## Optional rule hooks on the party's actual battle, never a second simulation.
var activity: Node
var _firing: AttackRun


func travel(body: CharacterBody3D, motion: Vector3) -> void:
	if activity:
		activity.travel(body, motion)
	else:
		super.travel(body, motion)


func move_body(body: CharacterBody3D, motion: Vector3) -> void:
	super.travel(body, motion)


func strike(run: AttackRun, index: int) -> int:
	var hold := super.strike(run, index)
	if activity and activity.accepts(run) and run.def.strikes[index].place == StrikeDef.Place.FRONT:
		activity.blade(run, index)
	return hold


func _fire(run: AttackRun, strike_def: StrikeDef) -> void:
	# The same action can also fling secondary drops, spray backwards or
	# generate a burst. Only the weapon's primary muzzle goes through _fire.
	if activity and activity.accepts(run):
		_firing = run
	super._fire(run, strike_def)
	_firing = null


func _sign(shot: Shot, run: AttackRun) -> void:
	super._sign(shot, run)
	if _firing == run:
		activity.originals[shot.id] = shot


func _step_shots() -> void:
	if activity:
		activity.before_shots()
	super._step_shots()


func note(kind: StringName, data := {}) -> void:
	if activity and kind == &"commit":
		activity.register_attack(data.run)
	super.note(kind, data)


func _separate() -> void:
	super._separate()
	if activity:
		_reached.clear()
		activity.after_motion()
