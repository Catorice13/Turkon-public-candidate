extends RefCounted
## Drives player inputs only. Residents still use their regular clocks and awareness.
var take: String
var frames := 0
var cleared_at := -1
var wave_two_at := -1
var spawns := []
var events := []
var checks := {}
var initial := []
var enemy_commits := {}
var white_frames := 0
var red_frames := 0
var next_dodge := 0
var last_decision := 0
var strafe := Vector3.ZERO
var equipped := false
var unoccupied: Array[Vector3] = []
var entered_at := -1
var camera_samples := []
var stride_samples := []
var bridge_start := Vector3.ZERO
var brake_start := Vector3.ZERO
var max_right_lag := 0.
var max_left_lag := 0.
var return_overshoot := 0.
var cursor_home := Vector2.ZERO
var neutral_screen := Vector2.ZERO
var stop_distance := 0.


func setup(room: Node3D, label: String) -> void:
	take = label
	room.food_rng.seed = 334
	room.look_rng.seed = 381
	room.fact_created.connect(observe)
	for target in room.targets:
		initial.append({"key":str(target.name), "point":str(target.position)})
	checks.first_roster = room.targets.map(func(target): return str(target.name)) == ["Bao","Jiao","Bao2","Jiao2"]
	checks.initial_ground = room.targets.all(func(target): return room.clear_spawn(target.position, unoccupied, 2.))
	var edge: Vector3 = room.project_ground(Vector3(13.,0.,0.),0.)
	checks.convex_boundary = absf(edge.x - 12.) < .015 and absf(edge.z) < .015
	checks.mantle = room.mantle.enabled
	bridge_start = room.hero.position
	cursor_home = room.camera.unproject_position(bridge_start) + Vector2(440.,0.)
	neutral_screen = room.camera.unproject_position(bridge_start+Vector3.UP*.84)


func observe(fact: Dictionary) -> void:
	match fact.kind:
		"room_entered": entered_at = frames
		"market_reinforcement": spawns.append(fact)
		"market_wave_started": wave_two_at = frames
		"room_cleared": cleared_at = frames
		"commit":
			if fact.get("faction","") == "enemy":
				enemy_commits[str(fact.original_source)] = frames
	if fact.kind in ["room_entered", "enemy_died", "market_reinforcement", "market_wave_started",
			"room_cleared", "room_failed", "enemy_windup", "rule", "dodge_started"] or (fact.kind=="commit" and fact.get("faction","")=="enemy"):
		events.append([frames,fact.kind,str(fact.get("attack",fact.get("target",fact.get("rule",""))))])


func before_tick(room: Node3D) -> void:
	frames += 1
	if frames == 12: room.entry_held = true
	if take == "switch" and frames in [18, 53]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_V
		event.pressed = true
		room._unhandled_input(event)
	if room.result == "approach":
		if take == "camera":
			# On the bridge, keep the cursor parked at screen right while trying both directions.
			room.pointer_override = Vector2(150.,cursor_home.y) if frames in range(104,118) else cursor_home
			if frames in [118,129]:
				var event := InputEventKey.new()
				event.physical_keycode = KEY_M
				event.pressed = true
				room._unhandled_input(event)
			room.move_override = Vector2.ZERO
			if (frames>=36 and frames<=77) or frames>=183:
				room.move_override = Vector2(1,-1)
			elif frames>=137 and frames<=157:
				room.move_override = Vector2(-1,1)
		else:
			room.move_override = Vector2(1,-1) if frames>=36 else Vector2.ZERO
		return
	room.move_override = Vector2.ZERO
	if room.result != "battle": return
	var nearest: CharacterBody3D
	var closest := INF
	for target in room.targets:
		if target.hp<=0: continue
		var distance: float = target.position.distance_to(room.hero.position)
		if distance < closest:
			nearest = target
			closest = distance
	if not nearest: return
	var to: Vector3 = room.hero.position.direction_to(nearest.position)
	room.test_aim = to
	if frames < last_decision+13:
		steer(room,strafe)
		return
	var attacked: bool = room.targets.any(func(foe):
		return foe.hp>0 and foe.windup() and foe.position.distance_to(room.hero.position)<3.7)
	if frames >= next_dodge and attacked and room.style=="idle":
		var left := to.cross(Vector3.UP)
		strafe = left if room.clear_spawn(room.hero.position+left*1.42, unoccupied, 0.) else -left
		steer(room,strafe)
		room.pending_dodge = true
		last_decision = frames
		next_dodge = frames+56
		return
	if closest > 1.53:
		steer(room,to)
	elif closest < .75 and room.style=="idle":
		steer(room,-to)
	if closest <= 2.35 and frames%13==0:
		room.pending_attack = true


func steer(room: Node3D, axis: Vector3) -> void:
	var screen: Vector3 = axis.rotated(Vector3.UP, -room.cam_yaw)
	room.move_override = Vector2(screen.x, screen.z)


func after_tick(room: Node3D) -> void:
	var pitch := rad_to_deg(-room.camera.rotation.x)
	equipped = equipped or room.inventory.has("milk_ray")
	if frames == 34:
		checks.idle_before_entry = room.result=="approach" and enemy_commits.is_empty()
	if take == "switch" and frames in [52, 88]:
		var desired := 32. if frames == 52 else 13.
		checks["camera_%d"%frames] = absf(pitch-desired)<.05
	if frames == 1:
		checks.bridge_low_view = absf(pitch-13.)<.05 and room.camera.size<7.
	if entered_at>0 and frames == entered_at+17:
		checks.smooth_entry = pitch>15. and pitch<29.
	if entered_at>0 and frames == entered_at+37:
		checks.battle_view = absf(pitch-32.)<.05
	if frames == wave_two_at+1 and wave_two_at>0:
		checks.wave_two_keeps_view = absf(pitch-32.)<.05
	if cleared_at>0 and frames == cleared_at+17:
		checks.smooth_clear = pitch>15. and pitch<29.
	if cleared_at>0 and frames == cleared_at+38:
		checks.clear_low_view = absf(pitch-13.)<.05 and room.camera.size<7.
	if take == "camera": check_walk_and_framing(room, pitch)
	for target in room.targets:
		if target.current_edge==target.Edge.NEAR: white_frames += 1
		if target.current_edge==target.Edge.WARNING: red_frames += 1
	if frames<2100 and room.result!="failed" and (cleared_at<0 or frames<cleared_at+78):
		return
	checks.finished = room.result == "cleared" and room.defeated == 7
	checks.loadout = equipped
	checks.both_edges = white_frames > 0 and red_frames > 0
	checks.reinforcements = spawns.map(func(fact): return str(fact.target)) == ["Stick","Soy","Milk"]
	checks.spawn_visibility = spawns.all(func(fact): return fact.in_frame == (not fact.stall.is_empty()))
	checks.last_death_gates_wave = wave_two_at>0 and events.filter(func(e): return e[0] < wave_two_at and e[1]=="enemy_died").size()==4
	var report := {"result":room.result,"ticks":frames,"hp":room.player_hp,"defeated":room.defeated, "entered_tick":entered_at,
		"wave_two_tick":wave_two_at,"clear_tick":cleared_at,"checks":checks,"spawns":spawns,"initial":initial,
		"enemy_commits":enemy_commits,"white_frames":white_frames,"red_frames":red_frames,"events":events,
		"hero_position":str(room.hero.position),"boundary_projection":str(room.project_ground(Vector3(13.,0.,0.),0.)),
		"camera_samples":camera_samples,"stride_samples":stride_samples, "stop_distance_m":stop_distance,
		"right_lag_m":max_right_lag,"left_lag_m":max_left_lag,"overshoot_x_m":return_overshoot,
		"remaining":room.targets.filter(func(foe): return foe.hp>0).map(func(foe): return [str(foe.name),foe.hp,str(foe.position)])}
	var file := FileAccess.open(ProjectSettings.globalize_path(room.REVIEW+"view_"+take+".json"),FileAccess.WRITE)
	if not file:
		push_error("Cannot write morning market review")
		room.get_tree().quit(1)
		return
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	print("MARKET ", checks, " HP ", room.player_hp, " tick ", frames, " defeated ", room.defeated)
	room.get_tree().quit(1 if checks.values().has(false) else 0)


func check_walk_and_framing(room: Node3D, pitch: float) -> void:
	var right := room.camera.global_basis.x as Vector3
	var lag: float = (room.hero.position - room.followed_position).dot(right)
	var speed: float = room.last_motion.length() * 60.
	var face: Vector3 = room.rig.global_basis.z
	if frames in [35, 36, 37, 38, 40, 42, 48, 77, 78, 79, 82, 85, 90]:
		stride_samples.append([frames,speed])
	if frames in [35,48,77,82,100,127,136,157,175]:
		camera_samples.append([frames,pitch,room.camera.size,lag,face.dot(right)])
	if frames in range(44,78): max_right_lag = maxf(max_right_lag, lag)
	if frames in range(93,137): return_overshoot = minf(return_overshoot, lag)
	if frames in range(143,158): max_left_lag = maxf(max_left_lag,-lag)
	if frames == 36:
		checks.start_moves_first_tick = speed>.3 and speed<2.
	if frames == 77:
		brake_start = room.hero.position
		checks.walk_reaches_speed = speed>3.15 and speed<3.26
		checks.walks_toward_screen_right = (room.hero.position-bridge_start).dot(right)>1.
	if frames == 94:
		stop_distance = room.hero.position.distance_to(brake_start)
		checks.release_brakes = speed < .001 and stop_distance>.05 and stop_distance<.20
	if frames == 117:
		var screen: Vector2 = room.camera.unproject_position(room.hero.position + Vector3.UP*.84)
		checks.mouse_turn_does_not_reframe = face.dot(right)<-.75 and screen.distance_to(neutral_screen)<3.
	if frames == 130:
		checks.follows_and_overshoots = max_right_lag>.30 and return_overshoot<-.009 and return_overshoot>-.20 and absf(lag)<.025
		var screen: Vector2 = room.camera.unproject_position(room.hero.position + Vector3.UP*.84)
		checks.rest_composition_fixed = neutral_screen.x<get_viewport_center(room).x and \
			neutral_screen.y>get_viewport_center(room).y and screen.distance_to(neutral_screen)<3.
	if frames in [118,129]:
		checks["aim_mode_%d"%frames] = room.look_mode == (frames==129) and room.aim_setting.selected == (0 if frames==129 else 1)
	if frames == 157:
		var projected: Vector2 = room.camera.unproject_position(room.hero.position)
		checks.reverse_lag_and_facing = max_left_lag>.20 and room.last_motion.dot(right)<-.01 and \
			face.dot(right)>.85 and cursor_home.x>projected.x


func get_viewport_center(room: Node3D) -> Vector2:
	return room.get_viewport().get_visible_rect().get_center()
