extends SceneTree

class Probe extends Node3D:
	const Afterimages = preload("../skill_afterimages.gd")
	const Space = preload("../skill_space.gd")
	const SLOTS := [
		{"yaw_deg":0.0,"radius":1.70,"height":0.55},
		{"yaw_deg":143.0,"radius":1.39,"height":0.93},
		{"yaw_deg":42.0,"radius":2.24,"height":0.67},
		{"yaw_deg":-124.0,"radius":1.63,"height":0.85},
		{"yaw_deg":-32.0,"radius":1.94,"height":0.78},
		{"yaw_deg":79.0,"radius":1.41,"height":0.58}
	]
	var space_body := CharacterBody3D.new()
	var wall := StaticBody3D.new()
	var cases := ["follows_knockback_then_freezes_dead", "freeze_out_of_range", "freeze_behind_wall",
		"shrink_before_wall", "blocked_before_spawn", "offscreen_shrink"]
	var replay := Afterimages.new()
	var id := 0
	var age := 0
	var settle := 1
	var output := ""
	var rows: Array[Dictionary] = []
	var fatal: Array[String] = []
	var summaries: Array[Dictionary] = []
	var previous := {}
	var event_rows: Array[Dictionary] = []
	var initial_radius := -1.0
	var max_follow := 0.0
	var max_source_step := 0.0

	func _ready() -> void:
		add_child(space_body)
		space_body.collision_mask = 1
		space_body.collision_layer = 2
		add_child(wall)
		wall.collision_mask = 0
		wall.collision_layer = 1
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.20, 1.48, 4.0)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position.y = 0.74
		wall.add_child(collider)
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--out="):
				output = arg.trim_prefix("--out=")
		_begin_case()

	func _begin_case() -> void:
		settle = 2
		age = 0
		max_follow = 0.0
		max_source_step = 0.0
		initial_radius = -1.0
		previous.clear()
		event_rows.clear()
		wall.position.x = [-99.0, -99.0, 0.90, 1.00, 0.65, -99.0][id]
		var settings := {"slots":SLOTS,"span_ticks":8,"max_follow_mps":4.0,"offset":1.20,"min_radius":0.62}
		if id == 4:
			settings.min_radius = 0.90
		replay.reset(settings, {"id":"target", "pos":Vector3.ZERO}, Vector3.RIGHT)

	func _fits(point: Vector3) -> bool:
		return id != 5 or point.x < 0.96

	func _physics_process(_dt: float) -> void:
		if settle > 0:
			settle -= 1
			return
		age += 1
		var target_x := 0.0
		if id == 0 and age >= 10:
			target_x = 0.72
		if id == 1 and age >= 12:
			target_x = 1.36
		if id == 2 and age >= 9:
			target_x = 1.11
		var targets := {"target":{"pos":Vector3(target_x, 0, 0), "alive":id != 0 or age < 35}}
		var data := replay.step(age, targets, space_body, _fits)
		var src: Dictionary = data.source
		var drift := 0.0
		var travel := 0.0
		if not previous.is_empty():
			drift = Vector3(previous.anchor).distance_to(data.anchor)
			max_follow = maxf(max_follow, drift)
			var old: Dictionary = previous.source
			if not old.is_empty() and not src.is_empty() and old.show and src.show and old.slot == src.slot:
				travel = Vector3(old.pos).distance_to(src.pos)
				max_source_step = maxf(max_source_step, travel)
		if src.get("show", false) and (not _fits(src.pos) or not Space.wall_clear(space_body, src.pos, data.anchor)):
			fatal.append("%s unsafe visible shadow at %d" % [cases[id], age])
		if src.get("strike_active", false) and not src.get("show", false):
			fatal.append("%s hidden source attacked at %d" % [cases[id], age])
		for e: Dictionary in data.emits:
			e["tick"] = age
			event_rows.append(e)
			if e.event == "AfterimageSpawn" and e.slot == 1:
				initial_radius = float(e.radius)
		rows.append({"case":cases[id],"tick":age,"source":_components(src.get("pos", Vector3.ZERO)),
			"visible":src.get("show", false),"strike":src.get("strike_active", false),"slot":src.get("slot", 0),
			"source_delta":travel,"anchor":_components(data.anchor),"anchor_delta":drift,"error":data.freeze_reason,"events":_names(data.emits)})
		if not replay.step(age, targets, space_body, _fits).emits.is_empty():
			fatal.append("Repeated physics age fired an event again")
		previous = data
		if age < 48:
			return
		_check_case()
		id += 1
		if id == cases.size():
			set_physics_process(false)
			_finish()
		else:
			_begin_case()

	func _check_case() -> void:
		var spawn := event_rows.filter(func(e): return e.event == "AfterimageSpawn")
		var ends := event_rows.filter(func(e): return e.event == "AfterimageEnd")
		var blocked := event_rows.filter(func(e): return e.event == "AfterimageBlocked")
		var anchors := event_rows.filter(func(e): return e.event == "AnchorFrozen")
		var ok: bool = ends.size() == 6 and previous.complete and max_follow <= 4.0/60.0 + 0.00001 and max_source_step <= 0.55
		var i := 0
		for e in ends:
			i += 1
			ok = ok and e.slot == i and e.tick == i * 8
		match id:
			0:
				ok = ok and spawn.size() == 6 and blocked.is_empty() and anchors.size() == 1 and anchors[0].tick == 35 \
					and previous.freeze_reason == "target_dead" and is_equal_approx(previous.anchor.x, 0.72)
			1:
				ok = ok and anchors.size() == 1 and anchors[0].tick == 12 and previous.freeze_reason == "target_out_of_range" and previous.anchor == Vector3.ZERO
			2:
				ok = ok and anchors.size() == 1 and anchors[0].tick == 9 and previous.freeze_reason == "target_out_of_bounds"
			3:
				ok = ok and initial_radius > 0.60 and initial_radius < 0.75
			4:
				ok = ok and initial_radius < 0.0 and blocked.any(func(e): return e.slot == 1 and e.tick == 1)
			5:
				ok = ok and initial_radius >= 0.62 and initial_radius < 0.96
		if not ok:
			fatal.append("Unexpected %s behavior: %s/%s/%s, radius %f, anchor %s, max source step %f" \
				% [cases[id], spawn.size(), ends.size(), blocked.size(), initial_radius, previous.anchor, max_source_step])
		summaries.append({"case":cases[id],"pass":ok,"max_follow_m_per_step":max_follow,"max_source_m_per_step":max_source_step,
			"spawns":spawn.size(),"ends":ends.size(),"blocked":blocked.size(),"first_radius_m":initial_radius,"anchor":_components(previous.anchor),
			"freeze_reason":previous.freeze_reason,"third_end_step":ends[2].tick if ends.size() >= 3 else -1})

	static func _components(v: Vector3) -> Array[float]:
		return [v.x,v.y,v.z]

	static func _names(events: Array) -> Array[String]:
		var names: Array[String] = []
		for e in events:
			names.append(e.event)
		return names

	func _finish() -> void:
		var verdict := {"pass":fatal.is_empty(),"cases":summaries,"errors":fatal, "digest":JSON.stringify(rows).sha256_text()}
		print("Afterimages: %d checks, %d errors, %s" % [summaries.size(), fatal.size(), verdict.digest])
		for err in fatal:
			push_error(err)
		if not output.is_empty():
			var report := FileAccess.open(output.path_join("verdict.json"), FileAccess.WRITE)
			var csv := FileAccess.open(output.path_join("steps.csv"), FileAccess.WRITE)
			if report == null or csv == null:
				get_tree().quit(2)
				return
			report.store_string(JSON.stringify(verdict, "\t") + "\n")
			var keys: Array = rows[0].keys()
			csv.store_csv_line(PackedStringArray(keys))
			for row in rows:
				var fields := PackedStringArray()
				for key in keys:
					fields.append(JSON.stringify(row[key]))
				csv.store_csv_line(fields)
			report.close()
			csv.close()
		get_tree().quit(0 if fatal.is_empty() else 1)


func _initialize() -> void:
	root.add_child.call_deferred(Probe.new())
