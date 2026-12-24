extends SceneTree

class Probe extends Node3D:
	const Delivery = preload("../skill_delivery.gd")
	const CASES := ["standing_catch","moving_catch","owns_after_cancel","outside_catch_window","timeout",
		"wall_away","wall_return","wall_spawn"]
	var delivery := Delivery.new()
	var actor := CharacterBody3D.new()
	var wall := StaticBody3D.new()
	var side := 0
	var age := 0
	var settle := 2
	var output := ""
	var rows: Array[Dictionary] = []
	var events: Array[Dictionary] = []
	var summaries: Array[Dictionary] = []
	var issues: Array[String] = []
	var receiver_motion := 0.0
	var max_step := 0.0
	var scopes := {}

	func _ready() -> void:
		add_child(actor)
		actor.collision_mask = 1
		actor.collision_layer = 2
		add_child(wall)
		wall.collision_mask = 0
		wall.collision_layer = 1
		var collision := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.16, 1.4, 6.0)
		collision.shape = box
		collision.position.y = 0.70
		wall.add_child(collision)
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--out="):
				output = arg.trim_prefix("--out=")
		_prepare()

	func _prepare() -> void:
		settle = 2
		age = 0
		receiver_motion = 0.0
		max_step = 0.0
		scopes.clear()
		events.clear()
		wall.position.x = [99.0,99.0,99.0,99.0,99.0,0.95,-0.51,0.37][side]
		delivery.reset()

	func _command(step: int) -> Vector3:
		if side == 1:
			return Vector3(0.18 + 0.008 * step, 0.65, minf(0.75, 0.017 * maxi(0, step - 12)))
		if side == 6:
			return Vector3(-0.94,0.65,0)
		return Vector3(0.22,0.65,0)

	func _physics_process(_dt: float) -> void:
		if settle > 0:
			settle -= 1
			if settle == 0:
				var spec := {"radius":0.18, "y":0.65, "away_ticks":15, "away_mps":8.0, "return_mps":7.0, "return_ticks":50,
					"max_ticks":78,"catch_radius":0.35,"catch_open":5,"catch_close":37}
				if side == 3:
					spec.catch_open = 2
					spec.catch_close = 4
				if side == 4:
					spec.max_ticks = 22
				if side == 6:
					spec.catch_radius = 0.60
				if side == 7:
					spec.launch_forward_m = 0.68
				if not delivery.launch(spec, Vector3.ZERO, Vector3.RIGHT, 1) or delivery.launch(spec, Vector3.ONE, Vector3.LEFT, 1):
					issues.append("Launch failed or duplicate consumed Guided ownership")
			return
		age += 1
		var receive := _command(age)
		var may_catch := side != 2 or age > 26
		var snapshot := delivery.step(age, actor, receive, may_catch)
		var again := delivery.step(age, actor, receive, may_catch)
		if not again.events.is_empty() or not again.segment.is_empty():
			issues.append("Repeated tick emitted flight data")
		if actor.global_position != Vector3.ZERO:
			issues.append("Delivery wrote the owner")
		events.append_array(snapshot.events)
		var displacement := Vector3(snapshot.position).distance_to(snapshot.previous)
		if not snapshot.segment.is_empty():
			scopes[snapshot.key] = int(scopes.get(snapshot.key, 0)) + 1
			max_step = maxf(max_step, displacement)
		if not may_catch:
			receiver_motion += displacement
		rows.append({"case":CASES[side],"step":age,"state":snapshot.state,"return_age":snapshot.return_age,
			"key":snapshot.key,"x":snapshot.position.x,"y":snapshot.position.y,"z":snapshot.position.z,"receive_x":receive.x,"receive_z":receive.z,
			"moved":displacement,"may_catch":may_catch,"events":snapshot.events.map(func(e): return e.event), "reason":snapshot.reason})
		if snapshot.state not in ["Caught", "Expired"] and age <= 90:
			return
		var stopped := delivery.step(age + 1, actor, receive, true)
		if not stopped.events.is_empty() or not stopped.segment.is_empty():
			issues.append("Terminated disc replayed")
		_check(snapshot, receive)
		side += 1
		if side >= CASES.size():
			set_physics_process(false)
			_finish()
		else:
			_prepare()

	func _check(result: Dictionary, receive: Vector3) -> void:
		var first := events.filter(func(e): return e.event == "DeliveryRelease")
		var turns := events.filter(func(e): return e.event == "DeliveryReturn")
		var ends := events.filter(func(e): return e.event in ["DeliveryCaught","DeliveryExpired"])
		var ok: bool = first.size() == 1 and ends.size() == 1 and max_step <= 8.0/60.0 + 0.0001
		match side:
			0, 1, 2:
				ok = ok and result.state == "Caught" and result.return_age >= 5 and result.return_age <= 37 \
					and turns.size() == 1 and scopes.has("away") and scopes.has("return")
				var distance := Vector3(result.position).distance_to(receive)
				ok = ok and distance <= 0.38
				if side == 2:
					ok = ok and receiver_motion > 2.0 and age > 26
			3:
				ok = ok and result.reason == "missed" and turns.size() == 1 and result.return_age == 5
			4:
				ok = ok and result.reason == "timeout" and age == 23
			5:
				ok = ok and result.reason == "wall" and turns.is_empty() and result.position.x < 0.70
			6:
				ok = ok and result.reason == "wall" and turns.size() == 1 and result.position.x > -0.26
			7:
				ok = ok and result.reason == "wall" and scopes.is_empty() and age == 1 and result.position.x < 0.12
		if not ok:
			issues.append("Unexpected %s at step %d: %s" % [CASES[side],age,result])
		summaries.append({"case":CASES[side],"pass":ok,"terminal":result.state,"reason":result.reason,
			"return_age":result.return_age,"depart_steps":scopes.get("away",0),"return_steps":scopes.get("return",0),
			"age":age,"position":[result.position.x,result.position.y,result.position.z],"max_m_per_step":max_step,
			"motion_no_catch_m":receiver_motion,"terminal_events":ends.size()})

	func _finish() -> void:
		var report := {"pass":issues.is_empty(),"checks":summaries,"errors":issues,"digest":JSON.stringify(rows).sha256_text()}
		if not output.is_empty():
			var j := FileAccess.open(output.path_join("verdict.json"), FileAccess.WRITE)
			var csv := FileAccess.open(output.path_join("steps.csv"), FileAccess.WRITE)
			if j == null or csv == null:
				get_tree().quit(2)
				return
			j.store_string(JSON.stringify(report, "\t") + "\n")
			var keys: Array = rows[0].keys()
			csv.store_csv_line(PackedStringArray(keys))
			for row in rows:
				var fields := PackedStringArray()
				for key in keys:
					fields.append(JSON.stringify(row[key]))
				csv.store_csv_line(fields)
			j.close()
			csv.close()
		print("Delivery: %d checks; %d errors; %s" % [summaries.size(),issues.size(),report.digest])
		for err in issues:
			push_error(err)
		get_tree().quit(0 if issues.is_empty() else 1)


func _initialize() -> void:
	root.add_child.call_deferred(Probe.new())
