extends Node3D
## Presentation consumes the authoritative trajectory and never queries hits.

const H := 1.68
const BASE_LENGTH := 1.1 * H
const PEAK_LENGTH := 1.4 * H
const BREAD_RADIUS := 0.122
const ACTIVE_RANGE := Color(0.42, 0.95, 0.76, 0.96)
const INACTIVE_RANGE := Color(0.42, 0.74, 0.70, 0.46)
const TRAIL_COLOR := Color(1.0, 0.72, 0.32)
const INK := Color(0.055, 0.046, 0.048)
const FLATBREAD_HEIGHT := 0.94
const FLATBREAD_CATCH_SECONDS := 0.115
const Guard = preload("weapon_guard.gd")
const BreadPath = preload("continuous_bread.gd")
const BreadVisibility = preload("bread_visibility.gdshader")

var visible_tip := Vector3.ZERO
var contact_accent := 0.0
var shaft_compression_m := 0.0
var visible_total_length := BASE_LENGTH
var ghost_extension_length := 0.0
var active_trail_samples := 0
var contact_cue_alpha := 0.0
var contact_cue_point := Vector3.ZERO

func rendered_solid_tip() -> Vector3:
	if _white_enabled:
		return _white_debug.get("solid_tip", Vector3.ZERO)
	return _bread.to_global(Vector3(0, 0.5, 0))
var visible_solid_length := BASE_LENGTH
var alignment_weight := 0.0
var live_ground_tip := Vector3.ZERO

var _root: Node3D
var _bread: MeshInstance3D
var _ghost: MeshInstance3D
var _cuts: Array[MeshInstance3D] = []
var _crust: StandardMaterial3D
var _score: StandardMaterial3D
var _shadow: StandardMaterial3D
var _range: ImmediateMesh
var _ink: ImmediateMesh
var _impact: ImmediateMesh
var _impact_material: StandardMaterial3D
var _range_mat: StandardMaterial3D
var _ink_mat: StandardMaterial3D
var _trail: Array[Dictionary] = []
var _trail_group := 0
var _trail_held := false
var _last_tick := -1
var _geometry_enabled := true
var _last_attack := -1
var _last_t := -1.0
var _last_hit := -1
var _hit_age := 10.0
var _hit_point := Vector3.ZERO
var _lag := Vector3.ZERO
var _has_lag := false
var _white_enabled := false
var _white_bread: Array[MeshInstance3D] = []
var _white_scores: Array[MeshInstance3D] = []
var _firm_shaft: MeshInstance3D
var _firm_scores: Array[MeshInstance3D] = []
var _firm_surface: ShaderMaterial
var _firm_score_surface: ShaderMaterial
var _white_taper: MeshInstance3D
var _white_carried: MeshInstance3D
var _white_outline := Color("d5e2df")
var _white_material: StandardMaterial3D
var _white_wave_material: StandardMaterial3D
var _white_flight_mesh: CylinderMesh
var _white_wave_mesh: CylinderMesh
var _white_flights := {}
var _white_range: ImmediateMesh
var _white_ink: ImmediateMesh
var _white_trail: Array[Dictionary] = []
var _white_debug := {}
var _presenting_skill := false


func _ready() -> void:
	_crust = _mat(Color("b87735"))
	_score = _mat(Color("f8d578"))
	_shadow = _mat(INK)
	_range_mat = _debug_mat()
	_ink_mat = _debug_mat()
	_root = Node3D.new()
	_root.name = "Baguette"
	add_child(_root)
	var bread_mesh := CapsuleMesh.new()
	bread_mesh.height = 1.0
	bread_mesh.radius = 0.115
	bread_mesh.radial_segments = 18
	bread_mesh.rings = 8
	_bread = _instance(bread_mesh, _crust, _root)
	var score_mesh := BoxMesh.new()
	score_mesh.size = Vector3(0.14, 0.026, 0.022)
	for index in range(3):
		_cuts.append(_instance(score_mesh, _score, _root))
	_ghost = _instance(_ghost_mesh(), _debug_mat(), _root)
	_range = ImmediateMesh.new()
	_instance(_range, _range_mat, self)
	_ink = ImmediateMesh.new()
	_instance(_ink, _ink_mat, self)
	_impact_material = _debug_mat()
	_impact_material.no_depth_test = true
	_impact_material.render_priority = 5
	_impact = ImmediateMesh.new()
	_instance(_impact, _impact_material, self)
	_make_whitebox()


func reset() -> void:
	_trail.clear()
	_presenting_skill = false
	_trail_group = 0
	_trail_held = false
	_last_tick = -1
	_last_attack = -1
	_last_t = -1.0
	_last_hit = -1
	_hit_age = 10.0
	_has_lag = false
	if is_instance_valid(_root):
		_range.clear_surfaces()
		_ink.clear_surfaces()
		_clear_whitebox()


func set_geometry_enabled(enabled: bool) -> void:
	_geometry_enabled = enabled

func present(s: Dictionary, anchor: Vector3, delta: float, show_range: bool, effects: bool) -> void:
	if not is_instance_valid(_root):
		return
	if s.has("skill_weapon"):
		_present_skill_weapon(s, effects)
		return
	if _presenting_skill:
		_presenting_skill = false
		_clear_whitebox()
		_has_lag = false
	var origin: Vector3 = s.get("pos", Vector3.ZERO)
	var fwd: Vector3 = s.get("facing", Vector3.FORWARD)
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
	var recipe: Dictionary = s.get("recipe", {})
	var whitebox := bool(s.get("whitebox", false))
	var slice := bool(s.get("combat_slice", false))
	var t := float(s.get("t", -1.0))
	var tick := int(s.get("tick", 0))
	var attack := int(s.get("attack_id", s.get("action_id", -1)))
	var effective := bool(s.get("effective", false))
	var silhouette := bool(s.get("silhouette", false))
	var idle := t < 0.0 or recipe.is_empty()
	var module := str(recipe.get("module", ""))
	var throw_module := whitebox and module in ["Projectile", "Boomerang"]
	var side := fwd.cross(Vector3.UP)
	var base_motion := origin + side * 0.65 + fwd * 1.02
	live_ground_tip = s.get("tip", base_motion) if not idle else base_motion
	contact_accent = float(s.get("contact_accent", 0.0)) if not idle else 0.0
	var radial := live_ground_tip - origin
	radial.y = 0.0
	radial = radial.normalized() if radial.length_squared() > 0.001 else fwd
	var window := clampf(float(recipe.get("align_window", 0.042)), 0.033, 0.050)
	var windup := float(recipe.get("windup", 0.1))
	var active := float(recipe.get("active", 0.08))
	var peak := float(recipe.get("contact_peak", windup + active * 0.55))
	var in_windup := t >= 0.0 and t < windup
	var new_action := not idle and (attack != _last_attack or _last_t < 0.0 or t < _last_t)
	if new_action or not _has_lag:
		_lag = live_ground_tip
		_has_lag = true
	_lag += (live_ground_tip - _lag) * (1.0 - exp(-maxf(delta, 0.0) * (18.0 if idle else 29.0)))
	alignment_weight = 0.0 if idle else 1.0 - smoothstep(0.0, window * 0.5, absf(t - peak))
	# Keep the front edge within the supplied ground footprint throughout active contact.
	var desired_tip := live_ground_tip if effective else _lag.lerp(live_ground_tip, alignment_weight)
	if slice and not idle:
		desired_tip = live_ground_tip
	var swell := 0.0 if idle else 1.0 - smoothstep(0.0, maxf(active * 0.70, window), absf(t - peak))
	var height := lerpf(origin.y + 0.80, anchor.y, 0.35) if idle else origin.y + 0.90
	height += swell * 0.16
	if in_windup:
		height += 0.30 * smoothstep(0.0, windup, t)
	var bulge := 1.0 - swell * 0.13
	desired_tip.y = height
	visible_tip = desired_tip
	var nominal_length := lerpf(BASE_LENGTH, PEAK_LENGTH, swell)
	var ghost_length := (nominal_length - BASE_LENGTH) * 0.62 if effective else 0.0
	# Compress the rear of the solid shaft around its already visible front edge.
	# Rebound releases the compression without lengthening past the live curve.
	shaft_compression_m = maxf(0.0, contact_accent) * (0.20 if recipe.get("id") == "heavy" else 0.15)
	visible_total_length = nominal_length - shaft_compression_m
	ghost_extension_length = ghost_length
	visible_solid_length = visible_total_length - ghost_length
	var horizontal_rake := radial
	var from_anchor := desired_tip - anchor
	from_anchor.y = 0.0
	if not effective and from_anchor.length_squared() > 0.01:
		horizontal_rake = radial.lerp(from_anchor.normalized(), 0.40 * (1.0 - alignment_weight)).normalized()
	var rise := clampf((desired_tip.y - anchor.y) * lerpf(0.25, 0.85, alignment_weight), -0.38, 0.35)
	if idle:
		horizontal_rake = (fwd + side * 0.10).normalized()
		rise = 0.10
		var gait: Dictionary = s.get("gait", {})
		var travel: Vector3 = s.get("travel", fwd)
		var motion: Vector3 = s.get("move", Vector3.ZERO)
		var carry := float(gait.get("walk_blend", 0.0)) * smoothstep(0.15, 1.1, motion.length())
		if t < 0.0 and bool(gait.get("candidate", false)) and s.get("phase") != "Dodge" and gait.get("state") != "Suspended":
			# Let the physical stop pose ease the baton into idle. Reading
			# raw collision speed here swaps the grip as soon as the root stops.
			carry = clampf(maxf(float(gait.get("pose_weight", 0.0)), 0.24 * float(gait.get("settle_weight", 0.0))), 0.0, 1.0)
		var run := float(gait.get("walk_run_blend", 0.0))
		var sway := sin(float(gait.get("phase", 0.0)) * TAU)
		# Carry relative to the hand and travel heading. The attack still
		# samples the live aim/trajectory immediately on Windup.
		var stance: Vector3 = gait.get("stance_heading", travel)
		var stance_yaw := fwd.signed_angle_to(stance, Vector3.UP)
		var carry_yaw := clampf(stance_yaw * 0.24 + sway * 0.05, -0.24, 0.24)
		horizontal_rake = horizontal_rake.rotated(Vector3.UP, carry_yaw * carry)
		rise = lerpf(rise, lerpf(0.12, 0.15, run) - sway * 0.025 * run, carry)
		var hand_tip := anchor + (horizontal_rake + Vector3.UP * rise).normalized() * (BASE_LENGTH * 0.57)
		desired_tip = desired_tip.lerp(hand_tip, carry)
		visible_tip = desired_tip
	var axis := (horizontal_rake + Vector3.UP * rise).normalized()
	var side_axis := axis.cross(Vector3.UP).normalized()
	var score_normal := side_axis.cross(axis).normalized()
	_root.global_transform = Transform3D(Basis(side_axis, axis, score_normal), desired_tip)
	var is_dark := silhouette
	_bread.material_override = _shadow if is_dark else _crust
	_bread.visible = not whitebox
	_bread.scale = Vector3(bulge * BREAD_RADIUS / 0.115, visible_solid_length, bulge * BREAD_RADIUS / 0.115)
	_bread.position = Vector3(0.0, -visible_solid_length * 0.5, 0.0)
	for index in range(_cuts.size()):
		var cut := _cuts[index]
		cut.visible = not is_dark and not whitebox
		cut.position = Vector3(0.0, -visible_solid_length * (0.28 + 0.18 * index), BREAD_RADIUS * 0.96 * bulge)
		cut.rotation.z = -0.46 + contact_accent * 0.16
	_ghost.visible = ghost_length > 0.012 and not whitebox
	_ghost.scale = Vector3(BREAD_RADIUS * bulge, maxf(ghost_length, 0.001), BREAD_RADIUS * bulge)
	# Range markers always use the live simulation sample.
	if whitebox:
		_present_whitebox(s, anchor, desired_tip, axis, fwd, bulge, nominal_length, swell, throw_module, silhouette,
			active > 0.0 and in_windup, show_range, effects and not silhouette, delta)
	elif _white_enabled:
		_clear_whitebox()
	_white_enabled = whitebox
	_draw_range(s, show_range and not idle and not throw_module, bool(s.get("logic_effective", effective)))
	var held := bool(s.get("view_contact", false))
	if held and not _trail_held and s.get("bread_impact", "legacy") != "legacy":
		_trail_group += 1 # Let the pre-contact trail fade; never bridge the hold.
	_trail_held = held
	_sample_trail(tick, attack, _geometry_enabled and effective and effects and not silhouette and not throw_module
		and not held, live_ground_tip, delta)
	active_trail_samples = _trail.size()
	_root.visible = _geometry_enabled
	_record_hit(s, delta, not slice and effects and bool(s.get("impact_enabled", true)))
	_draw_ink(anchor, radial, _geometry_enabled and effects and not silhouette, effective,
		(in_windup or alignment_weight > 0.03 or contact_accent > 0.03) and not throw_module)
	if not slice:
		_draw_contact_cue(s)
	else:
		_impact.clear_surfaces()
	_last_tick = tick
	_last_attack = attack
	_last_t = t


func whitebox_sample() -> Dictionary:
	return _white_debug.duplicate(true)


func _make_whitebox() -> void:
	_white_material = _mat(_white_outline)
	_white_wave_material = _mat(Color("9dd8ce"))
	_white_wave_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_white_wave_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_white_wave_material.albedo_color.a = 0.78
	var segment := CapsuleMesh.new()
	segment.height = 1.0
	segment.radius = 0.115
	segment.radial_segments = 20
	segment.rings = 6
	var proof_mark := BoxMesh.new()
	proof_mark.size = Vector3(0.104, 0.15, 0.008)
	var proof_material := _mat(Color("aaa88e"))
	for i in range(3):
		var link := _instance(segment, _white_material, self)
		link.name = "BaguetteSection%d" % (i + 1)
		link.hide()
		_white_bread.append(link)
		var score := _instance(proof_mark, proof_material, link)
		score.position = Vector3(0.0, 0.0, 0.105)
		score.rotation.z = -0.43
		_white_scores.append(score)
	_firm_surface = ShaderMaterial.new()
	_firm_surface.shader = BreadVisibility
	_firm_score_surface = _firm_surface.duplicate()
	_firm_score_surface.set_shader_parameter("tint", Color("aaa88e"))
	_firm_shaft = _instance(segment, _white_material, self)
	_firm_shaft.name = "RigidBaguette"
	_firm_shaft.material_override = _firm_surface
	_firm_shaft.hide()
	for i in range(3):
		var score := _instance(proof_mark, proof_material, _firm_shaft)
		score.material_override = _firm_score_surface
		score.position = Vector3(0.0, 0.25 - 0.25 * i, 0.109)
		score.rotation.z = -0.43
		_firm_scores.append(score)
	_white_taper = _instance(_ghost_mesh(), _debug_mat(), self)
	_white_taper.hide()
	_white_flight_mesh = CylinderMesh.new()
	_white_flight_mesh.top_radius = 0.90
	_white_flight_mesh.bottom_radius = 0.86
	_white_flight_mesh.height = 0.23
	_white_flight_mesh.radial_segments = 20
	_white_flight_mesh.rings = 1
	_white_wave_mesh = CylinderMesh.new()
	_white_wave_mesh.top_radius = 0.82
	_white_wave_mesh.bottom_radius = 1.0
	_white_wave_mesh.height = 0.15
	_white_wave_mesh.radial_segments = 20
	_white_wave_mesh.rings = 1
	_white_carried = _instance(_white_flight_mesh, _white_material, self)
	_white_carried.name = "CarriedFlatbread"
	_white_carried.hide()
	_white_range = ImmediateMesh.new()
	_instance(_white_range, _range_mat, self)
	_white_ink = ImmediateMesh.new()
	_instance(_white_ink, _ink_mat, self)


func _present_whitebox(s: Dictionary, anchor: Vector3, tip: Vector3, axis: Vector3, facing: Vector3,
		bulge: float, nominal_length: float, swell: float, throw_module: bool, silhouette: bool,
		winding: bool, show_range: bool, effects: bool, delta: float) -> void:
	var recipe: Dictionary = s.recipe
	var module := str(recipe.get("module", ""))
	var t: float = s.t
	var tick: int = s.tick
	var effective: bool = s.effective
	var traces: Array = s.get("module_trace", [])
	var projectiles: Array = s.get("projectiles", [])
	var strike_height := tip.y
	var local_length := nominal_length - shaft_compression_m
	var fade_length := (nominal_length - BASE_LENGTH) * 0.62 if effective else 0.0
	var bend := 0.028 + swell * 0.075
	var torso: Array = s.get("torso_guard", [])
	var measure_guard := not torso.is_empty() and not throw_module
	var guarded := measure_guard and bool(s.get("experimental_torso_guard", false))
	var bread_stage := int(s.get("bread_stage", 0))
	var rail := measure_guard and bread_stage > 0 and BreadPath.supports(recipe)
	var impact_mode := str(s.get("bread_impact", "legacy"))
	var firm_bread := not throw_module and impact_mode != "legacy" and not guarded
	var impact_scale := _bread_impact_scale(s) if impact_mode == "compression" and firm_bread else Vector2.ONE
	if firm_bread:
		# At rest only the opaque body is rigid. Keep extra, non-damaging
		# reach translucent; preserve the existing active footprint budget.
		local_length = BASE_LENGTH + fade_length
		bulge = impact_scale.y
		bend = 0.0
	var guard_rules: Array[String] = []
	var probe_margin := 0.0
	var stage := ""
	var extra_tip_width := 0.0
	if measure_guard and effective:
		# The added terminal band is carried by the same visible weapon.
		# No independent ranged effect implies extra reach.
		extra_tip_width = minf(0.036, float(recipe.get("tolerance_m",0.0)) * 1.25)
	if module == "Orbit":
		bend *= 1.55
	elif module == "Slam" and t >= 0.0:
		var peak: float = recipe.contact_peak
		var close: float = recipe.markers.ContactClose
		var recover: float = recipe.markers.RecoverControl
		var elevated := 1.0 - smoothstep(maxf(0.0, peak - 0.075), peak, t)
		var return_lift := smoothstep(close, maxf(close + 0.001, recover), t)
		strike_height = s.pos.y + lerpf(0.19, 1.80, maxf(elevated, return_lift * 0.49))
		axis = axis.lerp(-Vector3.UP, 0.88 * (1.0 - return_lift)).normalized()
		if not firm_bread:
			bend = 0.032 + swell * 0.055
	tip.y = strike_height
	var charge_slash: bool = measure_guard and recipe.id == "charge_slash"
	if charge_slash and t >= 0.0 and t < float(recipe.markers.ContactOpen):
		stage = "charge_cocked"
		var side := facing.cross(Vector3.UP)
		var release: float = recipe.markers.Release
		var charge := float(s.get("charge_ratio", 0.0))
		var grip := anchor + side * 0.22
		grip.y = minf(grip.y, s.pos.y + 0.94)
		var cocked_axis := (side * (0.58 + charge * 0.18) + facing * 0.32 - Vector3.UP * 0.19).normalized()
		var drive := smoothstep(release, float(recipe.markers.ContactOpen), t)
		tip = (grip + cocked_axis * 0.94).lerp(tip, drive)
		axis = cocked_axis.lerp(axis, drive).normalized()
	# The charge choreography is authored; it is not a response to intersection.
	var guard_base_tip := tip
	var guard_base_axis := axis
	if guarded and module == "LineThrust" and t >= 0.0 and not effective and recipe.id != "double_thrust":
		# Stow outboard, then bring the point onto the strike line from
		# above the elbow. Withdrawal takes the same safe side corridor.
		var side := facing.cross(Vector3.UP)
		var release: float = recipe.markers.ContactOpen
		var close: float = recipe.markers.ContactClose
		var stow := 1.0 - smoothstep(maxf(0.0, release - 0.085), release, t) if t < release else smoothstep(close, close + 0.12, t)
		if stow > 0.0001:
			guard_rules.append("outboard_stow")
		var draw_tip: Vector3 = s.pos + side * 0.67 + facing * 0.82 + Vector3.UP * 1.17
		tip = tip.lerp(draw_tip, stow)
		axis = axis.lerp((facing + side * 0.08 - Vector3.UP * 0.12).normalized(), stow).normalized()
	if measure_guard and t >= 0.0:
		var side := facing.cross(Vector3.UP)
		var carry_axis := (facing + side * 0.10 + Vector3.UP * 0.10).normalized()
		var carry_tip: Vector3 = s.pos + side * 0.65 + facing * 1.02
		carry_tip.y = lerpf(s.pos.y + 0.80, anchor.y, 0.35)
		var close: float = recipe.markers.ContactClose
		var settle: float = maxf(close + 0.07, float(recipe.markers.RecoverControl) - 0.015)
		var beat := smoothstep(close, settle, t)
		if t < float(recipe.markers.Release):
			beat = 1.0 - smoothstep(0.0, minf(0.08, float(recipe.markers.Release) * 0.70), t)
		if beat > 0.0001:
			stage += "+authored_carry"
		tip = tip.lerp(carry_tip, beat)
		axis = axis.lerp(carry_axis, beat).normalized()
		guard_base_tip = guard_base_tip.lerp(carry_tip, beat)
		guard_base_axis = guard_base_axis.lerp(carry_axis, beat).normalized()
	if guarded and module == "LineThrust" and effective:
		# A poke must read along its hit line. Keep that axis even if
		# the rear must shorten; swinging the whole shaft sideways made
		# the old guard look like a horizontal parry on impact.
		axis = (facing + Vector3.UP * clampf(axis.y, -0.14, 0.14)).normalized()
		guard_rules.append("force_axial")
	if effective and not throw_module:
		# Exact clipped hit segment determines the length of the opaque shaft.
		# Only the taper can continue beyond it. A nearly vertical slam stays
		# within its impact disk even when the visible bread is full length.
		var found := false
		var footprint := 0.0
		for row in traces:
			if str(row.get("module", "")) not in [module, "Melee"]:
				continue
			var a: Vector3 = row.from
			var b: Vector3 = row.to
			if Vector2(b.x - live_ground_tip.x, b.z - live_ground_tip.z).length() > 0.006:
				continue
			if bool(row.get("occluded", false)):
				footprint = 0.0
				found = true
				continue
			footprint = Vector2(b.x - a.x, b.z - a.z).length() + float(row.get("radius", 0.0)) * 0.52
			found = true
		if found:
			var planar_axis := Vector2(axis.x, axis.z).length()
			var solid_budget := footprint / maxf(planar_axis, 0.06)
			fade_length = maxf(fade_length, local_length - solid_budget)
	visible_total_length = local_length
	ghost_extension_length = clampf(fade_length, 0.0, local_length)
	visible_solid_length = local_length - ghost_extension_length
	visible_tip = tip
	var joints: Array[Vector3] = []
	var rail_pose := {}
	if rail:
		var frame := BreadPath.frame(s, facing)
		var rail_snap: Dictionary = frame.snapshot
		var rail_facing: Vector3 = frame.facing
		var rail_tip := live_ground_tip
		if t < 0.0 and float(rail_snap.t) >= 0.0 and recipe.module == "LineThrust":
			rail_tip = Vector3(s.pos) + rail_facing * float(recipe.reach)
		rail_pose = BreadPath.sample(rail_snap, rail_facing, rail_tip, BASE_LENGTH if firm_bread else visible_solid_length, anchor, bread_stage)
		rail_pose.facing = rail_facing
		joints = rail_pose.joints
		tip = joints[0]
		axis = joints[1].direction_to(tip)
		visible_tip = tip
	var use_bread := not throw_module and _geometry_enabled and visible_solid_length > 0.014
	var bend_normal := axis.cross(Vector3.UP).normalized()
	if bend_normal.is_zero_approx():
		bend_normal = facing.cross(Vector3.UP)
	var effective_bend := minf(bend, visible_solid_length * 0.13)
	var guard_margin := 0.0
	var guard_trim := 0.0
	var outboard_joints: Array[Vector3] = []
	var uncompressed_body_length := 0.0
	var reach_mask_m := 0.0
	var sections: Array[Dictionary] = []
	var rendered_radius := BREAD_RADIUS * bulge
	_firm_shaft.hide()
	if use_bread and measure_guard:
		probe_margin = Guard.margin(tip, tip + Vector3.UP * 0.0001, torso,
			BREAD_RADIUS * bulge + extra_tip_width + effective_bend + 0.010)
	if use_bread and guarded:
		var guard_radius := BREAD_RADIUS * bulge + extra_tip_width + effective_bend + 0.010
		if probe_margin < Guard.CLEARANCE:
			tip.y = maxf(tip.y, torso[-1].y + Guard.BODY_RADIUS + guard_radius + Guard.CLEARANCE)
			guard_rules.append("hard_tip_lift")
		var requested_length := visible_solid_length
		var side_route := (facing + facing.cross(Vector3.UP) * 0.82 - Vector3.UP * 0.36).normalized()
		var desired_safe := Guard.safe_length(tip, axis, requested_length, torso, guard_radius)
		var alternative_safe := Guard.safe_length(tip, side_route, requested_length, torso, guard_radius)
		var route := smoothstep(0.0, 0.48, requested_length - desired_safe) if alternative_safe > desired_safe and not (effective and module == "LineThrust") else 0.0
		if route > 0.0001:
			guard_rules.append("alternate_shaft_axis")
		axis = axis.lerp(side_route, route).normalized()
		bend_normal = axis.cross(Vector3.UP).normalized()
		visible_solid_length = Guard.safe_length(tip, axis, requested_length, torso, guard_radius)
		if module == "LineThrust" and effective and visible_solid_length < requested_length - 0.035 and visible_solid_length > 0.18:
			var front_length := minf(requested_length / 3.0, visible_solid_length * 0.72)
			var joint := tip - axis * front_length
			var outboard := facing.cross(Vector3.UP)
			var back_yaw := lerpf(0.0, 1.48, smoothstep(0.016, 1.05, requested_length - visible_solid_length))
			var mid_yaw := back_yaw * 0.76
			var mid_direction := (facing * cos(mid_yaw) + outboard * sin(mid_yaw) + Vector3.UP * axis.y).normalized()
			var tail_direction := (facing * cos(back_yaw) + outboard * sin(back_yaw) + Vector3.UP * axis.y).normalized()
			var mids := Guard.safe_length(joint, mid_direction, (requested_length - front_length) * 0.48, torso, guard_radius)
			var middle := joint - mid_direction * mids
			var tail := Guard.safe_length(middle, tail_direction, requested_length - front_length - mids, torso, guard_radius)
			if front_length + mids + tail > visible_solid_length and minf(mids, tail) > 0.05:
				outboard_joints.assign([tip, joint, middle, middle - tail_direction * tail])
				visible_solid_length = front_length + mids + tail
				ghost_extension_length = 0.0
				guard_rules.append("replace_tail_chain")
		guard_trim = requested_length - visible_solid_length
		if guard_trim > 0.001:
			guard_rules.append("trim_shaft")
		ghost_extension_length = minf(ghost_extension_length,
			maxf(0.0, Guard.safe_length(tip, axis, visible_solid_length + ghost_extension_length, torso, guard_radius) - visible_solid_length))
		effective_bend = minf(effective_bend, visible_solid_length * 0.13)
		visible_tip = tip
	if use_bread:
		var projected := visible_solid_length
		# Recover the bend's contribution to arc length so length reports are
		# measured on the same centers used to position the three parts.
		projected = sqrt(maxf(0.0, projected * projected - effective_bend * effective_bend * 3.1))
		if rail:
			pass # Joints already sampled from the single authored rail.
		elif not outboard_joints.is_empty():
			joints = outboard_joints
		else:
			for i in range(4):
				var f := float(i) / 3.0
				joints.append(tip - axis * (projected * f) + bend_normal * (sin(f * PI) * effective_bend))
		if firm_bread:
			# The authored guides yield one shaft axis, not one per link.
			# The front sample and the held phase are the
			# same in both modes. Deform back from that stationary tip.
			var chord := joints[-1].direction_to(tip)
			axis = chord
			var thrust_root: Vector3 = s.pos
			var thrust_facing: Vector3 = rail_pose.get("facing", facing)
			var thrust_right := thrust_facing.cross(Vector3.UP)
			if module == "LineThrust" and rail:
				# Drive a single straight shaft from the right flank toward
				# the delivered point. Neither strike needs to be perpendicular
				# to the chest; both withdraw back through the same corridor.
				var relative_tip := tip - thrust_root
				var lateral := relative_tip.dot(thrust_right)
				var drive := maxf(0.41, relative_tip.dot(thrust_facing) - 0.22)
				var gap := maxf(0.0, 0.68 - lateral) + float(rail_pose.anchor_shift_m)
				var yaw := minf(deg_to_rad(43.0), atan2(gap, drive))
				axis = (thrust_facing * cos(yaw) - thrust_right * sin(yaw)).normalized()
			if axis.is_zero_approx():
				axis = facing
			var unmasked_length := visible_solid_length
			var opaque_length := unmasked_length
			if module == "LineThrust" and rail:
				# Fade behind the attacking part of the right-side rod. Use
				# the displayed point, even when the live sweep has moved on,
				# so a frozen or easing display never loses its fade budget.
				var relative_tip := tip - thrust_root
				var x := relative_tip.dot(thrust_facing)
				var side_m := relative_tip.dot(thrust_right)
				var width := float(recipe.strike_width)
				var on_axis := 1.0 - smoothstep(0.24, 0.60, side_m)
				var from_nose := minf((x + width * 0.52) / maxf(axis.dot(thrust_facing), 0.50),
					0.30 + width / maxf(absf(axis.dot(thrust_right)), 0.10))
				var contact_budget := lerpf(BASE_LENGTH, clampf(from_nose, 0.17, BASE_LENGTH), on_axis)
				opaque_length = minf(opaque_length, contact_budget)
				var shoulder_distance := maxf(0.17, (relative_tip.dot(thrust_facing) - 0.38) / maxf(axis.dot(thrust_facing), 0.50))
				var shoulder_side := (relative_tip - axis * shoulder_distance).dot(thrust_right)
				var outboard := smoothstep(0.30, 0.49, shoulder_side)
				opaque_length = lerpf(minf(opaque_length, shoulder_distance), opaque_length, outboard)
				reach_mask_m = maxf(0.0, unmasked_length - opaque_length)
			uncompressed_body_length = BASE_LENGTH
			var length := BASE_LENGTH * impact_scale.x
			shaft_compression_m = BASE_LENGTH - length
			visible_solid_length = opaque_length * impact_scale.x
			# Use the rear of the same shell for the non-damaging taper. On
			# a short centerline poke the mask never paints a long ghost
			# through the chest. Marks keep their positions on the shell.
			var available_fade := maxf(0.0, length - visible_solid_length)
			ghost_extension_length = available_fade if module == "LineThrust" and rail else minf(available_fade, ghost_extension_length)
			if silhouette:
				ghost_extension_length = 0.0
			visible_total_length = visible_solid_length + ghost_extension_length
			var tolerance_radius := minf(0.036, float(recipe.get("tolerance_m",0.0)) * 1.25) * 0.38 if measure_guard else 0.0
			rendered_radius = (BREAD_RADIUS + tolerance_radius) * bulge
			_pose_firm_bread(tip, axis, length, rendered_radius, silhouette)
			for i in range(1, 4):
				joints[i] = tip - axis * (visible_solid_length * float(i) / 3.0)
			if measure_guard:
				guard_margin = Guard.margin(tip, joints[-1], torso, rendered_radius)
				var basis := _firm_shaft.global_basis.orthonormalized()
				for i in range(3):
					sections.append({"center":_firm_shaft.to_global(Vector3(0.0, (1.0 - float(i)) / 3.0, 0.0)),
						"rotation":basis.get_rotation_quaternion()})
		# Legacy remains only as a replay/reference route for this slice.
	if use_bread and not firm_bread:
		var radii := [1.0, 1.0, 0.91]
		visible_solid_length = 0.0
		for i in range(3):
			# The inner caps overlap to retain one baked-bread silhouette,
			# instead of three separate pellets along the curve.
			var toward_tip := joints[i + 1].direction_to(joints[i])
			var a := joints[i + 1] - toward_tip * (0.074 if i < 2 else 0.0)
			var b := joints[i] + toward_tip * (0.074 if i > 0 else 0.0)
			var segment_radius: float = BREAD_RADIUS * bulge * radii[i] + extra_tip_width * (1.0 if i == 0 else (0.38 if i == 1 else 0.0))
			_pose_bread_section(_white_bread[i], a, b, segment_radius, silhouette)
			visible_solid_length += joints[i + 1].distance_to(joints[i])
			if measure_guard:
				var m := Guard.margin(a, b, torso, segment_radius)
				guard_margin = m if i == 0 else minf(guard_margin, m)
		visible_total_length = visible_solid_length + ghost_extension_length
		_white_taper.visible = ghost_extension_length > 0.014 and not silhouette
		if _white_taper.visible:
			_white_taper.global_transform = Transform3D(_shaft_basis(-axis), joints[-1])
			_white_taper.scale = Vector3(BREAD_RADIUS * bulge, ghost_extension_length, BREAD_RADIUS * bulge)
	else:
		for part in _white_bread:
			part.hide()
		_white_taper.hide()
		if throw_module:
			visible_solid_length = 0.0
			visible_total_length = 0.0
			ghost_extension_length = 0.0
	var rendered_flights := _draw_white_flights(projectiles, silhouette)
	var active_throw := false
	for projectile in projectiles:
		if str(projectile.get("module", "")) in ["Projectile", "Boomerang"]:
			active_throw = true
	var show_carried := _geometry_enabled and throw_module and not active_throw
	if show_carried and t >= 0.0 and bool(s.get("released", not winding)):
		show_carried = t >= float(recipe.markers.RecoverControl)
	_white_carried.visible = show_carried
	var carry_catch_progress := -1.0
	if show_carried:
		var charge := clampf(float(s.get("charge_ratio", 0.0)), 0.0, 1.0)
		var hand := anchor + facing * 0.11 + Vector3.UP * 0.055
		var launch: Vector3 = s.get("launch_point", hand)
		launch.y = s.pos.y + FLATBREAD_HEIGHT
		var release: float = recipe.markers.Release
		var released := bool(s.get("released", not winding and t >= 0.0))
		var reach := smoothstep(release - 0.070, release, t) if t >= 0.0 and not released else 0.0
		var disc_basis := Basis(facing.cross(Vector3.UP), lerpf(lerpf(-0.20, 0.44, charge), 0.0, reach))
		var disk_scale := _flight_scale(float(recipe.get("projectile_radius", 0.21)), false)
		var held_scale := disk_scale + Vector3(0.06, 0.04, 0.06) * charge
		var center := hand.lerp(launch, reach)
		var final_scale := held_scale.lerp(disk_scale, reach)
		var caught: Dictionary = s.get("last_projectile_catch", {})
		if not caught.is_empty():
			var elapsed := float(tick - int(caught.tick)) / float(Engine.physics_ticks_per_second)
			if elapsed >= 0.0 and elapsed < FLATBREAD_CATCH_SECONDS:
				# The authoritative disc already expired. Continue only its visible
				# shape from the final swept point, using the absolute physics tick.
				carry_catch_progress = smoothstep(0.0, FLATBREAD_CATCH_SECONDS, elapsed)
				var caught_center: Vector3 = caught.position + Vector3.UP * FLATBREAD_HEIGHT
				center = caught_center.lerp(center, carry_catch_progress)
				center.y += 0.035 * 4.0 * carry_catch_progress * (1.0 - carry_catch_progress)
				disc_basis = Basis.IDENTITY.slerp(disc_basis, carry_catch_progress)
				final_scale = _flight_scale(float(caught.radius), false).lerp(final_scale, carry_catch_progress)
		_white_carried.global_transform = Transform3D(disc_basis, center)
		_white_carried.scale = final_scale
		_white_carried.material_override = _shadow if silhouette else _white_material
	_draw_white_paths(traces, projectiles, tick, show_range, effects, delta)
	if measure_guard and use_bread and not firm_bread:
		for part in _white_bread:
			sections.append({"center":part.global_position, "rotation":part.global_basis.orthonormalized().get_rotation_quaternion()})
	_white_debug = {
		"solid_visible": use_bread, "solid_tip": (_firm_shaft if firm_bread else _white_bread[0]).to_global(Vector3(0.0, 0.5, 0.0)) if use_bread else Vector3.ZERO,
		"logic_tip": live_ground_tip, "solid_length_m": visible_solid_length, "ghost_length_m": ghost_extension_length,
		"joints": joints, "projectile_centers": rendered_flights, "max_bend_m": effective_bend if use_bread else 0.0,
		"held_projectile_visible": show_carried, "held_projectile_center": _white_carried.global_position if show_carried else Vector3.ZERO,
		"carry_catch_progress": carry_catch_progress,
		"guard_margin_m":guard_margin, "guard_trim_m":guard_trim,
		"sample_t":t, "shaft_axis":axis, "held_contact":s.get("view_contact", false),
		"shaft_radius_m":rendered_radius,
		"guard_rules":guard_rules, "guard_probe_margin_m":probe_margin,
		"guard_tip_correction_m":tip - guard_base_tip, "guard_axis_correction_deg":rad_to_deg(guard_base_axis.angle_to(axis)),
		"authored_stage":stage,
		"sections":sections, "presentation_facing":facing,
		"bread_impact":impact_mode, "bread_axial_scale":impact_scale.x, "bread_radial_scale":impact_scale.y,
		"bread_rest_length_m":uncompressed_body_length, "bread_reach_mask_m":reach_mask_m,
		"bread_mesh_length_m":_firm_shaft.global_basis.y.length() if firm_bread and use_bread else 0.0,
		"display_contact_window":effective, "logic_contact_window":s.get("logic_effective", effective),
		"bread_stage":bread_stage, "rail":rail_pose,
	}


func _bread_impact_scale(s: Dictionary) -> Vector2:
	var age := float(s.get("bread_contact_age", -1.0))
	if age < 0.0 or not bool(s.get("impact_enabled", false)):
		return Vector2.ONE
	var id: String = s.recipe.id
	var depth := Vector2(0.025, 0.034)
	var peak_steps := 1
	match id:
		"thrust", "double_thrust":
			depth = Vector2(0.020, 0.030)
		"heavy":
			depth = Vector2(0.037, 0.048)
			peak_steps = 2
		"charge_slash":
			depth = Vector2(0.045, 0.056)
			peak_steps = 2
	return _impact_scale_at(age, depth, peak_steps)


func _impact_scale_at(age: float, depth: Vector2, peak_steps: int) -> Vector2:
	if age < 0.0:
		return Vector2.ONE
	var recovery := maxf(0.0, age - float(peak_steps - 1) / float(Engine.physics_ticks_per_second))
	# Unit step's critically damped remainder with zero incoming velocity.
	# Both factors are nonincreasing: return to rest once, without overshoot.
	var x := 62.0 * recovery
	var weight := (1.0 + x) * exp(-x) * (1.0 - smoothstep(0.088, 0.125, recovery))
	return Vector2(1.0 - depth.x * weight, 1.0 + depth.y * weight)


func _pose_firm_bread(tip: Vector3, axis: Vector3, length: float, radius: float, silhouette: bool, alpha := 1.0) -> void:
	_firm_shaft.global_transform = Transform3D(_shaft_basis(axis), tip - axis * (0.5 * length))
	_firm_shaft.scale = Vector3(radius / 0.115, length, radius / 0.115)
	_firm_surface.set_shader_parameter("tint", INK if silhouette else _white_outline)
	for material in [_firm_surface, _firm_score_surface]:
		material.set_shader_parameter("nose", tip)
		material.set_shader_parameter("axis", axis)
		material.set_shader_parameter("opaque_m", visible_solid_length)
		material.set_shader_parameter("fade_m", ghost_extension_length)
		material.set_shader_parameter("body_alpha", alpha)
	for mark in _firm_scores:
		mark.visible = not silhouette
	_firm_shaft.show()


func _present_skill_weapon(s: Dictionary, effects: bool) -> void:
	# Scene owns overlays for all sources. This adapter renders only the
	# provided rigid sample; it never finds a better axis or extends reach.
	if not _presenting_skill:
		_presenting_skill = true
		_clear_whitebox()
		_trail.clear()
		_range.clear_surfaces()
		_ink.clear_surfaces()
		_impact.clear_surfaces()
	_root.hide()
	_white_enabled = true
	_firm_shaft.hide()
	var sample: Dictionary = s.skill_weapon
	var visible_shell := _geometry_enabled and not sample.is_empty() and bool(sample.get("visible", true))
	active_trail_samples = 0
	contact_accent = 0.0
	shaft_compression_m = 0.0
	ghost_extension_length = 0.0
	visible_solid_length = 0.0
	visible_total_length = 0.0
	visible_tip = Vector3.ZERO
	live_ground_tip = Vector3.ZERO
	_white_debug = {"solid_visible":false}
	if not visible_shell:
		return
	var tip: Vector3 = sample.tip
	var axis: Vector3 = Vector3(sample.axis).normalized()
	if axis.is_zero_approx():
		axis = Vector3.FORWARD
	var silhouette := bool(s.get("silhouette", false))
	var age := float(sample.get("contact_age", -1.0)) if effects and not silhouette else -1.0
	var impact := clampf(float(sample.get("impact", 0.45)), 0.0, 1.0)
	var scales := _impact_scale_at(age, Vector2(lerpf(0.02, 0.045, impact), lerpf(0.03, 0.056, impact)),
		2 if impact >= 0.72 else 1)
	var rest_span := float(sample.get("span", BASE_LENGTH))
	var length := rest_span * scales.x
	var alpha := float(sample.get("alpha", 1.0))
	shaft_compression_m = rest_span - length
	visible_tip = tip
	live_ground_tip = Vector3(tip.x, 0.0, tip.z)
	visible_solid_length = clampf(rest_span - float(sample.get("fade_m", 0.0)), 0.0, rest_span) * scales.x
	ghost_extension_length = 0.0 if silhouette else length - visible_solid_length
	visible_total_length = visible_solid_length + ghost_extension_length
	_pose_firm_bread(tip, axis, length, BREAD_RADIUS * scales.y, silhouette, alpha)
	_white_debug = {"solid_visible":true, "solid_tip":_firm_shaft.to_global(Vector3(0.0, 0.5, 0.0)),
		"solid_length_m":visible_solid_length, "ghost_length_m":ghost_extension_length, "shaft_axis":axis,
		"bread_axial_scale":scales.x, "bread_radial_scale":scales.y, "bend_deg":0.0,
		"anchor_id":sample.get("anchor_id", ""), "held_contact":sample.get("held_contact", false),
		"display_contact_window":bool(sample.get("enabled", false)) and bool(sample.get("harmful", true)),
		"sample_t":float(sample.get("section_u", 0.0)), "skill_sample":sample.duplicate()}


func _pose_bread_section(part: MeshInstance3D, a: Vector3, b: Vector3, radius: float, silhouette: bool) -> void:
	part.global_transform = Transform3D(_shaft_basis(a.direction_to(b)), a.lerp(b, 0.5))
	part.scale = Vector3(radius / 0.115, a.distance_to(b), radius / 0.115)
	part.material_override = _shadow if silhouette else _white_material
	_white_scores[_white_bread.find(part)].visible = not silhouette
	part.show()


func _shaft_basis(direction: Vector3) -> Basis:
	var side := direction.cross(Vector3.UP).normalized()
	if side.is_zero_approx():
		side = direction.cross(Vector3.RIGHT).normalized()
	return Basis(side, direction, side.cross(direction).normalized())


func _draw_white_flights(instances: Array, silhouette: bool) -> Dictionary:
	var centers := {}
	for row in instances:
		var id := int(row.id)
		var is_wave := str(row.get("module", "")) == "Shockwave"
		if not _white_flights.has(id):
			_white_flights[id] = _instance(_white_wave_mesh if is_wave else _white_flight_mesh,
				_white_wave_material if is_wave else _white_material, self)
		var part: MeshInstance3D = _white_flights[id]
		var r := float(row.radius)
		var center: Vector3 = row.position
		center.y += 0.05 if is_wave else FLATBREAD_HEIGHT
		part.global_position = center
		part.scale = _flight_scale(r, is_wave)
		part.material_override = _shadow if silhouette else (_white_wave_material if is_wave else _white_material)
		part.visible = _geometry_enabled
		if _geometry_enabled:
			centers[id] = part.global_position
	for id in _white_flights.keys():
		if not centers.has(id):
			_white_flights[id].queue_free()
			_white_flights.erase(id)
	return centers


func _flight_scale(radius: float, is_wave: bool) -> Vector3:
	return Vector3.ONE * radius if is_wave else Vector3(radius / 0.90, radius * 1.3, radius / 0.90)


func _draw_white_paths(traces: Array, instances: Array, tick: int, show_range: bool, effects: bool, dt: float) -> void:
	_white_range.clear_surfaces()
	_white_ink.clear_surfaces()
	if show_range and (not traces.is_empty() or not instances.is_empty()):
		_white_range.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _range_mat)
		for row in traces:
			var a: Vector3 = row.from
			var b: Vector3 = row.to
			var r := float(row.radius)
			if bool(row.get("occluded", false)):
				_ribbon(_white_range, b + Vector3.UP * 0.049 - Vector3.RIGHT * 0.08,
					b + Vector3.UP * 0.049 + Vector3.RIGHT * 0.08, 0.025, Color("c68e6d"), Color("c68e6d"))
			else:
				_draw_capsule_wire(_white_range, a + Vector3.UP * 0.049, b + Vector3.UP * 0.049, r, ACTIVE_RANGE)
		for row in instances:
			var center: Vector3 = row.position
			_draw_capsule_wire(_white_range, center + Vector3.UP * 0.050, center + Vector3.UP * 0.050, float(row.radius), ACTIVE_RANGE)
		_white_range.surface_end()
	for index in range(_white_trail.size() - 1, -1, -1):
		_white_trail[index].age += dt
		if _white_trail[index].age >= 0.10:
			_white_trail.remove_at(index)
	if effects and _geometry_enabled and tick != _last_tick:
		for row in traces:
			if str(row.module) not in ["Projectile", "Boomerang", "Shockwave"]:
				continue
			_white_trail.append({"from":row.from, "to":row.to, "radius":row.radius, "age":0.0})
	if effects and _geometry_enabled and not _white_trail.is_empty():
		_white_ink.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _ink_mat)
		for row in _white_trail:
			var alpha := 0.24 * (1.0 - smoothstep(0.0, 0.10, float(row.age)))
			var tint := Color(_white_outline, alpha)
			var lift := Vector3.UP * 0.060
			_ribbon(_white_ink, row.from + lift, row.to + lift, minf(0.15, float(row.radius) * 2.0), tint, tint)
		_white_ink.surface_end()


func _draw_capsule_wire(mesh: ImmediateMesh, a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var forward := (b - a).normalized()
	var across := forward.cross(Vector3.UP).normalized()
	if across.is_zero_approx():
		_draw_wire_arc(mesh, a, Vector3.RIGHT, TAU, 16, radius, color)
	else:
		_ribbon(mesh, a - across * radius, b - across * radius, 0.017, color, color)
		_ribbon(mesh, a + across * radius, b + across * radius, 0.017, color, color)
		_draw_wire_arc(mesh, a, -across, PI, 8, radius, color)
		_draw_wire_arc(mesh, b, across, PI, 8, radius, color)


func _draw_wire_arc(mesh: ImmediateMesh, center: Vector3, direction: Vector3, angle: float, steps: int,
		radius: float, color: Color) -> void:
	for i in range(steps):
		var p := direction.rotated(Vector3.UP, angle * float(i) / steps)
		var q := direction.rotated(Vector3.UP, angle * float(i + 1) / steps)
		_ribbon(mesh, center + p * radius, center + q * radius, 0.016, color, color)


func _clear_whitebox() -> void:
	for part in _white_bread:
		part.hide()
	_white_carried.hide()
	_firm_shaft.hide()
	_white_taper.hide()
	for id in _white_flights.keys():
		_white_flights[id].queue_free()
	_white_flights.clear()
	_white_range.clear_surfaces()
	_white_ink.clear_surfaces()
	_white_trail.clear()
	_white_debug.clear()


func _draw_range(s: Dictionary, show_range: bool, effective: bool) -> void:
	_range.clear_surfaces()
	if not show_range:
		return
	var points: PackedVector3Array = s.get("sector", PackedVector3Array())
	var color := ACTIVE_RANGE if effective else INACTIVE_RANGE
	var lift := Vector3.UP * 0.038
	_range.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _range_mat)
	if points.size() >= 2:
		for i in range(points.size()):
			_ribbon(_range, points[i] + lift, points[(i + 1) % points.size()] + lift, 0.022 if effective else 0.012, color, color)
	var tip := live_ground_tip + lift
	_ribbon(_range, tip - Vector3.RIGHT * 0.067, tip + Vector3.RIGHT * 0.067, 0.024, color, color)
	_ribbon(_range, tip - Vector3.FORWARD * 0.067, tip + Vector3.FORWARD * 0.067, 0.024, color, color)
	_range.surface_end()


func _sample_trail(tick: int, attack: int, effective: bool, tip: Vector3, delta: float) -> void:
	for index in range(_trail.size() - 1, -1, -1):
		_trail[index].age += delta
		if _trail[index].age > 0.11:
			_trail.remove_at(index)
	if effective and tick != _last_tick:
		_trail.append({"tip": tip, "age": 0.0, "attack": attack, "group": _trail_group})


func _record_hit(s: Dictionary, delta: float, effects: bool) -> void:
	_hit_age += delta
	var serial := int(s.get("hit_pulse", -1))
	var hit_edge := serial > 0 and serial != _last_hit
	_last_hit = serial
	if not effects:
		_hit_age = 10.0
		return
	# When an explicit event serial is absent, a rising local hitstop flag is a fallback.
	if serial < 0 and _hit_age > 0.15 and float(s.get("hitstop", 0.0)) > 0.0:
		hit_edge = true
	if hit_edge:
		_hit_point = s.get("impact_surface", live_ground_tip)
		_hit_age = 0.0


func _draw_ink(anchor: Vector3, radial: Vector3, effects: bool, effective: bool, show_coupling: bool) -> void:
	_ink.clear_surfaces()
	if not effects:
		return
	# The ground ribbon is an exterior-tip history, not an independent expanded damage fan.
	var drew_trail := false
	for i in range(1, _trail.size()):
		var before: Dictionary = _trail[i - 1]
		var after: Dictionary = _trail[i]
		if before.attack != after.attack or before.group != after.group or before.tip.is_equal_approx(after.tip):
			continue
		if not drew_trail:
			_ink.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _ink_mat)
			drew_trail = true
		var alpha := 0.40 if effective else 0.17
		var c0 := Color(TRAIL_COLOR, alpha * (1.0 - smoothstep(0.0, 0.11, before.age)))
		var c1 := Color(TRAIL_COLOR, alpha * (1.0 - smoothstep(0.0, 0.11, after.age)))
		_ribbon(_ink, before.tip + Vector3.UP * 0.044, after.tip + Vector3.UP * 0.044, 0.048, c0, c1)
	if drew_trail:
		_ink.surface_end()
	if show_coupling or _hit_age < 0.14:
		_ink.surface_begin(Mesh.PRIMITIVE_LINES, _ink_mat)
		if show_coupling:
			var guide := visible_tip - _root.global_basis.y * (visible_solid_length * 0.76)
			var joints: Array = _white_debug.get("joints", [])
			if _white_enabled and joints.size() == 4:
				guide = joints[2].lerp(joints[3], 0.55)
			_line(_ink, anchor, guide, Color(0.70, 0.82, 0.83, 0.24 + alignment_weight * 0.21))
		if _hit_age < 0.14:
			var spread := _hit_age / 0.14
			var contrast := 1.0 - spread
			for i in range(7):
				var direction := radial.rotated(Vector3.UP, (float(i) - 3.0) * 0.36)
				var point := _hit_point + direction * (0.085 + spread * 0.23) + Vector3.UP * (0.11 + spread * (0.30 - absf(float(i) - 3.0) * 0.07))
				_line(_ink, point, point + direction * 0.14 + Vector3.UP * 0.05, Color(0.99, 0.86, 0.52, contrast))
		_ink.surface_end()


func _ribbon(mesh: ImmediateMesh, a: Vector3, b: Vector3, width: float, ca: Color, cb: Color) -> void:
	var across := (b - a).cross(Vector3.UP).normalized() * width * 0.5
	if across.length_squared() < 0.00000001:
		return
	for v in [a - across, a + across, b + across, a - across, b + across, b - across]:
		mesh.surface_set_color(ca if v.distance_squared_to(a) < v.distance_squared_to(b) else cb)
		mesh.surface_add_vertex(to_local(v))


func _line(mesh: ImmediateMesh, a: Vector3, b: Vector3, color: Color) -> void:
	mesh.surface_set_color(color)
	mesh.surface_add_vertex(to_local(a))
	mesh.surface_set_color(color)
	mesh.surface_add_vertex(to_local(b))


func _ghost_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(7):
		var y0 := float(row) / 7.0
		var y1 := float(row + 1) / 7.0
		var r0 := 0.69 * pow(1.0 - y0, 0.58)
		var r1 := 0.69 * pow(1.0 - y1, 0.58)
		for side in range(14):
			var a0 := TAU * float(side) / 14.0
			var a1 := TAU * float(side + 1) / 14.0
			var p := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var q := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var r := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var v := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			for point: Vector3 in [p, q, r, q, v, r]:
				surface.set_color(Color(0.94, 0.74, 0.46, 0.35 * pow(1.0 - point.y, 2.0)))
				surface.add_vertex(point)
	return surface.commit()


func _debug_mat() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _mat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.93
	return material


func _instance(mesh: Mesh, material: Material, parent: Node) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance

func _draw_contact_cue(s: Dictionary) -> void:
	_impact.clear_surfaces()
	contact_cue_alpha = 0.0
	if _hit_age >= 0.09 or not _geometry_enabled:
		return
	var view := get_viewport().get_camera_3d()
	if view == null:
		return
	var b := view.global_basis
	var center: Vector3 = s.get("impact_surface", _hit_point)
	var scale_factor := 1.0 if s.recipe.id == "light" else 1.24
	var size := scale_factor * lerpf(0.116, 0.172, minf(1.0, _hit_age / 0.09))
	contact_cue_point = center
	contact_cue_alpha = 1.0 - smoothstep(0.012, 0.09, _hit_age)
	var ink := Color(0.30, 0.11, 0.07, contact_cue_alpha * 0.94)
	var gold := Color(1.0, 0.62, 0.27, contact_cue_alpha)
	var cream := Color(1.0, 0.93, 0.62, contact_cue_alpha)
	_impact.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _impact_material)
	for i in range(8):
		var angle := (i + 0.35) * TAU / 8.0
		var radial := b.x * cos(angle) + b.y * sin(angle)
		var tangent := b.x * sin(angle) - b.y * cos(angle)
		var core := center + radial * size * 0.17
		var tip := center + radial * size * (1.0 + float(i % 3) * 0.24)
		_stamp_triangle(core - tangent * size * 0.24, core + tangent * size * 0.24, tip + radial * 0.035, ink)
		_stamp_triangle(core - tangent * size * 0.11 + b.z * 0.001, core + tangent * size * 0.11 + b.z * 0.001, tip + b.z * 0.001, gold if i % 2 == 0 else cream)
	_impact.surface_end()

func _stamp_triangle(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	for v in [a,b,c]:
		_impact.surface_set_color(color)
		_impact.surface_add_vertex(to_local(v))
