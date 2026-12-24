extends SceneTree
## Same fixed aim/input drives the silhouette, overlay and numerical runs.
## Presentation evidence is sampled on the 60 Hz capture run only.

class Replay extends "res://sandbox/graybox_action/main.gd":
	const START_STRIKE := 20
	const LAST_STEP := 210
	const REQUIRED_FRAMES := ["Prepare", "Release", "ContactPeak", "FollowThrough", "RecoverControl"]
	const COLUMNS := ["tick", "recipe", "module", "phase", "clock_s", "move", "aim", "attack", "charge",
		"dodge", "root_world", "requested_mps", "actual_delta_m", "input_mps", "lunge_mps", "external_mps",
		"root_authority_error_m", "foot_root_correction_m", "lunge_requested_m", "lunge_actual_m", "wall_cut_m",
		"planted", "feet", "gait_state", "gait_phase_delta", "effective", "logical_tip", "outline", "charge_ratio",
		"hitstop_s", "events", "module_trace", "projectiles", "visual"]
	var recipe_id := ""
	var test_case := "showcase"
	var view_mode := "logic"
	var destination := ""
	var matrix_rows: Array[Dictionary] = []
	var event_ticks := {}
	var events_seen: Array[Dictionary] = []
	var images := {}
	var markers := {}
	var errors: Array[String] = []
	var digest := HashingContext.new()
	var fixed_aim := Vector3.FORWARD
	var start := Vector3.ZERO
	var charged_until := 52
	var prev_dodge := false
	var max_tip_gap := 0.0
	var effective_samples := 0
	var peak_ghost := 0.0
	var peak_charge := 0.0
	var root_error := 0.0
	var previous_render_tick := -1
	var closing := false
	var visual_pose_samples := 0
	var trace_samples := 0
	var projectile_samples := 0
	var measured_rate := 60
	var summary_only := false
	var max_projectile_gap := 0.0
	var projectile_visual_samples := 0
	var max_foot_gap := 0.0
	var max_reverse_impulse := 0.0
	var last_flight_center := Vector3.INF
	var last_catch_center := Vector3.INF
	var catch_steps := 0
	var max_catch_step_m := 0.0

	func _ready() -> void:
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--matrix-recipe="): recipe_id = arg.get_slice("=", 1)
			if arg.begins_with("--matrix-case="): test_case = arg.get_slice("=", 1)
			if arg.begins_with("--matrix-view="): view_mode = arg.get_slice("=", 1)
			if arg.begins_with("--matrix-out="): destination = arg.get_slice("=", 1)
			if arg.begins_with("--matrix-rate="): measured_rate = arg.get_slice("=", 1).to_int()
			if arg == "--matrix-summary-only": summary_only = true
		if destination.is_empty() or recipe_id.is_empty():
			push_error("Specify --matrix-recipe and --matrix-out.")
			get_tree().quit(2)
			return
		super._ready()
		if not bool(sim.get("whitebox")) or not sim.has_method("select_recipe"):
			push_error("Whitebox runtime not loaded; pass --whitebox.")
			get_tree().quit(2)
			return
		sim.call("select_recipe", recipe_id)
		if str(sim.p.id) != recipe_id:
			push_error("Unknown whitebox Recipe: " + recipe_id)
			get_tree().quit(2)
			return
		fixed_aim = default_aim
		var distance := _target_distance()
		var point := start + fixed_aim * distance
		match test_case:
			"wall", "wall_late":
				fixed_aim = forward
				start = _wall_pos() - forward * (0.73 if test_case == "wall" else 2.84)
				point = _wall_pos() + forward * 0.70
			"miss":
				fixed_aim = -default_aim
				point = start - fixed_aim * 4.0
			"buffer_early":
				point = start - fixed_aim * 4.0
			"cancel":
				point = start + fixed_aim * distance
			"multi":
				if recipe_id == "flatbread":
					point = start + fixed_aim * 2.04
			"charge_short":
				charged_until = 22
		_reset(start, fixed_aim, point)
		if str(sim.p.id) != recipe_id:
			sim.call("select_recipe", recipe_id)
		if test_case == "multi":
			var side := fixed_aim.cross(Vector3.UP)
			var separation := side * 0.35
			if recipe_id in ["charge_wave", "flatbread"]:
				separation = fixed_aim * 0.47 + side * 0.10
			sim.probe_targets = {"probe_2":sim.target + separation}
		ui.hide()
		effects = true
		clean_silhouette = false
		show_range = view_mode != "clean"
		show_feet = view_mode != "clean"
		replaying = true
		digest.start(HashingContext.HASH_SHA256)

	func _target_distance() -> float:
		match recipe_id:
			"light": return 1.40
			"thrust": return 1.80
			"heavy": return 1.75
			"power_thrust": return 2.30
			"flourish": return 1.40
			"charge_wave": return 2.75
			"flatbread": return 2.55
		return float(sim.p.reach) * 0.8

	func _commands(t: int) -> Dictionary:
		var charge := t >= START_STRIKE and t < charged_until
		var move := Vector3.ZERO
		var dodge := false
		if test_case == "wall" and t < 53:
			move = fixed_aim
		if test_case == "cancel" and not prev_dodge:
			var release_tick := int(event_ticks.get("Release", -1))
			var anchor := str(sim.p.get("dodge_anchor", "RecoverControl"))
			dodge = release_tick > 0 and (sim.sent.has(anchor) or (sim.clock >= 0.0 and sim.clock + 1.0 / 60.0 >= float(sim.p.markers.get(anchor, INF))))
		if test_case == "buffer_early":
			dodge = t == START_STRIKE + 6
		var pressed := t == START_STRIKE
		return {"move":move, "aim":fixed_aim, "attack":pressed, "dodge":dodge, "charge":charge}

	func _physics_process(dt: float) -> void:
		if freeze_capture or sim.body == null:
			return
		var packet := _commands(sim.tick + 1)
		var before := actor.global_position
		super._physics_process(dt)
		prev_dodge = prev_dodge or packet.dodge
		var snapshot := sim.snapshot()
		var after := actor.global_position
		var residual := after.distance_to(before + sim.last_delta)
		root_error = maxf(root_error, maxf(residual, sim.foot_root_correction_m))
		var rows_events: Array[Dictionary] = []
		for e: Dictionary in sim.events:
			if e.name == "Foot":
				continue
			rows_events.append(e.duplicate(true))
			events_seen.append(e.duplicate(true))
			if not event_ticks.has(e.name):
				event_ticks[e.name] = sim.tick
			if e.name in REQUIRED_FRAMES and not markers.has(e.name):
				markers[e.name] = sim.tick
			if e.name == "Hit" and not markers.has("Hit"):
				markers.Hit = sim.tick
			if recipe_id == "flatbread" and test_case == "showcase" and e.name == "ProjectileExpire" and e.value == "caught":
				markers.Catch = sim.tick
				markers.CatchSettle = sim.tick + 8
		if not markers.has("Prepare") and sim.clock >= 0.0 and not sim.sent.has("Release"):
			# A pre-release frame close to peak anticipation, including held charge.
			if sim.clock >= float(sim.p.markers.Release) * 0.69 or sim.tick >= START_STRIKE + 17:
				markers.Prepare = sim.tick
		var trace_row: Array = snapshot.get("module_trace", [])
		var projectiles_row: Array = snapshot.get("projectiles", [])
		trace_samples += trace_row.size()
		projectile_samples += projectiles_row.size()
		if not packet.dodge and not prev_dodge:
			max_reverse_impulse = maxf(max_reverse_impulse, -sim.external_v.dot(fixed_aim))
		peak_charge = maxf(peak_charge, float(snapshot.get("charge_ratio", 0.0)))
		var row := {"tick":sim.tick, "recipe":sim.p.id, "module":sim.p.module, "phase":sim.phase_name, "clock_s":sim.clock,
			"move":packet.move, "aim":packet.aim, "attack":packet.attack, "charge":packet.charge, "dodge":packet.dodge,
			"root_world":after, "requested_mps":sim.last_requested, "actual_delta_m":sim.last_delta, "input_mps":sim.input_v,
			"lunge_mps":sim.lunge_v, "external_mps":sim.external_v, "root_authority_error_m":residual,
			"foot_root_correction_m":sim.foot_root_correction_m, "lunge_requested_m":sim.lunge_requested,
			"lunge_actual_m":sim.lunge_actual, "wall_cut_m":sim.last_collision_loss, "planted":snapshot.planted, "feet":snapshot.feet,
			"gait_state":snapshot.gait.get("state", ""), "gait_phase_delta":snapshot.gait.get("phase_delta", 0.0),
			"effective":snapshot.effective, "logical_tip":snapshot.tip, "outline":snapshot.sector,
			"charge_ratio":snapshot.get("charge_ratio", 0.0), "hitstop_s":snapshot.hitstop, "events":rows_events,
			"module_trace":trace_row.duplicate(true), "projectiles":projectiles_row.duplicate(true), "visual":{}}
		digest.update(var_to_bytes(row))
		matrix_rows.append(row)
		if sim.tick >= LAST_STEP:
			freeze_capture = true

	func _process(dt: float) -> void:
		if sim.body == null or closing:
			return
		var clean := view_mode == "clean"
		effects = not clean
		clean_silhouette = clean
		super._process(dt)
		effects = true
		clean_silhouette = false
		if sim.tick <= 0 or sim.tick == previous_render_tick:
			return
		previous_render_tick = sim.tick
		if view_mode != "logic":
			_sample_visual()
			var requested: Array[String] = []
			for label: String in markers:
				if markers[label] == sim.tick and not images.has(label):
					requested.append(label)
			if not requested.is_empty():
				var frame_tick := sim.tick
				await RenderingServer.frame_post_draw
				var image := get_viewport().get_texture().get_image()
				for label in requested:
					if image.save_png(destination.path_join("%s_t%03d.png" % [label, frame_tick])) == OK:
						images[label] = frame_tick
					else:
						errors.append("Could not save frame %s." % label)
		if freeze_capture and not closing:
			closing = true
			_finish()

	func _sample_visual() -> void:
		var snap := sim.snapshot()
		var visual: Dictionary = weapon.call("whitebox_sample") if weapon.has_method("whitebox_sample") else {}
		visual.weapon_anchor = puppet.weapon_anchor()
		visual.contact_accent = puppet.get("contact_accent")
		visual.shaft_compression_m = weapon.get("shaft_compression_m")
		visual.alignment_weight = weapon.get("alignment_weight")
		visual.active_trail_samples = weapon.get("active_trail_samples")
		var pose := {}
		for part in ["head", "chest", "hip_blocks", "hand_left", "hand_right"]:
			var node := puppet.get_node_or_null(part) as Node3D
			if node != null:
				pose[part] = {"position":node.global_position,"facing":-node.global_basis.z}
		visual.body_pose = pose
		var anchors: Array = snap.gait.get("feet_frames", [])
		for i in range(2):
			if snap.planted[i]:
				var point: Vector3 = anchors[i].anchor if _uses_walk_pose(snap) and anchors.size() == 2 else snap.feet[i]
				var actual: Vector3 = puppet.visual_contacts[i] if _uses_walk_pose(snap) else puppet.visual_feet[i]
				var foot_gap := point.distance_to(actual)
				visual["planted_gap_%d_m" % i] = foot_gap
				if sim.phase_name != "Dodge":
					max_foot_gap = maxf(max_foot_gap, foot_gap)
		if snap.effective and bool(visual.get("solid_visible", false)):
			var solid: Vector3 = visual.get("solid_tip", Vector3.INF)
			var logical: Vector3 = snap.tip
			var gap := Vector2(solid.x - logical.x, solid.z - logical.z).length()
			visual.effective_tip_gap_xz_m = gap
			max_tip_gap = maxf(max_tip_gap, gap)
			effective_samples += 1
		var centers: Dictionary = visual.get("projectile_centers", {})
		for projectile: Dictionary in snap.get("projectiles", []):
			if centers.has(projectile.id):
				var world: Vector3 = projectile.position
				var displayed: Vector3 = centers[projectile.id]
				max_projectile_gap = maxf(max_projectile_gap, Vector2(world.x - displayed.x, world.z - displayed.z).length())
				projectile_visual_samples += 1
				if recipe_id == "flatbread":
					last_flight_center = displayed
		if markers.has("Catch") and sim.tick >= int(markers.Catch) and sim.tick <= int(markers.CatchSettle):
			if bool(visual.get("held_projectile_visible", false)) and last_flight_center.is_finite():
				var center: Vector3 = visual.held_projectile_center
				var before := last_catch_center if last_catch_center.is_finite() else last_flight_center
				max_catch_step_m = maxf(max_catch_step_m, center.distance_to(before))
				last_catch_center = center
				catch_steps += 1
		peak_ghost = maxf(peak_ghost, float(visual.get("ghost_length_m", 0.0)))
		matrix_rows[sim.tick - 1].visual = visual
		visual_pose_samples += 1

	func _count(name: String) -> int:
		var count := 0
		for ev in events_seen:
			count += int(ev.name == name)
		return count

	func _finish() -> void:
		var has_projectile := recipe_id in ["charge_wave", "flatbread"]
		var hit_count := _count("Hit")
		var hitstop_count := _count("HitStopStart")
		if matrix_rows.size() != LAST_STEP: errors.append("Replay skipped physics.")
		if root_error > 0.0001: errors.append("Foot/pose modified solved root.")
		if _count("Release") != 1:
			errors.append("Release must occur exactly once.")
		if test_case == "showcase":
			for label in REQUIRED_FRAMES:
				if not markers.has(label): errors.append("Missing semantic frame %s." % label)
				if view_mode != "logic" and not images.has(label): errors.append("No captured frame for %s." % label)
			if hit_count < 1: errors.append("Showcase missed its designated target.")
			if view_mode != "logic" and hit_count >= 1 and not images.has("Hit"):
				errors.append("Actual hit frame was not preserved.")
		if test_case in ["wall", "wall_late"]:
			if hit_count != 0: errors.append("A wall-blocked target was hit.")
			if has_projectile:
				var occluded := _count("DeliveryOccluded") == 1 and _count("ProjectileSpawn") == 0
				var clipped := _count("ProjectileSpawn") == 1 and _count("ProjectileWall") == 1
				if not (clipped or (test_case == "wall" and occluded)):
					errors.append("Delivery neither rejected before spawn nor clipped against wall.")
			if sim.lunge_actual > sim.lunge_requested + 0.0001: errors.append("Wall refunded blocked lunge.")
			if test_case == "wall" and recipe_id == "power_thrust" and sim.lunge_actual >= sim.lunge_requested * 0.3:
				errors.append("Thrust wall replay did not actually block the planned lunge.")
		if test_case == "multi" and (hit_count != 2 or hitstop_count != 1):
			errors.append("Two targets must produce two hits and one hitstop.")
		if test_case == "multi" and has_projectile and hit_count == 2:
			var hit_ticks: Array = events_seen.filter(func(e): return e.name == "Hit").map(func(e): return e.tick)
			if hit_ticks[0] == hit_ticks[1]:
				errors.append("Detached delivery did not exercise hits across separate steps.")
		if test_case in ["miss", "buffer_early"] and hit_count != 0:
			errors.append("A miss or pre-release cancel hit unexpectedly.")
		if test_case == "buffer_early":
			if _count("Cancel") != 0 or _count("DodgeStart") != 0 or _count("BufferExpired") != 1:
				errors.append("Premature dodge must expire without interrupting charged release.")
		if test_case == "cancel":
			if _count("Cancel") < 1: errors.append("Replay did not exercise a cancel window.")
			var cancelled := int(event_ticks.get("Cancel", LAST_STEP))
			if matrix_rows.any(func(r): return r.tick > cancelled and r.lunge_mps.length() > 0.0001):
				errors.append("Cancelled lunge velocity was paid back.")
			if has_projectile and not matrix_rows.any(func(r): return r.tick > cancelled and not r.projectiles.is_empty()):
				errors.append("Committed projectile never survived the cancel.")
		if has_projectile and _count("DeliveryOccluded") == 0:
			# A blocked muzzle can spawn and expire atomically, before the first flight sample.
			var spawn_wall_tick := int(event_ticks.get("ProjectileSpawn", -1))
			var terminated_at_spawn := test_case == "wall" and spawn_wall_tick >= 0 \
				and events_seen.any(func(e): return e.name == "ProjectileWall" and e.value == "spawn_overlap" and e.tick == spawn_wall_tick) \
				and events_seen.any(func(e): return e.name == "ProjectileExpire" and e.value == "wall" and e.tick == spawn_wall_tick)
			if _count("ProjectileSpawn") != 1 or (not terminated_at_spawn and (trace_samples == 0 or projectile_samples == 0)):
				errors.append("Module did not publish a live projectile and authoritative sweep.")
			if not matrix_rows[-1].projectiles.is_empty():
				errors.append("Projectile did not finish its lifecycle.")
			if test_case == "miss" and _count("ProjectileExpire") == 0:
				errors.append("No expiry event was observed.")
			if test_case == "miss" and recipe_id == "charge_wave":
				if not events_seen.any(func(e): return e.name == "ProjectileExpire" and e.value == "ttl"):
					errors.append("Shockwave miss did not exercise TTL.")
			if test_case == "miss" and recipe_id == "flatbread" and _count("ProjectileReturn") == 0:
				errors.append("Boomerang did not enter return.")
		if has_projectile and test_case == "showcase" and peak_charge < 0.45:
			errors.append("Held charge never reached the long-charge sample.")
		if test_case == "charge_short" and peak_charge >= 0.45:
			errors.append("Short charge was unexpectedly promoted to long charge.")
		if recipe_id == "flatbread" and test_case == "showcase" and max_reverse_impulse <= 0.001:
			errors.append("Charged throw never produced recoil on the external channel.")
		if view_mode != "logic" and max_tip_gap > 0.002:
			errors.append("Active solid weapon endpoint exceeded 2 mm from logic in XZ.")
		if view_mode != "logic" and max_projectile_gap > 0.002:
			errors.append("A projectile render center exceeded 2 mm from logic in XZ.")
		if view_mode != "logic" and test_case == "showcase" and has_projectile and projectile_visual_samples == 0:
			errors.append("No visible projectile sample matched its authoritative ID.")
		if view_mode != "logic" and test_case == "showcase" and recipe_id != "flatbread" and effective_samples == 0:
			errors.append("No rendered solid tip was present during the contact window.")
		if view_mode != "logic" and test_case == "showcase" and recipe_id == "flatbread":
			if catch_steps != 9 or not images.has("Catch") or not images.has("CatchSettle"):
				errors.append("Return-to-hold handoff was not fully rendered and captured.")
			if max_catch_step_m > 0.14:
				errors.append("Caught disc moved faster than its 0.117 m in-flight step plus handoff tolerance.")
		var summary := {"recipe":recipe_id, "module":sim.p.module, "case":test_case, "view":view_mode, "render_hz":measured_rate,
			"rows":matrix_rows.size(), "authority_sha256":digest.finish().hex_encode(), "root_authority_error_m":root_error,
			"peak_charge_ratio":peak_charge, "hit_count":hit_count, "hitstop_count":hitstop_count, "event_ticks":event_ticks,
			"events":events_seen, "markers":markers, "captured_frames":images, "effective_visual_samples":effective_samples,
			"visual_pose_samples":visual_pose_samples, "max_effective_tip_gap_m":max_tip_gap, "peak_ghost_m":peak_ghost,
			"max_projectile_gap_xz_m":max_projectile_gap, "projectile_visual_samples":projectile_visual_samples,
			"max_foot_gap_m":max_foot_gap, "peak_reverse_recoil_mps":max_reverse_impulse,
			"max_catch_step_m":max_catch_step_m, "catch_visual_steps":catch_steps,
			"trace_samples":trace_samples, "projectile_samples":projectile_samples, "errors":errors, "pass":errors.is_empty()}
		var json := FileAccess.open(destination.path_join("summary.json"), FileAccess.WRITE)
		if json == null:
			get_tree().quit(2)
			return
		if not summary_only:
			var csv := FileAccess.open(destination.path_join("steps.csv"), FileAccess.WRITE)
			if csv == null:
				get_tree().quit(2)
				return
			csv.store_csv_line(PackedStringArray(COLUMNS))
			for row: Dictionary in matrix_rows:
				var line := PackedStringArray()
				for column: String in COLUMNS:
					line.append(JSON.stringify(_plain(row[column])))
				csv.store_csv_line(line)
		json.store_line(JSON.stringify(_plain(summary), "\t"))
		print(JSON.stringify({"recipe":recipe_id,"case":test_case,"mode":view_mode,"hits":hit_count,"errors":errors}))
		get_tree().quit(0 if errors.is_empty() else 3)

	func _plain(value: Variant) -> Variant:
		if value is Vector3:
			return [value.x, value.y, value.z]
		if value is Vector2:
			return [value.x, value.y]
		if value is Array or value is PackedVector3Array:
			var array := []
			for element in value:
				array.append(_plain(element))
			return array
		if value is Dictionary:
			var dictionary := {}
			for key in value:
				dictionary[str(key)] = _plain(value[key])
			return dictionary
		return value

func _initialize() -> void:
	_add_replay.call_deferred()

func _add_replay() -> void:
	root.add_child(Replay.new())
