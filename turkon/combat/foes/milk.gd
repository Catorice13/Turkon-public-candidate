extends "../foe.gd"

const LOCK := 18


func _attack() -> Vector3:
	var strike := run.def.strikes[0]
	if run.clock < strike.open_tick - LOCK:
		track(3.8)
	elif run.clock >= strike.open_tick and run.clock < strike.close_tick:
		track(deg_to_rad(strike.beam.turn_deg))
	run.advance(battle)
	if run.finished():
		recover()
	return Vector3.ZERO
