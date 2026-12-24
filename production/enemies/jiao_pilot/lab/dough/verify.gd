extends RefCounted

const Dough = preload("res://dough/drop.gd")
const Impact = preload("res://impact.gd")

var checks := {}
var trigger_tick := -1
var swing_fact: Dictionary
var second: CharacterBody3D
var outside: CharacterBody3D
var first_hp := 0
var hit_point: Vector3

func setup(room: Node3D) -> void:
	var first: CharacterBody3D = room.resident
	second = room.targets[1]
	outside = room.spawn_enemy("OutOfReach", true, Vector3(3.6, 0., -.60), 802)
	for target in room.targets:
		target.hp = 900
		target.cooldown = 900
	var probe := {
		"id": room.next_id(), "kind": "hit", "source": "melee", "attack_source_key": "melee",
		"faction": "player", "target": first.name, "weapon": room.active_weapon_id,
		"source_weapon_instance_id": room.active_weapon_id, "action": 0, "strike": 1,
		"base": 100., "original_source": "verify_fixture",
	}
	room.dough.observe(probe)
	checks["requires_pickup"] = facts(room, "dough_spawn").is_empty()
	room.hero.position = room.pickups[0].anchor.position
	room.try_interact()
	checks["pickup_through_normal_path"] = room.inventory.has(Dough.Item.id)
	var initial_state: int = room.food_rng.state
	for invalid in [
		probe.merged({"kind":"damage"}, true),
		probe.merged({"source":"tomato", "attack_source_key":"food_projectile"}, true),
		probe.merged({"attack_source_key":"hand", "source_weapon_instance_id":""}, true),
		probe.merged({"source_weapon_instance_id":""}, true),
		probe.merged({"faction":"enemy"}, true),
	]:
		room.dough.observe(invalid)
	checks["ineligible_sources_do_not_roll"] = room.food_rng.state == initial_state
	choose_seed(room, false)
	room.dough.observe(probe)
	checks["eight_percent_and_failed_roll_do_not_spawn"] = float(Dough.Item.chance) == .08 and facts(room, "dough_spawn").is_empty()
	var missed_state: int = room.food_rng.state
	room.dough.observe(probe)
	checks["failed_fact_is_not_rolled_twice"] = room.food_rng.state == missed_state
	choose_seed(room, true)
	room.hero.position = Vector3(-1.42, 0., .31)
	first.position = Vector3(.13, 0., .34)
	second.position = Vector3(1.22, 0., -.92)
	room.test_aim = Vector3.RIGHT
	room.fact_created.connect(capture_trigger.bind(room))

func capture_trigger(event: Dictionary, room: Node3D) -> void:
	if event.kind == "hit" and event.get("source") == "melee" and trigger_tick < 0:
		swing_fact = event
		trigger_tick = room.world_tick
		hit_point = room.resident.position

func choose_seed(room: Node3D, success: bool) -> void:
	for seed_value in 2000:
		room.food_rng.seed = seed_value
		if (room.food_rng.randf() < float(Dough.Item.chance)) == success:
			room.food_rng.seed = seed_value
			return

func before_tick(room: Node3D) -> void:
	if room.world_tick == 1:
		room.pending_attack = true
	if trigger_tick >= 0 and room.world_tick == trigger_tick + 2:
		# Reposition after the source Strike and exercise the two sides of the AoE boundary.
		room.resident.position = hit_point + Vector3.LEFT * 1.42
		second.position = hit_point + Vector3.RIGHT * 1.19
		outside.position = hit_point + Vector3(0., 0., 1.21)
		for target in room.targets:
			target.knockback_remaining = Vector3.ZERO
		room.hero.position = Vector3(-4.6, 0., -3.3)
		room.resident.state = room.resident.Mode.ROAM
		for target in room.targets:
			target.wander_to = target.position
			target.wander_time = 9999
		first_hp = room.resident.hp
		room.set_weapon_slot(room.active_weapon_id, 0)

func after_tick(room: Node3D) -> void:
	if trigger_tick < 0:
		if room.world_tick == 100:
			checks["real_melee_hit"] = false
			finish(room)
		return
	var elapsed: int = room.world_tick - trigger_tick
	if elapsed == 1:
		var rng_cursor: int = room.food_rng.state
		room.dough.observe(swing_fact)
		checks["real_melee_hit"] = swing_fact.get("attack_source_key") == "melee"
		checks["eligible_fact_deduplicated"] = facts(room, "dough_spawn").size() == 1 and rng_cursor == room.food_rng.state
	if elapsed == 21:
		checks["no_damage_in_air"] = facts(room, "damage").is_empty() and facts(room, "dough_landed").is_empty()
	if elapsed == 62:
		var landings := facts(room, "dough_landed")
		var damages := facts(room, "damage")
		var hits := facts(room, "hit")
		var spawns := facts(room, "dough_spawn")
		checks["single_landing_at_fixed_hit_position"] = landings.size() == 1 and landings[0].origin == [hit_point.x, 0., hit_point.z]
		checks["fall_duration_24_physics_ticks"] = landings.size() == 1 and landings[0].world - spawns[0].world == 24
		checks["aoe_landing_time_and_boundary"] = hits.size() == 1 and damages.size() == 1 and damages[0].target == second.name \
			and damages[0].world == landings[0].world and second.hp == 660 and outside.hp == 900 and room.resident.hp == first_hp
		checks["weapon_snapshot_240_percent_and_light"] = damages.size() == 1 and damages[0].amount == 240 \
			and damages[0].impact_level == Impact.Level.LIGHT and room.weapon_base_damage() == 150.
		checks["source_and_rule_chain"] = damages.size() == 1 and spawns.size() == 1 and damages[0].parent_event_id == hits[0].id \
			and hits[0].parent_event_id == landings[0].id and landings[0].parent_event_id == spawns[0].id \
			and spawns[0].root_event_id == swing_fact.id and damages[0].root_event_id == swing_fact.id \
			and damages[0].source_weapon_instance_id == swing_fact.source_weapon_instance_id and facts(room, "rule").size() == 1
		checks["visual_cleanup"] = room.dough.drops.is_empty() and room.dough.get_child_count() == 0
		finish(room)

func facts(room: Node3D, kind: String) -> Array:
	return room.events.filter(func(event: Dictionary) -> bool:
		return event.kind == kind and event.get("source") == Dough.Source)

func finish(room: Node3D) -> void:
	room.fact_created.disconnect(capture_trigger.bind(room))
	var report := JSON.stringify(checks, "\t")
	print(report)
	var file := FileAccess.open("res://../../dough_pilot/review/verification.json", FileAccess.WRITE)
	if file:
		file.store_string(report + "\n")
	room.get_tree().quit(0 if not checks.values().has(false) and file else 1)
