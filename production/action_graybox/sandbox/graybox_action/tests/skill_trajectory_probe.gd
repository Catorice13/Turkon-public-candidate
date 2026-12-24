extends SceneTree
## Independent geometry+presentation checks. No SkillRecipe names or gameplay fixture mocks.

const Trajectory = preload("../skill_trajectory.gd")
const Weapon = preload("../weapon_view.gd")
const Disc = preload("../skill_disc_view.gd")
const ORIGIN := Vector3(0.1, 0.0, -0.2)
const FACING := Vector3(0.0, 0.0, -1.0)
var errors: Array[String] = []
var rows: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var view := Weapon.new()
	root.add_child(view)
	for id in Trajectory.MODULES:
		var spec := {"module":id, "reach":1.4}
		if id == "OrbitSweep":
			spec.merge({"center":Vector3(0.75, 0.0, 0.0), "orbit_radius":0.75, "reach":0.45,
				"angle_from":0.0, "angle_to":TAU}, true)
		var previous: Dictionary = {}
		for tick in range(61):
			var u := float(tick) / 60.0
			var sample := Trajectory.sample(spec, ORIGIN, FACING, u)
			view.present({"skill_weapon":sample}, Vector3.ZERO, 1.0 / 60.0, true, true)
			var displayed: Dictionary = view.whitebox_sample()
			var pose_error: float = sample.tip.distance_to(displayed.solid_tip)
			_check(pose_error < 0.0001, "%s presentation did not consume the sample endpoint" % id)
			_check(sample.axis.is_normalized() and sample.plane.is_normalized(), "%s basis invalid" % id)
			_check(absf((sample.tip - sample.pivot).dot(sample.plane)) < 0.0001, "%s tip off authored plane" % id)
			var to: Vector3 = sample.to
			var hit := Trajectory.hit_fraction(previous, sample, to, 0.04)
			_check((hit < 0.0) == (id == "Flourish"), "%s wrong active tip result" % id)
			rows.append({"module":id, "tick":tick, "u":u, "tip":[to.x,to.y,to.z], "angle":sample.angle,
				"hit_fraction":hit, "render_tip_error_m":pose_error, "bend_deg":displayed.bend_deg})
			previous = sample
	var orbit := {"module":"OrbitSweep", "center":Vector3(0.9, 0.0, -0.38), "orbit_radius":0.75, "reach":0.45,
		"angle_from":0.26, "angle_to":0.43}
	var o0 := Trajectory.sample(orbit, ORIGIN, FACING, 0.0)
	var o1 := Trajectory.sample(orbit, ORIGIN, FACING, 1.0)
	_check(absf(o1.angle - o0.angle - 0.17) < 0.0001, "partial orbital interval unfolded full attack")
	var orbit_summary := _check_orbit_guides(view)
	var plant := Vector3(0.35, 0.0, -0.64)
	var vault := {"module":"VaultArc", "plant_point":plant, "plant_weight":1.0, "harmful":false}
	var plant_a := Trajectory.sample(vault, ORIGIN, FACING, 0.08)
	var plant_b := Trajectory.sample(vault, ORIGIN + FACING * 0.16 + Vector3.UP * 0.23, FACING, 0.21)
	_check(plant_a.tip == plant and plant_b.tip == plant and not plant_b.harmful,
		"vault planted contact drifted or gained attack authority")
	_check(absf((plant_b.tip - plant_b.pivot).dot(plant_b.plane)) < 0.0001,
		"vault plant axis left the actual support plane")
	var line := {"module":"PierceLine", "reach":2.1, "start_reach":2.1, "radius":0.17}
	var piercing := Trajectory.sample(line, Vector3.ZERO, FACING, 1.0)
	var wall := Trajectory.clipped(piercing, Vector3(0.0, 0.0, -0.9))
	_check(absf(wall.tip.z + 0.9) < 0.0001 and wall.tip.y == piercing.tip.y, "crop did not preserve the original plane")
	var before_wall := Vector3(0.0, 0.0, -0.68)
	var behind_wall := Vector3(0.0, 0.0, -1.30)
	_check(Trajectory.hit_fraction({}, wall, before_wall, 0.05) >= 0, "crop removed legal target")
	_check(Trajectory.hit_fraction({}, wall, behind_wall, 0.05) < 0, "crop hit through blocked segment")
	_check(Trajectory.hit_fraction({}, piercing, behind_wall, 0.05) >= 0, "uncropped control did not reach far target")
	var sweep_a := {"from":Vector3(-1, 0, -1), "to":Vector3(-1, 0, -2)}
	var sweep_b := {"from":Vector3(1, 0, -1), "to":Vector3(1, 0, -2), "radius":0.2, "enabled":true, "harmful":true}
	_check(absf(Trajectory.hit_fraction(sweep_a, sweep_b, Vector3(0, 0, -1.5), 0.05) - 0.375) < 0.0001,
		"continuous sweep missed analytic TOI")
	var prev := 0.0
	for tick in range(12):
		var sample := piercing.duplicate()
		sample.contact_age = float(tick) / 60.0
		sample.impact = 1.0
		view.present({"skill_weapon":sample}, Vector3.ZERO, 1.0 / 60.0, false, true)
		var detail := view.whitebox_sample()
		var scale: float = detail.bread_axial_scale
		_check(scale + 0.000001 >= prev and scale <= 1.0, "impact oscillation or overextension")
		_check(scale >= 0.95499 and detail.bread_radial_scale <= 1.05601, "impact scale outside hard cap")
		_check(detail.solid_tip.distance_to(sample.tip) < 0.0001, "compression moved the contact point")
		_check(absf(scale - 0.955) < 0.00001 if tick < 2 else scale > 0.955, "peak must last exactly two physics steps")
		prev = scale
	view.present({"skill_weapon":{}}, Vector3.ZERO, 1.0 / 60.0, false, true)
	_check(not view.whitebox_sample().solid_visible, "leftover mesh after empty skill sample")
	var disc_summary := _check_disc()
	var report := {"pass":errors.is_empty(), "rows":rows, "orbit_guide":orbit_summary, "disc":disc_summary, "errors":errors}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			var file := FileAccess.open(arg.trim_prefix("--out="), FileAccess.WRITE)
			if file != null:
				file.store_string(JSON.stringify(report, "\t"))
			else:
				_check(false, "could not save report")
	print("Skill trajectory: ", rows.size(), " samples, ", errors.size(), " errors.")
	for error in errors:
		printerr(error)
	quit(0 if errors.is_empty() else 1)


func _check_orbit_guides(view: Node3D) -> Dictionary:
	var minimum := INF
	var maximum_step := 0.0
	var max_tip_error := 0.0
	for ring in [[0.75, 0.8], [1.25, 0.86]]:
		var before := Vector3.ZERO
		for step in range(61):
			var u := float(step) / 60.0
			var phi := -TAU * u
			var radial := FACING * cos(phi) + FACING.cross(Vector3.UP) * sin(phi)
			var orbit_center := Vector3(0.5, 0.0, -1.2)
			var orbit_root: Vector3 = orbit_center + radial * float(ring[0])
			var card := {"module":"OrbitSweep", "center":orbit_center, "orbit_radius":ring[0], "reach":ring[1],
				"inner_offset":0.20, "radius":0.16, "angle_from":0.0, "angle_to":-TAU}
			var shot := Trajectory.sample(card, orbit_root, FACING, u)
			var axis: Vector3 = shot.axis
			var old_tip := orbit_root + radial * float(ring[1]) + Vector3.UP
			var old_start := orbit_root - radial * 0.2 + Vector3.UP
			minimum = minf(minimum, float(shot.orbit_shell_clearance_m))
			_check(shot.orbit_shell_clearance_m > 0.48, "fixed axis did not clear modeled torso")
			_check(absf(axis.dot(Vector3.UP)) < 0.00001, "outboard lead altered the swept plane")
			_check(shot.from.distance_to(old_start) < 0.00001 and shot.to.distance_to(old_tip) < 0.00001,
				"outboard lead changed the authoritative orbital capsule")
			_check(float(shot.span - shot.fade_m) * absf(axis.dot(Vector3.UP.cross(radial))) <= float(shot.radius) + 0.00001,
				"outboard tail off the radial sweep was rendered as fully active")
			if step > 0:
				maximum_step = maxf(maximum_step, rad_to_deg(before.angle_to(axis)))
				_check(before.angle_to(axis) < deg_to_rad(6.01), "outboard guide switched sides along its orbit")
			before = axis
			view.present({"skill_weapon":shot}, Vector3.ZERO, 1.0 / 60.0, false, true)
			var display: Dictionary = view.whitebox_sample()
			max_tip_error = maxf(max_tip_error, display.solid_tip.distance_to(old_tip))
			if step == 16:
				var near_chest := Trajectory.clipped(shot, orbit_root + radial * 0.11)
				_check(near_chest.axis == shot.axis and near_chest.plane == shot.plane, "wall crop rerouted the shaft")
				_check(float(near_chest.alpha) < 0.01, "near-torso wall crop did not fade the shell")
	return {"rings":2, "samples_per_ring":61, "old_centerline_clearance_m":0.0,
		"min_centerline_clearance_m":minimum, "max_axis_step_deg":maximum_step, "max_tip_error_m":max_tip_error}


func _check_disc() -> Dictionary:
	var disc := Disc.new()
	root.add_child(disc)
	var at := Vector3(0.37, 1.14, -1.52)
	var radius := 0.24
	var first_yaw := 0.0
	for state in Disc.VISIBLE_STATES:
		disc.present({"state":state, "position":at, "tick":14, "segment":{"radius":radius}}, state == "Caught")
		_check(disc.visible and disc.global_position == at, "disc visual altered authority position")
		_check(absf(disc.get_child(0).scale.x - radius) < 0.00001, "disc size changed between ownership states")
		if state == "Guided":
			first_yaw = disc.rotation.y
		else:
			_check(absf(disc.rotation.y - first_yaw) < 0.00001, "disc yaw changed without physics time")
	disc.present({"state":"Expired", "position":at}, false)
	_check(not disc.visible, "expired disc remained rendered")
	return {"shown":Disc.VISIBLE_STATES, "expired_visible":disc.visible, "authority_tick":14, "radius_m":radius}


func _check(ok: bool, message: String) -> void:
	if not ok and not errors.has(message):
		errors.append(message)
