extends SceneTree
## Fixed-input comparison. Use --frames only with a renderer at fixed 60 FPS.

class Replay extends "../main.gd":
	var output := ""
	var view := false
	var tick_limit := 190
	var case_name := "movement"
	var aim_dir := Vector3.FORWARD
	var legacy_arms := false
	var arm_log: FileAccess
	var gait_log: FileAccess
	var skin_log: FileAccess
	var all_frames := false
	var held := {}
	var last := -1
	var logic: FileAccess
	var pose: FileAccess
	var ab := 0
	var hits := 0
	var captured: Array[int] = []
	var busy := false

	func _ready() -> void:
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--out="): output = arg.trim_prefix("--out=")
			if arg.begins_with("--case="): case_name = arg.trim_prefix("--case=")
			if arg == "--ab-b": ab = 1
			if arg == "--r09-arms=legacy": legacy_arms = true
			if arg == "--frames": view = true
			if arg == "--all-frames": all_frames = true
		assert(DirAccess.dir_exists_absolute(output))
		logic = FileAccess.open(output.path_join("logic.csv"), FileAccess.WRITE)
		pose = FileAccess.open(output.path_join("pose.csv"), FileAccess.WRITE)
		arm_log = FileAccess.open(output.path_join("arms.csv"), FileAccess.WRITE)
		if "--skin-audit" in OS.get_cmdline_user_args():
			skin_log = FileAccess.open(output.path_join("skin.bin"), FileAccess.WRITE)
		gait_log = FileAccess.open(output.path_join("gait.csv"), FileAccess.WRITE)
		gait_log.store_csv_line(["tick","speed","state","run","phase","flight","support","hip_y",
			"left_knee_deg","right_knee_deg","left_sole_y","right_sole_y","left_elbow_deg","right_elbow_deg"])
		arm_log.store_csv_line(["tick","action","clock","phase","elapsed_s","progress","root","left_wrist","right_wrist",
			"left_elbow","right_elbow","left_upper_deg","right_upper_deg","left_out_deg","right_out_deg","left_local_wrist","right_local_wrist"])
		logic.store_csv_line(["tick","root","delta","input","lunge","external","feet","phase","charge","view_t","events","tip"])
		pose.store_csv_line(["tick","hip","hip_drop_m","weapon_guide","left_ankle","right_ankle","left_reach_m","right_reach_m",
			"left_ground_error_m","right_ground_error_m","left_wrist_error_m","right_wrist_error_m","left_markers","right_markers",
			"left_pivot","right_pivot","left_anchor","right_anchor","left_planted","right_planted"])
		whitebox = true
		super._ready()
		mode = ab
		ui.hide()
		replaying = true
		show_feet = false
		show_range = false
		aim_dir = -default_aim if case_name.begins_with("arm_") else default_aim
		if case_name in ["stride", "front", "retreat", "strafe"]:
			tick_limit = 260
			aim_dir = {"stride":-right, "front":-forward, "retreat":right, "strafe":-forward}[case_name]
			var travel := -forward if case_name == "front" else -right
			_reset(-travel * 4.8, aim_dir, right * 3.5 + forward * 2.0)
			held = {6:true, 83:true, 100:true, 175:true, 190:true, 227:true, 254:true}
			for step in range(200, 214): held[step] = true
		elif case_name == "movement":
			_reset(-right * 1.55, default_aim)
			held = {9:true, 57:true, 75:true, 106:true, 128:true, 149:true}
		elif case_name == "arm_walk":
			_reset(right, aim_dir)
			held = {36:true, 65:true, 88:true, 120:true, 151:true}
		elif case_name in ["arm_hold","arm_link","arm_cancel","arm_chain"]:
			sim.select_recipe("light")
			_reset(right * 0.7, aim_dir, right * 0.7 + aim_dir * 1.55)
			held = {20:true, 31:true, 48:true, 61:true, 109:true, 117:true, 121:true}
			if case_name == "arm_link":
				held = {34:true, 74:true, 109:true, 110:true, 114:true, 124:true}
			elif case_name in ["arm_hold","arm_chain"]:
				held = {31:true, 60:true, 71:true, 79:true, 80:true, 85:true, 91:true}
		else:
			show_range = view and not clean_silhouette
			if case_name != "combo":
				sim.select_recipe(case_name)
			_reset(Vector3.ZERO, default_aim, default_aim * (1.39 if case_name != "double_thrust" else 1.84))
			match case_name:
				"charge_slash": held = {41:true, 67:true, 72:true, 77:true, 90:true}
				"heavy": held = {31:true, 36:true, 39:true, 43:true, 56:true}
				"double_thrust": held = {28:true, 33:true, 36:true, 40:true, 50:true}
				_: held = {24:true, 27:true, 53:true, 63:true, 81:true, 98:true, 116:true}

	func _commands(t: int) -> Dictionary:
		var movement := Vector3.ZERO
		var attack := false
		var dodge := false
		var charge := false
		match case_name:
			"stride","front","retreat","strafe":
				if t in range(10,226): movement = -forward if case_name == "front" else -right
			"movement":
				if t in [8,13] or t in range(27,73): movement = right
				if t in range(94,129): movement = -default_aim
				dodge = t == 149
			"arm_walk":
				if t in range(20,95): movement = -right * 0.43
				if t in range(110,170): movement = -aim_dir
			"arm_hold": attack = t == 20
			"arm_link": attack = t in [20,110,144]
			"arm_chain": attack = t in [20,80,114]
			"arm_cancel":
				attack = t in [20,67]
				dodge = t == 48
			"combo": attack = t in [20,36,55,82]
			"charge_slash":
				attack = t == 20
				charge = t >= 20 and t < 68
			"double_thrust": attack = t == 25
			"heavy":
				movement = default_aim * 0.60 if t in range(19, 53) else Vector3.ZERO
				attack = t == 25
		return {"move":movement,"aim":aim_dir,"attack":attack,"dodge":dodge,"charge":charge}

	func _physics_process(dt: float) -> void:
		if busy or sim.tick >= tick_limit:
			return
		super._physics_process(dt)
		var s := sim.snapshot()
		for e in sim.events:
			if e.name == "Hit":
				hits += 1
		var line := PackedStringArray()
		for v in [sim.tick, actor.global_position, sim.last_delta, sim.input_v, sim.lunge_v,
			sim.external_v, s.feet, s.phase, s.get("charge_ratio",0), s.get("view_t",-1), sim.events, s.tip]:
			line.append(str(v))
		logic.store_csv_line(line)

	func _process(dt: float) -> void:
		super._process(dt)
		if last == sim.tick or busy or sim.tick < 1:
			return
		var tick := sim.tick
		last = tick
		if puppet.get("samples") != null:
			var p: Dictionary = puppet.samples
			assert(not p.is_empty() and p.bone_count == 78)
			var l: Dictionary = p.feet[0]
			var r: Dictionary = p.feet[1]
			var la: Dictionary = p.arms[0]
			var ra: Dictionary = p.arms[1]
			var local_l: Vector3 = Basis(la.basis).transposed() * (Vector3(la.wrist) - Vector3(la.shoulder))
			var local_r: Vector3 = Basis(ra.basis).transposed() * (Vector3(ra.wrist) - Vector3(ra.shoulder))
			var joints := PackedStringArray()
			for v in [tick,sim.serial,sim.clock,p.arm_phase,p.arm_elapsed_s,p.arm_progress,actor.global_position,
				la.wrist,ra.wrist,la.elbow,ra.elbow,la.upper_from_down_deg,ra.upper_from_down_deg,
				la.upper_out_deg,ra.upper_out_deg,local_l,local_r]:
				joints.append(str(v))
			arm_log.store_csv_line(joints)
			_measure(tick, p)
			var cells := PackedStringArray()
			for v in [tick,p.skin_hip,p.skin_hip_drop_m,p.weapon_guide,l.native_ankle,r.native_ankle,l.reach_residual_m,
				r.reach_residual_m,l.ground_error_m,r.ground_error_m,p.arms[0].wrist_error_m,p.arms[1].wrist_error_m,
				l.markers,r.markers,l.pivot,r.pivot,l.anchor,r.anchor,l.planted,r.planted]:
				cells.append(str(v))
			pose.store_csv_line(cells)
		if view and (held.has(tick) or all_frames):
			busy = true
			await RenderingServer.frame_post_draw
			var png := get_viewport().get_texture().get_image()
			if png.save_png(output.path_join("frame_%03d.png" % tick)) != OK:
				get_tree().quit(2)
				return
			captured.append(tick)
			busy = false
		if tick >= tick_limit:
			logic.close()
			pose.close()
			arm_log.close()
			gait_log.close()
			if skin_log: skin_log.close()
			var result := {"case":case_name,"physics_steps":tick,"hits":hits,
				"r09":puppet.get("samples") != null,"legacy_arms":legacy_arms,"captured":captured}
			FileAccess.open(output.path_join("run.json"), FileAccess.WRITE).store_string(JSON.stringify(result, "\t"))
			get_tree().quit(0)

	func _measure(tick: int, p: Dictionary) -> void:
		var g: Dictionary = sim.snapshot().gait
		var cells := PackedStringArray()
		for v in [tick,sim.actual.length(),g.state,g.walk_run_blend,g.phase,g.flight,g.get("support_foot",-1),p.skin_hip.y]:
			cells.append(str(v))
		var skeleton: Skeleton3D = puppet.get("skeleton")
		for side in [".L",".R"]:
			var a := skeleton.get_bone_global_pose(skeleton.find_bone("thigh" + side)).origin
			var b := skeleton.get_bone_global_pose(skeleton.find_bone("shin" + side)).origin
			var c := skeleton.get_bone_global_pose(skeleton.find_bone("foot" + side)).origin
			cells.append(str(rad_to_deg((b-a).angle_to(c-b))))
		for foot: Dictionary in p.feet:
			cells.append(str(minf(foot.markers.heel.y, minf(foot.markers.ball.y,foot.markers.toe.y))))
		for arm: Dictionary in p.arms:
			cells.append(str(rad_to_deg((arm.elbow-arm.shoulder).angle_to(arm.wrist-arm.elbow))))
		gait_log.store_csv_line(cells)
		if not skin_log: return
		# Offline mesh check: store rest-to-world transforms, never drive the rig.
		var names := PackedStringArray()
		var data := PackedFloat32Array()
		for i in range(skeleton.get_bone_count()):
			names.append(skeleton.get_bone_name(i))
			var pose_world := skeleton.global_transform * skeleton.get_bone_global_pose(i)
			var rest_world := skeleton.global_transform * skeleton.get_bone_global_rest(i)
			var xform := pose_world * rest_world.affine_inverse()
			for col in [xform.basis.x,xform.basis.y,xform.basis.z,xform.origin]:
				data.append_array(PackedFloat32Array([col.x,col.y,col.z]))
		if skin_log.get_position() == 0: skin_log.store_line(",".join(names))
		skin_log.store_buffer(data.to_byte_array())

func _initialize() -> void:
	root.add_child.call_deferred(Replay.new())
