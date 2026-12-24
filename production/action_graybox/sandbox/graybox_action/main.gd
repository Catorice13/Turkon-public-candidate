extends Node3D
const ContactAccent = preload("contact_accent.gd")
const Evidence = preload("evidence_capture.gd")
const Sim = preload("sim.gd")
const Puppet = preload("puppet.gd")
const Weapon = preload("weapon_view.gd")
const DebugPanel = preload("ui.gd")
const C0 := Color("26393c")
const GRID := Color("4b6261")
const CYAN := Color("5be9cf")
const YELLOW := Color("f6c563")
const START := Vector3.ZERO
const END_TICK := 264
var sim := Sim.new()
var actor := CharacterBody3D.new()
var camera := Camera3D.new()
var puppet: Node3D = Puppet.new()
var weapon: Node3D = Weapon.new()
var ui: CanvasLayer = DebugPanel.new()
var field := MeshInstance3D.new()
var dummy_root := Node3D.new()
var ghost := MeshInstance3D.new()
var foot_overlay := MeshInstance3D.new()
var right := Vector3.RIGHT
var forward := Vector3.FORWARD
var default_aim := Vector3.FORWARD
var dummy := Vector3.ZERO
var mode := 0
var replaying := false
var effects := true
var show_feet := true
var show_range := true
var pending_attack := false
var pending_dodge := false
var mouse_aim := false
var rows: Array[PackedStringArray] = []
var trace: Array[Dictionary] = []
var step_digest := HashingContext.new()
var sampled_visual_tick := -1
var max_sole_error := 0.0
var peak_sole_tick := 0
var max_anchor_drift := 0.0
var trace_before_feet: Array[Vector3] = []
var trace_before_planted: Array[bool] = []
var csv_path := ""
var output_csv := ""
var render_count := 0
var last_event := "等候输入"
var status := "就绪 · 选择四组或按 P 回放"
var auto := false
var fixed_render := 0
var suite: Array[Dictionary] = []
var case_index := 0
var test_results: Array[Dictionary] = []
var test_errors: Array[String] = []
var report_path := ""
var capture_path := ""
var capture_tick := 82
var freeze_capture := false
var render_start := 0
var last_ui_tick := -1
var test_max_error := 0.0
var hitstop_advanced_steps := 0
var evidence := Evidence.new()
var evidence_path := ""
var ablation := 3
var clean_silhouette := false
var camera_base := Vector3.ZERO
var impact_elapsed := 10.0
var last_impact_tick := 0
var camera_offset := Vector3.ZERO
var dummy_offset := Vector3.ZERO
var hit_body_dir := Vector3.ZERO
var gait_choice := "candidate"
var gait_walk_only := false
var walk_pose_previous := {}
var walk_pose_current := {}
@export var whitebox := false
var whitebox_variant := 0
var combat_slice := false
var experimental_torso_guard := false
var continuous_bread_stage := 3
var bread_impact := "compression"
var bread_exit_sample := {}
var contact_grade := 1

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if "--muye-r09" in args:
		var adapter := load("res://sandbox/graybox_action/muye_r09/puppet_r09.gd") as Script
		if adapter != null and adapter.can_instantiate():
			puppet.free()
			puppet = adapter.new()
	for a in args:
		if a.begins_with("--evidence="):
			evidence_path = a.get_slice("=", 1)
		if a.begins_with("--layer="):
			ablation = clampi(a.get_slice("=", 1).to_int(), 0, 3)
		if a == "--clean-silhouette":
			clean_silhouette = true
		if a.begins_with("--verify="):
			auto = true
			report_path = a.get_slice("=", 1)
		if a.begins_with("--render="):
			fixed_render = a.get_slice("=", 1).to_int()
		if a.begins_with("--capture="):
			capture_path = a.get_slice("=", 1)
		if a.begins_with("--csv="):
			output_csv = a.get_slice("=", 1)
		if a.begins_with("--mode="):
			mode = clampi(a.get_slice("=", 1).to_int(), 1, 4) - 1
		if a.begins_with("--capture-tick="):
			capture_tick = a.get_slice("=", 1).to_int()
		if a == "--silhouette":
			effects = false
		if a.begins_with("--gait=") and a.get_slice("=", 1) in ["legacy", "candidate", "long"]:
			gait_choice = a.get_slice("=", 1)
		if a == "--gait-walk-only":
			gait_walk_only = true
		if a == "--whitebox":
			whitebox = true
		if a == "--combat-slice":
			combat_slice = true
			whitebox = true
		if a == "--experimental-torso-guard":
			experimental_torso_guard = true
		if a.begins_with("--bread-stage="):
			continuous_bread_stage = clampi(a.get_slice("=", 1).to_int(), 0, 3)
		if a.begins_with("--bread-impact=") and a.get_slice("=", 1) in ["rigid", "compression", "legacy"]:
			bread_impact = a.get_slice("=", 1)
		if a.begins_with("--hold-grade="):
			contact_grade = clampi(a.get_slice("=", 1).to_int(), 0, 2)
		if a.begins_with("--variant="):
			whitebox_variant = clampi(a.get_slice("=", 1).to_int(), 0, 4)
	_setup_camera()
	_setup_stage()
	actor.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	actor.collision_layer = 2
	actor.collision_mask = 1
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.height = 1.48
	shape.radius = 0.27
	col.shape = shape
	col.position.y = 0.74
	actor.add_child(col)
	add_child(actor)
	add_child(puppet)
	add_child(weapon)
	add_child(ui)
	ui.request.connect(_request)
	sim.whitebox = whitebox
	sim.combat_slice = combat_slice
	sim.hold_grade = contact_grade
	sim.camera_forward = forward
	sim.variant = whitebox_variant
	sim.setup(actor)
	if whitebox:
		ui.set_whitebox(combat_slice)
	if auto:
		for m in range(4):
			suite.append({"mode": m,"test":"ab"})
		for m in [0, 2, 4]:
			suite.append({"mode": m,"test":"isolated"})
		suite.append({"mode":0,"test":"wall"})
		suite.append({"mode":0,"test":"occlusion"})
		suite.append({"mode":0,"test":"buffer_expiry"})
		suite.append({"mode":0,"test":"multihit"})
		_start_case()
	else:
		_reset()
		if not capture_path.is_empty() or not output_csv.is_empty() or not evidence_path.is_empty():
			replaying = true
			status = "同输入回放中 · 约 4.4 秒"
	if not evidence_path.is_empty():
		ui.hide()
		evidence.begin(evidence_path, mode, ablation, clean_silhouette)

func _physics_process(dt: float) -> void:
	if freeze_capture:
		return
	var next := sim.tick + 1
	var sample := _commands(next) if replaying or auto else _live()
	sim.effects = effects and ablation == 3 and not clean_silhouette
	var before_clock := sim.clock
	var before_stop := sim.hitstop
	if combat_slice and continuous_bread_stage > 0 and not experimental_torso_guard and sim.clock >= 0.0:
		var previous := sim.snapshot()
		bread_exit_sample = {"tick":sim.tick, "t":previous.view_t, "facing":previous.facing,
			"attack_id":sim.serial, "recipe":previous.recipe}
	sim.step(dt, sample.move, sample.aim, sample.attack, sample.dodge, sample.get("charge", false))
	var walk_snapshot := sim.snapshot() if gait_choice != "legacy" else {}
	if not walk_snapshot.is_empty() and _uses_walk_pose(walk_snapshot):
		walk_pose_previous = walk_pose_current
		walk_pose_current = walk_snapshot
		puppet.present(walk_snapshot, dt)
		if auto:
			_check_visual_contacts(walk_snapshot)
	else:
		walk_pose_previous.clear()
		walk_pose_current.clear()
	if before_stop > dt and sim.clock > before_clock and before_clock >= 0.0:
		hitstop_advanced_steps += 1
	_record(sample)
	if not evidence_path.is_empty():
		evidence.logic_sample(sim, sample)
	if not capture_path.is_empty() and sim.tick >= capture_tick:
		freeze_capture = true
	elif auto and sim.tick >= END_TICK:
		_finish_case()
	elif replaying and sim.tick >= END_TICK:
		replaying = false
		status = "回放完成 · C 保存本次记录"
		if not output_csv.is_empty():
			_save_csv(output_csv)
			get_tree().quit(0 if not csv_path.is_empty() else 2)

func _process(dt: float) -> void:
	render_count += 1
	if sim.body == null:
		return
	var snap := sim.snapshot()
	if puppet.has_method("toggle_skin"):
		snap.r09_display = true
	snap.silhouette = not effects or clean_silhouette
	snap.impact_enabled = effects and ablation == 3 and not clean_silhouette
	var hit_age := float(snap.tick - int(snap.hit_started_tick)) / float(Engine.physics_ticks_per_second)
	var during_own_attack: bool = snap.t >= 0.0 and sim.hit_pose_strike == sim.serial and int(snap.hit_started_tick) > 0
	snap.contact_accent = ContactAccent.sample(hit_age, snap.recipe.hitstop) if snap.impact_enabled and during_own_attack else 0.0
	if combat_slice:
		snap.logic_t = snap.t
		snap.bread_impact = "legacy" if experimental_torso_guard else bread_impact
		snap.bread_contact_age = hit_age if during_own_attack else -1.0
		snap.bread_stage = 0 if experimental_torso_guard else continuous_bread_stage
		if snap.bread_stage > 0:
			snap.bread_exit_sample = bread_exit_sample
		snap.logic_tip = snap.tip
		snap.logic_effective = snap.effective
		if snap.has("view_tip"):
			snap.t = snap.view_t
			snap.tip = snap.view_tip
			snap.effective = snap.t >= float(snap.recipe.markers.ContactOpen) and snap.t <= float(snap.recipe.markers.ContactClose)
			if snap.recipe.has("strike_windows"):
				snap.effective = snap.recipe.strike_windows.any(func(w): return snap.t >= float(w[0]) and snap.t <= float(w[2]))
			snap.contact_accent = snap.view_contact_mix if effects and not clean_silhouette else 0.0
	puppet.visible = ablation >= 1
	weapon.set_geometry_enabled(ablation >= 2)
	if _uses_walk_pose(snap):
		if not replaying and not auto and not freeze_capture and evidence_path.is_empty():
			_sample_walk_pose(snap, Engine.get_physics_interpolation_fraction())
		puppet.present(snap, 0.0)
	else:
		puppet.present(snap, 0.0 if bool(snap.get("view_contact", false)) else dt)
	sampled_visual_tick = sim.tick
	if auto and sim.dodge_age < 0.0 and not _uses_walk_pose(snap):
		_check_visual_contacts(snap)
	var clean_frame := not evidence_path.is_empty() and evidence.is_clean_frame(sim.tick)
	snap.impact_surface = _surface_contact(snap)
	if combat_slice:
		snap.torso_guard = puppet.torso_guard()
		snap.experimental_torso_guard = experimental_torso_guard
	weapon.present(snap, puppet.weapon_anchor(), dt, show_range and not clean_frame, effects and ablation >= 2 and not clean_silhouette)
	_feedback(snap)
	_set_dummy_pose()
	if show_feet and not clean_frame:
		_draw_feet(snap)
	else:
		foot_overlay.mesh = null
	if last_ui_tick != sim.tick and (sim.tick % 3 == 0 or freeze_capture):
		last_ui_tick = sim.tick
		_sync_ui(snap)
	if not evidence_path.is_empty():
		var frame: String = evidence.visual_sample(self, snap)
		var close_frame: String = evidence.close_frame_name(sim.tick, sim.p.id)
		if not frame.is_empty() or not close_frame.is_empty():
			await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			for mark: String in [frame,close_frame]:
				if not mark.is_empty() and image.save_png(evidence_path.path_join(mark + ".png")) != OK:
					push_error("Could not store " + mark)
					get_tree().quit(2)
		if sim.tick == END_TICK:
			get_tree().quit(0 if evidence.finish(self) else 2)
	if freeze_capture and not capture_path.is_empty():
		var output := capture_path
		capture_path = ""
		await RenderingServer.frame_post_draw
		var err := get_viewport().get_texture().get_image().save_png(output)
		get_tree().quit(0 if err == OK else 2)

func _uses_walk_pose(s: Dictionary) -> bool:
	return s.t < 0.0 and s.phase != "Dodge" and s.gait.get("candidate", false) and s.gait.state != "Suspended"

func _check_visual_contacts(s: Dictionary) -> void:
	for i in range(2):
		if s.planted[i]:
			var err := _foot_visual_error(s, i)
			if err > max_sole_error:
				max_sole_error = err
				peak_sole_tick = sim.tick

func _foot_visual_error(s: Dictionary, i: int) -> float:
	if _uses_walk_pose(s) and s.planted[i]:
		return puppet.visual_contacts[i].distance_to(s.gait.feet_frames[i].anchor)
	return puppet.visual_feet[i].distance_to(s.feet[i])

func _sample_walk_pose(s: Dictionary, fraction: float) -> void:
	if walk_pose_previous.is_empty():
		return
	var previous := walk_pose_previous
	var gait: Dictionary = s.gait
	var old: Dictionary = previous.gait
	s.pos = previous.pos.lerp(s.pos, fraction)
	s.travel = previous.travel.slerp(s.travel, fraction)
	s.facing = previous.facing.slerp(s.facing, fraction)
	for k in ["pose_weight", "walk_blend", "walk_run_blend", "start_load", "settle_weight", "settle_load", "attack_resume_weight", "chest_aim_yaw", "head_aim_yaw"]:
		gait[k] = lerpf(float(old[k]), float(gait[k]), fraction)
	if s.has("pose_resume_age_s"):
		s.pose_resume_age_s = lerpf(float(previous.pose_resume_age_s), float(s.pose_resume_age_s), fraction)
	gait.phase = fposmod(lerpf(float(old.phase_total), float(gait.phase_total), fraction), 1.0)
	gait.body_heading = old.body_heading.slerp(gait.body_heading, fraction)
	gait.stance_heading = gait.body_heading
	for i in range(2):
		var f: Dictionary = gait.feet_frames[i]
		var p: Dictionary = old.feet_frames[i]
		f.forward = p.forward.slerp(f.forward, fraction)
		f.pitch = lerpf(float(p.pitch), float(f.pitch), fraction)
		if bool(f.planted) and bool(p.planted) and f.pivot == p.pivot and f.anchor == p.anchor:
			var fd: Vector3 = f.forward
			var basis := Basis.looking_at(fd, Vector3.UP).rotated(fd.cross(Vector3.UP), f.pitch)
			f.sole = f.anchor - basis * f.pivot_local
		else:
			f.sole = p.sole.lerp(f.sole, fraction)

func _setup_camera() -> void:
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 8.4
	camera.current = true
	var azimuth := deg_to_rad(42.0)
	var pitch := deg_to_rad(32.0)
	var offset := Vector3(sin(azimuth) * cos(pitch), sin(pitch), cos(azimuth) * cos(pitch))
	right = Vector3.UP.cross(offset).normalized()
	forward = Vector3(-offset.x, 0, -offset.z).normalized()
	default_aim = (right * 0.87 + forward * 0.49).normalized()
	var gaze := Vector3(0, 0.44, 0) - right * 2.0 + forward * 0.18
	camera.look_at_from_position(gaze + offset * 18.0, gaze)
	camera_base = camera.position

func _setup_stage() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("14252a")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("d2e1da")
	env.environment.ambient_light_energy = 0.66
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -34.0, 0.0)
	sun.light_energy = 1.0
	sun.light_color = Color("ffdeb5")
	sun.shadow_enabled = true
	add_child(sun)
	_box(self, Vector3(17.0, 0.18, 13.0), Vector3(0, -0.1, 0), C0)
	field.mesh = _grid()
	field.material_override = _unlit(GRID)
	add_child(field)
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	wall.collision_mask = 0
	add_child(wall)
	wall.global_position = _wall_pos()
	wall.rotation.y = atan2(-forward.x, -forward.z)
	_box(wall, Vector3(3.8, 0.96, 0.46), Vector3(0, 0.48, 0), Color("665445"))
	_box(wall, Vector3(3.94, 0.09, 0.58), Vector3(0, 0.96, 0), Color("e2ac5b"))
	for i in range(-2, 3):
		_box(wall, Vector3(0.10, 0.92, 0.49), Vector3(i * 0.73, 0.47, 0), Color("855f49"))
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.8, 1.4, 0.46)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.68
	wall.add_child(col)
	dummy = START + default_aim * 1.72
	add_child(dummy_root)
	var stand := CylinderMesh.new()
	stand.top_radius = 0.32
	stand.bottom_radius = 0.38
	stand.height = 0.15
	_mesh(dummy_root, stand, Vector3(0, 0.075, 0), Color("503f39"))
	_box(dummy_root, Vector3(0.4, 0.99, 0.41), Vector3(0, 0.57, 0), Color("ae6a4e"))
	_box(dummy_root, Vector3(0.58, 0.56, 0.57), Vector3(0, 1.0, 0), Color("e5ad74"))
	_box(dummy_root, Vector3(0.598, 0.16, 0.584), Vector3(0, 1.01, 0), Color("884b43"))
	_box(dummy_root, Vector3(0.60, 0.09, 0.59), Vector3(0, 1.25, 0), Color("f1ca8f"))
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.27
	capsule.height = 1.48
	var ghost_mat := _unlit(Color(0.34, 0.96, 0.85, 0.11))
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost.mesh = capsule
	ghost.material_override = ghost_mat
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ghost)
	add_child(foot_overlay)
	foot_overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arena_label("动作试场   /   1 m 网格", -right * 0.35 - forward * 2.0, Color("9caeaa"))
	_arena_label("碰撞墙", _wall_pos() + forward * 0.38 + Vector3.UP, Color("f0c67e"))

func _wall_pos() -> Vector3:
	return right * 2.55 + forward * 2.34

func _arena_label(text: String, pos: Vector3, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = pos + Vector3.UP * 0.05
	label.font_size = 36
	label.pixel_size = 0.004
	label.modulate = color
	label.outline_size = 6
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = false
	add_child(label)

func _grid() -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for x in range(-8, 9):
		mesh.surface_add_vertex(Vector3(x, 0.006, -6))
		mesh.surface_add_vertex(Vector3(x, 0.006, 6))
	for z in range(-6, 7):
		mesh.surface_add_vertex(Vector3(-8, 0.006, z))
		mesh.surface_add_vertex(Vector3(8, 0.006, z))
	mesh.surface_end()
	return mesh

func _unlit(col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat

func _mesh(parent: Node3D, primitive: Mesh, at: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new()
	m.mesh = primitive
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.94
	m.material_override = mat
	m.position = at
	parent.add_child(m)

func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	var model := BoxMesh.new()
	model.size = size
	_mesh(parent, model, at, color)

func _set_dummy_pose() -> void:
	dummy_root.position = sim.target + dummy_offset
	var squash := (0.15 if sim.p.id == "light" else 0.24) if sim.hitstop > 0.0 and effects else 0.0
	if combat_slice and effects and not clean_silhouette:
		squash = maxf(squash, (0.15 if sim.p.id == "light" else 0.24) * float(sim.snapshot().get("view_contact_mix", 0.0)))
	dummy_root.scale = Vector3(1.0 + squash * 0.45, 1.0 - squash, 1.0 + squash * 0.45)
	ghost.position = actor.position + Vector3.UP * 0.74
	ghost.visible = show_feet and Input.is_physical_key_pressed(KEY_G)

func _draw_feet(s: Dictionary) -> void:
	var mesh := ImmediateMesh.new()
	var mat := _unlit(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = true
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	for i in range(2):
		var anchor: Vector3 = s.feet[i] + Vector3.UP * 0.031
		var actual: Vector3 = puppet.visual_feet[i] + Vector3.UP * 0.030
		if _uses_walk_pose(s) and s.planted[i]:
			anchor = s.gait.feet_frames[i].anchor + Vector3.UP * 0.031
			actual = puppet.visual_contacts[i] + Vector3.UP * 0.030
		var c := CYAN if s.planted[i] else Color("86a0a3")
		_line(mesh, anchor - Vector3.RIGHT * 0.10, anchor + Vector3.RIGHT * 0.10, c)
		_line(mesh, anchor - Vector3.FORWARD * 0.10, anchor + Vector3.FORWARD * 0.10, c)
		_line(mesh, actual - right * 0.064, actual + right * 0.064, YELLOW)
		_line(mesh, anchor, actual + Vector3.UP * 0.006, Color("e98272"))
	mesh.surface_end()
	foot_overlay.mesh = mesh

func _line(mesh: ImmediateMesh, a: Vector3, b: Vector3, color: Color) -> void:
	mesh.surface_set_color(color)
	mesh.surface_add_vertex(a)
	mesh.surface_set_color(color)
	mesh.surface_add_vertex(b)

func _unhandled_input(event: InputEvent) -> void:
	if auto or freeze_capture:
		return
	if event is InputEventMouseMotion:
		mouse_aim = true
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not replaying:
		pending_attack = true
	if event is InputEventKey and event.pressed and not event.echo:
		if whitebox and event.physical_keycode in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]:
			_request("variant", event.physical_keycode - KEY_1)
			return
		match event.physical_keycode:
			KEY_1, KEY_2, KEY_3, KEY_4: _request("mode", event.physical_keycode - KEY_1)
			KEY_J: pending_attack = not replaying
			KEY_SPACE: pending_dodge = not replaying
			KEY_R: _request("reset", 0)
			KEY_P: _request("replay", 0)
			KEY_V: _request("effects", int(not effects))
			KEY_F: _request("feet", int(not show_feet))
			KEY_H: _request("range", int(not show_range))
			KEY_C: _request("csv", 0)
			KEY_F6:
				if combat_slice:
					contact_grade = (contact_grade + 1) % 3
					sim.hold_grade = contact_grade
					status = "接触保持 · " + ["短", "中", "长"][contact_grade]
			KEY_F7:
				if combat_slice:
					mode = 1 - mode
					sim.mode = mode
					status = "活动段输入 · " + ["A 保速", "B 限速"][mode]
			KEY_F8:
				gait_choice = {"legacy":"candidate", "candidate":"long", "long":"legacy"}[gait_choice]
				_request("reset", 0)
				status = "步态 · %s（F8 切换并重置）" % gait_choice
			KEY_F9:
				if puppet.has_method("toggle_skin"):
					puppet.toggle_skin()
					status = "表现 · " + ("木叶 R09" if puppet.skin_enabled else "白模")

func _live() -> Dictionary:
	var x := int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
	var y := int(Input.is_physical_key_pressed(KEY_W)) - int(Input.is_physical_key_pressed(KEY_S))
	var aim := sim.facing
	if mouse_aim:
		var mouse := get_viewport().get_mouse_position()
		var p: Variant = Plane(Vector3.UP, 0.0).intersects_ray(camera.project_ray_origin(mouse) - camera_offset, camera.project_ray_normal(mouse))
		if p is Vector3:
			var direction: Vector3 = p - actor.global_position
			if direction.length_squared() > 0.04:
				aim = direction.normalized()
	var packet := {"move": (right * x + forward * y).normalized(), "aim":aim, "attack":pending_attack, "dodge":pending_dodge}
	if whitebox:
		packet.charge = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_physical_key_pressed(KEY_J)
	pending_attack = false
	pending_dodge = false
	return packet

func _commands(tick: int) -> Dictionary:
	if combat_slice and not auto:
		return {"move":Vector3.ZERO,"aim":default_aim,"attack":tick in [12,28,47,75] if whitebox_variant == 0 else tick == 12,
			"dodge":false,"charge":tick in range(12, 70) and whitebox_variant >= 3}
	if whitebox and not auto:
		return {"move":Vector3.ZERO,"aim":default_aim,"attack":tick in [12, 88, 162] if whitebox_variant == 0 else tick == 12,
			"dodge":false,"charge":tick in range(12, 52) and whitebox_variant >= 3}
	var type: String = suite[case_index].test if auto else "ab"
	if type == "isolated" or type == "multihit":
		return {"move":Vector3.ZERO,"aim":default_aim,"attack":tick==12,"dodge":false}
	if type == "wall" or type == "occlusion":
		return {"move":forward if type == "wall" and tick > 120 else Vector3.ZERO,"aim":forward,"attack":tick==12,"dodge":false}
	if type == "buffer_expiry":
		return {"move":Vector3.ZERO,"aim":default_aim,"attack":tick==10,"dodge":tick==11}
	var v := Vector3.ZERO
	if tick in range(56, 111):
		v = forward
	elif tick in range(112, 156):
		v = -forward
	elif tick in range(163, 214):
		v = right
	var aim := default_aim if tick < 126 else (-right if tick < 165 else forward)
	var dodge_tick := 189 if mode < 2 else 195
	return {"move":v,"aim":aim,"attack":tick in [12, 78, 128, 181],"dodge":tick == dodge_tick}

func _request(action: String, value: int) -> void:
	if whitebox and action in ["mode", "variant"]:
		whitebox_variant = clampi(value, 0, 4)
		sim.variant = whitebox_variant
		sim.select_recipe("")
		replaying = false
		_reset()
		status = "白模 · %s" % sim.white_data.variants[whitebox_variant].label
		return
	match action:
		"mode":
			mode = clampi(value, 0, 3)
			replaying = false
			_reset()
		"replay":
			if replaying:
				replaying = false
				status = "回放停止 · C 保存当前记录"
				return
			_reset()
			replaying = true
			status = "同输入回放中 · 约 4.4 秒"
		"reset":
			replaying = false
			_reset()
		"effects": effects = value != 0
		"feet": show_feet = value != 0
		"range": show_range = value != 0
		"csv": _save_csv()

func _reset(origin: Vector3 = START, aim: Vector3 = Vector3.ZERO, target: Vector3 = Vector3.INF) -> void:
	bread_exit_sample = {}
	aim = default_aim if aim == Vector3.ZERO else aim
	target = dummy if target == Vector3.INF else target
	pending_attack = false
	pending_dodge = false
	mouse_aim = false
	sim.feet.gait_variant = gait_choice
	sim.feet.locomotor.allow_run = not gait_walk_only
	sim.reset(origin, aim, mode, target)
	walk_pose_previous = {}
	walk_pose_current = {}
	if weapon.has_method("reset"):
		weapon.reset()
	if puppet.has_method("clear_pose"):
		puppet.clear_pose()
	rows.clear()
	trace.clear()
	sampled_visual_tick = -1
	max_sole_error = 0.0
	peak_sole_tick = 0
	max_anchor_drift = 0.0
	trace_before_feet.clear()
	trace_before_planted.clear()
	if auto:
		step_digest.start(HashingContext.HASH_SHA256)
	test_max_error = 0.0
	hitstop_advanced_steps = 0
	last_event = "等候输入"
	status = "就绪 · P 回放 / C 导出"
	last_impact_tick = 0
	impact_elapsed = 10.0
	dummy_offset = Vector3.ZERO
	camera_offset = Vector3.ZERO

func _record(input: Dictionary) -> void:
	var batch: PackedStringArray = []
	for e in sim.events:
		batch.append("%s%s" % [e.name, ":" + e.value if not e.value.is_empty() else ""])
		if e.name != "Foot":
			last_event = batch[-1]
		if auto and e.name != "Foot":
			trace.append(e.duplicate())
	if auto:
		if trace_before_feet.size() == 2:
			for i in range(2):
				if trace_before_planted[i] and sim.feet.planted[i]:
					max_anchor_drift = maxf(max_anchor_drift, trace_before_feet[i].distance_to(sim.feet.feet[i]))
		trace_before_feet = sim.feet.feet.duplicate()
		trace_before_planted = sim.feet.planted.duplicate()
		step_digest.update(var_to_bytes([sim.tick,sim.clock,sim.body.global_position,sim.input_v,sim.lunge_v,sim.external_v,sim.hitstop,sim.buffer,sim.feet.feet,sim.feet.planted,sim.events]))
		if sim.phase_name == "Active":
			test_max_error = maxf(test_max_error, sim.input_v.length())
		return
	if rows.size() >= 36000:
		rows.pop_front()
	var t := sim.snapshot()
	var foot_errors := [_foot_visual_error(t, 0), _foot_visual_error(t, 1)]
	var projected := camera.unproject_position(t.pos + t.facing * float(sim.p.lunge)) - camera.unproject_position(t.pos)
	var step_px := camera.unproject_position(t.pos) - camera.unproject_position(t.pos - sim.last_delta)
	var data := [sim.tick, Time.get_ticks_usec(), sim.mode, sim.serial, t.t, sim.phase_name, input.attack, input.dodge, input.move, input.aim, t.facing, t.pos, sim.input_v, sim.lunge_v, sim.external_v, sim.last_requested, sim.actual, sim.last_delta, sim.last_requested / 60.0 - sim.last_delta, Vector3.ZERO, sim.lunge_requested, sim.lunge_actual, projected, step_px, sim.buffer.get("attack", -1), sim.buffer.get("dodge", -1), sim.dodge_cool, sim.sent.has("RecoverControl"), sim.sent.has(sim.p.dodge_anchor), t.feet[0], t.feet[1], t.planted[0], t.planted[1], sim.feet.reason, foot_errors[0], foot_errors[1], sampled_visual_tick, t.tip, t.effective, _alignment(t), sim.hitstop, "|".join(batch)]
	var fields: PackedStringArray = []
	for item in data:
		fields.append(str(item))
	rows.append(fields)

func _alignment(s: Dictionary) -> float:
	return (1.0 - smoothstep(0.0, s.recipe.align_window * 0.5, absf(s.t - s.recipe.contact_peak))) if s.t >= 0.0 else 0.0

func _save_csv(explicit_path: String = "") -> void:
	var path := ProjectSettings.globalize_path("res://captures")
	if DirAccess.make_dir_recursive_absolute(path) != OK and not DirAccess.dir_exists_absolute(path):
		status = "导出失败：无法创建 captures"
		return
	path += "/graybox_%s_%s.csv" % [mode + 1, Time.get_datetime_string_from_system().replace(":", "-")]
	if not explicit_path.is_empty():
		path = explicit_path
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		status = "导出失败：无法写 CSV"
		return
	f.store_line("\ufefftick,real_us,mode,attack_action_id,action_s,phase,input_attack,input_dodge,input_dir,aim_dir,locked_facing,body_pos,input_vel,lunge_vel,external_vel,requested_vel,actual_vel,collider_delta,collision_loss,anim_root_delta,lunge_plan_m,lunge_actual_est_m,plan_projected_px,collider_step_projected_px,attack_expires,dodge_expires,dodge_cool_s,move_cancel,dodge_cancel,anchor_l,anchor_r,planted_l,planted_r,foot_reason,visual_error_l_m,visual_error_r_m,visual_sample_tick,logic_tip,contact_open,align_weight,hitstop_s,semantic_events")
	for r in rows:
		f.store_csv_line(r)
	status = "已保存 %d 步 · captures/" % rows.size()
	csv_path = path
	print(path)

func _sync_ui(s: Dictionary) -> void:
	var a: Dictionary = s.recipe
	var m := sim.mode
	var pixel := camera.unproject_position(s.pos + s.facing * float(a.lunge)) - camera.unproject_position(s.pos)
	var feet_l: float = puppet.visual_feet[0].distance_to(s.feet[0]) * 100.0
	var feet_r: float = puppet.visual_feet[1].distance_to(s.feet[1]) * 100.0
	var foot_text := "%s %.1f / %s %.1f cm · %s" % ["撑" if s.planted[0] else "摆", feet_l, "撑" if s.planted[1] else "摆", feet_r, sim.feet.reason]
	var queued_ticks := maxi(int(sim.buffer.get("attack", -1)), int(sim.buffer.get("dodge", -1))) - sim.tick
	var queued_time := "%d ms" % roundi(queued_ticks * 1000.0 / float(Engine.physics_ticks_per_second)) if queued_ticks >= 0 else "—"
	var mode_text := "%s  ·  %s" % [a.label,"保留" if m % 2 == 0 else "限速"]
	var align_text := "对齐 %3.0f%%  ·  前冲投影 %d × %d px" % [_alignment(s)*100.0,roundi(absf(pixel.x)),roundi(absf(pixel.y))]
	if whitebox:
		m = whitebox_variant
		mode_text = "%s  ·  %s" % [a.label,a.module]
		align_text = "蓄力 %d%%  ·  飞行体 %d" % [roundi(s.charge_ratio * 100.0), s.projectiles.size()]
	ui.sync({"mode":m,"mode_label":mode_text,"phase":"%s  ·  %03d" % [s.phase,sim.tick],"movement":"输入 %.2f   前冲 %.2f   外力 %.2f\n实速 %.2f m/s  ·  %.2f / %.2f m" % [sim.input_v.length(),sim.lunge_v.length(),sim.external_v.length(),sim.actual.length(),sim.lunge_actual,a.lunge],"feet_text":foot_text,"alignment":align_text,"timeline":"缓冲 %s  ·  闪避 %s  ·  顿帧 %d ms" % [queued_time,"可" if s.t < 0.0 or sim.sent.has(a.dodge_anchor) else "锁", roundi(sim.hitstop*1000.0)],"last_event":last_event,"status":status,"effects":effects,"feet":show_feet,"range":show_range,"replaying":replaying})

func _start_case() -> void:
	var c := suite[case_index]
	mode = c.mode
	var start := START
	var aim := default_aim
	var goal := dummy
	if c.test == "wall" or c.test == "occlusion":
		start = _wall_pos() - forward * (0.38 if c.test == "wall" else 0.67)
		aim = forward
		goal = _wall_pos() + forward * 0.50
	_reset(start, aim, goal)
	if c.test == "multihit":
		sim.probe_targets = {"probe_2": sim.target + right * 0.01}
	render_start = render_count

func _finish_case() -> void:
	var c := suite[case_index]
	var name: String = c.test
	var clean: Array = []
	for e in trace:
		clean.append([e.tick,e.action_id,e.name,e.value, snappedf(e.clock, 0.0001), snappedf(e.hitstop,0.0001)])
	var pos := actor.global_position
	var result := {"mode":mode,"name":name,"event_trace":clean,"end":[snappedf(pos.x,0.00001),snappedf(pos.z,0.00001)],"lunge_requested":snappedf(sim.lunge_requested,0.00001),"lunge_actual":snappedf(sim.lunge_actual,0.00001),"active_input_peak":snappedf(test_max_error,0.00001),"render_samples":render_count-render_start,"hitstop_advanced_steps":hitstop_advanced_steps,"physics_trace_sha256":step_digest.finish().hex_encode(),"max_planted_visual_error_m":snappedf(max_sole_error,0.00001),"peak_sole_tick":peak_sole_tick,"max_planted_anchor_drift_m":snappedf(max_anchor_drift,0.00001)}
	var hits := trace.filter(func(e): return e.name == "Hit")
	if name == "isolated":
		_verify(absf(pos.distance_to(START) - float(sim.p.lunge)) < 0.001, "isolated lunge %.4f expected %.4f mode %s" % [pos.distance_to(START),sim.p.lunge,mode])
		_verify(hits.size() == 1, "isolated strike exactly one hit mode %s" % mode)
		for marker in Sim.MARKS:
			_verify(trace.filter(func(e): return e.name == marker).size() == 1, "%s emitted once mode %s" % [marker,mode])
		_verify(hitstop_advanced_steps > 0, "authoritative clock proceeds during hitstop mode %s" % mode)
	elif name == "multihit":
		var stops := trace.filter(func(e): return e.name == "HitStopStart")
		_verify(hits.size() == 2 and hits[0].tick == hits[1].tick, "two targets share one contact step")
		_verify(stops.size() == 1, "multiple targets share one hitstop")
	elif name == "buffer_expiry":
		_verify(trace.any(func(e): return e.name == "BufferExpired" and e.value == "dodge" and e.tick == 18), "buffer TTL 100 ms inclusive; expiry at tick 18")
		_verify(not trace.any(func(e): return e.name == "DodgeStart"), "expired dodge must not trigger")
	elif name == "wall":
		_verify(sim.lunge_actual < sim.lunge_requested * 0.32, "wall cuts off lunge")
		_verify((actor.global_position - _wall_pos()).dot(forward) <= -0.48, "body remains outside wall")
	elif name == "occlusion":
		_verify(hits.is_empty(), "wall occludes target in range")
	elif name == "ab":
		_verify(trace.filter(func(e): return e.name == "DodgeStart").size() == 1, "one legal dodge in replay mode %s" % mode)
		_verify(trace.any(func(e): return e.name == "Cancel" and e.value == "dodge"), "dodge cancels at legal window mode %s" % mode)
		if mode % 2 == 1:
			_verify(test_max_error < float(test_results[-1].active_input_peak), "A/B lowers peak input velocity mode %s" % mode)
	_verify(max_anchor_drift <= 0.001, "planted logic anchor must remain at its world point mode %s %s" % [mode,name])
	_verify(max_sole_error <= 0.02, "visual planted sole max %.4f m at tick %s mode %s %s" % [max_sole_error,peak_sole_tick,mode,name])
	test_results.append(result)
	case_index += 1
	if case_index < suite.size():
		_start_case()
		return
	var out := FileAccess.open(report_path, FileAccess.WRITE)
	if out == null:
		push_error("Cannot write report: " + report_path)
		get_tree().quit(2)
		return
	var x0 := camera.unproject_position(Vector3.ZERO)
	var x1 := camera.unproject_position(right)
	var y1 := camera.unproject_position(forward)
	out.store_line(JSON.stringify({"requested_render_fps":fixed_render,"physics_hz":Engine.physics_ticks_per_second,"projected_ground_1m_px":[x0.distance_to(x1),x0.distance_to(y1)],"cases":test_results,"failures":test_errors}, "  "))
	out.close()
	print("GRAYBOX fps=%d cases=%d failures=%d" % [fixed_render, test_results.size(), test_errors.size()])
	for error in test_errors:
		push_error(error)
	get_tree().quit(0 if test_errors.is_empty() else 1)

func _verify(ok: bool, why: String) -> void:
	if not ok:
		test_errors.append(why)

func _feedback(s: Dictionary) -> void:
	if not s.impact_enabled:
		camera_offset = Vector3.ZERO
		dummy_offset = Vector3.ZERO
		camera.position = camera_base
		return
	if int(s.hit_started_tick) > last_impact_tick:
		last_impact_tick = int(s.hit_started_tick)
		hit_body_dir = s.hit_direction
	impact_elapsed = float(s.tick - last_impact_tick) / 60.0 if last_impact_tick > 0 else 10.0
	if combat_slice:
		var has_hold := not sim.slice_hold.is_empty() and int(sim.slice_hold.tick) == last_impact_tick
		var hold_s := float(sim.slice_hold.get("steps", 0)) / 60.0 if has_hold else 0.0
		var held_response := maxf(0.0, impact_elapsed - hold_s)
		var push := 0.095 if s.recipe.id in ["light","thrust","double_thrust"] else 0.17
		var response := (0.28 + 0.72 * sin(PI * clampf(held_response / 0.19, 0.0, 1.0))) * (1.0 - smoothstep(0.12, 0.21, held_response))
		dummy_offset = hit_body_dir * (push * response) if last_impact_tick > 0 else Vector3.ZERO
		var camera_kick := 0.0
		if s.bread_impact != "legacy" and has_hold and impact_elapsed < 0.09:
			camera_kick = (0.008 if s.recipe.id in ["heavy", "charge_slash"] else 0.004) * (1.0 - smoothstep(0.0, 0.09, impact_elapsed))
		# _live subtracts this translation from the orthographic aim ray.
		camera_offset = (hit_body_dir * 0.78 + Vector3.UP * 0.30) * camera_kick
		camera.position = camera_base + camera_offset
		return
	var envelope := 1.0 - smoothstep(0.0, 0.115, impact_elapsed)
	var amp := 0.018 if s.recipe.id == "light" else 0.032
	camera_offset = (right * sin(impact_elapsed * 142.0) + Vector3.UP * 0.42 * sin(impact_elapsed * 101.0)) * amp * envelope
	var push := 0.095 if s.recipe.id == "light" else 0.17
	var held_fraction := 0.32
	var rebound_age := maxf(0.0, impact_elapsed - float(s.recipe.hitstop))
	var response := held_fraction * (1.0 - smoothstep(0.06,0.19,rebound_age)) + (1.0 - held_fraction) * sin(PI * clampf(rebound_age / 0.19,0.0,1.0))
	dummy_offset = hit_body_dir * (push * response) if last_impact_tick > 0 else Vector3.ZERO
	camera.position = camera_base + camera_offset
func _surface_contact(s: Dictionary) -> Vector3:
	# The planar hit selects a point along the sampled strike; this is mapped to
	# the target's visual side and does not add a collision or change the sweep.
	var center: Vector3 = s.hit_point
	var nearest := Geometry3D.get_closest_point_to_segment(center, s.hit_origin, s.hit_tip)
	var flank := nearest - center
	if flank.length_squared() < 0.0001:
		flank = -s.hit_direction
	return center + flank.normalized() * 0.31 + Vector3.UP * 0.94
