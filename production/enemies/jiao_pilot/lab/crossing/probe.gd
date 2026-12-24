extends SceneTree
## Test-only controls. All travel uses the trial's movement, collision and dash.

const OUTPUT = "res://../../../environments/island_stitch/review/"

func _initialize() -> void:
	call_deferred("start")

func start() -> void:
	change_scene_to_file("res://crossing/study.tscn")
	await scene_changed
	var room = current_scene
	var pilot := Probe.new()
	room.review = pilot
	pilot.setup(room,"stitch")
	for key in room.MOVEMENT_TUNING:
		room.movement_tuning[key] = room.MOVEMENT_TUNING[key].default
	pilot.shots = "--stills" in OS.get_cmdline_user_args()
	pilot.first_fight = "--fight-first" in OS.get_cmdline_user_args()
	pilot.wait_to_pick = "--late-gift" in OS.get_cmdline_user_args()
	pilot.phase = "west" if room.from_west else "begin"
	pilot.checks.clear()
	print("STITCH seed=",room.layout_seed," fight=",room.islands.battle_side," tree=",room.islands.tree_side)


class Probe extends "res://market/check.gd":
	var phase := ""
	var start_tick := 0
	var shots := false
	var first_fight := false
	var wait_to_pick := false
	var gift_id := 0
	var taken := {}
	var sequence := []
	var pose := []
	var gates := 0
	var combat_entries := 0
	var rewards := 0
	var previous := Vector3.INF
	var max_stride := 0.
	var nearest_gate := INF
	var dash_seen := false
	var hub_complete := true
	var rest_complete := true
	var did_reverse := false
	var lit := {}
	var matching_pose := false

	func jump(next: String) -> void:
		print("STITCH ",frames, " ",phase," -> ",next)
		sequence.append([phase,frames])
		phase = next
		start_tick = frames

	func observe(fact: Dictionary) -> void:
		super(fact)
		if fact.kind == "room_entered" and fact.get("room") == "quay_shore": combat_entries += 1
		if fact.kind == "quay_gift_taken": rewards += 1
		if fact.kind == "room_cleared": gates += 1

	func walk_to(room, target: Vector3, local := true) -> bool:
		var point: Vector3 = room.islands.to_global(target) if local else target
		var offset: Vector3 = point-room.hero.position
		if offset.length() < .21: return true
		steer(room,offset.normalized())
		return false

	func before_tick(room: Node3D) -> void:
		if phase == "west" and not room.islands.opened:
			super(room)
			return
		frames += 1
		room.move_override = Vector2.ZERO
		var age := frames-start_tick
		var p: Vector3 = room.islands.to_local(room.hero.position)
		var fight: int = room.islands.battle_side
		var hub := Vector3(0.,0.,-16.2)
		var reward := hub+Vector3.LEFT*(18.6*fight)
		var arena := hub+Vector3.RIGHT*(18.6*fight)
		match phase:
			"west":
				checks.two_waves = room.defeated == 7 and room.wave == 2 and gates == 1
				jump("centre")
			"centre":
				if walk_to(room,Vector3(0.,0.,-2.),false): jump("approach")
			"approach":
				if walk_to(room,Vector3(0.,0.,3.9)): jump("begin")
			"begin":
				room.test_aim = room.quay.fwd
				if age > 40: jump("half")
			"half":
				steer(room,room.quay.fwd)
				if p.z < -5.83: jump("hold")
			"hold":
				if age == 45:
					pose = room.islands.middle.pieces.map(func(piece): return piece.item.transform)
				if age == 79:
					checks.frozen = pose == room.islands.middle.pieces.map(func(piece): return piece.item.transform)
					checks.mid_air = room.islands.middle.pieces.any(func(piece): return piece.t > .02 and piece.t < .98)
					jump("reverse")
			"reverse":
				steer(room,-room.quay.fwd)
				if p.z > -.28: jump("dash")
			"dash":
				if age == 12:
					checks.disassembled = room.islands.middle.pieces.all(func(piece): return not piece.item.visible)
				if age > 22:
					steer(room,room.quay.fwd)
					if p.z < -6.8 and not did_reverse:
						room.pending_dodge = true
						did_reverse = true
					if p.z < -15.94: jump("fork")
			"fork":
				if age > 38: jump("cross" if first_fight else "rest")
			"rest":
				if walk_to(room,reward): jump("take")
			"take":
				if age in [18,23] and not wait_to_pick: room.entry_held = true
				if age == 45:
					checks.rest = room.rest_visited and room.gift_taken != wait_to_pick
					if wait_to_pick: gift_id = room.nearest_pickup().anchor.get_instance_id()
					jump("cross")
			"cross":
				walk_to(room,arena)
				if room.side_started: jump("fight")
			"fight":
				if room.side_cleared:
					jump("leave")
					return
				if age < 24:
					steer(room,Vector3.LEFT.rotated(Vector3.UP,room.cam_yaw)*fight)
					nearest_gate = minf(nearest_gate,p.x*fight)
					return
				frames -= 1
				super(room)
			"leave":
				if walk_to(room,arena): jump("back")
			"back":
				if walk_to(room,reward):
					if wait_to_pick:
						checks.retained = not room.gift_taken and room.nearest_pickup().anchor.get_instance_id() == gift_id
					jump("again")
			"again":
				room.entry_held = true
				if walk_to(room,arena): jump("finish")
			"finish":
				if walk_to(room,hub): jump("return")
			"return":
				if walk_to(room,Vector3(0.,0.,4.26)): jump("done")

	func snap(room, key: String) -> void:
		if not shots or taken.has(key): return
		taken[key] = true
		await RenderingServer.frame_post_draw
		var image: Image = room.get_viewport().get_texture().get_image()
		var path := ProjectSettings.globalize_path(OUTPUT+key+".png")
		checks["shot_"+key] = image.save_png(path) == OK

	func after_tick(room: Node3D) -> void:
		var p: Vector3 = room.islands.to_local(room.hero.position)
		var age := frames-start_tick
		for key in room.visited:
			if not lit.has(key): lit[key] = frames
		if lit.size() != room.visited.size(): checks.lost_room = false
		if phase == "hold" and age == 52:
			var poses: Array = room.islands.middle.pieces.map(func(piece): return piece.item.transform)
			room.islands.advance(Vector3(0.,0.,-15.))
			room.islands.advance(p)
			matching_pose = poses == room.islands.middle.pieces.map(func(piece): return piece.item.transform)
		if previous.is_finite(): max_stride = maxf(max_stride,previous.distance_to(p))
		previous = p
		if phase == "dash" and room.state == "Dodge": dash_seen = true
		if room.on_path and -p.z >= 11.2 and absf(p.x) < 6.6:
			hub_complete = hub_complete and room.islands.middle.settled == room.islands.middle.pieces.size()
		if room.on_path and absf(p.x) >= 12.6:
			var bank = room.islands.ends[signi(roundi(p.x))]
			rest_complete = rest_complete and bank.settled == bank.pieces.size()
		if phase == "begin" and age == 21: snap(room,"empty")
		if phase == "half":
			if p.z < 2.: snap(room,"align")
			if p.z < -.4: snap(room,"gate")
			if p.z < -3.3: snap(room,"rail")
		if phase == "hold" and age == 53: snap(room,"hold")
		if phase == "dash":
			if age == 16: snap(room,"unfold")
			if p.z < -7.4: snap(room,"roof")
			if p.z < -10.8: snap(room,"shore")
		if phase == "fork" and age == 28: snap(room,"fork")
		if phase == "rest" and absf(p.x) > 8.5: snap(room,"branch")
		if phase == "take" and age == 13: snap(room,"rest")
		if phase == "fight" and age == 39: snap(room,"fight")
		if phase == "again" and p.x*room.islands.battle_side > 15.: snap(room,"revisit")
		if phase == "done" and age > 35:
			checks.same_position_same_pose = matching_pose
			checks.map = lit.size() == 4 and room.current_room == "market"
			checks.no_extra_fights = combat_entries == 1 and room.side_cleared and room.result == "cleared"
			checks.no_extra_clear = gates == (2 if room.from_west else 1)
			checks.no_extra_gifts = rewards == 1 and room.pickups.filter(func(v): return v.id in ["quay_gift","tomato"]).size() == 1
			checks.sealed = nearest_gate > 12.9 and nearest_gate < 14.
			checks.dash = dash_seen
			checks.no_teleport = max_stride < .5
			checks.ready = hub_complete and rest_complete
			checks.returned = not room.on_path and room.visited.has("fork") and room.islands.middle.settled == 0
			finish(room)
		elif frames > 7400 or room.result == "failed" or (phase != "west" and age > 1100):
			checks.reached_end = false
			finish(room)

	func finish(room) -> void:
		var report := {"checks":checks,"sequence":sequence,"lit":lit,"phase":phase,"max_stride":max_stride,
			"frames":frames,"layout":room.layout_seed,"fight_side":room.islands.battle_side,
			"position":str(previous),"defeated":room.defeated,"gifts":rewards,"clears":gates,"hp":room.player_hp}
		var name := "west" if room.from_west else "walk"
		var file := FileAccess.open(OUTPUT+name+str(room.layout_seed)+".json",FileAccess.WRITE)
		file.store_string(JSON.stringify(report,"\t"))
		file.close()
		print("STITCH ",JSON.stringify(report))
		room.get_tree().quit(1 if checks.values().has(false) else 0)
