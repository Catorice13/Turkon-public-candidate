extends "../foe.gd"

const TURN := 1.9


func _attack() -> Vector3:
	if run.clock < run.def.last_close():
		track(TURN)
	run.advance(battle)
	if run.finished():
		recover()
	return Vector3.ZERO
