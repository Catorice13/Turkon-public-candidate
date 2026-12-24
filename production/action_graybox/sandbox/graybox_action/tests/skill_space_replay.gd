extends SceneTree

const Space = preload("../skill_space.gd")

class Probe extends Node3D:
	const Space = preload("../skill_space.gd")
	const DEFAULT_TARGET := {"pos":Vector3(0.9,0,0), "radius":0.25}
	const CASES := [
		{"id":"lunge_body", "spec":{"kind":"Lunge", "distance":2.40, "ticks":15}, "target":DEFAULT_TARGET},
		{"id":"pierce_body", "spec":{"kind":"PierceDash", "distance":2.40, "ticks":15}, "target":DEFAULT_TARGET},
		{"id":"pierce_solid_target", "spec":{"kind":"PierceDash", "distance":2.40, "ticks":15}, "target":{"pos":Vector3(0.9,0,0), "radius":0.25, "phaseable":false}},
		{"id":"pierce_wall", "spec":{"kind":"PierceDash", "distance":3.9, "ticks":18}, "target":DEFAULT_TARGET, "wall":2.7},
		{"id":"pierce_occupied", "spec":{"kind":"PierceDash", "distance":1.25, "ticks":15}, "target":DEFAULT_TARGET},
		{"id":"pierce_interrupt_inside", "spec":{"kind":"PierceDash", "distance":2.40, "ticks":15}, "target":DEFAULT_TARGET, "interrupt_inside":true},
		{"id":"pierce_late_occupancy", "spec":{"kind":"PierceDash", "distance":2.40, "ticks":15},
			"late_target":{"pos":Vector3(2.40,0,0), "radius":0.28}, "late_at":14},
		{"id":"pierce_blocked_inside", "spec":{"kind":"PierceDash", "distance":2.40, "ticks":15}, "target":DEFAULT_TARGET,
			"solid":{"pos":Vector3(1.50,0,0), "radius":0.25, "phaseable":false}},
		{"id":"relocate_clean", "spec":{"kind":"Relocate", "destination":Vector3(2.10,0,0), "ticks":18}},
		{"id":"relocate_wall", "spec":{"kind":"Relocate", "destination":Vector3(4.30,0,0), "ticks":20}, "wall":2.0},
		{"id":"relocate_occupied", "spec":{"kind":"Relocate", "destination":Vector3(2.10,0,0), "ticks":20}, "target":{"pos":Vector3(2.07,0,0), "radius":0.26}},
		{"id":"relocate_bypass", "spec":{"kind":"Relocate", "destination":Vector3(2.10,0,0), "ticks":22, "bypass_enemies":true}, "target":DEFAULT_TARGET},
		{"id":"relocate_bypass_other_side", "spec":{"kind":"Relocate", "destination":Vector3(2.10,0,0), "ticks":22, "bypass_enemies":true, "bypass_side":-1.0}, "target":DEFAULT_TARGET},
		{"id":"relocate_bypass_dynamic", "spec":{"kind":"Relocate", "destination":Vector3(2.10,0,0), "ticks":22, "bypass_enemies":true},
			"target":DEFAULT_TARGET, "late_target":{"pos":Vector3(1.24,0,0.59),"radius":0.25}, "late_at":6},
		{"id":"relocate_bypass_wall_still_blocks", "spec":{"kind":"Relocate", "destination":Vector3(4.30,0,0), "ticks":22, "bypass_enemies":true}, "wall":2.0},
		{"id":"orbit", "spec":{"kind":"Orbit", "radius":0.75, "degrees":360, "ticks":42, "entry_mps":2.0, "exit_mps":3.5}},
		{"id":"orbit_wall", "spec":{"kind":"Orbit", "radius":0.75, "degrees":360, "ticks":42}, "wall":0.75},
		{"id":"orbit_enemy", "spec":{"kind":"Orbit", "radius":0.75, "degrees":360, "ticks":42}, "target":{"pos":Vector3(0.74,0,-0.40), "radius":0.22}},
		{"id":"jump_hang_slam", "spec":{"kind":"VerticalJump", "height":1.0, "rise":12, "hold":26, "fall":10, "landing":10}},
		{"id":"airhang", "spec":{"kind":"AirHang", "start_height":1.0, "hold":26}},
		{"id":"slam_down", "spec":{"kind":"SlamDown", "start_height":1.0, "fall":10, "landing":10}},
		{"id":"vault", "spec":{"kind":"PoleVaultPlant", "distance":1.20, "height":0.82, "plant":4, "rise":9, "hold":2, "fall":11, "landing":10}},
		{"id":"vault_no_plant", "spec":{"kind":"PoleVaultPlant", "plant_point":Vector3(1.4,0,0), "distance":1.20}},
		{"id":"vault_wall", "spec":{"kind":"PoleVaultPlant", "plant_point":Vector3(0.60,0,0), "distance":1.20}, "wall":0.45},
		{"id":"dodge", "spec":{"kind":"PerfectDodge", "distance":2.0, "ticks":18, "iframes":[4,11]}},
		{"id":"dodge_wall", "spec":{"kind":"PerfectDodge", "distance":2.0, "ticks":18, "iframes":[2,15]}, "wall":1.0},
		{"id":"dodge_body", "spec":{"kind":"PerfectDodge", "distance":2.0, "ticks":18, "iframes":[2,15]}, "target":DEFAULT_TARGET},
		{"id":"dodge_phase", "spec":{"kind":"PerfectDodge", "distance":2.0, "ticks":18, "iframes":[2,15], "phase_enemies":true}, "target":DEFAULT_TARGET},
		{"id":"dodge_ground_only", "spec":{"kind":"PerfectDodge", "distance":1.50, "ticks":18, "iframes":[2,15], "invuln_mask":["ground"]}}
	]

	var actor := CharacterBody3D.new()
	var wall := StaticBody3D.new()
	var ability := Space.new()
	var output := ""
	var current := 0
	var settle := 0
	var suite := []
	var rows := []
	var errors: Array[String] = []
	var observed := []
	var interrupted := false

	func _ready() -> void:
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--out="):
				output = arg.trim_prefix("--out=")
		actor.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
		actor.collision_layer = 2
		actor.collision_mask = 1
		add_child(actor)
		var col := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.27
		cap.height = 1.48
		col.shape = cap
		col.position.y = 0.74
		actor.add_child(col)
		add_child(wall)
		wall.collision_layer = 1
		wall.collision_mask = 0
		var wall_col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.20,1.4,4.0)
		wall_col.shape = box
		wall_col.position.y = 0.68
		wall.add_child(wall_col)
		_next_case()

	func _next_case() -> void:
		actor.global_position = Vector3.ZERO
		actor.velocity = Vector3.ZERO
		wall.global_position = Vector3(float(CASES[current].get("wall", 99.0)), 0.0, 0.0)
		settle = 2
		observed.clear()
		interrupted = false

	func _physics_process(dt: float) -> void:
		if settle > 0:
			settle -= 1
			if settle == 0:
				ability.start(CASES[current].spec, actor.global_position, Vector3.RIGHT)
			return
		var fixture: Dictionary = CASES[current]
		var targets := {"enemy":fixture.target} if fixture.has("target") else {}
		if fixture.has("solid"):
			targets.solid = fixture.solid
		if fixture.has("late_target") and observed.size() >= int(fixture.late_at):
			targets.late = fixture.late_target
		if fixture.get("interrupt_inside", false) and not interrupted and actor.global_position.x > 0.66:
			ability.interrupt()
			interrupted = true
		var from := actor.global_position
		var request := ability.plan(from, targets, actor)
		# This simulates the single root velocity slot used by the caller.
		actor.velocity = request.delta / dt
		actor.move_and_slide()
		var tick := ability.after_move(from, actor.global_position, request)
		var y := float(tick.height)
		var a := actor.global_position
		var row := {"case":fixture.id, "step":tick.tick, "x":roundf(a.x * 100000.0) / 100000.0,
			"z":roundf(a.z * 100000.0) / 100000.0, "h":roundf(y * 100000.0) / 100000.0, "root_y":a.y,
			"phase":tick.phase, "requested":Vector3(tick.requested_delta).length(), "actual":Vector3(tick.actual_delta).length(),
			"grounded":tick.grounded, "blocked":tick.blocked, "reason":tick.reason, "inv":tick.invulnerable,
			"ground_hit_rejection":Space.hit_rejection({"height_mode":"ground"}, tick),
			"air_hit_rejection":Space.hit_rejection({"height_mode":"air"}, tick),
			"any_hit_rejection":Space.hit_rejection({}, tick), "unavoidable_rejection":Space.hit_rejection({"unavoidable":true}, tick),
			"inside_enemy":not Space.landing_safe(null, a, targets), "landed":tick.landed,
			"plant_ready":tick.vault_ready, "angle":roundf(float(tick.total_angle) * 100000.0) / 100000.0,
			"crossed":tick.crossed, "recovery":tick.recovery_pending, "finished":tick.finished,
			"bypass_z":Vector3(tick.bypass_offset).z}
		observed.append(row)
		rows.append(row)
		if not tick.finished and observed.size() < 100:
			return
		_validate(fixture, row, targets)
		current += 1
		if current < CASES.size():
			_next_case()
			return
		set_physics_process(false)
		_finish()

	func _validate(fixture: Dictionary, last: Dictionary, targets: Dictionary) -> void:
		var id: String = fixture.id
		var peak := 0.0
		var lands := 0
		var inside := 0
		var hanging := 0
		var ready_steps := 0
		var peak_z := 0.0
		var min_z := 0.0
		var inv_steps: Array[int] = []
		for row in observed:
			peak = maxf(peak, row.h)
			lands += int(row.landed)
			inside += int(row.inside_enemy)
			hanging += int(row.phase == "Hanging")
			ready_steps += int(row.phase == "VaultPlant" and row.plant_ready)
			peak_z = maxf(peak_z, row.z)
			min_z = minf(min_z, row.z)
			if row.inv:
				inv_steps.append(int(row.step))
			if absf(row.root_y) > 0.000001 or row.x > float(fixture.get("wall", 99.0)) - 0.36:
				errors.append("%s edited height on physical root or crossed wall at step %s" % [id, row.step])
			if row.unavoidable_rejection != "":
				errors.append("%s granted unrequested protection against an unavoidable hit" % id)
		var ok: bool = last.finished and not last.inside_enemy
		match id:
			"lunge_body", "pierce_solid_target", "dodge_body":
				ok = ok and last.reason.begins_with("enemy:") and last.x < 0.39 and inside == 0
			"pierce_body", "dodge_phase":
				ok = ok and last.x >= 1.95 and inside > 1 and last.reason == ""
			"pierce_wall":
				ok = ok and last.x >= 2.20 and inside > 1 and last.reason == "wall"
			"pierce_occupied":
				ok = ok and last.x < 0.39 and inside == 0 and last.reason == "arrival_occupied"
			"pierce_interrupt_inside":
				ok = ok and inside > 1 and last.x < 0.39 and last.reason == "interrupted"
			"pierce_late_occupancy":
				ok = ok and last.x > 1.68 and last.x < 1.86 and last.reason == "arrival_occupied" \
					and observed.any(func(frame): return frame.recovery)
			"pierce_blocked_inside":
				ok = ok and inside > 1 and last.x < 0.39 and last.reason == "enemy:solid" \
					and observed.any(func(frame): return frame.recovery)
			"relocate_clean":
				ok = ok and absf(last.x - 2.10) <= 0.001 and last.reason == ""
			"relocate_wall", "dodge_wall":
				ok = ok and last.x >= float(fixture.wall) - 0.43 and last.reason == "wall"
			"relocate_occupied":
				ok = ok and last.x > 1.48 and last.x < 1.55 and last.reason == "arrival_occupied"
			"relocate_bypass":
				ok = ok and absf(last.x - 2.10) < 0.001 and absf(last.z) < 0.001 and last.reason == "" \
					and inside == 0 and peak_z > 0.54 and min_z == 0.0 and last.bypass_z > 0.54
			"relocate_bypass_other_side":
				ok = ok and absf(last.x - 2.10) < 0.001 and absf(last.z) < 0.001 and last.reason == "" \
					and inside == 0 and min_z < -0.54 and peak_z == 0.0 and last.bypass_z < -0.54
			"relocate_bypass_dynamic":
				ok = ok and last.x < 1.30 and last.reason == "enemy:late" and inside == 0 and last.bypass_z > 0.54
			"relocate_bypass_wall_still_blocks":
				ok = ok and last.x >= float(fixture.wall) - 0.43 and last.reason == "wall" and last.bypass_z == 0.0
			"orbit":
				ok = ok and absf(last.angle - TAU) < 0.001 and absf(last.x) < 0.001 and absf(last.z) < 0.001
			"orbit_wall":
				ok = ok and last.angle > 0.10 and last.angle < PI and last.reason == "wall"
			"orbit_enemy":
				ok = ok and last.angle > 0.10 and last.angle < PI and last.reason.begins_with("enemy:")
			"jump_hang_slam":
				ok = ok and observed.size() == 58 and is_equal_approx(peak, 1.0) and hanging == 26 and lands == 1 \
					and observed[47].landed and observed[20].ground_hit_rejection == "height" \
					and observed[20].air_hit_rejection == "" and observed[20].any_hit_rejection == ""
			"airhang":
				ok = ok and observed.size() == 26 and is_equal_approx(last.h, 1.0) and lands == 0 and hanging == 26
			"slam_down":
				ok = ok and observed.size() == 20 and observed[9].landed and lands == 1
			"vault":
				ok = ok and ready_steps == 4 and is_equal_approx(peak, 0.82) and lands == 1 and absf(last.x - 1.20) < 0.001
			"vault_no_plant", "vault_wall":
				ok = ok and last.reason == "vault_plant_unavailable" and peak == 0.0 and lands == 0 and last.x == 0.0
			"dodge":
				ok = ok and inv_steps == [4, 5, 6, 7, 8, 9, 10] and observed[2].ground_hit_rejection == "" \
					and observed[3].ground_hit_rejection == "iframes" and observed[10].ground_hit_rejection == ""
			"dodge_ground_only":
				ok = ok and observed[4].ground_hit_rejection == "iframes" and observed[4].any_hit_rejection == ""
		if not Space.landing_safe(actor, actor.global_position, targets):
			ok = false
		if not ok:
			errors.append("Failed %s: %s" % [id, last])
		suite.append({"case":id, "pass":ok, "steps":observed.size(), "x":last.x, "z":last.z, "peak_height":peak,
			"landings":lands, "hanging_steps":hanging, "inside_enemy_steps":inside, "invuln_steps":inv_steps,
			"angle_rad":last.angle, "stop":last.reason, "bypass_m":last.bypass_z, "lateral_min_m":min_z, "lateral_max_m":peak_z})

	func _finish() -> void:
		var verdict := {"pass":errors.is_empty(), "checks":suite, "errors":errors,
			"fixed_physics_hz":Engine.physics_ticks_per_second, "digest":JSON.stringify(rows).sha256_text()}
		if not output.is_empty():
			var csv := FileAccess.open(output.path_join("steps.csv"), FileAccess.WRITE)
			var summary := FileAccess.open(output.path_join("verdict.json"), FileAccess.WRITE)
			if csv == null or summary == null:
				push_error("Unable to write space evidence to " + output)
				get_tree().quit(2)
				return
			var keys: Array = rows[0].keys()
			csv.store_csv_line(PackedStringArray(keys))
			for row in rows:
				var fields := PackedStringArray()
				for key in keys:
					fields.append(JSON.stringify(row[key]))
				csv.store_csv_line(fields)
			csv.close()
			summary.store_string(JSON.stringify(verdict, "\t") + "\n")
			summary.close()
		print("Space: %d cases, %d errors, digest %s" % [suite.size(), errors.size(), verdict.digest])
		for error in errors:
			push_error(error)
		get_tree().quit(0 if errors.is_empty() else 1)


func _initialize() -> void:
	root.add_child.call_deferred(Probe.new())
