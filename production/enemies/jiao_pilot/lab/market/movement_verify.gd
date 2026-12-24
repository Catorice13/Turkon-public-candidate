extends SceneTree
## Run with --headless --path <lab> --script res://market/movement_verify.gd.

const DT := 1. / 60.
const START := Vector3(-8., 0., .25)
const MENU = preload("res://market/entry_menu.gd")
var failures := 0
var room


func _initialize() -> void:
	call_deferred("run_checks")


func check(label: String, passed: bool, measured: Variant = null) -> void:
	print("MARKET MOVEMENT ", "PASS " if passed else "FAIL ", label, " ", measured)
	if not passed: failures += 1


func run_checks() -> void:
	change_scene_to_file(MENU.TITLE_SCENE)
	await scene_changed
	current_scene.primary_button.pressed.emit()
	await scene_changed
	room = current_scene
	room.set_physics_process(false)
	await physics_frame
	check("title opens the market on the west bridge", room.result == "approach" and room.targets.size() == 4)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	check("Esc opens the pause overlay", paused and room.get_child(-1).cover.visible)
	root.push_input(escape)
	check("Esc resumes", not paused and not room.get_child(-1).cover.visible)
	var restart := InputEventKey.new()
	restart.physical_keycode = KEY_R
	restart.pressed = true
	root.push_input(restart)
	await scene_changed
	check("R creates a fresh run", room != current_scene and current_scene.result == "approach" and current_scene.defeated == 0)
	room = current_scene
	room.set_physics_process(false)
	await physics_frame
	check_pursuit_and_failure(restart)
	await scene_changed
	room = current_scene
	room.set_physics_process(false)
	await physics_frame
	check("restart after defeat restores health and waves", room.player_hp == 100 and room.wave == 1 and room.targets.size() == 4)
	for key in room.MOVEMENT_TUNING:
		room.movement_tuning[key] = room.MOVEMENT_TUNING[key].default
	# Exercise the same callback as the + and − controls without writing user settings.
	room.review_take = "movement_verify"
	for key in room.MOVEMENT_TUNING:
		var original: float = room.movement_tuning[key]
		room.adjust_movement_tuning(key, 1)
		check("tuning changes live: " + key, is_equal_approx(room.movement_tuning[key], original + room.MOVEMENT_TUNING[key].step))
		room.adjust_movement_tuning(key, -1)
	# Empty the encounter to compare the same trajectory through complete swings.
	room.targets.clear()
	for enemy in room.get_children().filter(func(node): return node is CharacterBody3D and node != room.hero):
		enemy.free()
	room.result = "cleared"
	var walk_speed: float = room.movement_tuning.walk_speed
	var walk_while_attacking: Array[float] = []
	var attack_ticks := 0
	var return_ticks := 0
	for sample in 2:
		reset_movement()
		Input.action_press(&"ui_right")
		for frame in range(1, 83):
			if sample == 1 and frame in [1, 40]: click_attack()
			step()
			var speed := metres_per_second()
			if sample == 0:
				walk_while_attacking.append(speed)
			else:
				if room.state == "Attack": attack_ticks += 1
				if room.state == "Combat Return": return_ticks += 1
				walk_while_attacking[frame - 1] = absf(walk_while_attacking[frame - 1] - speed)
			if sample == 0 and frame == 1: check("first tick responds", speed > .5 and speed < 1., speed)
			if sample == 0 and frame == 47: check("below cap through tick 47", speed < walk_speed, speed)
			if sample == 0 and frame == 48: check("walk cap at 0.8 s", absf(speed - walk_speed) < .002, speed)
		Input.action_release(&"ui_right")
	var largest_difference: float = walk_while_attacking.max()
	check("walking, attacking and recovery use the same curve",
		attack_ticks > 0 and return_ticks > 0 and largest_difference < .01, largest_difference)

	var default_delay_ticks: int = room.run_delay_ticks()
	for boost in [30., 40., 50., 60.]:
		reset_movement()
		room.movement_tuning.run_boost = boost
		Input.action_press(&"ui_right")
		for frame in range(1, default_delay_ticks + 19):
			step()
			if boost == 60. and frame == 150: check("still walking at exactly 2.50 s", not room.running)
			if boost == 60. and frame == 151: check("running after 2.50 s", room.running)
		var expected := walk_speed * (1. + float(boost) / 100.)
		check("run boost %d%%" % boost, absf(metres_per_second() - expected) < .005, metres_per_second())
		Input.action_release(&"ui_right")
		step()
		check("release exits running", not room.running and metres_per_second() < expected)

	check_dodge_and_recovery(walk_speed)
	check_dodge_timing()
	root.push_input(restart)
	await scene_changed
	check("restart after clear restores the first wave", current_scene.result == "approach" and current_scene.wave == 1)
	unload_current_scene()
	await process_frame
	quit(1 if failures else 0)


func check_dodge_and_recovery(walk_speed: float) -> void:
	reset_movement()
	room.movement_tuning.run_boost = 30.
	Input.action_press(&"ui_right")
	var beginning: Vector3 = room.hero.position
	room.pending_dodge = true
	for frame in 13:
		if frame == 10:
			click_attack()
		step()
	var distance: float = room.hero.position.distance_to(beginning)
	var echo_life := 0
	for echo in room.body_echo.slots:
		echo_life = maxi(echo_life, echo.life)
	check("dodge reaches 2.75 m in 13 ticks", absf(distance - 2.75) < .005, distance)
	check("dodge ink lingers 19 ticks", echo_life == 19, echo_life)
	check("late click does not attack inside the dodge", room.style == "idle" and room.dash_ticks == 0)
	step()
	check("late click attacks on the first available tick and exits running",
		room.state == "Attack" and room.dash_attack_edges.is_empty() and not room.running
		and room.run_eligible_ticks == 0 and absf(metres_per_second() - walk_speed) < .005)
	while room.style != "idle": step()
	check("active attack time cannot build a run", room.run_eligible_ticks == 0)
	reset_movement()
	room.dash_recharge = 0.
	room.pending_dodge = true
	for frame in 14: step()
	check("dodge carries straight into running", room.running and absf(metres_per_second() - walk_speed * 1.3) < .005,
		metres_per_second())
	Input.action_release(&"ui_right")

	reset_movement()
	room.cursor = 0
	room.dash_recharge = 0.
	click_attack()
	for frame in 12: step()
	check("sweep reached first frame after last hit window", room.tick == 12 and room.committed)
	var action_id: int = room.action
	var painted_mark: Node3D = room.ink.stroke.get("node")
	room.pending_dodge = true
	step()
	check("the first recovery frame can switch straight to dodge", room.state == "Dodge" and room.style == "idle"
		and room.dash_ticks == 12 and room.action == action_id and room.committed)
	check("painted stroke continues at its original position", is_instance_valid(painted_mark)
		and room.ink.recovery.any(func(mark): return mark.node == painted_mark and mark.life > .115))
	check("release of direction does not force a run out of the dodge", not room.running)
	for frame in 12: step()
	check("dodge without direction ends in idle", room.state == "Idle" and not room.running)

	reset_movement()
	room.cursor = 0
	click_attack()
	for frame in 12: step()
	room.dash_recharge = .3
	room.pending_dodge = true
	step()
	check("dodge on cooldown does not stall the recovery", room.state == "Attack" and room.tick == 13)
	while room.style != "idle": step()

	reset_movement()
	room.dash_recharge = 0.
	room.movement_tuning.dash_distance = 3.5
	Input.action_press(&"ui_right")
	beginning = room.hero.position
	room.pending_dodge = true
	for frame in 13: step()
	check("adjusted distance applies on the next dodge", absf(room.hero.position.distance_to(beginning) - 3.5) < .005)
	Input.action_release(&"ui_right")


func check_dodge_timing() -> void:
	for cursor_index in [0, 3]:
		reset_movement()
		room.cursor = cursor_index
		room.dash_recharge = 0.
		click_attack()
		step()
		var attack_style: String = room.style
		var last_hit_end: int = room.STEPS[attack_style][2].back()[1]
		for frame in range(1, last_hit_end - 2): step()
		var brush_visible: bool = not room.ink.stroke.is_empty() and room.ink.stroke.node.visible
		press_dodge()
		step()
		check("%s cannot dodge during the last two active ticks" % attack_style,
			brush_visible and room.tick == last_hit_end - 1 and room.dash_ticks == 0)
		step()
		check("%s processes its last active tick" % attack_style, room.tick == last_hit_end and room.dash_ticks == 0)
		step()
		check("%s consumes one early press on the very first recovery tick" % attack_style, room.state == "Dodge" and room.dash_ticks == 12)
		for frame in 12: step()

	reset_movement()
	room.dash_recharge = DT * 2.5
	press_dodge()
	for frame in 3: step()
	check("short cooldown still applies while dodge is queued", room.state != "Dodge")
	step()
	check("one press in the last 50 ms of cooldown dodges when ready", room.state == "Dodge" and room.dash_ticks == 12)
	for frame in 12: step()

	reset_movement()
	room.dash_recharge = .2
	press_dodge()
	for frame in 14: step()
	check("an expired press cannot trigger a late dodge", room.state != "Dodge" and room.dash_recharge <= .00001)


func press_dodge() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_SPACE
	event.pressed = true
	room._unhandled_input(event)


func check_pursuit_and_failure(restart: InputEventKey) -> void:
	room.result = "battle"
	var target: CharacterBody3D = room.targets.front()
	for other: CharacterBody3D in room.targets:
		if other == target: continue
		other.position = Vector3(10., 0., -4.)
	target.position = START + Vector3.RIGHT * 2.45
	reset_movement()
	room.test_aim = Vector3.RIGHT
	room.begin_attack()
	room.tick = 6
	room.move_attack_body()
	check("an attack still closes distance by pursuing its target",
		room.locked == target and room.travel > .04 and room.hero.position.x > START.x)
	reset_movement()
	# The bridge gate must still stop both a dash and a chase toward its other side.
	room.passage.seal(true)
	room.hero.position = Vector3(-11.35, 0., 0.)
	target.position = Vector3(-13.1, 0., 0.)
	room.shot_dir = Vector3.LEFT
	check("closed gate rejects pursuit displacement", room.apply_attack_displacement(.8) < .43 and room.hero.position.x > -11.62)
	room.heading_input = Vector3.LEFT
	room.begin_dodge()
	for frame in 13: step()
	check("longer dodge cannot leave through the closed gate", room.hero.position.x > -11.62, room.hero.position.x)
	room.running = true
	room.run_eligible_ticks = 200
	room.damage_player(target, Vector3.RIGHT, 10, 0, 0, "test")
	check("actual damage clears running immediately", not room.running and room.run_eligible_ticks == 0 and room.player_hp == 90)
	room.player_invulnerable_until = 0
	room.damage_player(target, Vector3.RIGHT, 100, 0, 0, "test")
	check("player can still be defeated", room.result == "failed" and room.player_hp == 0)
	root.push_input(restart)


func reset_movement() -> void:
	room.hero.position = START
	room.walk_velocity = Vector3.ZERO
	room.walk_input_ticks = 0
	room.reset_run()
	room.cam_yaw = 0.
	if room.style != "idle": room.finish_attack(true)
	room.enter("Idle")


func click_attack() -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = Vector2(1080., 340.)
		event.pressed = pressed
		room._unhandled_input(event)


func step() -> void:
	room._physics_process(DT)


func metres_per_second() -> float:
	return room.last_motion.length() / DT
