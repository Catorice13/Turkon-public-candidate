extends SceneTree

class Replay extends "res://sandbox/graybox_action/main.gd":
	const Guard = preload("res://sandbox/graybox_action/weapon_guard.gd")
	const Trajectory = preload("res://sandbox/graybox_action/trajectory.gd")
	const RAIL_KEYS := ["bread_stage","rail_side","rail_plane_error_m","rail_min_poke_side_m","rail_load_min_side_m","rail_active_tip_error_m","anchor_step_m","section_step_m","tail_shift_m","tail_inset_m","anchor_shift_m","yield","wall_crop_m","leg_margin_m"]
	const IMPACT_KEYS := ["bread_impact","bend_deg","bread_axial_scale","bread_radial_scale","bread_rest_length_m","bread_mesh_length_m","bread_reach_mask_m","shaft_radius_m","ghost_length_m","camera_kick_m"]
	const KEYS := ["tick","recipe","move","aim","attack","dodge","charge","clock","view_t","assist","root","input_v","lunge_v","external_v","actual","lunge_request","lunge_actual","wall_loss","foot_error","planted","feet","events","tip","trace","tip_view","shaft_axis","axial_error_deg","torso_margin","shaft_length","held","body_t","weapon_t","squash","trail","pelvis","chest","hand","weapon_center","section_transforms","tip_velocity_mps","tip_root_velocity_mps","max_section_step_deg","anchor_id","anchor_switch","anchor_world","anchor_side_m","weapon_side_m","plane_normal","tip_height_m","guard_rules","guard_probe_margin_m","guard_tip_correction_m","guard_axis_correction_deg","guard_trim_m","torso_intersects","authored_stage","hold_start_tick","hold_end_exclusive","hold_edge","logic_contact_window","display_contact_window","view_action_id"]
	var scenario := "gap"
	var folder := ""
	var captures := false
	var rate := 60
	var case_mode := 0
	var clean := false
	var entries: Array[Dictionary] = []
	var phase_events: Array = []
	var checks: Array[String] = []
	var measured := -1
	var stop_at := 230
	var digest := HashingContext.new()
	var want_frames := {}
	var pins := PackedStringArray()
	var finishing := false

	func _ready() -> void:
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--case="): scenario = arg.get_slice("=", 1)
			if arg.begins_with("--out="): folder = arg.get_slice("=", 1)
			if arg.begins_with("--rate="): rate = arg.get_slice("=", 1).to_int()
			if arg.begins_with("--ab="): case_mode = arg.get_slice("=", 1).to_int()
			if arg == "--slice-frames": captures = true
			if arg == "--slice-clean": clean = true
			if arg.begins_with("--slice-pins="): pins = arg.get_slice("=", 1).split(",")
		super._ready()
		var id := "thrust"
		var start := Vector3.ZERO
		var aim := default_aim
		var target := aim * 2.75
		match scenario:
			"gap": target = aim * 2.97
			"assist": target = aim.rotated(Vector3.UP, deg_to_rad(19.0)) * 2.48
			"cone": target = aim.rotated(Vector3.UP, deg_to_rad(36.0)) * 2.48
			"wall":
				aim = forward
				start = _wall_pos() - aim * 0.68
				target = start + aim * 2.97
			"wall_sweep":
				id = "heavy"
				aim = forward
				start = _wall_pos() - aim * 0.53
				target = start + aim * 2.97
			"heavy","heavy_buffer","multi","multi_same","ab_heavy":
				id = "heavy"
				target = aim * 1.7
			"ab_light":
				id = "light"
				target = aim * 1.5
			"level_light":
				id = "light"
				target = aim * 1.6
			"charge","charge_cancel","charge_move","charge_tap":
				id = "charge_slash" if combat_slice else "charge_wave"
				target = aim * 1.55
			"combo":
				id = ""
				target = aim * 1.42
			"double","double_cancel":
				id = "double_thrust" if combat_slice else "thrust"
				target = aim * 1.85
			"close": target = aim * 0.72
			"turn_heavy","turn_light":
				id = "heavy" if scenario == "turn_heavy" else "light"
				target = aim * 1.57
		mode = case_mode
		sim.select_recipe(id)
		_reset(start, aim, target)
		if scenario == "multi":
			sim.probe_targets["second"] = target + aim.cross(Vector3.UP) * 0.08
		if scenario == "multi_same":
			sim.probe_targets["second"] = target + aim * 0.008
		replaying = true
		ui.hide()
		clean_silhouette = clean
		show_range = not clean
		show_feet = not clean
		digest.start(HashingContext.HASH_SHA256)

	func _commands(t: int) -> Dictionary:
		var aim := forward if scenario in ["wall","wall_sweep"] else default_aim
		var move := Vector3.ZERO
		var attack := t == 20
		var dodge := false
		var charge := false
		match scenario:
			"combo": attack = t in [20,36,55,82]
			"charge","charge_move": charge = t >= 20 and t < 88
			"charge_cancel":
				charge = t >= 20 and t < 88
				dodge = t == 60
				attack = t == 20 or t == 93
			"double_cancel": dodge = t == 32
			"heavy_buffer": dodge = t == 36
			"ab_light","ab_heavy": move = aim if t in range(10,95) else Vector3.ZERO
			"turn_heavy","turn_light":
				move = aim.cross(Vector3.UP) if t in range(12, 46) else Vector3.ZERO
				aim = aim.rotated(Vector3.UP, deg_to_rad(28.0)) if t >= 22 else aim
			"wall_sweep": move = aim if t in range(10, 47) else Vector3.ZERO
		if scenario == "charge_move":
			move = aim.cross(Vector3.UP) if t in range(5, 115) else Vector3.ZERO
		return {"move":move,"aim":aim,"attack":attack,"dodge":dodge,"charge":charge}

	func _physics_process(dt: float) -> void:
		if freeze_capture or sim.body == null:
			return
		var input := _commands(sim.tick + 1)
		super._physics_process(dt)
		var s := sim.snapshot()
		var item := {"tick":sim.tick,"recipe":sim.p.id,"move":input.move,"aim":input.aim,"attack":input.attack,
			"dodge":input.dodge,"charge":input.charge,"clock":sim.clock,"assist":s.get("assist", {}),"root":actor.global_position,
			"input_v":sim.input_v,"lunge_v":sim.lunge_v,"external_v":sim.external_v,"actual":sim.actual,"lunge_request":sim.lunge_requested,
			"lunge_actual":sim.lunge_actual,"wall_loss":sim.last_collision_loss,"foot_error":sim.foot_root_correction_m,"planted":s.planted,
			"feet":s.feet,"events":sim.events.duplicate(true),"tip":s.tip,"trace":s.module_trace}
		for e in sim.events:
			if e.name != "Foot":
				phase_events.append(e.duplicate(true))
				if e.name in ["Windup","Release","ChargeFull","ContactPeak","FollowThrough","RecoverControl","Hit","Strike2Peak"]:
					want_frames[sim.tick] = e.name
				if e.name == "VisualContact":
					var steps := int(e.value.get_slice(":", 1))
					want_frames[sim.tick + steps] = "HoldExit"
					want_frames[sim.tick + steps + 3] = "Handoff"
				if e.name == "Strike1Close":
					want_frames[sim.tick + 2] = "Withdraw"
		var authority := item.duplicate()
		authority.events = item.events.filter(func(e): return e.name != "VisualContact")
		digest.update(var_to_bytes(authority))
		entries.append(item)
		if sim.tick >= stop_at:
			freeze_capture = true

	func _process(dt: float) -> void:
		if sim.body == null or finishing:
			return
		super._process(dt)
		if sim.tick > 0 and sim.tick != measured:
			measured = sim.tick
			var v: Dictionary = weapon.whitebox_sample()
			var row := entries[sim.tick - 1]
			var torso_margin := float(v.get("guard_margin_m", 0.0))
			if not combat_slice and v.get("joints", []).size() == 4:
				torso_margin = INF
				var torso: Array = puppet.torso_guard()
				for i in range(3):
					torso_margin = minf(torso_margin, Guard.margin(v.joints[i], v.joints[i + 1], torso, float(v.shaft_radius_m)))
			var axial := 0.0
			var view_t := float(v.get("sample_t", -1.0))
			var view_contact: bool = view_t >= float(sim.p.markers.ContactOpen) and view_t <= float(sim.p.markers.ContactClose)
			if sim.p.has("strike_windows"):
				view_contact = sim.p.strike_windows.any(func(w): return view_t >= float(w[0]) and view_t <= float(w[2]))
			if sim.p.module == "LineThrust" and view_contact:
				var shaft: Vector3 = v.get("shaft_axis", Vector3.ZERO)
				shaft.y = 0.0
				axial = rad_to_deg(shaft.angle_to(sim.attack_dir))
			row.merge({"view_t":v.get("sample_t", sim.clock),"held":v.get("held_contact", false),"tip_view":v.get("solid_tip", Vector3.ZERO),
				"shaft_axis":v.get("shaft_axis", Vector3.ZERO),"torso_margin":torso_margin,"shaft_length":v.get("solid_length_m", 0.0),
				"axial_error_deg":axial,
				"body_t":puppet.upper_pose_sample_s,"weapon_t":v.get("sample_t", sim.clock),"squash":dummy_root.scale.y,
				"trail":weapon.active_trail_samples,"pelvis":puppet.get_node("hip_blocks").global_position,
				"chest":puppet.get_node("chest").global_position,"hand":puppet.get_node("hand_right").global_position}, true)
			if combat_slice:
				_diagnostic_sample(row, v)
			if captures and (want_frames.has(sim.tick) or str(sim.tick) in pins):
				var image_tick := sim.tick
				var label: String = want_frames.get(image_tick, "Trace")
				await RenderingServer.frame_post_draw
				if get_viewport().get_texture().get_image().save_png(folder.path_join("%03d_%s.png" % [image_tick,label])) != OK:
					checks.append("frame write failed")
		if freeze_capture and not finishing:
			finishing = true
			_finish()

	func _diagnostic_sample(row: Dictionary, v: Dictionary) -> void:
		var segments: Array = v.get("sections", [])
		if segments.size() == 3:
			var bend_deg := 0.0
			for i in range(2):
				var a: Quaternion = segments[i].rotation
				var b: Quaternion = segments[i+1].rotation
				bend_deg += rad_to_deg((a * Vector3.UP).angle_to(b * Vector3.UP))
			row.merge({"bread_impact":v.bread_impact, "bend_deg":bend_deg,
				"bread_axial_scale":v.bread_axial_scale, "bread_radial_scale":v.bread_radial_scale,
				"bread_rest_length_m":v.bread_rest_length_m, "shaft_radius_m":v.shaft_radius_m,
				"bread_reach_mask_m":v.bread_reach_mask_m, "bread_mesh_length_m":v.bread_mesh_length_m,
				"ghost_length_m":v.ghost_length_m, "camera_kick_m":camera_offset.length()})
		var root_pos: Vector3 = row.root
		var prior: Dictionary = entries[sim.tick - 2] if sim.tick >= 2 else {}
		var facing: Vector3 = v.get("presentation_facing", sim.facing)
		var rightward := facing.cross(Vector3.UP)
		var anchor: Vector3 = puppet.weapon_anchor()
		# ID and side are observations from the existing provider, not new
		# routing controls. Signed side may cross zero in a designed sweep.
		var anchor_id := str(sim.p.get("anchor_tag", "palm"))
		if anchor_id == "paired" and float(v.get("sample_t", -1.0)) < 0.0:
			anchor_id = "palm"
		var hold_in := int(sim.slice_hold.get("tick", -1))
		var held: bool = row.held
		var was_held: bool = prior.get("held", false)
		var tip: Vector3 = row.tip_view
		var joints: Array = v.get("joints", [])
		var center: Vector3 = (Vector3(joints[0]) + Vector3(joints[-1])) * 0.5 if joints.size() == 4 else Vector3.ZERO
		row.merge({"weapon_center":center,"section_transforms":segments,"anchor_id":anchor_id,"anchor_world":anchor,
			"anchor_side_m":(anchor - root_pos).dot(rightward), "weapon_side_m":(center - root_pos).dot(rightward) if not segments.is_empty() else null,
			"anchor_switch":not prior.is_empty() and prior.get("anchor_id","") != anchor_id,
			"plane_normal":Vector3.UP,"tip_height_m":tip.y-root_pos.y,"guard_rules":v.guard_rules,
			"guard_probe_margin_m":v.guard_probe_margin_m,"guard_tip_correction_m":v.guard_tip_correction_m,
			"guard_axis_correction_deg":v.guard_axis_correction_deg,"guard_trim_m":v.guard_trim_m,
			"torso_intersects":not segments.is_empty() and float(row.torso_margin) < 0.0,"authored_stage":v.authored_stage,
			"hold_start_tick":hold_in, "hold_end_exclusive":hold_in + int(sim.slice_hold.get("steps",0)) if hold_in >= 0 else -1,
			"hold_edge":("start" if held else "exit") if held != was_held else "",
			"logic_contact_window":v.logic_contact_window,"display_contact_window":v.display_contact_window,
			"view_action_id":sim.serial},true)
		var old_segments: Array = prior.get("section_transforms", [])
		if segments.size() == 3 and old_segments.size() == 3:
			var dt := 1.0 / float(Engine.physics_ticks_per_second)
			row.tip_velocity_mps = (tip - prior.tip_view) / dt
			row.tip_root_velocity_mps = ((tip - root_pos) - (prior.tip_view - prior.root)) / dt
			var max_angle := 0.0
			for i in range(3):
				var old_q: Quaternion = old_segments[i].rotation
				var new_q: Quaternion = segments[i].rotation
				max_angle = maxf(max_angle, rad_to_deg(2.0 * acos(clampf(absf(old_q.dot(new_q)), 0.0, 1.0))))
			row.max_section_step_deg = max_angle
			var section_step := 0.0
			for i in range(3):
				var section_center: Vector3 = segments[i].center
				section_step = maxf(section_step, (section_center - root_pos).distance_to(old_segments[i].center - prior.root))
			row.section_step_m = section_step
		var rail: Dictionary = v.get("rail", {})
		row.bread_stage = int(v.get("bread_stage", 0))
		if rail.is_empty() or joints.size() != 4:
			return
		var n: Vector3 = rail.plane
		var rail_facing: Vector3 = rail.facing
		var side := rail_facing.cross(Vector3.UP)
		var actual_guide: Vector3 = rail.anchor
		row.anchor_id = rail.anchor_id
		row.anchor_world = actual_guide
		row.anchor_side_m = (actual_guide - root_pos).dot(side)
		row.anchor_switch = prior.has("anchor_id") and prior.get("anchor_id") != rail.anchor_id
		row.plane_normal = n
		row.rail_side = rail.side
		row.yield = rail.yield
		row.tail_shift_m = rail.tail_shift_m
		row.tail_inset_m = rail.tail_inset_m
		row.anchor_shift_m = rail.anchor_shift_m
		row.rail_plane_error_m = 0.0
		for joint: Vector3 in joints:
			row.rail_plane_error_m = maxf(row.rail_plane_error_m, absf((joint - root_pos - Vector3.UP * float(rail.plane_offset_m)).dot(n)))
		if sim.p.module == "LineThrust":
			row.rail_min_poke_side_m = minf((joints[2] - root_pos).dot(side), (joints[3] - root_pos).dot(side))
		if row.display_contact_window:
			var end: Vector3 = v.logic_tip
			row.rail_active_tip_error_m = Vector2(tip.x - end.x, tip.z - end.z).length()
			var raw_tip := Trajectory.point(root_pos, rail_facing, sim.p, Trajectory.phase_at(float(row.view_t), sim.p))
			var shortfall := maxf(0.0, raw_tip.distance_to(root_pos) - end.distance_to(root_pos))
			row.wall_crop_m = 0.0
			if shortfall > 0.05:
				var h := Vector3.UP * 0.55
				var query := PhysicsRayQueryParameters3D.create(root_pos + h, raw_tip + h, 1)
				if not actor.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
					row.wall_crop_m = shortfall
		if prior.has("rail_side") and int(prior.view_action_id) == sim.serial:
			row.anchor_step_m = (actual_guide - root_pos).distance_to(prior.anchor_world - prior.root)
		if sim.p.id == "charge_slash" and float(row.view_t) >= 0.0 and float(row.view_t) < float(sim.p.markers.Release):
			var leg_margin := INF
			row.rail_load_min_side_m = INF
			for joint: Vector3 in joints:
				row.rail_load_min_side_m = minf(row.rail_load_min_side_m, (joint - root_pos).dot(side))
			for limb in ["left", "right"]:
				var thigh: Vector3 = puppet.get_node("thigh_" + limb).global_position
				var calf: Vector3 = puppet.get_node("calf_" + limb).global_position
				var boot: Vector3 = puppet.get_node("boot_" + limb).global_position
				for i in range(3):
					var upper := Geometry3D.get_closest_points_between_segments(joints[i], joints[i+1], thigh, calf)
					var lower := Geometry3D.get_closest_points_between_segments(joints[i], joints[i+1], calf, boot)
					leg_margin = minf(leg_margin, minf(upper[0].distance_to(upper[1]), lower[0].distance_to(lower[1])) - 0.095 - float(v.shaft_radius_m))
			row.leg_margin_m = leg_margin

	func _finish() -> void:
		var count_by := {}
		var yaw := 0.0
		var assist_request := 0.0
		var bad := 0
		var foot := 0.0
		var min_margin := INF
		var last_yaw := 0.0
		var yaw_step := 0.0
		var after_release := false
		var active_yaw_delta := 0.0
		var max_hold_drift := 0.0
		var peak_exit_step := 0.0
		var max_phase_speed := 0.0
		var max_axial := 0.0
		var held_sync := 0.0
		var axis_change := 0.0
		var prev := {}
		var hold_count := 0
		var first_hold := -1000
		var hold_spans := []
		var held_press_progress := 0.0
		var charge_speed := 0.0
		var slots: Array = []
		var strike_ids: Array = []
		var rail_result := {"active_samples":0,"severe_torso_steps":0,"sustained_torso_steps":0,"max_sustained_run_steps":0,
			"max_plane_error_m":0.0,"side_fault_steps":0,"anchor_switches":0,"max_guide_step_m":0.0,"max_active_tip_error_m":0.0,
			"max_tip_speed_mps":0.0,"max_section_step_m":0.0,"max_section_step_deg":0.0,
			"max_cropped_tip_speed_mps":0.0,"cropped_steps":0,"min_load_leg_gap_m":null,
			"max_anchor_shift_m":0.0,"max_tail_shift_m":0.0}
		var run := 0
		for row in entries:
			var angle := float(row.assist.get("yaw_deg", 0.0))
			yaw = maxf(yaw, absf(angle))
			if not after_release:
				yaw_step = maxf(yaw_step, absf(angle - last_yaw))
			for e in row.events:
				if e.name == "Release":
					after_release = true
				count_by[e.name] = int(count_by.get(e.name, 0)) + 1
				if e.name == "Windup": slots.append(row.recipe)
				if e.name == "Hit": strike_ids.append(e.strike_id)
				if e.name == "VisualContact":
					first_hold = int(row.tick)
					hold_spans.append(int(e.value.get_slice(":", 1)))
			if after_release and row.clock >= 0.0 and scenario in ["assist","cone","gap"]:
				active_yaw_delta = maxf(active_yaw_delta, absf(angle - last_yaw) if not row.events.any(func(e): return e.name == "Release") else 0.0)
			last_yaw = angle
			assist_request = maxf(assist_request, float(row.assist.get("requested_m", 0.0)))
			foot = maxf(foot, row.foot_error)
			max_axial = maxf(max_axial, float(row.get("axial_error_deg", 0.0)))
			if row.get("shaft_length", 0.0) > 0.03 and row.has("torso_margin"):
				min_margin = minf(min_margin, row.torso_margin)
				bad += int(row.torso_margin < -0.001)
			if row.has("torso_margin") and float(row.clock) >= 0.0:
				rail_result.severe_torso_steps += int(float(row.torso_margin) < -0.080)
				if float(row.torso_margin) < -0.045:
					run += 1
					rail_result.max_sustained_run_steps = maxi(rail_result.max_sustained_run_steps, run)
					rail_result.sustained_torso_steps += 1 if run > 3 else (3 if run == 3 else 0)
				else:
					run = 0
			else:
				run = 0
			if row.has("rail_side"):
				var same_action: bool = not prev.is_empty() and prev.get("view_action_id", -1) == row.view_action_id
				rail_result.max_plane_error_m = maxf(rail_result.max_plane_error_m, row.rail_plane_error_m)
				rail_result.max_anchor_shift_m = maxf(rail_result.max_anchor_shift_m, row.anchor_shift_m)
				rail_result.max_tail_shift_m = maxf(rail_result.max_tail_shift_m, row.tail_shift_m)
				rail_result.side_fault_steps += int(row.get("rail_min_poke_side_m", 1.0) < -0.001 or float(row.anchor_side_m) < 0.0
					or row.get("rail_load_min_side_m", 1.0) < 0.0)
				rail_result.anchor_switches += int(same_action and row.anchor_switch)
				rail_result.max_guide_step_m = maxf(rail_result.max_guide_step_m, row.get("anchor_step_m", 0.0))
				if row.has("rail_active_tip_error_m"):
					rail_result.active_samples += 1
					rail_result.max_active_tip_error_m = maxf(rail_result.max_active_tip_error_m, row.rail_active_tip_error_m)
				if row.has("leg_margin_m"):
					var old_leg: Variant = rail_result.min_load_leg_gap_m
					rail_result.min_load_leg_gap_m = minf(old_leg, row.leg_margin_m) if old_leg != null else row.leg_margin_m
				if (row.clock >= 0.0 or prev.get("clock", -1.0) >= 0.0) and row.has("tip_root_velocity_mps"):
					var speed: Vector3 = row.tip_root_velocity_mps
					var cropped := float(row.get("wall_crop_m",0.0)) > 0.05 or float(prev.get("wall_crop_m",0.0)) > 0.05
					if cropped:
						rail_result.max_cropped_tip_speed_mps = maxf(rail_result.max_cropped_tip_speed_mps, speed.length())
						rail_result.cropped_steps += 1
					else:
						rail_result.max_tip_speed_mps = maxf(rail_result.max_tip_speed_mps, speed.length())
						rail_result.max_section_step_m = maxf(rail_result.max_section_step_m, row.section_step_m)
						rail_result.max_section_step_deg = maxf(rail_result.max_section_step_deg, row.max_section_step_deg)
			if row.charge and row.tick >= 65 and row.tick < 88 and row.clock >= 0.0:
				charge_speed = maxf(charge_speed, row.input_v.length())
			if row.get("held", false):
				hold_count += 1
				held_sync = maxf(held_sync, absf(row.body_t - row.weapon_t))
				if prev.get("held", false) and int(row.tick) == int(prev.tick) + 1:
					max_hold_drift = maxf(max_hold_drift, (row.tip_view - row.root).distance_to(prev.tip_view - prev.root))
					axis_change = maxf(axis_change, rad_to_deg(row.shaft_axis.angle_to(prev.shaft_axis)))
					held_press_progress = maxf(held_press_progress, row.clock - prev.clock)
			if row.tick - first_hold in range(1, 14) and int(row.tick) == int(prev.get("tick",0)) + 1 and row.get("view_t", -1.0) >= 0.0 and prev.get("view_t", -1.0) >= 0.0:
				peak_exit_step = maxf(peak_exit_step, (row.tip_view - row.root).distance_to(prev.tip_view - prev.root))
				max_phase_speed = maxf(max_phase_speed, 60.0 * (row.view_t - prev.view_t))
			prev = row
		if foot > 0.0001: checks.append("foot modified root")
		if combat_slice:
			if experimental_torso_guard:
				# Keep the historical experiment's gates. With the guard
				# isolated these two values are measurements for diagnosis.
				if bad > 0: checks.append("visible shaft intersected the torso envelope")
				if max_axial > 3.0: checks.append("poke shaft looked like a parry instead of following the strike axis")
			if yaw > 12.001 or yaw_step > 2.001 or active_yaw_delta > 0.001: checks.append("assist exceeded its angular contract")
			if scenario == "gap" and (assist_request < 0.099 or int(count_by.get("Hit", 0)) != 1): checks.append("0.10 m gap was not bridged")
			if scenario == "assist" and (yaw < 7.0 or int(count_by.get("Hit", 0)) != 1): checks.append("valid off-axis target not acquired")
			if scenario in ["wall","cone"] and (assist_request > 0.001 or int(count_by.get("Hit", 0)) != 0 or yaw > 0.001): checks.append("wall/outside cone acquired")
			if scenario == "combo" and (slots != ["light","thrust","double_thrust","heavy"] or count_by.get("CommitPoint",0) != 4 or strike_ids.size() != 5 or strike_ids[2] == strike_ids[3]):
				checks.append("combo or two strikes not distinct")
			if scenario == "double" and (count_by.get("Hit",0) != 2 or strike_ids[0] == strike_ids[1] or count_by.get("CommitPoint",0) != 1):
				checks.append("double poke must hit twice in one committed action")
			if scenario == "double_cancel" and (count_by.get("DodgeStart",0) != 1 or count_by.get("Strike2Open",0) != 0 or count_by.get("CommitPoint",0) != 1):
				checks.append("between-poke dodge did not cancel only the second strike")
			if scenario == "heavy_buffer":
				var expected := phase_events.filter(func(e): return e.name in ["FollowThrough","DodgeStart"])
				var queued := phase_events.any(func(e): return e.name == "BufferQueued" and e.tick == 36 and str(e.value).begins_with("dodge:"))
				if not queued or expected.size() != 2 or expected[0].tick != expected[1].tick or int(count_by.get("HitStopStart",0)) != 1:
					checks.append("dodge buffered during contact did not execute when FollowThrough opened")
			if scenario == "charge_cancel":
				var commits := phase_events.filter(func(e): return e.name == "CommitPoint")
				if count_by.get("DodgeStart",0) != 1 or commits.size() != 1 or commits[0].action_id != 2 or slots != ["charge_slash","charge_slash"]:
					checks.append("pre-commit dodge changed the action count or next recipe")
			if scenario in ["charge","charge_move"] and (count_by.get("ChargeFull",0) != 1 or not phase_events.any(func(e): return e.name == "Release" and e.tick == 88)):
				checks.append("full charge did not wait for release")
			if scenario == "charge_move" and (charge_speed < 0.12 or charge_speed > 0.84): checks.append("charged movement is not slowed to its configured input")
			if scenario in ["multi","multi_same"] and (count_by.get("Hit",0) != 2 or count_by.get("HitStopStart",0) != 1 or hold_spans.size() != 1):
				checks.append("multitarget repeated contact feedback")
			if scenario == "multi_same":
				var hits := phase_events.filter(func(e): return e.name == "Hit")
				if hits.size() != 2 or hits[0].tick != hits[1].tick: checks.append("same-step double target was not exercised")
			if rate == 60 and (held_sync > 0.000001 or max_hold_drift > 0.002):
				checks.append("weapon/body sample is out of sync or slides during hold")
			if rate == 60 and scenario in ["charge","heavy","multi","multi_same"] and (hold_spans.is_empty() or hold_count != int(hold_spans[0]) or peak_exit_step > 0.97 or held_press_progress < 0.016 or max_phase_speed > 1.7 or axis_change > 2.0):
				checks.append("hold length, advancing clock or exit continuity failed")
		var file := FileAccess.open(folder.path_join("steps.csv"), FileAccess.WRITE)
		if file == null: get_tree().quit(2); return
		file.store_csv_line(PackedStringArray(KEYS + RAIL_KEYS + IMPACT_KEYS))
		for entry in entries:
			var cells := PackedStringArray()
			for k in KEYS + RAIL_KEYS + IMPACT_KEYS: cells.append(JSON.stringify(_plain(entry.get(k, null))))
			file.store_csv_line(cells)
		file.close()
		var report := {"scenario":scenario,"slice":combat_slice,"experimental_torso_guard":experimental_torso_guard,"fps":rate,"rows":entries.size(),"sampled_view_steps":entries.filter(func(row): return row.has("body_t")).size(),"events":phase_events,"counts":count_by,
			"digest":digest.finish().hex_encode(),"checks":checks,"pass":checks.is_empty(),"root_error_m":foot,
			"yaw_deg":yaw,"yaw_step_deg":yaw_step,"active_yaw_delta_deg":active_yaw_delta,"assist_request_m":assist_request,"max_poke_axis_error_deg":max_axial,
			"penetration_samples":bad,"min_margin_m":min_margin if is_finite(min_margin) else null,
			"hold_steps":hold_count,"hold_events":hold_spans,"relative_tip_drift_m":max_hold_drift,"exit_max_step_m":peak_exit_step,
			"phase_speed_max":max_phase_speed,"logic_advance_during_hold_s":held_press_progress,"body_weapon_time_error_s":held_sync,"held_axis_step_deg":axis_change,"charge_speed_mps":charge_speed,
			"recipes":slots,"strike_ids":strike_ids,"bread_stage":continuous_bread_stage,"rail":rail_result}
		var json := FileAccess.open(folder.path_join("summary.json"), FileAccess.WRITE)
		if json == null: get_tree().quit(2); return
		json.store_line(JSON.stringify(_plain(report), "\t"))
		json.close()
		get_tree().quit(0 if checks.is_empty() else 3)

	func _plain(value: Variant) -> Variant:
		if value is Vector3: return [value.x,value.y,value.z]
		if value is Quaternion: return [value.x,value.y,value.z,value.w]
		if value is Dictionary:
			var out := {}
			for key in value: out[key] = _plain(value[key])
			return out
		if value is Array:
			var out := []
			for child in value: out.append(_plain(child))
			return out
		return value

func _initialize() -> void:
	root.add_child(Replay.new())
