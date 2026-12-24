extends RefCounted
## Replay the actual physics, contact and input paths. Fixtures only set up positions.
var scenario: String
var output: String
var frame := 0
var release_at := -1
var repeat_attack_at := 0
var initial := {}
var squat_seen := false
var alternating := [false,false]
var hover_seen := false
var warning_fade := {}
var highest_hop := 0.
var poses: Array[Dictionary] = []
var final_frame := -1
var cleared_at := -1
var tracking_enemy: Node3D
var tracking_start := -1
var tracking_commit := -1
var aim_samples: Array[Dictionary] = []
var passage_stage := 0
var reverse_at := -1
var samples_at_gate: Array[Dictionary] = []
var single_defeat_observed := false
var clear_gate_observed := false
var reward_is_near_and_free := false
var selected_weapon := 0
var battle_started_at := -1
var inventory_counts: Array[int] = []
var empty_hands_seen := false

func setup(room: Node3D, test_name: String, path: String) -> void:
	scenario = test_name
	output = path
	for enemy in room.targets:
		initial[enemy.name] = enemy.position
	if scenario.begins_with("track_"):
		var is_bao := scenario.contains("_bao_")
		tracking_enemy = room.targets[0 if is_bao else 1]
		var other: Node3D = room.targets[1 if is_bao else 0]
		room.hero.position = Vector3(-.6,0.,-.7)
		tracking_enemy.position = Vector3(1.35 if is_bao else 2.4,0.,-.7)
		other.position = Vector3(3.52,0.,-2.3)
		other.cooldown = 240
		for enemy in room.targets:
			enemy.wander_to = enemy.position
	if scenario in ["threats","evade","fail"]:
		room.hero.position = Vector3(-.50,0.,.05)
		room.targets[0].position = Vector3(1.35,0.,.12)
		room.targets[1].position = Vector3(1.95,0.,-1.49)
		if scenario == "fail":
			room.player_hp = 13
			room.targets[0].cooldown = 120
		else:
			room.targets[1].cooldown = 124
		for enemy in room.targets:
			enemy.wander_to = enemy.position
	if scenario == "gallery":
		room.result = "gallery"
		room.hero.hide()
		for pickup in room.pickups:
			pickup.anchor.hide()
		room.room_state_label.get_parent().get_parent().hide()
		room.targets[0].position = Vector3(-.72,0.,0.)
		room.targets[1].position = Vector3(.70,0.,0.)
		for enemy in room.targets:
			enemy.model.rotation.y = 0.

func walk(direction: Vector3) -> void:
	for action in ["ui_left","ui_right","ui_up","ui_down"]:
		Input.action_release(action)
	if direction.x < -.25:
		Input.action_press("ui_left")
	if direction.x > .25:
		Input.action_press("ui_right")
	if direction.z < -.25:
		Input.action_press("ui_up")
	if direction.z > .25:
		Input.action_press("ui_down")

func click(room: Node3D, target: Vector3, held: int) -> void:
	room.test_aim = room.hero.position.direction_to(target)
	room.mouse_edges.append({"down":true,"pixel":room.camera.unproject_position(target)})
	release_at = frame + held

func press_key(room: Node3D, code: Key) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.pressed = true
	room.get_viewport().push_input(key)
	key = key.duplicate()
	key.pressed = false
	room.get_viewport().push_input(key)

func press_button(room: Node3D, button: Button) -> void:
	for down in [true,false]:
		send_mouse_button(room,button.get_global_rect().get_center(),down)

func send_mouse_button(room: Node3D, point: Vector2, down: bool) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = down
	mouse.position = point
	room.get_viewport().push_input(mouse,true)

func drag_seasoning(room: Node3D, weapon_id: String, slot: int) -> void:
	var from: Vector2 = room.bag.seasoning_button.get_global_rect().get_center()
	var to: Vector2 = room.bag.slot_buttons[weapon_id][slot].get_global_rect().get_center()
	send_mouse_button(room,from,true)
	var last := from
	for point: Vector2 in [from.lerp(to,.30),to]:
		var motion := InputEventMouseMotion.new()
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		motion.relative = point - last
		motion.position = point
		room.get_viewport().push_input(motion,true)
		last = point
	send_mouse_button(room,to,false)

func before_tick(room: Node3D) -> void:
	frame += 1
	walk(Vector3.ZERO)
	if scenario == "gallery":
		var index := mini(2,(frame-1)/11)
		var focus := Vector3(0.,.66,0.)
		var side_offset := [Vector3(0.,.03,8.),Vector3(8.,.03,0.),Vector3(0.,.03,-8.)][index] as Vector3
		if index == 1:
			room.targets[0].position=Vector3(0.,0.,.70)
			room.targets[1].position=Vector3(0.,0.,-.72)
		else:
			room.targets[0].position=Vector3(-.72,0.,0.)
			room.targets[1].position=Vector3(.70,0.,0.)
		room.camera.position = focus + side_offset
		room.camera.size = 1.68
		room.camera.look_at(focus)
		return
	if release_at == frame:
		room.mouse_edges.append({"down":false,"pixel":room.camera.unproject_position(room.hero.position+room.test_aim*1.7)})
		release_at = -1
	if scenario == "evade":
		if frame >= 47 and frame <= 63:
			walk(Vector3.BACK)
			if frame == 47:
				room.pending_dodge = true
		if frame >= 181 and frame <= 202:
			walk(Vector3.BACK)
			if frame == 181:
				room.pending_dodge = true
	if tracking_enemy:
		if tracking_start > 0 and frame >= tracking_start + tracking_enemy.windup_frames() - 18:
			walk(Vector3.BACK)
		if tracking_commit >= 0 and frame == tracking_commit + 1 and scenario.ends_with("_dodge"):
			room.pending_dodge = true
		return
	if scenario == "threshold":
		if passage_stage == 0:
			walk(Vector3.RIGHT)
			if room.hero.position.x >= room.PASSAGE.GATE_X:
				passage_stage = 1
		elif passage_stage == 1:
			walk(Vector3.LEFT)
			if room.hero.position.x < room.PASSAGE.OUTSIDE_EDGE:
				passage_stage = 2
		elif passage_stage == 2 and room.result == "approach":
			walk(Vector3.RIGHT)
		elif reverse_at < 0:
			reverse_at = frame
			walk(Vector3.LEFT)
			room.pending_dodge = true
		elif frame < reverse_at + 22:
			walk(Vector3.LEFT)
		elif frame < reverse_at + 42:
			walk(Vector3.FORWARD)
		else:
			walk(Vector3.LEFT)
			room.pending_dodge = frame == reverse_at + 42
		return
	if scenario not in ["full","full_sauce","weapon_source","weapon_source_plain","inventory"]:
		return
	if frame in [4,32,50]:
		press_key(room,KEY_F)
	if room.result == "approach":
		if frame < 51 or (frame >= 74 and scenario != "inventory"):
			walk(Vector3.RIGHT)
		if scenario != "full":
			match frame:
				51: press_key(room,KEY_B)
				57:
					if scenario != "inventory":
						press_button(room,room.bag.seasoning_button)
				60:
					if scenario == "inventory":
						drag_seasoning(room,"lab_baguette_1",1)
					else:
						press_button(room,room.bag.slot_buttons["lab_baguette_1"][1])
				73:
					if scenario != "inventory":
						press_key(room,KEY_B)
		if scenario == "weapon_source_plain" and frame == 74:
			press_key(room,KEY_TAB)
		if scenario == "inventory":
			match frame:
				102: press_key(room,KEY_B)
				117: press_key(room,KEY_Q)
				135: press_key(room,KEY_Q)
				152: press_key(room,KEY_F)
				169: press_key(room,KEY_F)
		return
	if room.result == "cleared":
		var reward: Dictionary = room.pickups.back()
		var reward_position: Vector3 = reward.anchor.position
		if not room.inventory.has("egg"):
			if room.hero.position.distance_to(reward_position) < .86:
				room.entry_held = frame >= cleared_at + 43
			else:
				go_toward(room, reward_position)
		elif not room.returned_to_corridor:
			var offset: float = room.PASSAGE.CENTER_Z - room.hero.position.z
			if absf(offset) > .24:
				walk(Vector3(0,0,signf(offset)))
			else:
				walk(Vector3.LEFT)
		elif room.hero.position.x > -6.5 and final_frame < 0:
			walk(Vector3.LEFT)
		elif final_frame >= 0 and room.hero.position.x < -4.06:
			walk(Vector3.RIGHT)
		return
	if room.result != "battle":
		return
	if battle_started_at < 0:
		battle_started_at = frame
	if scenario in ["full","full_sauce"]:
		match frame - battle_started_at:
			0: press_key(room,KEY_B)
			4: press_button(room,room.bag.seasoning_button)
			7: press_button(room,room.bag.slot_buttons["lab_baguette_1"][2])
			33: press_key(room,KEY_B)
		if frame < battle_started_at + 34:
			return
	if scenario in ["weapon_source","weapon_source_plain"]:
		room.debug_show = true
		if selected_weapon == 0 and not room.projectiles.is_empty() and room.can_change_weapon():
			var previous: String = room.active_weapon_id
			press_key(room,KEY_TAB)
			if room.active_weapon_id != previous:
				selected_weapon = 1
		var tomato_damage := events_of(room,"damage","tomato")
		if selected_weapon == 1 and not tomato_damage.is_empty() and frame >= int(tomato_damage[0].world) + 36:
			var previous: String = room.active_weapon_id
			press_key(room,KEY_TAB)
			if room.active_weapon_id != previous:
				selected_weapon = 2
		if selected_weapon > 0:
			return
	var enemy: Node3D
	for candidate in room.targets:
		if room.targetable(candidate) and (not enemy or room.hero.position.distance_to(candidate.position) < room.hero.position.distance_to(enemy.position)):
			enemy = candidate
	if not enemy:
		return
	var gap: Vector3 = enemy.position-room.hero.position
	room.test_aim = gap.normalized()
	if gap.length() > 1.55:
		walk(gap.normalized())
	if release_at < 0 and room.state != "Hit Reaction" and gap.length() <= 2.02 and frame >= repeat_attack_at:
		var charged: bool = room.sauce and scenario == "full_sauce"
		click(room,enemy.position,36 if charged else 2)
		repeat_attack_at = frame + (68 if charged else 27)

func go_toward(room: Node3D, point: Vector3) -> void:
	var delta: Vector3 = point - room.hero.position
	var angle := snappedf(Vector2(delta.x,delta.z).angle(),PI/4.)
	walk(Vector3(cos(angle),0.,sin(angle)))

func events_of(room: Node3D, kind: String, source: String = "") -> Array:
	return room.events.filter(func(e: Dictionary) -> bool: return e.kind == kind and (source.is_empty() or e.get("source","") == source))

func after_tick(room: Node3D) -> void:
	var bao: Node3D = room.targets[0]
	var fries: Node3D = room.targets[1]
	if scenario == "gallery":
		if frame >= 33:
			room.get_tree().quit()
		return
	for target in room.targets:
		if target.warning.visible:
			var clock: float = target.warning.paint.get_shader_parameter("readiness")
			var previous: Array = warning_fade.get(target.name,[1.,0.])
			warning_fade[target.name] = [minf(previous[0],clock),maxf(previous[1],clock)]
	squat_seen = squat_seen or (bao.state == bao.Mode.WINDUP and bao.torso.basis.y.length() < .83)
	highest_hop = maxf(highest_hop,bao.torso.position.y)
	for i in 2:
		alternating[i] = alternating[i] or (fries.feet[i].position.y > .067 and fries.feet[1-i].position.y < .005)
	hover_seen = hover_seen or not room.airborne.is_empty()
	if frame % 4 == 0:
		poses.append({"f":frame,"bao":str(bao.position),"bao_phase":bao.Mode.keys()[bao.state],"bao_y":bao.torso.position.y,"fries":str(fries.position),"fries_phase":fries.Mode.keys()[fries.state],"foot_l":fries.feet[0].position.y,"foot_r":fries.feet[1].position.y,"player":str(room.hero.position),"hp":room.player_hp})
	if scenario in ["full","full_sauce","threshold"]:
		samples_at_gate.append({"frame":frame,"x":room.hero.position.x,"z":room.hero.position.z,
			"result":room.result,"gate":room.passage.barrier.collision_layer,"elevation":room.passage.elevation,
			"dash":room.dash_ticks,"blocked":room.blocked_step})
	if scenario == "inventory" and frame in [60,117,135,152,169]:
		inventory_counts.append(room.carried_weapons.size())
		if frame == 135:
			empty_hands_seen = room.active_weapon_id.is_empty() and not room.rig.loaf.visible and room.weapon_base_damage() == 30.
	if scenario in ["full","full_sauce"]:
		if room.defeated == 1:
			single_defeat_observed = single_defeat_observed or (room.passage.sealed and events_of(room,"room_reward_spawned").is_empty())
		if room.result == "cleared" and cleared_at < 0:
			cleared_at = frame
			clear_gate_observed = room.passage.barrier.collision_layer == 0 and room.passage.elevation > .8
			var point: Vector3 = room.pickups.back().anchor.position
			var last_enemy: Node3D = room.get_node(str(events_of(room,"enemy_died").back().target))
			reward_is_near_and_free = point.distance_to(last_enemy.position) <= 1.5 and room.reward_ground_is_clear(point, room.pickups.back().anchor)
		if room.returned_to_corridor and room.hero.position.x <= -6.5 and final_frame < 0:
			final_frame = frame + 75
	if scenario == "fail" and room.result == "failed" and final_frame < 0:
		final_frame = frame + 24
	if tracking_enemy:
		record_aim(room)
	var deadline: int = {"threats":275,"evade":235,"full":880,"full_sauce":880,"weapon_source":300,
		"weapon_source_plain":300,"inventory":210,"roam":170,"fail":180,"threshold":170}.get(scenario,91)
	if not ((final_frame > 0 and frame >= final_frame) or frame >= deadline):
		return
	var checks := {}
	if scenario == "roam":
		checks = {"starts_in_corridor_with_gate_open":room.hero.position.x < room.PASSAGE.OUTSIDE_EDGE and room.result == "approach" and not room.passage.sealed,"no_windup":events_of(room,"enemy_windup").is_empty(),"bao_wandered":bao.position.distance_to(initial[bao.name]) > .20,"fries_wandered":fries.position.distance_to(initial[fries.name]) > .20,"feet_alternate":alternating[0] and alternating[1],"light_hop":highest_hop > .16}
	elif scenario == "threats":
		checks = {"bao_hits":not events_of(room,"damage","Bao").is_empty(),"fries_hit":not events_of(room,"damage","Fries").is_empty(),"bao_loads_then_jumps":squat_seen and highest_hop > .7,"projectile_flies":hover_seen,"warnings_ramp":warning_fade.has("Bao") and warning_fade.has("Fries") and warning_fade.Bao[0] < .03 and warning_fade.Bao[1] >= .97 and warning_fade.Fries[0] < .03 and warning_fade.Fries[1] >= .97}
	elif scenario == "evade":
		checks = {"no_damage":room.player_hp == 100,"bao_misses_committed_landing":not events_of(room,"enemy_miss","Bao").is_empty(),"fry_misses_or_evaded":not events_of(room,"enemy_miss","Fries").is_empty() or not events_of(room,"enemy_evaded","Fries").is_empty()}
	elif scenario in ["full","full_sauce"]:
		var deaths := events_of(room,"enemy_died")
		var releases := events_of(room,"wave")
		var expected_slot := 1 if scenario == "full_sauce" else -1
		var entries := events_of(room,"room_entered")
		var rejections := events_of(room,"loadout_rejected")
		var changes := events_of(room,"loadout_changed")
		checks = {"enters":entries.size() == 1,"both_died_once":deaths.size() == 2 and deaths[0].target != deaths[1].target,
			"one_clear":events_of(room,"room_cleared").size() == 1,"pickup_items":room.inventory.size() == 3,
			"player_food_projectiles":has_food_chain(room),"correct_recipe":releases.is_empty() == (expected_slot < 0),
			"loadout_fixed_after_entry":entries.size() == 1 and entries[0].sauce_slot == expected_slot and room.sauce_slot == expected_slot
				and rejections.size() == 1 and rejections[0].room_state == "battle" and rejections[0].sauce_slot == expected_slot
				and changes.size() == int(expected_slot >= 0)}
		checks.merge(reward_checks(room))
	elif scenario in ["weapon_source","weapon_source_plain"]:
		checks = weapon_source_checks(room)
	elif scenario == "inventory":
		var discarded := events_of(room,"weapon_dropped")
		var collected := events_of(room,"weapon_picked_up")
		var drawn := events_of(room,"weapon_selected")
		checks = {"pick_up_second_weapon":not collected.is_empty() and collected[0].weapon == "lab_baguette_2" and collected[0].count == 2,
			"drop_selects_backup_and_then_hand":discarded.size() == 2 and drawn.size() >= 2 and drawn[0].weapon == "lab_baguette_2" and empty_hands_seen,
			"pickup_round_trip_keeps_seasoning":discarded.size() == 2 and discarded[0].sauce_slot == 1 and discarded[1].sauce_slot == -1
				and room.weapon_instances["lab_baguette_1"].slot == 1 and room.weapon_instances["lab_baguette_2"].slot == -1,
			"pickup_and_drop_capacity":inventory_counts == [2,1,0,1,2]}
	elif scenario == "fail":
		checks = {"defeated":room.result == "failed" and room.player_hp == 0,"one_failure":events_of(room,"room_failed").size()==1,"no_clear_or_reward":events_of(room,"room_cleared").is_empty() and events_of(room,"room_reward_spawned").is_empty(),"no_live_projectile":room.airborne.is_empty()}
	elif scenario == "threshold":
		checks = threshold_checks(room)
	elif tracking_enemy:
		checks = tracking_checks(room)
	var ok := not checks.is_empty() and not checks.values().has(false)
	if not output.is_empty():
		var file := FileAccess.open(output,FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify({"scenario":scenario,"pass":ok,"checks":checks,"frames":frame,"hp":room.player_hp,"result":room.result,"events":room.events,"poses":poses,"aim":aim_samples,"passage":samples_at_gate},"\t"))
	print("FIRST ROOM ", scenario, ": ", checks)
	room.get_tree().quit(0 if ok else 1)

func threshold_checks(room: Node3D) -> Dictionary:
	var enters := events_of(room,"room_entered")
	if enters.size() != 1 or reverse_at < 0:
		return {"triggered_once":false}
	var release_frame := int(enters[0].world)
	var crossing := samples_at_gate[release_frame - 1]
	var reversing := samples_at_gate[reverse_at - 1]
	var shoulder := samples_at_gate[reverse_at + 41]
	var partly_entered := false
	var backed_out := false
	var kept_inside := true
	var no_early_windup := true
	for sample in samples_at_gate:
		if sample.frame < release_frame:
			partly_entered = partly_entered or (sample.x >= room.PASSAGE.GATE_X and sample.gate == 0)
			backed_out = backed_out or (partly_entered and sample.x <= room.PASSAGE.OUTSIDE_EDGE and sample.gate == 0)
		else:
			kept_inside = kept_inside and sample.x > room.PASSAGE.GATE_X
	for windup in events_of(room,"enemy_windup"):
		no_early_windup = no_early_windup and windup.world >= release_frame
	return {"step_back_from_threshold_before_battle":backed_out,"no_early_windup":no_early_windup,
		"seal_and_battle_on_same_frame":crossing.gate == 2 and crossing.elevation == 0. and crossing.x >= room.PASSAGE.INSIDE_EDGE,
		"first_frame_reverse_dodge_hits_seal":reverse_at == release_frame+1 and reversing.dash > 0 and reversing.blocked and reversing.elevation < .05,
		"shoulder_dodge_cannot_bypass":shoulder.dash > 0 and shoulder.blocked and absf(shoulder.z-room.PASSAGE.CENTER_Z) > room.PASSAGE.HALF_WIDTH-.29 and kept_inside}

func reward_checks(room: Node3D) -> Dictionary:
	var deaths := events_of(room,"enemy_died")
	var clears := events_of(room,"room_cleared")
	var rewards := events_of(room,"room_reward_spawned")
	var egg_pickups := events_of(room,"pickup").filter(func(event: Dictionary) -> bool: return event.item == "egg")
	var exits := events_of(room,"room_exited")
	var clear_at_final_death: bool = deaths.size() == 2 and clears.size() == 1 and rewards.size() == 1 and clears[0].parent == deaths[1].id and rewards[0].parent == clears[0].id and rewards[0].world == deaths[1].world
	return {"first_death_keeps_room_locked":single_defeat_observed,
		"physically_unlocked_during_opening":clear_gate_observed,
		"one_egg_on_final_death":clear_at_final_death,
		"egg_on_free_ground_near_last_enemy":reward_is_near_and_free,
		"egg_has_normal_f_pickup_and_reward_lineage":rewards.size() == 1 and egg_pickups.size() == 1 and egg_pickups[0].parent == rewards[0].id,
		"walk_back_out_and_reenter_without_restarting":exits.size() == 1 and room.returned_to_corridor and room.hero.position.x >= room.PASSAGE.INSIDE_EDGE and not room.passage.sealed}

func has_food_chain(room: Node3D) -> bool:
	var facts := {}
	for event in room.events:
		facts[event.id] = event
	for event in events_of(room,"damage","tomato"):
		var hit: Dictionary = facts.get(event.parent,{})
		var rule: Dictionary = facts.get(hit.get("parent",0),{})
		var triggering_hit: Dictionary = facts.get(rule.get("parent",0),{})
		if hit.get("kind") == "hit" and hit.get("entity",0) > 0 and rule.get("kind") == "rule" and triggering_hit.get("kind") == "hit":
			return true
	return false

func weapon_source_checks(room: Node3D) -> Dictionary:
	var switches := events_of(room,"weapon_selected")
	var plain := scenario == "weapon_source_plain"
	if plain and not switches.is_empty():
		switches.pop_front()
	var hits := events_of(room,"hit","tomato")
	var damage := events_of(room,"damage","tomato")
	if switches.size() != 2 or hits.is_empty() or damage.is_empty():
		return {"two_weapon_fixture_completed":false}
	var hit: Dictionary = hits[0]
	var resolved: Dictionary = damage[0]
	var spawn := events_of(room,"spawn","tomato").filter(func(e: Dictionary) -> bool: return e.entity == hit.entity)
	var trigger := events_of(room,"hit","melee").filter(func(e: Dictionary) -> bool: return e.id == hit.root_event_id)
	var activations := events_of(room,"rule").filter(func(e: Dictionary) -> bool: return e.effect_id == hit.created_by_effect_id)
	var original_weapon := "lab_baguette_2" if plain else "lab_baguette_1"
	var alternate_weapon := "lab_baguette_1" if plain else "lab_baguette_2"
	var original_base := 100. if plain else 150.
	var alternate_base := 150. if plain else 100.
	return {
		"switch_after_spawn_before_hit":spawn.size() == 1 and spawn[0].id < switches[0].id and switches[0].id < hit.id and resolved.id < switches[1].id,
		"same_definition_independent_slot_and_cursor":room.weapon_instances["lab_baguette_1"].definition == room.weapon_instances["lab_baguette_2"].definition
			and switches[0].weapon == alternate_weapon and switches[0].base == alternate_base and switches[0].cursor == 0
			and switches[1].weapon == original_weapon and switches[1].base == original_base and switches[1].cursor == 1,
		"hit_and_damage_keep_launch_weapon_and_base":spawn.size() == 1 and spawn[0].base == original_base and hit.base == original_base
			and resolved.base == original_base and resolved.amount == original_base * .50
			and hit.source_weapon_instance_id == original_weapon and resolved.source_weapon_instance_id == original_weapon,
		"direct_original_effect_and_parent_are_traceable":trigger.size() == 1 and activations.size() == 1
			and hit.direct_source == hit.entity and hit.direct_source != hit.created_by_effect_id
			and hit.original_source == trigger[0].original_source and hit.parent_event_id == trigger[0].id
			and activations[0].parent == trigger[0].id and resolved.parent_event_id == hit.id,
	}

func record_aim(room: Node3D) -> void:
	if tracking_start < 0 and tracking_enemy.state == tracking_enemy.Mode.WINDUP:
		tracking_start = frame
	if tracking_commit < 0:
		var commits := events_of(room,"commit",str(tracking_enemy.name))
		if not commits.is_empty():
			tracking_commit = int(commits[0].world)
	if tracking_start > 0:
		aim_samples.append({"frame":frame,"hero":room.hero.position,"from":tracking_enemy.source_point,
			"to":tracking_enemy.target_point,"warning":tracking_enemy.warning.position,"visible":tracking_enemy.warning.visible})

func tracking_checks(room: Node3D) -> Dictionary:
	var name := str(tracking_enemy.name)
	var commits := events_of(room,"commit",name)
	if commits.size() != 1:
		return {"released_once":false}
	var commit: Dictionary = commits[0]
	var release_index := tracking_commit - tracking_start
	var first: Dictionary = aim_samples[0]
	var release: Dictionary = aim_samples[release_index]
	var final: Dictionary = aim_samples.back()
	var expected_warning: Vector3 = release.to if tracking_enemy.is_bao else (release.from + release.to) * .5
	var locked := true
	for sample in aim_samples.slice(release_index):
		locked = locked and sample.from == release.from and sample.to == release.to
	var hero_at_release := release.hero as Vector3
	var travel := hero_at_release.distance_to(first.hero)
	var damage := events_of(room,"damage",name)
	var avoided := events_of(room,"enemy_miss",name).size() + events_of(room,"enemy_evaded",name).size()
	return {
		"tracks_a_moving_player":travel > .75 and (release.to as Vector3).distance_to(first.to) > .55,
		"close_to_center_at_release":float(commit.center_error) <= float(commit.radius) * .5,
		"release_preview_matches_resolution":release.visible and (release.warning as Vector3).distance_to(expected_warning + Vector3.UP * .034) < .001,
		"aim_stays_fixed_after_release":locked and (final.hero as Vector3).distance_to(hero_at_release) > .45,
		"walk_hit_or_dodge_escape":(damage.is_empty() and avoided > 0) if scenario.ends_with("_dodge") else damage.size() == 1,
	}
