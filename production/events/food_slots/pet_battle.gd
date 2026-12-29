extends "../event_battle.gd"
## Standalone prize sandbox only. A trial never grants a pet or changes targeting.
const Pet = preload("pet.gd")


func nearest_fighter(from: Vector3) -> Fighter:
	var best := super.nearest_fighter(from)
	for pet: Pet in activity.pets.values():
		if pet.alive() and (best == null or from.distance_to(pet.global_position) < from.distance_to(best.global_position)):
			best = pet
	return best


func _targets(team: StringName) -> Array:
	var targets := super._targets(team)
	if team != &"crew":
		_append_pets(targets)
	return targets


func _append_pets(targets: Array) -> void:
	for pet: Pet in activity.pets.values():
		if pet.alive():
			targets.append(pet)


func _grid(bodies: Array) -> Dictionary:
	if bodies.is_same_typed(fighters):
		bodies = bodies.duplicate()
		_append_pets(bodies)
	return super._grid(bodies)


func contact(run: AttackRun, index: int) -> void:
	super.contact(run,index)
	# Spin uses sustained contact, not _targets(). Keep its per-victim clock.
	var strike := run.def.strikes[index]
	var at := run.owner.global_position
	for pet: Pet in activity.pets.values():
		var record: Vector2i = run.struck[index].get(pet,Vector2i.ZERO)
		var close := pet.alive() and at.distance_to(pet.global_position) <= strike.reach+pet.radius()
		record.x = record.x+1 if close and clear_line(at,pet.global_position) else 0
		if record.x >= strike.contact_ticks and ticks >= record.y:
			if deal(pet,at,strike.damage,0,0,{}):
				record.y = ticks+strike.every_ticks
		run.struck[index][pet] = record


func deal(target: Node3D, from: Vector3, amount: float, knockback: float, poise: float, info: Dictionary) -> bool:
	if target is Pet:
		return target.hurt(amount,Vector3.ZERO,knockback,poise,info)
	return super.deal(target,from,amount,knockback,poise,info)
