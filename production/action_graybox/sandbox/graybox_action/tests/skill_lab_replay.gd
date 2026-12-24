extends SceneTree

class Replay extends "res://sandbox/graybox_action/skill_lab.gd":
	var folder := ""
	var scenario := ""
	var capture := false
	var rows_out: Array[Dictionary] = []
	var limits: Array[String] = []
	var done := false
	var finishing := false
	var captured := {}
	var end_tick := 155
	var target_at := Vector3.ZERO

	func _ready() -> void:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--out="): folder = a.get_slice("=", 1)
			if a.begins_with("--case="): scenario = a.get_slice("=", 1)
			if a == "--frames": capture = true
		super._ready()
		lab_replay = true
		var key := scenario
		var at := Vector3.ZERO
		var aim := default_aim
		var map := {}
		if scenario.ends_with("_wall"):
			key = scenario.trim_suffix("_wall")
			aim = forward
			at = _wall_pos() - forward * (0.60 if scenario == "pole_vault_wall" else 0.96)
			map["wood"] = {"pos":_wall_pos() + aim * 0.55,"radius":0.23,"body":true,"phaseable":true}
			if key == "pole_vault_late":
				key = "pole_vault"
		if scenario.begins_with("mirror_lance"):
			key = "mirror_lance"
			end_tick = 202
			if not scenario.ends_with("_wall"):
				target_at = at + aim * (4.4 if scenario.ends_with("_miss") else 1.42)
				map = {"a":{"pos":target_at,"radius":0.24,"health":220.0,"body":true,"phaseable":true}}
				if scenario == "mirror_lance_tie":
					map = {"z":map.a.duplicate(true), "a":map.a}
				if scenario == "mirror_lance_occupied":
					map["occupant"] = {"pos":at - aim * 2.0,"radius":0.22,"body":true,"phaseable":true}
		if scenario.begins_with("double_orbit"):
			key = "double_orbit"
			end_tick = 230
			if not scenario.ends_with("_wall"):
				map = {"a":{"pos":at + aim.cross(Vector3.UP) * 0.78,"radius":0.13,"health":200.0,"body":true}}
				map["front"] = {"pos":at + aim * 1.60,"radius":0.14,"health":180.0,"body":false}
		if scenario.begins_with("press_counter"):
			key = "press_counter"
			map["wood"] = {"pos":at + aim * 1.16,"radius":0.25,"health":200.0,"body":false}
		if scenario.begins_with("return_disc"):
			key = "return_disc"
			if not scenario.ends_with("_wall"):
				map["wood"] = {"pos":at + aim * 1.15,"radius":0.30,"health":200.0,"body":false}
		match scenario:
			"flourish","air_slam","pole_vault","timeline","steps":
				map["wood"] = {"pos":at + aim * (1.98 if scenario == "pole_vault" else 1.05),"radius":0.32,"body":false}
			"orbit_sweep":
				map["wood"] = {"pos":at + aim.cross(Vector3.UP) * 0.63,"radius":0.16,"body":true}
			"perfect_dodge":
				map["wood"] = {"pos":at + aim * 4.0,"radius":0.14,"body":false}
			"normal_dash","pierce_dash":
				map["wood"] = {"pos":at + aim * 1.16,"radius":0.24,"body":true,"phaseable":true}
		selected = maxi(0, card_keys.find(key))
		reset_lab(at, aim, map)
		if not at.is_zero_approx():
			camera.position = camera_base + at

	func _lab_commands(n: int) -> Dictionary:
		var aim := forward if scenario.ends_with("_wall") else default_aim
		var incoming := []
		if scenario == "mirror_lance_move" and runner.stage_id() == "mirrors":
			targets.a.pos = target_at + aim.cross(Vector3.UP) * minf(0.78, float(runner.age) * 0.037)
		if scenario == "mirror_lance_dead" and runner.stage_id() == "mirrors" and runner.age == 10:
			targets.a.alive = false
		if scenario == "mirror_lance_occupied" and runner.stage_id() == "mirrors" and runner.age == 21:
			targets.occupant.pos = actor.global_position - aim * 0.10
		if scenario == "mirror_lance_interrupt" and runner.stage_id() == "mirrors" and runner.age == 11:
			incoming.append({"id":"hidden-check","height_mode":"ground","stagger":true,"damage":7})
		if scenario == "double_orbit" and runner.stage_id() == "hang" and runner.age == 8:
			incoming.assign([{"id":"ground","height_mode":"ground"},{"id":"air","height_mode":"air"}])
		if scenario == "perfect_dodge" and n in [6, 10, 17]:
			incoming.append({"id":"poke-%d" % n,"height_mode":"ground"})
		if scenario == "air_slam" and n == 32:
			incoming.assign([{"id":"ground","height_mode":"ground"},{"id":"air","height_mode":"air"}])
		if scenario.begins_with("press_counter") and runner.stage_id() == "guard":
			var step := 6
			if scenario == "press_counter_early": step = 2
			elif scenario == "press_counter_late": step = 11
			if runner.age + 1 == step and not scenario.ends_with("_miss"):
				var source := -aim if scenario.ends_with("_back") else aim
				var opts := {"deflectable":not scenario.ends_with("_locked"),"aerial":scenario.ends_with("_air")}
				var a := actor.global_position + source * 1.20 + Vector3.UP * (1.37 if opts.aerial else 0.64)
				var b := actor.global_position - source * 0.18 + Vector3.UP * 0.64
				incoming.append(Skill.Reaction.contact("zeta" if scenario == "press_counter_multi" else "attack", a, b, actor.global_position, opts))
				if scenario == "press_counter_multi":
					incoming.append(Skill.Reaction.contact("alpha", a, b, actor.global_position))
		if scenario == "steps":
			if n in range(15, 28): aim = default_aim.cross(Vector3.UP)
			elif n in range(28, 44): aim = (default_aim.cross(Vector3.UP) + default_aim).normalized()
			elif n in range(44, 59): aim = -default_aim
		var cancel := scenario == "timeline" and n == 24
		if scenario == "return_disc_cancel" and runner.stage_id() == "throw" and runner.age == 10:
			cancel = true
		var move := aim.cross(Vector3.UP) if scenario == "return_disc_move" and n in range(27,64) else Vector3.ZERO
		return {"start":n == 5 or (scenario == "return_disc_cancel" and n == 37), "cancel":cancel, "incoming":incoming,
			"charge":(scenario.begins_with("mirror_lance") or scenario.begins_with("double_orbit")) and n in range(5,24),
			"move":move, "aim":aim}

	func _physics_process(dt: float) -> void:
		if done:
			return
		super._physics_process(dt)
		var req: Dictionary = runner.move_result
		var sample := {"tick":sim.tick,"root":actor.global_position,"height":runner.height,
			"input_v":sim.input_v,"lunge_v":sim.lunge_v,"external_v":sim.external_v,"actual":sim.last_delta,
			"root_error":sim.foot_root_correction_m,"stage":runner.stage_id(),"age":runner.age,"active":runner.active,
			"events":runner.events.duplicate(true),"height_phase":req.get("phase",""),
			"blocked":req.get("blocked",false),"blocked_by":req.get("reason",""),"center":req.get("center",Vector3.ZERO),
			"radius":req.get("radius",0.0),"orbit_angle":req.get("total_angle",0.0),"crossed":req.get("crossed",[]),
			"iframes":req.get("invulnerable",false),"vault_ready":req.get("vault_ready",false),
			"contact_drift_m":runner.foot_sample.get("contact_drift_m",0.0),
			"pivot_jump_m":runner.foot_sample.get("pivot_jump_m",0.0),"feet":runner.pose.get("feet_frames",[]),
			"attack_trace":runner.traces.duplicate(true),"held":not runner.hold.is_empty(),
			"weapon":runner.live_weapon.duplicate(true),"body_visible":runner.body_visible,
			"anchor":runner.anchor.duplicate(true),"shadow":runner.shadow.duplicate(true),
			"targets":targets.duplicate(true),"on_screen":_inside_screen(actor.global_position + Vector3.UP * runner.height),
			"disc":runner.disc.duplicate(true),"dodge":sim.dodge_age >= 0.0,
			"threats":threat_trace.duplicate(true)}
		rows_out.append(sample)
		if sim.tick == end_tick:
			done = true

	func _process(dt: float) -> void:
		super._process(dt)
		if capture and runner.active and not captured.has(sim.tick):
			if runner.events.any(func(e): return e.event in ["Enter","Release","ContactPeak","LandContact","HoldExit","AfterimageSpawn","BodyReappear","MotionBlocked","Deflect","DeflectPass","DeliveryReturn","DeliveryCaught","DeliveryExpired","Cancel"]) or runner.age % 12 == 0:
				var name := "%03d_%s.png" % [sim.tick, runner.stage_id()]
				captured[sim.tick] = true
				var ticks := sim.tick
				await RenderingServer.frame_post_draw
				var path := folder.path_join(name)
				if get_viewport().get_texture().get_image().save_png(path) != OK:
					limits.append("capture write failed " + str(ticks))
		if done and not finishing:
			finishing = true
			_finish()

	func _finish() -> void:
		var counts := {}
		var max_height := 0.0
		var max_angle := 0.0
		var anchors := 0.0
		var blocks := 0
		var crossings := 0
		var hanging := 0
		for row in rows_out:
			max_height = maxf(row.height, max_height)
			max_angle = maxf(row.orbit_angle, max_angle)
			anchors = maxf(row.contact_drift_m, anchors)
			blocks += int(row.blocked)
			crossings += row.crossed.size()
			hanging += int(row.height_phase == "Hanging")
			check(float(row.root_error) < 0.000001, "foot solver wrote root")
			for e in row.events:
				counts[e.event] = int(counts.get(e.event, 0)) + 1
		check(anchors <= 0.002, "planted contact drift")
		check(counts.get("SkillEnd", 0) == 1, "missing/duplicate SkillEnd")
		match scenario:
			"perfect_dodge":
				check(counts.get("IncomingRejected",0) == 1 and counts.get("IncomingHit",0) == 2, "dodge early/window/late")
			"perfect_dodge_wall","safe_return_wall":
				check(blocks > 0 and Skill.flat(actor.global_position - lab_frame).length() < 0.60, "wall crossing")
			"flourish":
				check(counts.get("ContactPeak",0) == 1 and counts.get("Hit",0) == 0, "flourish dealt damage")
			"orbit_sweep":
				check(absf(max_angle - TAU) < 0.035 and actor.global_position.distance_to(lab_frame) < 0.08, "did not complete actual orbit")
				check(counts.get("Hit",0) == 1, "circle strike failed or repeated")
			"orbit_sweep_wall":
				check(blocks > 0 and max_angle < TAU - 0.1 and counts.get("Hit",0) == 0, "orbit made up blocked angle or hit through wall")
			"pierce_dash":
				check(crossings > 0 and Skill.flat(actor.global_position - lab_frame).length() > 1.72, "pierce did not cross enemy")
			"normal_dash":
				check(blocks > 0 and Skill.flat(actor.global_position - lab_frame).length() < 0.82, "ordinary movement crossed enemy")
			"air_slam":
				check(max_height > 0.99 and hanging == 26 and counts.get("LandContact",0) == 1, "air height/hang/land")
				check(counts.get("IncomingRejected",0) == 1 and counts.get("IncomingHit",0) == 1, "air is not exclusive ground/air test")
			"pole_vault":
				check(max_height > 0.70 and counts.get("LandContact",0) == 1 and counts.get("ContactPeak",0) == 1, "vault to landing sweep")
			"pole_vault_wall":
				check(blocks > 0 and max_height < 0.001 and counts.get("Hit",0) == 0, "insecure pole plant")
			"pole_vault_late_wall":
				check(blocks > 0 and max_height > 0.50 and counts.get("LandContact",0) == 1
					and counts.get("Hit",0) == 0 and is_zero_approx(runner.height), "blocked vault must land safely")
			"timeline":
				check(counts.get("ContactClose",0) == 4 and counts.get("Cancel",0) == 1, "missing/duplicate markers or cancel")
				check(counts.get("HoldStart",0) <= 3, "duplicate feedback group")
		if scenario.begins_with("mirror_lance") or scenario.begins_with("double_orbit"):
			_featured(counts, max_height, hanging)
		if scenario.begins_with("press_counter") or scenario.begins_with("return_disc"):
			_originals(counts)
		var plain_rows: Array = _plain(rows_out)
		var data := JSON.stringify(plain_rows)
		var file := FileAccess.open(folder.path_join("steps.csv"), FileAccess.WRITE)
		if file != null and not rows_out.is_empty():
			var cols: Array = rows_out[0].keys()
			file.store_csv_line(PackedStringArray(cols))
			for row in plain_rows:
				var cells := PackedStringArray()
				for key in cols:
					cells.append(JSON.stringify(row[key]))
				file.store_csv_line(cells)
			file.close()
		var report := FileAccess.open(folder.path_join("verdict.json"), FileAccess.WRITE)
		if report == null:
			get_tree().quit(2)
			return
		report.store_string(JSON.stringify({"case":scenario,"pass":limits.is_empty(),"failures":limits,"rows":rows_out.size(),
			"digest":data.sha256_text(),"counts":counts,"max_height":max_height,"max_orbit_rad":max_angle,
			"max_anchor_drift":anchors,"blocks":blocks,"phase_crossings":crossings,"captures":captured.size(),"events":_plain(runner.history)},"\t") + "\n")
		report.close()
		print(scenario," ", "PASS" if limits.is_empty() else str(limits))
		get_tree().quit(0 if limits.is_empty() else 3)

	func _featured(counts: Dictionary, max_height: float, hanging: int) -> void:
		check(counts.get("ChargeReady",0) == 1 and counts.get("ChargeFull",0) == 1, "held charge replayed a semantic marker")
		check(rows_out.all(func(r): return r.on_screen), "body left the safe frame")
		if scenario in ["mirror_lance","double_orbit"]:
			for i in range(1, rows_out.size()):
				var last: Dictionary = rows_out[i-1].weapon
				var live: Dictionary = rows_out[i].weapon
				if not last.has("axis") or not live.has("axis") or live.get("blocked",false) or last.get("blocked",false):
					continue
				var last_tip: Vector3 = last.tip - rows_out[i-1].root
				var live_tip: Vector3 = live.tip - rows_out[i].root
				check(rad_to_deg(Vector3(last.axis).angle_to(live.axis)) <= 39.0, "weapon shaft jumped between stages")
				check(last_tip.distance_to(live_tip) <= 0.96, "weapon tip jumped between stages")
		if scenario in ["mirror_lance","mirror_lance_move","mirror_lance_dead","mirror_lance_tie","mirror_lance_occupied"]:
			var endings := _events("AfterimageEnd")
			var births := _events("AfterimageSpawn")
			var origin := _events("BodyHidden")
			var reappearance := _events("BodyReappear")
			check(endings.size() == 6 and origin.size() == 1 and reappearance.size() == 1, "six slots or third-slot body reappearance missing")
			if endings.size() == 6 and reappearance.size() == 1:
				var event: Dictionary = reappearance[0]
				check(event.tick >= endings[2].tick, "body visible before third shadow ended")
				check(scenario == "mirror_lance_occupied" or (event.tick == endings[2].tick and event.position.distance_to(origin[0].position) < 0.015), "reappearance changed the safe dash end")
				var toward: Vector3 = Skill.flat(event.anchor - event.position).normalized()
				check(Vector3(event.facing).dot(toward) > 0.86, "reappearance facing misses the anchor")
				var last := int(endings[-1].tick)
				check(_events("ContactOpen").filter(func(e): return e.stage == "finisher").all(func(e): return e.tick > last), "finisher started before final shadow ended")
			if scenario in ["mirror_lance","mirror_lance_tie","mirror_lance_move","mirror_lance_dead"]:
				check(births.size() == 6, "open layout did not spawn six shadow sources")
			var hit_keys := {}
			for h in _events("Hit"):
				var key: String = h.strike + "/" + h.target
				check(not hit_keys.has(key), "Strike hit same target twice")
				hit_keys[key] = true
			for i in range(1,births.size()):
				check(int(births[i].tick) - int(births[i-1].tick) >= 8, "shadow lifetime overlap")
			var max_follow := 0.0
			for i in range(1,rows_out.size()):
				var prev: Dictionary = rows_out[i-1].anchor
				var now: Dictionary = rows_out[i].anchor
				if prev.has("pos") and now.has("pos"):
					var distance: float = Vector3(prev.pos).distance_to(now.pos)
					max_follow = maxf(max_follow, distance)
					check(distance <= 4.0/60.0 + 0.00003, "shadow anchor jumped")
					if prev.frozen:
						check(distance < 0.00001, "frozen anchor moved")
			if scenario == "mirror_lance_move":
				check(max_follow > 0.005, "moving target did not carry anchor")
			if scenario == "mirror_lance_dead":
				check(_events("AnchorFrozen").any(func(e): return e.reason == "target_dead"), "dead target did not freeze anchor")
			if scenario == "mirror_lance_tie":
				check(not _events("FirstHit").is_empty() and _events("FirstHit")[0].id == "a","stable target tie selected the later ID")
			if scenario == "mirror_lance":
				check(actor.global_position.distance_to(lab_frame + default_aim * 0.32) < 0.035, "return did not finish before skill origin")
				check(_events("HoldStart").filter(func(e): return e.group == "final").size() == 1, "final slash hold not unique")
		elif scenario == "mirror_lance_interrupt":
			check(counts.get("IncomingHit",0) == 1 and counts.get("Interrupt",0) == 1, "hidden body was not interruptible")
			check(counts.get("AfterimageEnd",0) == 1 and counts.get("BodyReappear",0) == 0 and runner.body_visible,
				"interrupt left a stale shadow or body hidden")
			check(_events("Hit").all(func(e): return e.stage != "finisher"), "interrupt leaked final hits")
		elif scenario.begins_with("mirror_lance"):
			check(counts.get("AfterimageSpawn",0) == 0 and counts.get("BodyHidden",0) == 0,"unsafe miss or wall initiated mirrors")
		elif scenario == "double_orbit":
			var a := rows_out.filter(func(row): return row.stage == "inner_orbit" and row.orbit_angle > TAU - 0.02)
			var b := rows_out.filter(func(row): return row.stage == "outer_orbit" and row.orbit_angle > TAU - 0.02)
			check(not a.is_empty() and not b.is_empty(), "missing full safe orbits")
			if not a.is_empty() and not b.is_empty():
				check(Vector3(a[0].center).distance_to(b[0].center) > 0.48 and absf(float(a[0].radius) - float(b[0].radius)) >= 0.49,
					"orbits have same center or radius")
			var peaks := _events("ContactPeak").filter(func(e): return e.stage == "hang")
			check(peaks.size() == 2 and (peaks[1].tick - peaks[0].tick == 12 if peaks.size() == 2 else false), "air slashes lack rhythmic separation")
			check(max_height >= 0.999 and hanging == 26 and counts.get("LandContact",0) == 1, "double-orbit jump contract")
			check(counts.get("IncomingHit",0) == 1 and counts.get("IncomingRejected",0) == 1, "air mode ignored hit type")
		elif scenario == "double_orbit_wall":
			check(counts.get("MotionBlocked",0) >= 1 and max_height <= 0.01 and counts.get("Hit",0) == 0, "blocked first ring still jumped or hit behind wall")

	func _events(kind: String) -> Array:
		return runner.history.filter(func(e): return e.event == kind)

	func _originals(counts: Dictionary) -> void:
		if scenario.begins_with("press_counter"):
			if scenario in ["press_counter","press_counter_multi"]:
				check(counts.get("Deflect",0) == 1 and counts.get("Hit",0) == 1 and counts.get("DeflectMiss",0) == 0, "deflect did not trigger single counter")
				if scenario == "press_counter_multi":
					check(counts.get("IncomingHit",0) == 1 and _events("Deflect")[0].id == "alpha" and _events("IncomingHit")[0].id == "zeta",
						"parry ate multiple incoming strikes or did not use stable order")
				else:
					check(counts.get("IncomingHit",0) == 0,"deflected contact still hit")
			else:
				check(counts.get("Deflect",0) == 0 and counts.get("Hit",0) == 0 and counts.get("DeflectMiss",0) == 1,
					"invalid parry initiated counter")
				check(counts.get("IncomingHit",0) == (0 if scenario.ends_with("_miss") else 1),"invalid parry suppressed contact")
				var failure := _events("Enter").filter(func(e): return e.id == "failed")
				check(failure.size() == 1 and not _events("RecoverEnd").is_empty() and int(_events("RecoverEnd")[-1].tick) - int(failure[0].tick) == 21,
					"parry missing failure recovery")
				var wanted := {"press_counter_early":"outside_window","press_counter_late":"outside_window","press_counter_back":"outside_front_cone",
					"press_counter_locked":"not_deflectable","press_counter_air":"airborne_source"}
				if wanted.has(scenario):
					check(_events("DeflectPass").any(func(e): return e.reason == wanted[scenario]),"missing deflect rejection")
			return
		check(counts.get("DeliveryRelease",0) == 1,"duplicate delivery launch or no launch")
		var endings := int(counts.get("DeliveryCaught",0)) + int(counts.get("DeliveryExpired",0))
		check(endings == 1,"multiple or missing projectile final events")
		if scenario.ends_with("_wall"):
			check(_events("DeliveryExpired").any(func(e): return e.reason == "wall") and counts.get("DeliveryCaught",0) == 0 and counts.get("Hit",0) == 0,
				"wall returned, caught, or hit across wall")
		elif scenario == "return_disc_cancel":
			var release := _events("DeliveryRelease")
			var cancel := _events("Cancel")
			check(cancel.size() == 1 and release.size() == 1 and cancel[0].tick > release[0].tick
				and counts.get("DeliveryReturn",0) == 1,"cancel stopped or duplicated launched disc")
			check(not rows_out.filter(func(r): return r.dodge and r.disc.get("state","") in ["Away","Return"]).is_empty(),"flight and dodge did not overlap")
			check(_events("Enter").all(func(e): return e.id != "catch"),"independent catch stole body control after cancel")
		else:
			check(counts.get("DeliveryCaught",0) == 1 and counts.get("DeliveryExpired",0) == 0 and counts.get("DeliveryReturn",0) == 1,"disc did not catch")
			check(_events("Enter").any(func(e): return e.id == "catch"),"caught disc never entered guide pose")
			if scenario == "return_disc":
				var hits := _events("Hit")
				check(hits.size() == 2 and hits[0].strike == "delivery/away" and hits[1].strike == "delivery/return",
					"there must be one contact per leg with same target")
			if scenario == "return_disc_move" and not _events("DeliveryCaught").is_empty():
				var exit_tick := int(_events("DeliveryCaught")[0].tick)
				check(Vector3(rows_out[exit_tick - 1].root).distance_to(rows_out[26].root) > 0.22,"moving catch did not actually move")
		for row in rows_out:
			if row.disc.get("state", "") in ["Away","Return"] and row.stage in ["throw","receive"]:
				check(Vector3(row.lunge_v).length() < 0.001,"disc steered actor root")

	func check(value: bool, issue: String) -> void:
		if not value and issue not in limits:
			limits.append(issue)

	func _plain(item: Variant) -> Variant:
		if item is Vector3:
			return [snappedf(item.x, 0.000001),snappedf(item.y, 0.000001),snappedf(item.z, 0.000001)]
		if item is Vector2:
			return [item.x,item.y]
		if item is Dictionary:
			var output := {}
			for key in item:
				output[key] = _plain(item[key])
			return output
		if item is Array:
			return item.map(_plain)
		if item is float:
			return snappedf(item, 0.000001)
		return item

func _initialize() -> void:
	root.add_child.call_deferred(Replay.new())
