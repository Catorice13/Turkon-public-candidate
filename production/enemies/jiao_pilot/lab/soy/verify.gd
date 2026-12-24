extends RefCounted
## Runs the ordinary trial with recorded inputs. No production behavior reads the test clock.
const Slosh = preload("res://soy/slosh.gd")
const Flight = preload("res://soy/flight.gd")
const Impact = preload("res://impact.gd")
var room: Node3D
var step := 0
var checks: Array[Dictionary] = []
var initial_axis := Vector3.ZERO
var lock_step := 0
var launch_step := 0
var locked_origin := Vector3.ZERO
var locked_axis := Vector3.ZERO
var locked_warning := Transform3D.IDENTITY
var hero_start := Vector3.ZERO
var shoved_position := Vector3.ZERO
var shoved_axis := Vector3.ZERO
var shoved_action := 0

func check(label: String, valid: bool, value: Variant = null) -> void:
	checks.append({"check":label,"pass":valid,"value":value})
	if not valid: push_error("SOY VERIFY %s: %s" % [label,value])

func setup(arena: Node3D) -> void:
	room = arena

func events(kind: String, faction: String) -> Array:
	return room.events.filter(func(event): return event.kind == kind and event.get("faction") == faction)

func reverse_slopes() -> void:
	var right := Slosh.new()
	var left := Slosh.new()
	var dt := 1./60.
	for frame in range(1,10):
		var distance := float(frame)*.15*dt
		right.advance(dt,Vector3.RIGHT*distance,Basis.IDENTITY)
		left.advance(dt,Vector3.LEFT*distance,Basis.IDENTITY)
	check("opposite_accelerations_opposite_wave",right.tilt.x < -.018 and left.tilt.x > .018,[right.tilt.x,left.tilt.x])
	var crested := false
	for i in 80:
		right.advance(dt,Vector3.ZERO,Basis.IDENTITY)
		crested = crested or right.tilt.x > .012
	check("braking_wave_returns_then_settles",crested and right.tilt.length() < .001,[crested,right.tilt.length()])

func before_tick(_arena: Node3D) -> void:
	step += 1
	var soy: CharacterBody3D = room.resident
	if step == 1:
		reverse_slopes()
		check("pickup_requires_interaction",not room.inventory.has("soy_skin"))
		room.try_interact()
		check("food_picked_up",room.inventory.has("soy_skin"))
		room.hero.position = Vector3(.04,0.,2.67)
		soy.position = Vector3.ZERO
		for seed_value in 100:
			room.food_rng.seed = seed_value
			if room.food_rng.randf() < .2:
				room.food_rng.seed = seed_value
				break
		room.log_event("enemy_evaded",{"target":"Traveler","faction":"enemy","original_source":"Soy","action":0})
		check("no_proc_outside_actual_dodge",events("rule","player").is_empty())
	if step == 2:
		initial_axis = soy.axis
		hero_start = room.hero.position
		check("full_warning_is_80cm_by_350cm",soy.warning.visible and soy.warning_mesh.size.is_equal_approx(Vector2(.8,3.5)))
	if step == 12:
		room.hero.move_and_collide(Vector3.RIGHT*.63)
	if step == 18:
		room.hero.position = hero_start
	if step == 25:
		room.hero.move_and_collide(Vector3.LEFT*.63)
	if step == 31:
		room.hero.position = hero_start
	if step == 44:
		check("launch_reuses_warning_geometry",events("soy_skin_spawn","enemy").size() == 1 and soy_fx_geometry(locked_origin,locked_axis))
		var lead_s: float = (launch_step-lock_step)*soy.TICK_SECONDS
		check("lock_leads_launch_by_0_30_seconds",lock_step > 0 and is_equal_approx(lead_s,.30),lead_s)
	if step == 51:
		var flights: Array = room.soy_fx.flights
		if flights.size() == 1:
			var shot: Dictionary = flights[0]
			var waist: Vector3 = room.rig.sk.to_global(room.rig.frame("Pelvis").origin)
			var height: float = shot.node.global_position.y
			check("sheet_cruises_near_waist_over_floor_stain",
				absf(height-waist.y) < .18 and shot.stain.node.global_position.y < .04,
				{"sheet_y":height,"waist_y":waist.y,"stain_y":shot.stain.node.global_position.y})
		else:
			check("sheet_cruises_near_waist_over_floor_stain",false,flights.size())
	if step == 55:
		room.move_override = Vector2.UP
		room.pending_dodge = true
	if step == 57: room.move_override = Vector2.ZERO
	if step == 75:
		var player_hits := events("damage","player")
		check("evade_zero_damage_once_per_attack",room.player_hp == 100 and events("enemy_evaded","enemy").size() == 2 and events("rule","player").size() == 1)
		check("counter_uses_weapon_snapshot",player_hits.size() == 1 and player_hits[0].amount == 120. and player_hits[0].source_weapon_instance_id == "lab_baguette_1")
		check("both_stains_persist",room.soy_fx.stains.size() == 2 and room.soy_fx.flights.is_empty())
		soy.cooldown = 90.
		room.dash_ticks = 0
		room.state = "Idle"
		var enemy_stain: Dictionary = room.soy_fx.stains[0]
		var point: Vector3 = enemy_stain.origin + enemy_stain.axis*.55
		room.hero.position = point
		room.heading_input = Vector3.ZERO
		room.player_walk = Vector3.RIGHT*.054
		room.locomote()
		check("hostile_stain_retains_inertia_without_input",room.hero.position.x > point.x+.03)
		var friend: Dictionary = room.soy_fx.stains[1]
		room.hero.position = friend.origin + friend.axis*.27
		room.player_walk = Vector3.ZERO
		room.dash_recharge = .70
	if step == 77:
		check("friendly_stain_recharges_fifteen_percent_faster",absf(room.dash_recharge-(.70-2.*(1.15/60.))) < .00002,room.dash_recharge)
	if step == 264:
		check("stains_expire",room.soy_fx.stains.is_empty())
		check("corridor_closes_at_arena_edge",Flight.clear_travel(room,Vector3(0.,0.,3.6),Vector3.BACK,3.5,.8) < .65)
		soy.position = Vector3.ZERO
		room.hero.position = Vector3(0.,0.,2.)
		soy.cooldown = 0.
	if step == 269:
		check("second_charge_can_start",soy.windup() and soy.warning.visible)
		soy.receive_damage(11,Vector3.LEFT,soy.Impact.Level.MEDIUM)
		soy.cooldown = 90.
		check("interrupted_warning_clears",not soy.windup() and not soy.warning.visible)
	if step == 323:
		check("interruption_prevents_second_launch",events("soy_skin_spawn","enemy").size() == 1)
		verify_impact_rules(soy)
		reset_charge(soy)
	if step == 350:
		shoved_position = soy.position
		shoved_axis = soy.axis
		shoved_action = soy.action_id
		room.hero.position += Vector3.RIGHT*.85
		impact_damage(soy,135,Impact.Level.LIGHT)
		check("light_hit_preserves_locked_charge",soy.windup() and soy.aim_locked
			and soy.action_id == shoved_action and soy.axis == shoved_axis and soy.warning.visible)
	if step == 355:
		check("warning_follows_shove_without_reaiming",soy.position.x-shoved_position.x > .03
			and soy.axis.is_equal_approx(shoved_axis)
			and soy.warning.global_position.is_equal_approx(soy.origin+soy.axis*soy.reach*.5+Vector3.UP*.035))
	if step == 369:
		var spawns := events("soy_skin_spawn","enemy")
		check("shoved_charge_releases_on_time_along_warning",spawns.size() == 2 and spawns.back().action == shoved_action
			and soy_fx_geometry(soy.origin,shoved_axis),spawns.size())
		var success := checks.all(func(record): return record.pass)
		var file := FileAccess.open("res://../../soy_pilot/review/verification.json",FileAccess.WRITE)
		file.store_string(JSON.stringify({"pass":success,"checks":checks},"\t"))
		file.close()
		print("SOY_VERIFY ",success," ",checks.size()," checks")
		room.get_tree().quit(0 if success else 1)

func reset_charge(soy: CharacterBody3D) -> void:
	soy.cancel_attack("fixture_reset")
	soy.mode = soy.Mode.WALK
	soy.knockback_remaining = Vector3.ZERO
	soy.hp = 1000
	soy.position = Vector3.ZERO
	room.hero.position = Vector3(0.,0.,1.55)
	soy.begin_attack(Vector3.BACK)

func impact_damage(soy: CharacterBody3D, damage: int, level := -1) -> Dictionary:
	var fact := {"faction":"player","source":"soy_skin","target":soy.name,"amount":damage,"incoming":[1.,0.,0.]}
	if level >= 0: fact.impact_level = level
	return room.log_event("damage",fact)

func verify_impact_rules(soy: CharacterBody3D) -> void:
	var combos := [[Impact.Level.MEDIUM,Impact.Level.LIGHT,Impact.Level.LIGHT,Impact.Level.HEAVY],
		[Impact.Level.MEDIUM,Impact.Level.MEDIUM,Impact.Level.HEAVY]]
	for sauced in [false,true]:
		var chain: Array = room.SAUCED if sauced else room.BASE
		room.sauce = sauced
		for beat in chain.size():
			reset_charge(soy)
			room.cursor = beat
			room.facing = Vector3.FORWARD
			room.begin_attack()
			room.direction = Vector3.FORWARD
			room.shot_dir = Vector3.FORWARD
			var windows: Array = room.STEPS[chain[beat]][2]
			for window in windows:
				room.tick = int(window[0])
				room.advance_action()
			var levels: Array = []
			for fact in room.events:
				if fact.kind == "damage" and fact.get("source") == "melee" and fact.action == room.action:
					levels.append(fact.impact_level)
			var expected: int = combos[int(sauced)][beat]
			check("%s_beat_%s" % ["tomato" if sauced else "plain",beat+1],
				levels.size() == windows.size() and levels.all(func(level): return level == expected)
				and soy.windup() == (expected == Impact.Level.LIGHT),levels)
	room.style = "idle"
	room.state = "Idle"
	room.sauce = false
	reset_charge(soy)
	impact_damage(soy,600)
	var light_distance := travel(soy)
	check("high_damage_food_remains_light",soy.hp == 400 and soy.windup() and soy.warning.visible
		and light_distance > .07,light_distance)
	reset_charge(soy)
	impact_damage(soy,1,Impact.Level.LIGHT)
	check("same_level_same_travel_at_different_damage",soy.hp == 999 and soy.windup()
		and is_equal_approx(travel(soy),light_distance))
	var distances := []
	for poise in [Impact.Poise.LOW,Impact.Poise.MEDIUM,Impact.Poise.HIGH]:
		soy.poise = poise
		var interrupted := []
		for level in [Impact.Level.MEDIUM,Impact.Level.HEAVY,Impact.Level.EXTREME]:
			reset_charge(soy)
			impact_damage(soy,1,level)
			interrupted.append(not soy.windup() and not soy.warning.visible)
			if level == Impact.Level.EXTREME: distances.append(travel(soy))
		check("interrupt_threshold_%d" % poise,interrupted ==
			[[true,true,true],[false,true,true],[false,false,true]][poise],interrupted)
	check("same_attack_pushes_high_poise_less",distances[0] > distances[1] and distances[1] > distances[2] and distances[2] > .1,distances)
	reset_charge(soy)
	soy.super_armor = true
	impact_damage(soy,1,Impact.Level.EXTREME)
	check("armor_allows_damage_but_blocks_interrupt_and_travel",soy.hp == 999 and soy.windup() and travel(soy) == 0.)
	soy.super_armor = false
	impact_damage(soy,1,Impact.Level.EXTREME)
	check("armor_exit_restores_base_poise",not soy.windup() and travel(soy) > .1)
	soy.poise = Impact.Poise.LOW

func travel(soy: CharacterBody3D) -> float:
	var before: Vector3 = soy.position
	for i in 30: soy.advance_knockback()
	return soy.position.distance_to(before)

func soy_fx_geometry(origin: Vector3, axis: Vector3) -> bool:
	if room.soy_fx.flights.size() != 1: return false
	var shot: Dictionary = room.soy_fx.flights[0]
	return shot.origin == origin and shot.axis == axis and is_equal_approx(shot.reach,3.5) and is_equal_approx(shot.recipe.width_m,.8)

func after_tick(_arena: Node3D) -> void:
	var soy: CharacterBody3D = room.resident
	if step == 13:
		var toward_hero: Vector3 = soy.position.direction_to(room.hero.position)
		check("warning_and_body_turn_toward_moving_hero",soy.warning.visible and not soy.aim_locked
			and soy.axis.distance_to(initial_axis) > .18 and soy.axis.dot(toward_hero) > .999
			and soy.warning.global_basis.z.dot(soy.axis) > .999 and soy.facing == soy.axis)
	if lock_step == 0 and soy.windup() and soy.aim_locked:
		lock_step = step
		locked_axis = soy.axis
		locked_origin = soy.origin
		locked_warning = soy.warning.global_transform
	if step == 27:
		check("final_warning_stays_locked_when_hero_changes_side",lock_step > 0 and soy.warning.visible
			and soy.origin == locked_origin and soy.axis == locked_axis and soy.facing == locked_axis
			and soy.warning.global_transform == locked_warning
			and soy.axis.distance_to(soy.position.direction_to(room.hero.position)) > .18)
	if launch_step == 0 and not events("soy_skin_spawn","enemy").is_empty():
		launch_step = step
	if step == 57:
		# Replaying the same event while this dodge is active cannot draw a second roll.
		var evades := events("enemy_evaded","enemy")
		if evades.size() > 1: room.soy_skin.observe(evades.back())
