extends "main.gd"
## Optional laboratory scene; does not alter the established launchers.
const Skill = preload("skill_runtime.gd")
const Catalog = preload("skill_catalog.gd")
const Featured = preload("skill_featured.gd")
const Originals = preload("skill_originals.gd")
const DiscView = preload("skill_disc_view.gd")

var runner := Skill.new()
var cards := {}
var card_keys: Array = []
var selected := 0
var queued := false
var queued_cancel := false
var lab_overlay := ImmediateMesh.new()
var panel := Label.new()
var safety_frame := ReferenceRect.new()
var targets := {}
var lab_clean := false
var lab_replay := false
var lab_frame := Vector3.ZERO
var height_shadow: MeshInstance3D
var mirror_puppet: Node3D
var mirror_rod: Node3D
var camera_follow := Vector3.ZERO
var target_nodes := {}
var disc_view: Node3D
var queued_threat := false
var threat_trace: Array = []

func _ready() -> void:
	whitebox = true
	super._ready()
	ui.hide()
	ghost.hide()
	cards = Catalog.primitives()
	cards.merge(Featured.cards(Catalog))
	cards.merge(Originals.cards(Catalog))
	card_keys = cards.keys()
	var display := MeshInstance3D.new()
	display.mesh = lab_overlay
	add_child(display)
	var disk := CylinderMesh.new()
	disk.top_radius = 0.23
	disk.bottom_radius = 0.23
	disk.height = 0.006
	height_shadow = MeshInstance3D.new()
	height_shadow.mesh = disk
	height_shadow.material_override = _unlit(Color("32474a"))
	add_child(height_shadow)
	height_shadow.hide()
	mirror_puppet = Puppet.new()
	mirror_rod = Weapon.new()
	add_child(mirror_puppet)
	add_child(mirror_rod)
	mirror_puppet.hide()
	mirror_rod.hide()
	disc_view = DiscView.new()
	add_child(disc_view)
	var layer := CanvasLayer.new()
	add_child(layer)
	safety_frame.editor_only = false
	safety_frame.border_color = Color(0.54, 0.78, 0.71, 0.45)
	safety_frame.border_width = 1.5
	safety_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(safety_frame)
	panel.position = Vector2(24.0, 22.0)
	panel.add_theme_font_size_override("font_size", 21)
	layer.add_child(panel)
	for a in OS.get_cmdline_user_args():
		if a == "--skill-clean":
			lab_clean = true
		if a.begins_with("--skill-case="):
			selected = maxi(0, card_keys.find(a.get_slice("=", 1)))
	reset_lab()

func reset_lab(at := Vector3.ZERO, aim := Vector3.ZERO, test_targets := {}) -> void:
	if aim == Vector3.ZERO:
		aim = default_aim
	targets = test_targets if not test_targets.is_empty() else {
		"wood":{"pos":at + aim * 1.48, "radius":0.24, "alive":true, "body":true, "phaseable":true}}
	var wood: Variant = targets.values()[0]
	sim.skill_motion = Callable()
	_reset(at, aim, wood.pos if wood is Dictionary else wood)
	runner = Skill.new()
	runner.configure(actor, targets)
	runner.screen_fits = _inside_screen
	dummy_root.position = dummy
	lab_frame = at
	camera_follow = Vector3.ZERO
	for node in target_nodes.values():
		node.queue_free()
	target_nodes.clear()
	var ids := targets.keys()
	for i in range(1,ids.size()):
		var item := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.44, 0.79, 0.44)
		item.mesh = box
		item.material_override = _unlit(Color("bb9f66"))
		add_child(item)
		target_nodes[ids[i]] = item
	queued = false
	queued_cancel = false
	queued_threat = false

func _unhandled_input(event: InputEvent) -> void:
	if lab_replay:
		return
	if event is InputEventMouseMotion:
		mouse_aim = true
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		queued = true
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_J: queued = true
		KEY_SPACE: queued_cancel = true
		KEY_K: queued_threat = true
		KEY_V: lab_clean = not lab_clean
		KEY_R: reset_lab()
		KEY_TAB:
			selected = (selected + 1) % card_keys.size()
			reset_lab()

func _lab_commands(_tick: int) -> Dictionary:
	var p := _live()
	p.start = queued
	p.cancel = queued_cancel
	p.incoming = []
	if queued_threat:
		var from := actor.global_position + sim.facing * 1.33 + Vector3.UP * 0.64
		var to := actor.global_position - sim.facing * 0.12 + Vector3.UP * 0.64
		var contact := Skill.Reaction.contact("live-%d" % _tick, from, to, actor.global_position)
		if not contact.is_empty():
			p.incoming.append(contact)
	queued = false
	queued_cancel = false
	queued_threat = false
	return p

func _physics_process(dt: float) -> void:
	if freeze_capture:
		return
	var command := _lab_commands(sim.tick + 1)
	threat_trace = command.incoming
	var origin := actor.global_position
	var was_active := runner.active
	if bool(command.start) and sim.dodge_age < 0.0 and sim.clock < 0.0 and not runner.active:
		var feet_previous: Array = sim.snapshot().gait.get("feet_frames", [])
		runner.start(cards[card_keys[selected]], origin, command.aim, feet_previous)
	runner.advance_targets(dt)
	runner.begin_step(sim.tick + 1, origin, command.aim, command.cancel, command.incoming, command.get("charge", false))
	var released_cancel := runner.events.any(func(e): return e.event == "Cancel")
	if was_active and not runner.active and not released_cancel:
		_handoff_feet()
	sim.skill_motion = runner.movement if runner.active else Callable()
	var input: Vector3 = command.move
	if runner.active:
		input *= float(runner.recipe.stages[runner.index].get("input_weight", 0.0))
	sim.step(dt, input, command.aim, false, released_cancel or (command.cancel and not runner.active), false)
	if runner.active:
		runner.end_step(origin, actor.global_position)
	runner.delivery_step(actor.global_position, sim.dodge_age < 0.0 and runner.height < 0.04, command.aim)
	if not lab_replay:
		var wanted := Skill.flat(actor.global_position - lab_frame)
		camera_follow = camera_follow.lerp(wanted, 1.0 - exp(-7.0 * dt))

func _inside_screen(point: Vector3) -> bool:
	var view: Rect2 = get_viewport().get_visible_rect()
	var aspect := view.size.x / maxf(1.0, view.size.y)
	var from_camera := point - (camera_base + lab_frame + camera_follow)
	var x := absf(from_camera.dot(camera.global_basis.x))
	var y := absf((from_camera + Vector3.UP * 0.73).dot(camera.global_basis.y))
	return x < camera.size * aspect * 0.5 - 0.77 and y < camera.size * 0.5 - 0.83

func _handoff_feet() -> void:
	var frames: Array = runner.pose.get("feet_frames", [])
	if frames.size() != 2 or runner.height > 0.001:
		return
	var soles: Array[Vector3] = [frames[0].sole, frames[1].sole]
	var contacts := sim.feet
	contacts.locomotor.reset(soles, sim.facing)
	for i in range(2):
		contacts.feet[i] = soles[i]
		contacts.planted[i] = frames[i].planted
		contacts.locomotor.frames[i] = frames[i].duplicate(true)
	contacts.locomotor.support = int(runner.pose.get("support", -1))
	contacts.airborne = false

func _process(dt: float) -> void:
	if sim.body == null:
		return
	panel.visible = not lab_replay
	safety_frame.visible = not lab_clean
	var extent := get_viewport().get_visible_rect().size
	var px_per_m := extent.y / camera.size
	var margin := Vector2(0.77, 0.83) * px_per_m
	safety_frame.position = margin
	safety_frame.size = extent - margin * 2.0
	panel.text = "技能白模 · %s\nTab 切换  J/左键 出手  Space 闪避  WASD 移动  K 来袭  V 切剪影  R 重置\n%s  第 %d 步" % [
		cards[card_keys[selected]].label, runner.stage_id(), runner.age]
	lab_overlay.clear_surfaces()
	height_shadow.visible = runner.active and (runner.height > 0.001 or not runner.body_visible)
	height_shadow.position = actor.global_position + Vector3.UP * 0.01
	if not lab_replay:
		camera_offset = camera_follow
		camera.position = camera_base + lab_frame + camera_offset
	for id in target_nodes:
		target_nodes[id].position = Skill.Space.target_pos(targets[id]) + Vector3.UP * 0.40
		target_nodes[id].visible = not targets[id] is Dictionary or bool(targets[id].get("alive",true))
	if not targets.is_empty():
		var wood: Variant = targets.values()[0]
		dummy_root.position = Skill.Space.target_pos(wood)
		dummy_root.visible = not wood is Dictionary or bool(wood.get("alive",true))
	_render_shadow(dt)
	disc_view.present(runner.disc, lab_clean)
	if not runner.active:
		var idle := sim.snapshot()
		idle.silhouette = lab_clean
		if puppet.has_method("set_silhouette"):
			puppet.set_silhouette(lab_clean)
		puppet.show()
		weapon.visible = runner.disc.is_empty() or not runner.disc.get("state") in ["Away","Return","Caught"]
		puppet.present(idle, dt)
		weapon.present(idle, puppet.weapon_anchor(), dt, false, false)
		if not lab_clean:
			_draw_skill_trace()
		return
	var snapshot := sim.snapshot()
	snapshot.silhouette = lab_clean
	snapshot.skill_pose = runner.pose
	snapshot.skill_weapon = runner.live_weapon.duplicate()
	if not runner.hold.is_empty() and runner.hold.get("source", "body") == "body":
		snapshot.skill_pose = runner.pose.duplicate()
		snapshot.skill_pose.upper_phase = runner.hold.pose.get("upper_phase", runner.hold.pose.phase)
		snapshot.skill_pose.contact_mix = 1.0
		# Feet still read the current solved contacts while the upper pose
		# keeps the contact phase. Never freeze a planted foot in root space.
		snapshot.skill_pose.feet_frames = runner.pose.get("feet_frames", [])
		snapshot.skill_weapon = runner.hold.weapon.duplicate()
		var delta: Vector3 = actor.global_position - runner.hold.root
		snapshot.skill_weapon.tip += delta
		snapshot.skill_weapon.held_contact = true
	if runner.hold.is_empty() and runner.impact.get("source") == "body" and not snapshot.skill_weapon.is_empty():
		var age_after := runner.tick - int(runner.impact.until)
		if age_after >= 0 and age_after < 3 and runner.impact.pose.get("segment_id") == runner.stage_id():
			var blend := smoothstep(0.0, 3.0, float(age_after + 1))
			var tip: Vector3 = runner.impact.weapon.tip + actor.global_position - runner.impact.root
			snapshot.skill_weapon.tip = tip.lerp(snapshot.skill_weapon.tip, blend)
			snapshot.skill_weapon.axis = Vector3(runner.impact.weapon.axis).slerp(snapshot.skill_weapon.axis, blend).normalized()
			snapshot.skill_pose = runner.pose.duplicate()
			snapshot.skill_pose.upper_phase = lerpf(float(runner.impact.pose.phase), float(runner.pose.phase), blend)
	if runner.impact.get("source") == "body" and not snapshot.skill_weapon.is_empty() and runner.impact.pose.get("segment_id") == runner.stage_id():
		snapshot.skill_weapon.contact_age = float(runner.tick - int(runner.impact.tick)) / 60.0
		snapshot.skill_weapon.impact = runner.impact.strength
	snapshot.impact_enabled = not lab_clean
	puppet.visible = runner.body_visible
	weapon.visible = runner.body_visible and (runner.disc.is_empty() or runner.disc.get("state") == "Expired")
	puppet.present(snapshot, 0.0)
	weapon.present(snapshot, puppet.weapon_anchor(), dt, false, not lab_clean)
	if not lab_clean:
		_draw_skill_trace()

func _render_shadow(dt: float) -> void:
	var source := runner.shadow
	mirror_puppet.visible = source.get("show", false)
	mirror_rod.visible = mirror_puppet.visible
	if not mirror_puppet.visible:
		return
	var snap := sim.snapshot()
	snap.silhouette = true
	snap.pos = Skill.flat(source.pos)
	snap.skill_pose = Catalog.pose("AirTuck", "Drive")
	snap.skill_pose.merge({"facing":source.facing,"aim":source.facing,"phase":source.phase,
		"upper_phase":source.phase,"height_m":Vector3(source.pos).y}, true)
	snap.skill_weapon = runner.shadow_weapon.duplicate()
	if not runner.hold.is_empty() and runner.hold.get("source") == source.key:
		snap.skill_weapon = runner.hold.weapon.duplicate()
		snap.skill_weapon.contact_age = float(runner.tick - int(runner.hold.tick)) / 60.0
		snap.skill_weapon.held_contact = true
		snap.skill_pose.upper_phase = float(snap.skill_weapon.get("section_u", source.phase))
	mirror_puppet.present(snap, 0.0)
	mirror_rod.present(snap, mirror_puppet.weapon_anchor(), dt, false, false)

func _draw_skill_trace() -> void:
	if runner.traces.is_empty() and not threat_trace.any(func(e): return e.has("from") and e.has("to")):
		return
	var style := _unlit(Color.WHITE)
	style.vertex_color_use_as_albedo = true
	style.no_depth_test = true
	lab_overlay.surface_begin(Mesh.PRIMITIVE_LINES, style)
	for threat in threat_trace:
		if threat.has("from") and threat.has("to"):
			var a: Vector3 = threat.from
			var b: Vector3 = threat.to
			var wing := Skill.flat(a.direction_to(b)).cross(Vector3.UP) * 0.06
			var tint := Color("ff9f8f")
			for side in [-wing, Vector3.ZERO, wing]:
				_line(lab_overlay, a + side, b + side, tint)
	for sample in runner.traces:
		var a: Vector3 = sample.from
		var b: Vector3 = sample.to
		var tint := CYAN if sample.enabled and sample.harmful else YELLOW
		var r := Skill.flat(a.direction_to(b)).cross(Vector3.UP) * float(sample.radius)
		for offset in [-r, Vector3.ZERO, r]:
			_line(lab_overlay, a + offset, b + offset, tint)
		_line(lab_overlay, b - r, b + r, tint)
		var ground_a := Skill.flat(a) + Vector3.UP * 0.036
		var ground_b := Skill.flat(b) + Vector3.UP * 0.036
		var ground_ink := tint.darkened(0.28)
		_line(lab_overlay, ground_a + r, ground_b + r, ground_ink)
		_line(lab_overlay, ground_a - r, ground_b - r, ground_ink)
		_line(lab_overlay, ground_b + r, ground_b - r, ground_ink)
		if sample.module == "OrbitSweep":
			var center: Vector3 = sample.center
			_line(lab_overlay, center + Vector3.UP * 0.05, actor.global_position + Vector3.UP * 0.05, tint)
	lab_overlay.surface_end()
