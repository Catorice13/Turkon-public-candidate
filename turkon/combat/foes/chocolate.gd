extends "../foe.gd"


func on_down() -> void:
	var options: Array = battle.living()
	if options.is_empty():
		return
	var first: Node3D = battle.nearest_fighter(global_position)
	options.erase(first)
	var second: Node3D = first if options.is_empty() else options[0]
	for i in 2:
		var side := facing.cross(Vector3.UP) * (-1.0 if i == 0 else 1.0)
		var from: Vector3 = battle._muzzle(global_position, side, 0.42)
		var way := from.direction_to((first if i == 0 else second).global_position)
		var ghost = battle._launch(def.death_shot, team, from, facing if way.is_zero_approx() else way)
		ghost.source = &"charge"
		ghost.action_id = ghost.id
