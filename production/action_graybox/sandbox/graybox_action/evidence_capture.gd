extends RefCounted

const MARKERS := ["Release", "ContactPeak", "FollowThrough", "RecoverControl"]
const COLUMNS := ["tick","move_x","move_z","attack","dodge","action_id","phase","input_speed_mps","actual_speed_mps","lunge_plan_m","lunge_actual_m","anchor_l_x","anchor_l_z","anchor_r_x","anchor_r_z","foot_l_planted","foot_r_planted","foot_reason","hitstop_s","buffer_attack_ticks","buffer_dodge_ticks","collision_cut_m","logic_tip_x","logic_tip_z","visual_tip_speed_mps","solid_length_m","total_length_m","stretch_h","ghost_extension_m","trail_sample_count","mesh_tip_x","mesh_tip_z","align_weight","contact_visual_error_m","visual_foot_l_m","visual_foot_r_m","camera_offset_m","dummy_offset_m","camera_step_m","contact_cue_alpha","contact_cue_x","contact_cue_y","contact_cue_z","action_clock_s","upper_body_sample_s","body_contact_accent","weapon_contact_accent","chest_compression_m","shaft_compression_m","events"]
var dest: String
var mode: int
var layer: int
var silhouette: bool
var samples: Array[Dictionary] = []
var events: Array[Dictionary] = []
var frames: Dictionary = {}
var start_move := -1
var response := -1
var take := ""
var moving_hit_tick := -1
var prev_tip := Vector3.ZERO
var prev_camera := Vector3.ZERO
var peaks: Dictionary = {}

func begin(path: String, new_mode: int, new_layer: int, clean: bool) -> void:
	dest = path
	mode = new_mode
	layer = new_layer
	silhouette = clean

func logic_sample(sim, input: Dictionary) -> void:
	var tick: int = sim.tick
	if start_move < 0 and input.move.length_squared() > 0.0:
		start_move = tick
	if response < 0 and start_move >= 0 and sim.actual.dot(input.move) >= float(sim.cfg.walk) * 0.1:
		response = tick
	var step_events: PackedStringArray = []
	for event in sim.events:
		events.append(_json_event(event))
		step_events.append(event.name + (":" + event.value if not event.value.is_empty() else ""))
		if event.action_id == 1 and event.name in MARKERS:
			take = event.name
		if event.action_id == 2 and event.name == "ContactPeak":
			take = "MovingContact"
		if event.action_id == 2 and event.name == "Hit" and moving_hit_tick < 0:
			moving_hit_tick = tick
	if tick == 14:
		take = "Windup"
	var snap: Dictionary = sim.snapshot()
	var feet: Array = snap.feet
	var tip: Vector3 = snap.tip
	var cut: Vector3 = sim.last_collision_loss
	samples.append({"tick":tick,"move_x":input.move.x,"move_z":input.move.z,"attack":input.attack,"dodge":input.dodge,"action_id":sim.serial,"phase":sim.phase_name,"input_speed_mps":sim.input_v.length(),"actual_speed_mps":sim.actual.length(),"lunge_plan_m":sim.lunge_requested,"lunge_actual_m":sim.lunge_actual,"anchor_l_x":feet[0].x,"anchor_l_z":feet[0].z,"anchor_r_x":feet[1].x,"anchor_r_z":feet[1].z,"foot_l_planted":snap.planted[0],"foot_r_planted":snap.planted[1],"foot_reason":sim.feet.reason,"hitstop_s":sim.hitstop,"buffer_attack_ticks":int(sim.buffer.get("attack", tick-1))-tick,"buffer_dodge_ticks":int(sim.buffer.get("dodge", tick-1))-tick,"collision_cut_m":cut.length(),"logic_tip_x":tip.x,"logic_tip_z":tip.z,"events":"|".join(step_events)})

func visual_sample(scene, snap: Dictionary) -> String:
	if samples.is_empty():
		return ""
	var row: Dictionary = samples[-1]
	var vis: Vector3 = scene.weapon.rendered_solid_tip()
	var logic: Vector3 = snap.tip
	var on_ground := Vector3(vis.x, 0.0, vis.z)
	var l: float = scene.puppet.visual_feet[0].distance_to(snap.feet[0])
	var r: float = scene.puppet.visual_feet[1].distance_to(snap.feet[1])
	row.visual_tip_speed_mps = vis.distance_to(prev_tip)*60.0 if layer >= 2 and row.tick > 1 else null
	row.solid_length_m = scene.weapon.visible_solid_length if layer >= 2 else null
	row.total_length_m = scene.weapon.visible_total_length if layer >= 2 else null
	row.stretch_h = scene.weapon.visible_total_length / float(scene.sim.cfg.height) if layer >= 2 else null
	row.ghost_extension_m = scene.weapon.ghost_extension_length if layer >= 2 else null
	row.trail_sample_count = scene.weapon.active_trail_samples if layer >= 2 else null
	row.mesh_tip_x = vis.x if layer >= 2 else null
	row.mesh_tip_z = vis.z if layer >= 2 else null
	row.align_weight = scene.weapon.alignment_weight if layer >= 2 else null
	row.contact_visual_error_m = on_ground.distance_to(logic) if layer >= 2 and snap.effective else null
	row.visual_foot_l_m = l if layer >= 1 else null
	row.visual_foot_r_m = r if layer >= 1 else null
	row.camera_offset_m = scene.camera_offset.length()
	row.camera_step_m = scene.camera_offset.distance_to(prev_camera)
	row.dummy_offset_m = scene.dummy_offset.length()
	row.contact_cue_alpha = scene.weapon.contact_cue_alpha
	row.action_clock_s = snap.t
	row.upper_body_sample_s = scene.puppet.upper_pose_sample_s if layer >= 1 else null
	row.body_contact_accent = scene.puppet.contact_accent if layer >= 1 else null
	row.weapon_contact_accent = scene.weapon.contact_accent if layer >= 2 else null
	row.chest_compression_m = scene.puppet.chest_compression_m if layer >= 1 else null
	row.shaft_compression_m = scene.weapon.shaft_compression_m if layer >= 2 else null
	var cue: Vector3 = scene.weapon.contact_cue_point
	row.contact_cue_x = cue.x if row.contact_cue_alpha > 0.0 else null
	row.contact_cue_y = cue.y if row.contact_cue_alpha > 0.0 else null
	row.contact_cue_z = cue.z if row.contact_cue_alpha > 0.0 else null
	prev_tip = vis
	prev_camera = scene.camera_offset
	for k in ["contact_visual_error_m","camera_offset_m","camera_step_m","dummy_offset_m","hitstop_s","visual_tip_speed_mps","solid_length_m","stretch_h","ghost_extension_m"]:
		if row[k] != null:
			peaks[k] = maxf(float(peaks.get(k, 0.0)), float(row[k]))
	if layer >= 1:
		peaks.planted_sole_m = maxf(float(peaks.get("planted_sole_m", 0.0)), maxf(l if snap.planted[0] else 0.0, r if snap.planted[1] else 0.0))
	var name := take
	if is_clean_frame(row.tick):
		name = "CleanContact"
	var near := close_frame_name(row.tick, snap.recipe.id)
	if not near.is_empty():
		frames[near] = {"physics_tick":row.tick,"phase":row.phase,"image":near+".png","local_hitstop_s":row.hitstop_s}
	take = ""
	if not name.is_empty():
		frames[name] = {"physics_tick":row.tick,"phase":row.phase,"image":name+".png","local_hitstop_s":row.hitstop_s}
	return name

func finish(scene) -> bool:
	var csv := FileAccess.open(dest.path_join("metrics.csv"), FileAccess.WRITE)
	if csv == null:
		return false
	csv.store_csv_line(PackedStringArray(COLUMNS))
	for row in samples:
		var cells: PackedStringArray = []
		for key in COLUMNS:
			var v: Variant = row.get(key)
			cells.append("" if v == null else str(v))
		csv.store_csv_line(cells)
	csv.close()
	var p: Dictionary = scene.sim.p
	var response_ms := (response-start_move+1)*1000.0/60.0 if response >= 0 else -1.0
	var focus: Vector3 = scene.camera_base
	var summary := {"layer":layer,"silhouette":silhouette,"ticks":samples.size(),"physics_hz":60,"capture_fps":60,"camera_yaw":42,"camera_pitch":32,"camera_ortho_m":scene.camera.size,"viewport":[scene.get_viewport().size.x,scene.get_viewport().size.y] if scene.get_viewport() is SubViewport else [scene.get_viewport().get_visible_rect().size.x,scene.get_viewport().get_visible_rect().size.y],"rig_height_m":scene.sim.cfg.height,"windup_s":p.windup,"active_s":p.active,"recovery_s":p.recovery,"lunge_m":p.lunge,"buffer_ms":float(p.buffer)*1000.0,"align_window_ms":float(p.align_window)*1000.0,"first_input_tick":start_move,"response_tick":response,"response_ms_including_sampling_step":response_ms,"frames":frames,"peaks":peaks,"camera_base":[focus.x,focus.y,focus.z]}
	return _write_json("events.json",events) and _write_json("summary.json",summary) and frames.size() == (7 if silhouette else (15 if layer == 3 else 6)) and samples.size() == 264

func _json_event(event: Dictionary) -> Dictionary:
	var packed := event.duplicate()
	for key in packed:
		if packed[key] is Vector3:
			var coordinate: Vector3 = packed[key]
			packed[key] = [coordinate.x,coordinate.y,coordinate.z]
	return packed

func _write_json(name: String, value: Variant) -> bool:
	var file := FileAccess.open(dest.path_join(name), FileAccess.WRITE)
	if file == null:
		return false
	file.store_line(JSON.stringify(value,"  "))
	return true

func is_clean_frame(tick: int) -> bool:
	return silhouette and tick == moving_hit_tick

func close_frame_name(tick: int, recipe_id: String) -> String:
	var start := 90 if recipe_id == "heavy" else 84
	return "Close_%02d" % (tick - start) if layer == 3 and not silhouette and tick >= start and tick <= start + 8 else ""
