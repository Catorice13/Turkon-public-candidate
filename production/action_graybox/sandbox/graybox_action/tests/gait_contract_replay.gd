extends SceneTree
## Deterministic sandbox input and measurement. The renderer does not drive input.

class Replay extends "res://sandbox/graybox_action/main.gd":
	const COLUMNS := ["tick", "case", "mode", "move", "aim", "root_before", "root_world", "request_mps", "input_mps", "lunge_mps", "external_mps", "actual_delta", "actual_mps", "root_after_slide_residual_m", "root_foot_correction_m", "collision_loss", "collisions", "attack_phase", "clock_s", "hitstop_s", "gait_state", "phase", "phase_total", "phase_delta", "effective_displacement_m", "phase_expected_delta", "phase_error", "stride_m", "cadence_hz", "run_available", "flight", "duty_factor", "walk_blend", "run_blend", "flight_weight", "pose_weight", "settle_load", "settle_weight", "stop_s", "pivot_events", "battle_events", "feet", "pose"]
	const CASES := ["tap", "double", "fidget", "short_stop", "long_walk", "resume", "wall", "fold", "left", "right", "back", "attack", "long_run"]
	var scenario := ""
	var variant := "legacy"
	var destination := ""
	var check := false
	var physics_only := false
	var num_steps := 264
	var samples: Array[Dictionary] = []
	var requested_frames: Dictionary = {}
	var pending_frame := -1
	var root_digest := HashingContext.new()
	var logic_digest := HashingContext.new()
	var ground_digest := HashingContext.new()
	var last_phase := 0.0
	var stopping_direction := Vector3.ZERO
	var last_move := Vector3.ZERO
	var stop_tick := -1
	var previous_frames: Array = []
	var previous_pose := {}
	var previous_pose_tick := -1
	var previous_heel: Array = []
	var previous_ball: Array = []
	var previous_toe: Array = []
	var previous_visual_contacts: Array[Dictionary] = []
	var fail_io := false

	func _ready() -> void:
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--loc-replay="): scenario = arg.get_slice("=", 1)
			if arg.begins_with("--loc-out="): destination = arg.get_slice("=", 1)
			if arg.begins_with("--gait="): variant = arg.get_slice("=", 1)
			if arg == "--loc-assert": check = true
			if arg == "--loc-physics-only": physics_only = true
			if arg.begins_with("--loc-frames="):
				for tick_text in arg.get_slice("=", 1).split(","):
					requested_frames[int(tick_text)] = true
		if scenario not in CASES or destination.is_empty():
			push_error("Specify --loc-replay=<case> and --loc-out=<existing output directory>.")
			get_tree().quit(2)
			return
		super._ready()
		var start := Vector3.ZERO
		var aim := default_aim
		var target := sim.target
		match scenario:
			"wall":
				start = _wall_pos() - forward * 0.69
				aim = forward
			"long_run":
				start = -right * 3.0
				num_steps = 390
			"right", "left", "back":
				start = -_direction() * 2.0
			"attack":
				# Keep initial windup/hit inside the usual sandbox footprint.
				start = -right * 0.32
		_reset(start, aim, target)
		replaying = true
		root_digest.start(HashingContext.HASH_SHA256)
		logic_digest.start(HashingContext.HASH_SHA256)
		ground_digest.start(HashingContext.HASH_SHA256)

	func _direction() -> Vector3:
		var side := default_aim.cross(Vector3.UP)
		match scenario:
			"left": return -side
			"right": return side
			"back": return -default_aim
			"wall": return forward
			_: return right

	func _commands(t: int) -> Dictionary:
		var moving := false
		var attack := false
		var move := _direction()
		var aim := default_aim if scenario != "wall" else forward
		match scenario:
			"tap": moving = t == 10
			"double": moving = t in [10, 15]
			"fidget": moving = t in [10, 13, 16, 19, 22, 25, 28, 31]
			"short_stop": moving = t >= 10 and t < 46
			"long_walk", "left", "right", "back": moving = t >= 10 and t < 135
			"resume": moving = (t >= 10 and t < 46) or (t >= 52 and t < 100)
			"wall":
				moving = t >= 10 and t < 195
				if t >= 174: move = -move
			"fold":
				moving = t >= 10 and t < 135
				if t >= 73: move = -move
			"attack":
				moving = (t >= 10 and t < 37) or (t >= 46 and t < 130)
				attack = t in [33, 98]
				aim = (sim.target - actor.global_position).normalized()
			"long_run": moving = t >= 10 and t < 253
		return {"move":move if moving else Vector3.ZERO,"aim":aim,"attack":attack,"dodge":false}

	func _physics_process(dt: float) -> void:
		if freeze_capture or sim.body == null:
			return
		var input := _commands(sim.tick + 1)
		var before := actor.global_position
		var previous_move := last_move
		var previous_actual := sim.actual
		super._physics_process(dt)
		var gait: Dictionary = sim.snapshot().gait
		var is_candidate := bool(gait.get("candidate", false))
		var after := actor.global_position
		var residual := after.distance_to(before + sim.last_delta)
		var correction := float(sim.get("foot_root_correction_m")) if "foot_root_correction_m" in sim else residual
		if previous_move.length_squared() > 0.01 and input.move.length_squared() <= 0.01:
			stopping_direction = previous_actual.normalized() if previous_actual.length() > 0.02 else previous_move
			stop_tick = sim.tick
		elif input.move.length_squared() > 0.01:
			stopping_direction = Vector3.ZERO
			stop_tick = -1
		last_move = input.move
		var phase := float(gait.get("phase", 0.0))
		var phase_delta := float(gait.get("phase_delta", wrapf(phase - last_phase, -0.5, 0.5)))
		var actual_delta := sim.last_delta
		actual_delta.y = 0.0
		var state := str(gait.get("state", ""))
		var owns_locomotion := is_candidate and state != "Suspended" and sim.clock < 0.0 and sim.phase_name != "Dodge"
		var stride := float(gait.get("stride_m", 0.0))
		var fallback_active := (state in ["Walk", "Run", "Transition"] and sim.clock < 0.0 and sim.phase_name != "Dodge")
		var effective := float(gait.get("effective_displacement_m", actual_delta.length() if fallback_active else 0.0))
		var expected := effective / stride if stride > 0.0001 else 0.0
		var battle_events: Array = []
		for ev in sim.events:
			if ev.name != "Foot":
				battle_events.append(ev)
		var foot_rows: Array[Dictionary] = []
		var frames: Array = gait.get("feet_frames", []) if owns_locomotion else []
		for i in range(2):
			var frame: Dictionary = frames[i] if frames.size() > i else {}
			var position: Vector3 = frame.get("sole", sim.feet.feet[i])
			var anchor: Vector3 = frame.get("anchor", position)
			var pivot: String = str(frame.get("pivot", "legacy"))
			var active := bool(frame.get("planted", sim.feet.planted[i]))
			var old: Dictionary = previous_frames[i] if previous_frames.size() > i else {}
			var drift := 0.0
			if active and old.get("planted", false) and pivot == old.pivot and old.get("owns_locomotion", false) == owns_locomotion:
				drift = anchor.distance_to(old.anchor)
			var switched := false
			if active and old.get("planted", false) and pivot != old.pivot:
				switched = sim.feet.events.has("gait_unload_%d_%s" % [i, old.pivot]) and sim.feet.events.has("gait_takeover_%d_%s" % [i, pivot])
			var pivots: Dictionary = frame.get("pivots", {})
			foot_rows.append({"index":i,"planted":active,"pivot":pivot,"anchor":anchor,"heel":pivots.get("heel", frame.get("heel", null)),
				"ball":pivots.get("ball", frame.get("ball", null)),"toe":pivots.get("toe", frame.get("toe", null)),"pivot_local":frame.get("pivot_local", Vector3.ZERO),
				"pivot_jump_m":float(frame.get("pivot_jump_m", 0.0)),"pivot_switched":switched,
				"anchor_drift_m":drift,"pitch_rad":float(frame.get("pitch", 0.0)),"logical_sole":position,"owns_locomotion":owns_locomotion})
		previous_frames = foot_rows.duplicate(true)
		var row := {"tick":sim.tick,"case":scenario,"mode":variant,"move":input.move,"aim":input.aim,"root_before":before,"root_world":after,
			"request_mps":sim.last_requested,"input_mps":sim.input_v,"lunge_mps":sim.lunge_v,"external_mps":sim.external_v,
			"actual_delta":actual_delta,"actual_mps":sim.actual,"root_after_slide_residual_m":residual,"root_foot_correction_m":correction,
			"collision_loss":sim.last_collision_loss,"collisions":actor.get_slide_collision_count(),"attack_phase":sim.phase_name,"clock_s":sim.clock,
			"hitstop_s":sim.hitstop,"gait_state":state,"phase":phase,"phase_total":gait.get("phase_total", null),"phase_delta":phase_delta,
			"effective_displacement_m":effective,"phase_expected_delta":expected,"phase_error":absf(phase_delta - expected),"stride_m":stride,
			"cadence_hz":gait.get("cadence_hz", 0.0),"run_available":bool(gait.get("run_available", fallback_active and state == "Run")),
			"flight":bool(gait.get("flight", false)),"duty_factor":gait.get("duty_factor", null),"walk_blend":gait.get("walk_blend", 0.0),
			"run_blend":gait.get("walk_run_blend", 0.0),"flight_weight":gait.get("flight_weight", int(gait.get("flight", false))),
			"pose_weight":gait.get("pose_weight", null),"settle_load":gait.get("settle_load", null),"settle_weight":gait.get("settle_weight", null),
			"stop_s":float(sim.tick - stop_tick) * dt if stop_tick >= 0 else null,
			"pivot_events":sim.feet.events.duplicate(),"battle_events":battle_events,"feet":foot_rows,"pose":null,"candidate":is_candidate,"owns_locomotion":owns_locomotion,
			"reverse_stop_m":maxf(0.0, -actual_delta.dot(stopping_direction))}
		ground_digest.update(var_to_bytes([sim.tick,phase,phase_delta,effective,foot_rows]))
		samples.append(row)
		last_phase = phase
		if owns_locomotion and not physics_only:
			_take_pose(row, true)
		root_digest.update(var_to_bytes([sim.tick, after, sim.last_requested, sim.input_v, sim.lunge_v, sim.external_v, sim.last_delta, sim.clock, sim.hitstop, sim.buffer, battle_events]))
		logic_digest.update(var_to_bytes([sim.tick,gait,sim.feet.events]))
		replaying = true
		if sim.tick >= num_steps:
			freeze_capture = true
		if requested_frames.has(sim.tick):
			pending_frame = sim.tick
			freeze_capture = true

	func _process(dt: float) -> void:
		if sim.body == null:
			return
		super._process(dt)
		if samples.is_empty():
			return
		var row: Dictionary = samples[-1]
		if not physics_only and row.pose == null:
			_take_pose(row, false)
		if pending_frame >= 0:
			var current := pending_frame
			pending_frame = -1
			# Keep same orientation and orthographic scale, following the
			# collision root in evidence only so long-run feet stay in frame.
			camera.position = camera_base + actor.global_position
			await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			var path := destination.path_join("%s_t%03d.png" % [scenario, current])
			fail_io = image.save_png(path) != OK
			freeze_capture = sim.tick >= num_steps
		if sim.tick >= num_steps or fail_io:
			_finish()

	func _take_pose(row: Dictionary, authoritative_tick: bool) -> void:
		var hips: Node3D = puppet.get_node("hip_blocks")
		var chest: Node3D = puppet.get_node("chest")
		var head: Node3D = puppet.get_node("head")
		var shaft: Node3D = weapon.get("_root")
		var head_basis := head.global_basis.orthonormalized()
		var chest_basis := chest.global_basis.orthonormalized()
		var hip_basis := hips.global_basis.orthonormalized()
		var travel: Vector3 = sim.snapshot().travel
		var p := {"from_physics":authoritative_tick,"pelvis_rel_root":hips.global_position - row.root_world,"chest_rel_root":chest.global_position - row.root_world,
			"head_rel_root":head.global_position - row.root_world,"chest_lead_m":(chest.global_position - hips.global_position).dot(travel),
			"hip_tilt_deg":_tilt(hip_basis),"chest_tilt_deg":_tilt(chest_basis),"head_tilt_deg":_tilt(head_basis),
			"chest_hip_yaw_deg":_yaw(hip_basis, chest_basis),"head_chest_yaw_deg":_yaw(chest_basis, head_basis),
			"shaft_pitch_deg":rad_to_deg(asin(clampf(shaft.global_basis.y.normalized().y, -1.0, 1.0))),
			"head_angle_delta_deg":0.0,"chest_angle_delta_deg":0.0,"hip_angle_delta_deg":0.0,"head_local_delta_m":0.0}
		if previous_pose_tick == int(row.tick) - 1 and not previous_pose.is_empty():
			p.head_angle_delta_deg = _angle(previous_pose.head_basis, head_basis)
			p.chest_angle_delta_deg = _angle(previous_pose.chest_basis, chest_basis)
			p.hip_angle_delta_deg = _angle(previous_pose.hip_basis, hip_basis)
			p.head_local_delta_m = head.global_position.distance_to(row.root_world + previous_pose.head_rel_root)
		previous_pose = {"head_basis":head_basis,"chest_basis":chest_basis,"hip_basis":hip_basis,"head_rel_root":p.head_rel_root}
		previous_pose_tick = row.tick
		var overrides: Array = puppet.get("visual_contacts") if "visual_contacts" in puppet else []
		var current_visual_contacts: Array[Dictionary] = []
		for i in range(2):
			var foot: Dictionary = row.feet[i]
			var side := "left" if i == 0 else "right"
			var shoe: Node3D = puppet.get_node("boot_" + side)
			var thigh: Node3D = puppet.get_node("thigh_" + side)
			var calf: Node3D = puppet.get_node("calf_" + side)
			var joint: Node3D = puppet.get_node("knee_" + side)
			var sole: Vector3 = puppet.visual_feet[i]
			var actual_contact: Vector3 = overrides[i] if foot.owns_locomotion and overrides.size() > i else sole + shoe.global_basis * foot.pivot_local
			var hip := thigh.global_position * 2.0 - joint.global_position
			var ankle := calf.global_position * 2.0 - joint.global_position
			var requested_ankle: Vector3 = foot.logical_sole - shoe.global_basis * Vector3(0.0, -0.105, -0.055)
			foot["visual_sole"] = sole
			foot["visual_contact"] = actual_contact
			foot["visual_anchor_gap_m"] = actual_contact.distance_to(foot.anchor) if foot.planted else null
			foot["visual_contact_drift_m"] = null
			if previous_visual_contacts.size() == 2:
				var old: Dictionary = previous_visual_contacts[i]
				if old.tick + 1 == row.tick and old.planted and foot.planted and old.pivot == foot.pivot and old.owns_locomotion == foot.owns_locomotion:
					foot["visual_contact_drift_m"] = actual_contact.distance_to(old.point)
			current_visual_contacts.append({"tick":row.tick,"planted":foot.planted,"pivot":foot.pivot,"point":actual_contact,"owns_locomotion":foot.owns_locomotion})
			foot["visual_clearance_m"] = sole.y - row.root_world.y
			foot["rear_sweep_m"] = (sole - hips.global_position).dot(travel)
			foot["leg_request_m"] = requested_ankle.distance_to(hip)
			foot["thigh_m"] = hip.distance_to(joint.global_position)
			foot["shin_m"] = ankle.distance_to(joint.global_position)
			foot["ik_residual_m"] = ankle.distance_to(requested_ankle)
			foot["heel_world"] = sole + shoe.global_basis * Vector3(0.0, 0.0, 0.163)
			foot["ball_world"] = sole + shoe.global_basis * Vector3(0.0, 0.0, -0.093)
			foot["toe_world"] = sole + shoe.global_basis * Vector3(0.0, 0.0, -0.169)
			foot["corresponding_point_delta_m"] = null
			if foot.pivot_switched and previous_heel.size() == 2:
				var prior_point: Vector3 = previous_heel[i] if foot.pivot == "heel" else (previous_toe[i] if foot.pivot == "toe" else previous_ball[i])
				var current_point: Vector3 = foot.heel_world if foot.pivot == "heel" else (foot.toe_world if foot.pivot == "toe" else foot.ball_world)
				foot["corresponding_point_delta_m"] = Vector2(prior_point.x - current_point.x, prior_point.z - current_point.z).length()
			if i == 0:
				previous_heel = [foot.heel_world, previous_heel[1] if previous_heel.size() == 2 else Vector3.ZERO]
				previous_ball = [foot.ball_world, previous_ball[1] if previous_ball.size() == 2 else Vector3.ZERO]
				previous_toe = [foot.toe_world, previous_toe[1] if previous_toe.size() == 2 else Vector3.ZERO]
			else:
				previous_heel[1] = foot.heel_world
				previous_ball[1] = foot.ball_world
				previous_toe[1] = foot.toe_world
		previous_visual_contacts = current_visual_contacts
		row.pose = p

	func _tilt(basis: Basis) -> float:
		return rad_to_deg(acos(clampf(basis.y.dot(Vector3.UP), -1.0, 1.0)))

	func _yaw(from: Basis, to: Basis) -> float:
		var a := Vector3(from.z.x, 0, from.z.z).normalized()
		var b := Vector3(to.z.x, 0, to.z.z).normalized()
		return rad_to_deg(a.signed_angle_to(b, Vector3.UP))

	func _angle(from: Basis, to: Basis) -> float:
		return rad_to_deg(from.get_rotation_quaternion().angle_to(to.get_rotation_quaternion()))

	func _summary() -> Dictionary:
		var result := {"case":scenario,"mode":variant,"rows":samples.size(),"pose_rows":0,"candidate_rows":0,"root_authority_sha256":root_digest.finish().hex_encode(),
			"logic_sha256":logic_digest.finish().hex_encode(),"ground_contacts_sha256":ground_digest.finish().hex_encode(),"walk_ticks":0,"run_ticks":0,"walk_flight_steps":0,"run_flight_steps":0,"pivot_switches":0,
			"max_pivot_jump_m":0.0,"max_switch_point_delta_m":0.0,"max_anchor_drift_m":0.0,"max_visual_contact_drift_m":0.0,
			"max_visual_anchor_gap_m":0.0,"max_root_foot_correction_m":0.0,
			"max_root_after_slide_residual_m":0.0,"max_phase_error":0.0,"max_reverse_stopping_step_m":0.0,"loco_stall_steps":0,
			"blocked_steps":0,"blocked_phase_steps":0,"attack_phase_steps":0,"attack_advanced_phase_steps":0,"note_physics_only":physics_only,
			"max_stop_head_delta_m":0.0,"max_stop_head_angle_delta_deg":0.0,"rapid_tap_step_events":0,"walk_stride_m":0.0,"high_run_stride_m":0.0,
			"run_latch_changes":0,"run_latch_min_steps":null,"ineligible_flight_starts":0,"phase_reset_steps":0,"max_recovery_s":0.0,
			"max_steady_phase_delta_error":0.0,"max_stride_delta_m":0.0,"walk_actual_stride_m":null,"run_actual_stride_m":null,
			"max_walk_to_idle_head_delta_m":0.0,"resume_pivot_events":[],"errors":[]}
		var prev_latch := false
		var latch_tick := -1
		var prev_total = null
		var prev_flight := false
		var prev_stride := 0.0
		var prev_state := ""
		var previous_planted := [true,true]
		var strike_positions := {}
		var walk_distances: Array[float] = []
		var run_distances: Array[float] = []
		for row in samples:
			var pose = row.pose
			var feet: Array = row.feet
			var supporting := int(feet[0].planted) + int(feet[1].planted)
			var engaged_attack: bool = row.attack_phase in ["Windup", "Active", "Recovery", "Dodge"] or row.gait_state == "Suspended"
			var walk: bool = row.gait_state in ["Walk", "Transition"]
			var run: bool = row.gait_state == "Run"
			var loco: bool = walk or run or row.gait_state in ["StartLean", "Stopping"]
			var blocked: bool = row.collisions > 0 and row.actual_delta.length() <= 0.0001
			result.candidate_rows += int(row.candidate)
			result.walk_ticks += int(walk)
			result.run_ticks += int(run)
			result.walk_flight_steps += int(walk and supporting == 0)
			result.run_flight_steps += int(run and supporting == 0)
			if row.flight and not prev_flight and (not row.run_available or blocked or row.move.length_squared() <= 0.01 or row.stop_s != null):
				result.ineligible_flight_starts += 1
			prev_flight = row.flight
			if prev_stride > 0.001 and row.stride_m > 0.001:
				result.max_stride_delta_m = maxf(result.max_stride_delta_m, absf(row.stride_m - prev_stride))
			prev_stride = row.stride_m
			result.blocked_steps += int(blocked)
			result.blocked_phase_steps += int(blocked and absf(row.phase_delta) > 0.00001)
			result.attack_phase_steps += int(engaged_attack)
			result.attack_advanced_phase_steps += int(engaged_attack and absf(row.phase_delta) > 0.00001)
			result.max_root_after_slide_residual_m = maxf(result.max_root_after_slide_residual_m, row.root_after_slide_residual_m)
			result.max_root_foot_correction_m = maxf(result.max_root_foot_correction_m, row.root_foot_correction_m)
			result.max_phase_error = maxf(result.max_phase_error, row.phase_error)
			if (walk or run) and row.move.length_squared() > 0.01 and row.collisions == 0 and row.stride_m > 0.001 and row.lunge_mps.length() <= 0.001 and row.external_mps.length() <= 0.001:
				# Cross-check the logged effective distance against the physics
				# displacement, independently of the contact controller's math.
				result.max_steady_phase_delta_error = maxf(result.max_steady_phase_delta_error, absf(row.phase_delta - row.actual_delta.length() / float(row.stride_m)))
			result.max_reverse_stopping_step_m = maxf(result.max_reverse_stopping_step_m, row.reverse_stop_m)
			if row.phase_total != null and prev_total != null and row.phase_total < prev_total - 0.00001:
				result.phase_reset_steps += 1
			prev_total = row.phase_total
			if row.run_available != prev_latch:
				result.run_latch_changes += 1
				if latch_tick >= 0:
					var age: int = row.tick - latch_tick
					result.run_latch_min_steps = mini(result.run_latch_min_steps, age) if result.run_latch_min_steps != null else age
				latch_tick = row.tick
				prev_latch = row.run_available
			if walk and float(row.run_blend) < 0.02 and row.stride_m > 0.0:
				result.walk_stride_m = row.stride_m
			if run:
				result.high_run_stride_m = maxf(result.high_run_stride_m, row.stride_m)
			if scenario in ["tap", "double", "fidget"] and walk:
				result.rapid_tap_step_events += 1
			if row.stop_s != null and (row.gait_state == "Stopping" or (row.settle_weight != null and row.settle_weight > 0.001)):
				result.max_recovery_s = maxf(result.max_recovery_s, row.stop_s)
			if scenario == "resume" and int(row.tick) in range(51, 55):
				result.resume_pivot_events += row.pivot_events
			for foot in feet:
				var i: int = foot.index
				if foot.planted and not previous_planted[i]:
					var current: Vector3 = foot.anchor
					var classification: String = "Run" if run and row.run_blend >= 0.96 else ("Walk" if walk and row.run_blend <= 0.02 and row.actual_mps.length() > 2.45 else "")
					if classification != "":
						var previous: Dictionary = strike_positions.get(i, {})
						if previous.get("class", "") == classification:
							var displacement: Vector3 = current - previous.point
							var distance := Vector2(displacement.x, displacement.z).length()
							if distance > 0.1:
								if run: run_distances.append(distance)
								else: walk_distances.append(distance)
						strike_positions[i] = {"class":classification,"point":current}
					else:
						strike_positions.erase(i)
				previous_planted[i] = foot.planted
				if not engaged_attack:
					result.pivot_switches += int(foot.pivot_switched)
					result.max_anchor_drift_m = maxf(result.max_anchor_drift_m, foot.anchor_drift_m)
					result.max_pivot_jump_m = maxf(result.max_pivot_jump_m, foot.pivot_jump_m)
					if foot.get("corresponding_point_delta_m", null) != null:
						result.max_switch_point_delta_m = maxf(result.max_switch_point_delta_m, foot.corresponding_point_delta_m)
					if foot.get("visual_anchor_gap_m", null) != null:
						result.max_visual_anchor_gap_m = maxf(result.max_visual_anchor_gap_m, foot.visual_anchor_gap_m)
					if foot.get("visual_contact_drift_m", null) != null:
						result.max_visual_contact_drift_m = maxf(result.max_visual_contact_drift_m, foot.visual_contact_drift_m)
			if pose != null:
				result.pose_rows += 1
				if loco and row.actual_mps.length() > 0.8 and feet[0].ik_residual_m > 0.12 and feet[1].ik_residual_m > 0.12:
					result.loco_stall_steps += 1
				if row.stop_s != null and not engaged_attack:
					result.max_stop_head_delta_m = maxf(result.max_stop_head_delta_m, pose.head_local_delta_m)
					result.max_stop_head_angle_delta_deg = maxf(result.max_stop_head_angle_delta_deg, pose.head_angle_delta_deg)
					if prev_state != row.gait_state:
						result.max_walk_to_idle_head_delta_m = maxf(result.max_walk_to_idle_head_delta_m, pose.head_local_delta_m)
			prev_state = row.gait_state
		if not walk_distances.is_empty():
			result.walk_actual_stride_m = float(walk_distances.reduce(func(a, b): return a + b, 0.0)) / walk_distances.size()
		if not run_distances.is_empty():
			result.run_actual_stride_m = float(run_distances.reduce(func(a, b): return a + b, 0.0)) / run_distances.size()
		if check:
			_assert(result)
		result.pass = result.errors.is_empty() and not fail_io
		return result

	func _assert(result: Dictionary) -> void:
		var errors: Array = result.errors
		if result.rows != num_steps: errors.append("incomplete physical sampling")
		if variant != "legacy" and result.candidate_rows != num_steps: errors.append("candidate was not enabled for every tick")
		if not physics_only and result.pose_rows != num_steps: errors.append("incomplete visual sampling")
		if result.max_root_after_slide_residual_m > 0.000001 or result.max_root_foot_correction_m > 0.000001: errors.append("root modified after movement solve")
		if result.max_reverse_stopping_step_m > 0.000001: errors.append("root moved backwards during stop")
		if result.phase_reset_steps > 0: errors.append("unwrapped phase regressed")
		if result.max_phase_error > 0.02: errors.append("phase drift over 0.02 cycles")
		if result.max_steady_phase_delta_error > 0.02: errors.append("phase differs from collision-resolved displacement by > 0.02 cycles")
		if result.walk_flight_steps > 0: errors.append("Walk lost both support contacts")
		if result.max_anchor_drift_m > 0.002 or result.max_pivot_jump_m > 0.002: errors.append("ground pivot drift/jump > 2mm")
		if result.max_visual_contact_drift_m > 0.002: errors.append("sampled shoe pivot moved > 2mm while carrying load")
		if result.blocked_phase_steps > 0: errors.append("phase advanced when blocked")
		if result.attack_advanced_phase_steps > 0: errors.append("phase advanced in battle/dodge")
		if result.rapid_tap_step_events > 0: errors.append("rapid taps entered complete gait")
		if result.loco_stall_steps > 0: errors.append("both legs dragged beyond reach")
		if result.run_latch_min_steps != null and result.run_latch_min_steps < 3: errors.append("run eligibility toggled inside three ticks")
		if result.ineligible_flight_starts > 0: errors.append("new Flight began during masked gait")
		if result.max_recovery_s > 1.5: errors.append("recover-to-idle exceeded 1.5s")
		if result.max_stop_head_delta_m > 0.045 or result.max_stop_head_angle_delta_deg > 7.0: errors.append("stop caused a sharp one-step head pose jump")
		if scenario == "wall" and result.blocked_steps < 8: errors.append("replay did not sustain wall contact")
		if scenario == "attack" and result.attack_phase_steps < 8: errors.append("replay did not exercise attack")
		if scenario in ["short_stop", "long_walk", "left", "right", "back", "resume", "fold"] and result.walk_ticks < 8: errors.append("replay did not exercise Walk")
		if scenario == "long_run":
			if result.run_ticks < 20 or result.run_flight_steps < 4: errors.append("replay did not reach Run/Flight")
			if result.high_run_stride_m < result.walk_stride_m * 1.5: errors.append("Run stride below 1.5× Walk")
		if variant != "legacy" and scenario in ["short_stop", "long_walk", "long_run"] and result.pivot_switches < 4: errors.append("replay did not observe loaded heel/ball/toe handoffs")

	func _finish() -> void:
		var summary := _summary()
		var out := FileAccess.open(destination.path_join(scenario + ".json"), FileAccess.WRITE)
		var csv := FileAccess.open(destination.path_join(scenario + ".csv"), FileAccess.WRITE) if not physics_only else null
		if out == null or (csv == null and not physics_only) or fail_io:
			get_tree().quit(2)
			return
		out.store_line(JSON.stringify(summary, "\t"))
		if csv != null:
			var columns := PackedStringArray(COLUMNS)
			columns.append("reverse_stop_m")
			csv.store_csv_line(columns)
			for row in samples:
				var vals := PackedStringArray()
				for key in columns:
					vals.append(JSON.stringify(_serializable(row[key])))
				csv.store_csv_line(vals)
		print(JSON.stringify(summary))
		get_tree().quit(0 if summary.pass else 3)

	func _serializable(value):
		if value is Vector3:
			return [value.x,value.y,value.z]
		if value is Dictionary:
			var result := {}
			for k in value:
				result[k] = _serializable(value[k])
			return result
		if value is Array:
			return value.map(func(item): return _serializable(item))
		return value

func _initialize() -> void:
	_add_replay.call_deferred()

func _add_replay() -> void:
	root.add_child(Replay.new())
