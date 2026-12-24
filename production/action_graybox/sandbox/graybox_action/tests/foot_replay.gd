extends SceneTree
## Replays the recording's approach, attack, retreat, and return with fixed inputs.
## The video has no input log; this is a reconstructed reproduction, not a trace of it.

class Replay extends "res://sandbox/graybox_action/main.gd":
	const COLUMNS := ["tick", "phase", "attack_action", "clock_s", "hitstop_s", "attack", "dodge", "move", "aim", "root_world", "root_requested_mps", "root_velocity_after_slide_mps", "root_actual_mps", "root_delta_m", "input_mps", "lunge_mps", "external_mps", "collision_loss_m", "slide_count", "slide_normal_world", "foot_support_events", "foot_reason", "swing_phase", "left", "right", "events", "gait"]
	var test_name := "circle"
	var duration := END_TICK
	var dest := ""
	var test_frame := 0
	var seen := -1
	var steps: Array[Dictionary] = []
	var authority := HashingContext.new()
	var last_sample: Dictionary
	var peak_error := 0.0
	var peak_error_step := 0
	var peak_planted := 0.0
	var both_lag_steps := 0
	var longest_stall := 0
	var stall := 0
	var leg_length_error := 0.0
	var hitstop_steps := 0
	var collisions := 0
	var event_counts := {}
	var check_gait := false
	var prior_contacts: Array[Dictionary] = []

	func _ready() -> void:
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--foot-case="): test_name = arg.substr(12)
			if arg.begins_with("--foot-out="): dest = arg.substr(11)
			if arg.begins_with("--foot-frame="): test_frame = int(arg.substr(13))
			if arg == "--gait-assert": check_gait = true
		super._ready()
		if test_name == "wall":
			_reset(_wall_pos() - forward * 0.69, forward, _wall_pos() + forward * 0.5)
		if test_name == "chain":
			sim.probe_targets = {"probe_2":sim.target + right * 0.01}
		if test_name in ["gait_run", "gait_pivot"] or test_name.begins_with("gait_aim_"):
			duration = 360
		if test_name.begins_with("gait_aim_"):
			# Center the straight test path on the existing stage floor.
			_reset(-_fixed_aim_move() * 3.0, default_aim, sim.target)
		replaying = true
		authority.start(HashingContext.HASH_SHA256)

	func _commands(t: int) -> Dictionary:
		var move := Vector3.ZERO
		var aim := (sim.target - actor.global_position).normalized()
		var attack := false
		var dodge := false
		match test_name:
			"gait_tap":
				move = right if t in [10, 24] else Vector3.ZERO
			"gait_run":
				move = right if t in range(10, 259) else (-right if t in range(273, 322) else Vector3.ZERO)
			"gait_pivot":
				move = right if t in range(10, 220) else (-right if t in range(220, 342) else Vector3.ZERO)
			"gait_aim_left", "gait_aim_right", "gait_aim_back":
				aim = default_aim
				if t in range(10, 220):
					move = _fixed_aim_move()
			"gait_attack":
				move = right if t in range(10, 243) else Vector3.ZERO
				attack = t == 200
			"circle":
				if t in range(1, 32): move = right
				elif t in range(32, 124): move = -right
				elif t in range(124, 218): move = right
				attack = t in [14, 72, 173]
			"retreat":
				move = -default_aim if t <= 162 else Vector3.ZERO
				aim = default_aim
				attack = t in [48, 110]
			"advance":
				move = forward if t <= 146 else Vector3.ZERO
				aim = forward
				attack = t in [20, 65, 111]
			"turn":
				move = right if t < 115 else -right
				aim = default_aim if t < 62 or t > 161 else -default_aim
				attack = t in [35, 88, 151]
				dodge = t == (103 if mode < 2 else 104)
			"wall":
				move = forward if t < 143 else -forward
				aim = forward
				attack = t in [12, 69, 121, 160]
			"chain":
				aim = default_aim
				attack = t in ([12, 27, 48] if mode < 2 else [12, 42, 80])
			"run":
				move = -right if t < 216 else Vector3.ZERO
		return {"move":move,"aim":aim,"attack":attack,"dodge":dodge}

	func _fixed_aim_move() -> Vector3:
		var side := default_aim.cross(Vector3.UP)
		return -default_aim if test_name == "gait_aim_back" else (side if test_name == "gait_aim_right" else -side)

	func _physics_process(dt: float) -> void:
		if freeze_capture:
			return
		last_sample = _commands(sim.tick + 1)
		super._physics_process(dt)
		if sim.tick < duration:
			replaying = true
		if sim.tick >= duration or (test_frame > 0 and sim.tick >= test_frame):
			freeze_capture = true

	func _process(dt: float) -> void:
		super._process(dt)
		if test_frame > 0 and test_name.begins_with("gait_"):
			# Same yaw, pitch and zoom as the playable fixed camera. Center the
			# diagnostic crop on the runner so sustained runs stay in the frame.
			camera.position = camera_base + actor.global_position
		if sim.tick <= 0 or sim.tick == seen:
			return
		seen = sim.tick
		_sample_grounded_pose()
		if not freeze_capture:
			return
		if test_frame > 0:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(dest.path_join("%s_%d_tick%d.png" % [test_name,mode+1,seen]))
		_finish()

	func _sample_grounded_pose() -> void:
		var legs: Array[Dictionary] = []
		var requested := sim.last_requested
		var actual := sim.actual
		for i in range(2):
			var leg := _leg(i)
			var error: float = leg.sole_error_m
			if sim.feet.planted[i]: peak_planted = maxf(peak_planted,error)
			if error > peak_error:
				peak_error = error
				peak_error_step = sim.tick
			leg_length_error = maxf(leg_length_error, maxf(absf(leg.thigh_m - 0.385), absf(leg.shin_m - 0.375)))
			legs.append(leg)
		var is_drag: bool = sim.phase_name != "Dodge" and actual.length() > 0.8 and legs[0].sole_error_m > 0.12 and legs[1].sole_error_m > 0.12
		if is_drag:
			both_lag_steps += 1
			stall += 1
			longest_stall = maxi(longest_stall, stall)
		else:
			stall = 0
		var slide := actor.get_slide_collision_count()
		if slide > 0: collisions += 1
		if sim.hitstop > 0.0: hitstop_steps += 1
		var battle_events: Array = []
		for ev in sim.events:
			if ev.name != "Foot":
				battle_events.append(ev)
				var key: String = ev.name + (":" + ev.value if ev.name == "Cancel" else "")
				event_counts[key] = int(event_counts.get(key,0)) + 1
		authority.update(var_to_bytes([sim.tick,actor.global_position,requested,actual,actor.velocity,sim.input_v,sim.lunge_v,sim.external_v,sim.last_collision_loss,sim.lunge_requested,sim.lunge_actual,sim.clock,sim.hitstop,sim.buffer,battle_events]))
		steps.append({"tick":sim.tick,"phase":sim.phase_name,"attack_action":sim.serial,"clock_s":sim.clock,"hitstop_s":sim.hitstop,"attack":last_sample.attack,"dodge":last_sample.dodge,"move":_xyz(last_sample.move),"aim":_xyz(last_sample.aim),"root_world":_xyz(actor.global_position),"root_requested_mps":_xyz(requested),"root_velocity_after_slide_mps":_xyz(actor.velocity),"root_actual_mps":_xyz(actual),"root_delta_m":_xyz(sim.last_delta),"input_mps":_xyz(sim.input_v),"lunge_mps":_xyz(sim.lunge_v),"external_mps":_xyz(sim.external_v),"collision_loss_m":_xyz(sim.last_collision_loss),"slide_count":slide,"slide_normal_world":_xyz(actor.get_slide_collision(0).get_normal()) if slide > 0 else [],"foot_support_events":sim.feet.events.duplicate(),"foot_reason":sim.feet.reason,"swing_phase":sim.feet.phase,"left":legs[0],"right":legs[1],"events":battle_events.map(func(ev): return str(ev.name)+":"+str(ev.value))})
		var gait: Dictionary = sim.feet.call("gait_snapshot") if sim.feet.has_method("gait_snapshot") else {}
		var chest: Node3D = puppet.get_node("chest")
		var hips: Node3D = puppet.get_node("hip_blocks")
		var head: Node3D = puppet.get_node("head")
		var shaft: Node3D = weapon.get("_root")
		var forward := -hips.global_basis.z
		forward.y = 0.0
		forward = forward.normalized()
		var travel: Vector3 = sim.snapshot().travel
		var center := hips.global_position + chest.global_basis.y * 0.28
		gait.measured_lean_deg = rad_to_deg(acos(clampf(chest.global_basis.y.normalized().dot(Vector3.UP),-1.0,1.0)))
		gait.hip_lean_deg = rad_to_deg(acos(clampf(hips.global_basis.y.normalized().dot(Vector3.UP),-1.0,1.0)))
		gait.head_lean_deg = rad_to_deg(acos(clampf(head.global_basis.y.normalized().dot(Vector3.UP),-1.0,1.0)))
		gait.pelvis_y_m = hips.global_position.y - actor.global_position.y
		gait.root_y_m = actor.global_position.y
		gait.chest_lead_along_travel_m = (chest.global_position - hips.global_position).dot(travel)
		var hip_heading := _flat_heading(hips)
		var chest_heading := _flat_heading(chest)
		gait.hip_aim_yaw_deg = rad_to_deg(sim.facing.signed_angle_to(hip_heading, Vector3.UP))
		gait.chest_hip_yaw_deg = rad_to_deg(hip_heading.signed_angle_to(chest_heading, Vector3.UP))
		gait.head_aim_yaw_deg = rad_to_deg(sim.facing.signed_angle_to(_flat_heading(head), Vector3.UP))
		gait.shaft_pitch_deg = rad_to_deg(asin(clampf(shaft.global_basis.y.normalized().y, -1.0, 1.0)))
		var flat_shaft := shaft.global_basis.y
		flat_shaft.y = 0.0
		gait.shaft_yaw_to_travel_deg = rad_to_deg(travel.signed_angle_to(flat_shaft.normalized(), Vector3.UP))
		gait.support_count = int(sim.feet.planted[0]) + int(sim.feet.planted[1])
		gait.support_error_m = maxf(legs[0].sole_error_m if legs[0].planted else 0.0,legs[1].sole_error_m if legs[1].planted else 0.0)
		gait.support_drift_m = 0.0
		gait.overreach_count = 0
		gait.planted_overreach_count = 0
		gait.balance_proxy_world = _xyz(center)
		gait.support_proxy_outside_m = null
		var outside := INF
		for i in range(2):
			var leg := legs[i]
			var point: Vector3 = sim.feet.feet[i]
			leg.sweep_rel_pelvis_m = (point - hips.global_position).dot(travel)
			leg.sweep_rel_root_m = (point - actor.global_position).dot(travel)
			if not leg.reachable: gait.overreach_count += 1
			if leg.planted:
				if not leg.reachable: gait.planted_overreach_count += 1
				if prior_contacts.size() == 2 and prior_contacts[i].planted:
					var previous: Array = prior_contacts[i].contact_world
					gait.support_drift_m = maxf(gait.support_drift_m, point.distance_to(Vector3(previous[0],previous[1],previous[2])))
				var offset := center - point
				var span := Vector2(maxf(0.0, absf(offset.dot(forward)) - 0.174),
					maxf(0.0, absf(offset.dot(forward.cross(Vector3.UP))) - 0.101))
				outside = minf(outside, span.length())
		if gait.support_count == 1:
			gait.support_proxy_outside_m = outside
		prior_contacts = legs
		steps[-1].gait = gait

	func _leg(i: int) -> Dictionary:
		var side := "left" if i == 0 else "right"
		var upper: Node3D = puppet.get_node("thigh_" + side)
		var lower: Node3D = puppet.get_node("calf_" + side)
		var knee_node: Node3D = puppet.get_node("knee_" + side)
		var boot: Node3D = puppet.get_node("boot_" + side)
		var contact: Vector3 = sim.feet.feet[i]
		var sole: Vector3 = puppet.visual_feet[i]
		var knee := knee_node.global_position
		var hip := upper.global_position * 2.0 - knee
		var ankle := lower.global_position * 2.0 - knee
		var shoe_offset := boot.global_basis * Vector3(0.0,-0.105,-0.055)
		var requested_ankle := contact - shoe_offset
		var measured_contact := sole
		var snapshot := sim.snapshot()
		if snapshot.t < 0.0 and snapshot.phase != "Dodge" and snapshot.gait.get("candidate", false) and snapshot.gait.state != "Suspended":
			var frame: Dictionary = snapshot.gait.feet_frames[i]
			requested_ankle = Vector3(frame.sole) - shoe_offset
			if frame.planted:
				# A rolling sole center is not the target of a loaded heel,
				# ball or toe. Keep the same metric/tolerance at the actual
				# contact and use the actual ankle request for reach.
				contact = frame.anchor
				measured_contact = puppet.get("visual_contacts")[i]
		var basis := Basis.looking_at(snapshot.facing, Vector3.UP)
		return {"planted":sim.feet.planted[i],"contact_world":_xyz(contact),"contact_body_local":_xyz(actor.to_local(contact)),"contact_facing_local":_xyz(basis.inverse() * (contact-actor.global_position)),"ik_target_world":_xyz(requested_ankle),"solved_ankle_world":_xyz(ankle),"hip_world":_xyz(hip),"knee_world":_xyz(knee),"sole_world":_xyz(sole),"effective_leg_m":0.760,"ik_max_m":0.756,"ik_requested_m":requested_ankle.distance_to(hip),"reachable":requested_ankle.distance_to(hip) <= 0.75601,"sole_error_m":measured_contact.distance_to(contact),"thigh_m":knee.distance_to(hip),"shin_m":ankle.distance_to(knee)}

	func _finish() -> void:
		var key := "%s_%d%s" % [test_name,mode+1,"_frame" if test_frame > 0 else ""]
		var summary := {"case":test_name,"mode":mode+1,"rows":steps.size(),"both_lag_steps":both_lag_steps,"longest_stall":longest_stall,"peak_sole_error_m":peak_error,"peak_error_step":peak_error_step,"peak_planted_error_m":peak_planted,"max_leg_length_error_m":leg_length_error,"collision_steps":collisions,"hitstop_steps":hitstop_steps,"events":event_counts,"authority_sha256":authority.finish().hex_encode()}
		var out := FileAccess.open(dest.path_join(key+".json"), FileAccess.WRITE)
		var csv := FileAccess.open(dest.path_join(key+".csv"),FileAccess.WRITE)
		if out == null or csv == null:
			get_tree().quit(2)
			return
		out.store_line(JSON.stringify(summary,"\t"))
		csv.store_csv_line(PackedStringArray(COLUMNS))
		for row in steps:
			var cells: PackedStringArray = []
			for col: String in COLUMNS:
				cells.append(JSON.stringify(row[col]))
			csv.store_csv_line(cells)
		print(JSON.stringify(summary))
		if check_gait and not _verify_gait():
			get_tree().quit(3)
			return
		get_tree().quit(0)

	func _verify_gait() -> bool:
		if test_name.begins_with("gait_aim_"):
			return _verify_fixed_aim_run()
		if test_name != "gait_run":
			return true
		var walk := steps.slice(39, 145)
		var run := steps.slice(179, 254)
		var double_support := 0
		var walk_min := INF
		for row in walk:
			double_support += int(row.gait.support_count == 2)
			walk_min = minf(walk_min, row.gait.pelvis_y_m)
		var walk_stride := _measured_stride(walk)
		var run_stride := _measured_stride(run)
		var supports := 0
		var flight := 0
		var low := INF
		var overreach := 0
		var outside := 0.0
		var max_drift := 0.0
		var chest_peak := 0.0
		var soles_clear := 0
		for row in run:
			var g: Dictionary = row.gait
			supports += int(g.support_count)
			flight += int(g.support_count == 0)
			soles_clear += int(g.support_count == 0 and minf(row.left.sole_world[1], row.right.sole_world[1]) > 0.001)
			low = minf(low, g.pelvis_y_m)
			outside = maxf(outside, float(g.support_proxy_outside_m) if g.support_proxy_outside_m != null else 0.0)
			max_drift = maxf(max_drift, g.support_drift_m)
			chest_peak = maxf(chest_peak, g.measured_lean_deg)
			overreach += int(g.planted_overreach_count)
		var measured_duty := float(supports) / maxf(1.0, 2.0 * run.size())
		var ratio := run_stride / maxf(walk_stride, 0.001)
		var ok := measured_duty >= 0.35 and measured_duty <= 0.45 and flight >= 5 and soles_clear >= 4 and low >= 0.76 and outside <= 0.02
		ok = ok and max_drift <= 0.002 and chest_peak <= 10.0 and overreach == 0
		ok = ok and double_support >= 4 and walk_min >= 0.76 and ratio >= 1.50 and ratio <= 1.90
		print(JSON.stringify({"steady_steps":run.size(),"measured_duty":measured_duty,"flight_steps":flight,"both_soles_off_floor_steps":soles_clear,
			"min_hip_m":low,"single_support_proxy_outside_m":outside,"planted_ik_overreach":overreach,
			"max_anchor_drift_m":max_drift,"chest_peak_deg":chest_peak,"walk_dual_support_steps":double_support,
			"walk_min_hip_m":walk_min,"walk_stride_m":walk_stride,"run_stride_m":run_stride,"run_walk_stride_ratio":ratio,"pass":ok}))
		return ok

	func _verify_fixed_aim_run() -> bool:
		var run := steps.slice(179, 215)
		var lead_min := INF
		var lead_max := -INF
		var hip_yaw := 0.0
		var twist := 0.0
		var head_yaw := 0.0
		var low := INF
		var flight := 0
		var planted_overreach := 0
		for row in run:
			var g: Dictionary = row.gait
			lead_min = minf(lead_min, g.chest_lead_along_travel_m)
			lead_max = maxf(lead_max, g.chest_lead_along_travel_m)
			hip_yaw = maxf(hip_yaw, absf(g.hip_aim_yaw_deg))
			twist = maxf(twist, absf(g.chest_hip_yaw_deg))
			head_yaw = maxf(head_yaw, absf(g.head_aim_yaw_deg))
			low = minf(low, g.pelvis_y_m)
			flight += int(g.support_count == 0)
			planted_overreach += int(g.planted_overreach_count)
		var ok := run.size() == 36 and lead_min >= 0.006 and lead_max <= 0.058 and low >= 0.76
		ok = ok and hip_yaw <= 65.0 and twist <= 35.0 and head_yaw <= 12.0 and flight >= 4 and planted_overreach == 0
		print(JSON.stringify({"case":test_name,"lead_min_m":lead_min,"lead_max_m":lead_max,"peak_hip_aim_yaw_deg":hip_yaw,
			"peak_chest_hip_twist_deg":twist,"peak_head_aim_yaw_deg":head_yaw,"min_hip_m":low,"flight_steps":flight,
			"planted_ik_overreach":planted_overreach,"pass":ok}))
		return ok

	func _flat_heading(node: Node3D) -> Vector3:
		var flat := -node.global_basis.z
		flat.y = 0.0
		return flat.normalized()

	func _measured_stride(window: Array) -> float:
		var prev := {}
		var stride_sum := 0.0
		var n := 0
		for row in window:
			for i in range(2):
				if not row.foot_support_events.any(func(e): return e.begins_with("land_%d_" % i)):
					continue
				var point: Array = (row.left if i == 0 else row.right).contact_world
				var xz := Vector2(point[0], point[2])
				if prev.has(i):
					stride_sum += xz.distance_to(prev[i])
					n += 1
				prev[i] = xz
		return stride_sum / maxi(1, n)

	func _xyz(v: Vector3) -> Array:
		return [v.x,v.y,v.z]

func _initialize() -> void:
	add_replay.call_deferred()

func add_replay() -> void:
	root.add_child(Replay.new())
