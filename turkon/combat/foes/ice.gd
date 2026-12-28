extends "../foe.gd"

const NEAR := 2.55
const TRAIL := 300
const DRIFT := 3.1
var landing := Vector3.ZERO
var drift := Vector3.ZERO
var _expanded := false


func choose_attack(distance: float) -> AttackRun.ActionDef:
	landing = target.global_position
	drift = facing
	return def.attacks[1 if distance <= NEAR else 0]


func armored() -> bool:
	return run != null and run.def == def.attacks[1] and run.clock <= run.def.last_close()


func radius() -> float:
	return def.attacks[1].strikes[0].reach if _expanded else def.radius


func contact_active() -> bool:
	return _expanded


func freeze() -> void:
	super()
	if frozen > 0:
		_expand(false)


func _expand(active: bool) -> void:
	if active == _expanded:
		return
	_expanded = active
	var shape: CapsuleShape3D = get_child(0).shape
	shape.height = radius() * 2.0 + 0.05
	shape.radius = radius()
	get_child(0).position.y = shape.height * 0.5 + 0.02


func _attack() -> Vector3:
	if run.def == def.attacks[0]:
		if run.clock < run.def.first_open() * 0.6 and target != null:
			landing = target.global_position
		return super()
	run.advance(battle)
	var s := run.def.strikes[0]
	var active := run.clock >= s.open_tick and run.clock <= s.close_tick
	_expand(active)
	if active:
		track(2.2)
		drift = drift.move_toward(facing, DT * 0.92).normalized()
		return drift * DRIFT * DT
	if run.finished():
		recover()
		return Vector3.ZERO
	return facing * run.lunge_step()


func step() -> void:
	super()
	if not alive() or not _expanded:
		return
	for i in get_slide_collision_count():
		var normal := get_slide_collision(i).get_normal().slide(Vector3.UP).normalized()
		if drift.dot(normal) < 0:
			drift = drift.bounce(normal)
	battle.contact(run, 0)
	battle.stain(global_position, radius(), TRAIL, def.attacks[0].strikes[0].shot.slide_speed)
