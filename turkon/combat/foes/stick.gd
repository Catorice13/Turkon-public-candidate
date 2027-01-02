extends "../foe.gd"


func _attack() -> Vector3:
	var left := run.def.first_open() - run.clock
	if left > 1:
		track(3.0)
	run.advance(battle)
	if left == 1:
		battle.note(&"blast", {"at": global_position, "radius": run.def.strikes[0].reach, "by": def.id, "faint": false})
	if run.finished():
		recover()
	if left > 1 and target != null and global_position.distance_to(target.global_position) > 0.85:
		return facing * def.speed * DT
	return Vector3.ZERO
