extends SceneTree
## Body/foot adapter isolation probe; the fixture supplies resolved motion.
## The integrated skill replays separately exercise CharacterBody3D safety.

const Actor = preload("res://sandbox/graybox_action/puppet.gd")
const Feet = preload("res://sandbox/graybox_action/skill_feet.gd")
const Pose = preload("res://sandbox/graybox_action/skill_pose.gd")
const CASES := [
	["StartLoad","Idle", 0.0, 0.0, 0.0],
	["ChargeLoad","PairedGuide", 0.0, 0.0, 0.0],
	["LungeStep","Drive", 0.49, 0.0, 0.0],
	["PushOff","Arc", 0.41, 0.0, 0.0],
	["CrossStep","CounterDrive", 0.20, 0.28, 0.0],
	["SideStep","Press", 0.0, 0.36, 0.0],
	["BackStep","Scoop", -0.32, 0.05, 0.0],
	["Takeoff","Guide", 0.12, 0.0, 0.80],
	["AirTuck","Down", 0.0, 0.0, 0.82],
	["AirHangPose","Down", 0.0, 0.0, 1.00],
	["LandAbsorb","PairedGuide", 0.06, 0.0, -0.85],
	["OrbitLeanDash","OrbitGuide", 0.92, 0.18, 0.0],
	["PoleVaultPlant","PoleVault", 0.63, 0.0, 0.48],
	["Settle","Recover", 0.12, 0.0, 0.0],
	["StartLoad","Flourish", 0.0, 0.0, 0.0],
	["CrossStep","CounterDrive", 0.79, 0.28, 0.0],
]
const N := 33

var actor: Node3D
var contacts := Feet.new()
var case_id := 0
var frame_id := 0
var rows: Array[Dictionary] = []
var issues: Array[String] = []
var result := {}
var pending := ""
var evidence_dir := ""
var capture := false
var finishing := false
var previous := Vector3.ZERO
var facing := Vector3.FORWARD
var last := {}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			evidence_dir = arg.trim_prefix("--out=")
		if arg == "--frames":
			capture = true
	if evidence_dir.is_empty():
		push_error("Use --out=ABSOLUTE_PATH")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(evidence_dir)
	Engine.physics_ticks_per_second = 60
	call_deferred("_setup")


func _setup() -> void:
	var scene := Node3D.new()
	root.add_child(scene)
	var floor_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(100.0, 0.05, 100.0)
	floor_mesh.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("adbaad")
	floor_mesh.material_override = material
	floor_mesh.position.y = -0.023
	scene.add_child(floor_mesh)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.2
	scene.add_child(camera)
	camera.look_at_from_position(Vector3(4.45, 3.47, 5.02), Vector3(0.0, 0.83, 0.0))
	camera.make_current()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-56.0, -31.0, 0.0)
	scene.add_child(sun)
	actor = Actor.new()
	scene.add_child(actor)
	contacts.reset(Vector3.ZERO, facing)


func _physics_process(_dt: float) -> bool:
	if actor == null or finishing or not pending.is_empty():
		return false
	var row: Array = CASES[case_id]
	var lower: String = row[0]
	var upper: String = row[1]
	var u := float(frame_id) / float(N - 1)
	var forward_m: float = row[2]
	var right_m: float = row[3]
	var maximum_y: float = row[4]
	var travel := smoothstep(0.0, 1.0, u)
	var point := facing * forward_m * travel + Vector3.RIGHT * right_m * travel
	var height := 0.0
	if maximum_y > 0.0:
		height = maximum_y if lower in ["AirTuck","AirHangPose"] else maximum_y * smoothstep(0.33, 1.0, u)
	elif maximum_y < 0.0:
		height = -maximum_y * (1.0 - smoothstep(0.0, 0.62, u))
	var delta := point - previous
	var p := {"legs":lower,"upper":upper if upper != "Guide" else "OrbitGuide","phase":u,"facing":facing,
		"aim":facing.rotated(Vector3.UP, 0.84),"height_m":height,"bank":0.9,"segment_id":str(case_id)}
	if lower == "StartLoad" and upper == "Flourish":
		p.anchor_from = "chest"
		p.anchor_to = "right"
		p.anchor_u = smoothstep(0.20, 0.80, u)
	var feet := contacts.step(point, facing, p, delta)
	p.feet_frames = feet.feet_frames
	p.stride_phase = feet.stride_phase
	var stable := 0.0
	if not last.is_empty():
		for i in range(2):
			var a: Dictionary = last.feet_frames[i]
			var b: Dictionary = feet.feet_frames[i]
			if a.planted and b.planted and a.pivot == b.pivot and feet.events.all(func(e): return not str(e).begins_with("%d:" % i)):
				stable = maxf(stable, Vector3(a.anchor).distance_to(b.anchor))
	var input := {"pos":point,"move":delta * 60.0,"facing":facing,"whitebox":true,"silhouette":true,"skill_pose":p}
	actor.present(input, 0.0)
	if input.pos != point:
		issues.append("%s: body pose rewrote input root" % lower)
	var metrics: Dictionary = actor.skill_pose_metrics()
	var anchor_step := 0.0 if last.is_empty() else Vector3(last.anchor).distance_to(metrics.anchor)
	metrics.merge({"case":case_id,"lower":lower,"upper":p.upper,"tick":frame_id,"root_xz":point,"height_m":height,
		"support":feet.support,"airborne":feet.airborne,"contact_drift_m":feet.contact_drift_m,
		"stable_anchor_drift_m":stable,"pivot_jump_m":feet.pivot_jump_m,"events":feet.events,
		"feet_frames":feet.feet_frames,"anchor_step_m":anchor_step})
	rows.append(metrics)
	if feet.contact_drift_m > 0.002 or feet.pivot_jump_m > 0.002 or stable > 0.002:
		issues.append("%s@%d: logical contact or pivot drift" % [lower, frame_id])
	if absf(float(metrics.chest_twist_deg)) > 22.001:
		issues.append("%s@%d: exceeded chest/hip twist budget" % [lower, frame_id])
	if height > 0.001 and feet.feet_frames.any(func(v): return v.planted):
		issues.append("%s@%d: airborne pose planted a shoe" % [lower, frame_id])
	if float(metrics.support_error_m) > 0.0021:
		issues.append("%s@%d: visual shoe residual %.4f m" % [lower, frame_id, metrics.support_error_m])
	if capture and frame_id in [0, 12, 19, 28, 32]:
		pending = "%02d_%s_%02d.png" % [case_id, lower, frame_id]
	frame_id += 1
	if frame_id >= N:
		frame_id = 0
		case_id += 1
		contacts.reset(Vector3.ZERO, facing)
		previous = Vector3.ZERO
		last = {}
		if case_id == CASES.size():
			finishing = true
	else:
		previous = point
		last = {"feet_frames":feet.feet_frames,"anchor":metrics.anchor}
	return false


func _process(_dt: float) -> bool:
	if not pending.is_empty():
		if not pending.begins_with("@"):
			pending = "@" + pending
			RenderingServer.frame_post_draw.connect(_save_frame, CONNECT_ONE_SHOT)
	elif finishing:
		_finish()
	return false


func _save_frame() -> void:
	var file := pending.trim_prefix("@")
	if root.get_texture().get_image().save_png(evidence_dir.path_join(file)) != OK:
		issues.append("Could not capture " + file)
	pending = ""


func _clean(item: Variant) -> Variant:
	if item is Dictionary:
		var d := {}
		for key in item:
			d[key] = _clean(item[key])
		return d
	if item is Array:
		var a := []
		for value in item:
			a.append(_clean(value))
		return a
	if item is Vector3:
		return [item.x,item.y,item.z]
	return item


func _finish() -> void:
	var profile := rows.filter(func(v): return v.case == 2)
	var peaks := {}
	var before := -1
	for key in ["rear_push","hip_drive","chest_drive","shoulder_drive","elbow_drive","wrist_drive","follow"]:
		var best := -1.0
		var tick := -1
		for s in profile:
			if float(s[key]) > best:
				best = s[key]
				tick = s.tick
		if best < 0.25 or tick <= before:
			issues.append("Invalid lunge force chain at " + key)
		before = tick
		peaks[key] = tick
	var table := FileAccess.open(evidence_dir.path_join("pose_steps.csv"), FileAccess.WRITE)
	var keys: Array = rows[0].keys()
	table.store_csv_line(PackedStringArray(keys))
	var max_visual := 0.0
	var max_twist := 0.0
	var max_anchor := 0.0
	var recoveries := 0
	for row in rows:
		max_visual = maxf(max_visual, row.support_error_m)
		max_twist = maxf(max_twist, absf(row.chest_twist_deg))
		max_anchor = maxf(max_anchor, row.anchor_step_m)
		recoveries += row.events.filter(func(v): return str(v).ends_with("SupportRecovery")).size()
		var values := PackedStringArray()
		for key in keys:
			values.append(JSON.stringify(_clean(row[key])))
		table.store_csv_line(values)
	table.close()
	if recoveries <= 0:
		issues.append("Missing the overreach mid-swing contact recovery fixture")
	var json := FileAccess.open(evidence_dir.path_join("verdict.json"), FileAccess.WRITE)
	result = {"pass":issues.is_empty(),"issues":issues,"samples":rows.size(),"figures":capture,
		"lower_contracts":Pose.LOWER,"upper_contracts":Pose.UPPER,"force_peak_ticks":peaks,
		"max_visual_m":max_visual,"max_chest_twist_deg":max_twist,"max_anchor_step_m":max_anchor,
		"overreach_recoveries":recoveries}
	json.store_string(JSON.stringify(result, "\t"))
	json.close()
	print("pose fixture: ", rows.size(), " steps, ", issues.size(), " issue(s), visual error ",max_visual)
	quit(0 if issues.is_empty() else 1)
