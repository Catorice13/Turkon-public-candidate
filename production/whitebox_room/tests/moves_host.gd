extends SceneTree
## 仅宿主机。北房 32 度战斗镜头，四名木叶同时试招；抓图与计时互斥。
const Host = preload("../../pressure_host.gd")
const Film = preload("moves_film.gd")
const Room = preload("../room.gd")
const NAMES := ["idle", "vault", "rift", "shade"]
const WARM := 2
const ROUNDS := 5
const WINDOW := 90

var room: Room
var targets := {}
var prefix := ""
var crew := 4
var mode := 0
var tick := -1
var previous := 0
var last_tick := -1
var measured := false
var frames := [[], [], [], []]
var updates := [[], [], [], []]
var failed := false


func _initialize() -> void:
	if not Host.allowed(true):
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("shots="):
			prefix = arg.trim_prefix("shots=")
		if arg == "solo":
			crew = 1
	if prefix.is_empty() and (crew != 4 or "--fixed-fps" in OS.get_cmdline_args()
			or "--write-movie" in OS.get_cmdline_args() or Engine.max_fps != 0
			or DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED):
		printerr("Timing requires four players, uncapped rendering, no recording.")
		quit(2)
		return
	await process_frame
	room = Film.ROOM.instantiate()
	room.live = false
	root.add_child(room)
	room.hud.help_shown = false
	room._dummy_wait = 10000
	var battle := room.session.battle
	battle.rng.seed = 33
	for slot in range(1, crew):
		room._join(slot, 0)
		room._dress(slot, Room.ActorView.Look.MUYE)
	for slot in crew:
		room.pilots.append(Film.Still.new())
	# 只在测试副本中让靶子占住战斗波次，避免额外刷怪和镜头回落。
	var target := Room.PRACTICE.duplicate()
	target.practice = false
	target.max_hp = 100000.0
	for slot in crew:
		for offset in [Vector3(1.8, 0, 0.15), Vector3(3.6, 0, -0.4), Vector3(4.8, 0, 0.2)]:
			var at: Vector3 = _start(slot) + offset
			targets[battle.add_foe(target, at)] = at
	_place()
	room.session.current = room.session.rooms[0]
	room.session.current.open_fight(battle)
	room.camera.mix = 1.0
	for i in 90:
		await physics_frame
	if root.size != Vector2i(1920, 1080) or root.msaa_3d != Viewport.MSAA_4X \
			or Engine.physics_ticks_per_second != 60 or not Room.ActorView.Wear.ready() \
			or not room.hud.is_visible_in_tree() or not is_equal_approx(rad_to_deg(room.camera.pitch()), 32.0):
		printerr("Invalid viewport, camera, Muye model or physics rate.")
		quit(2)
		return
	print("MUYE_HOST crew=", crew, " pitch=", rad_to_deg(room.camera.pitch()), " height=", room.camera.height)
	RenderingServer.frame_post_draw.connect(_frame)
	var filming := not prefix.is_empty()
	for cycle in (1 if filming else WARM + ROUNDS):
		for action in range(1 if filming else 0, NAMES.size()):
			mode = action
			_place()
			for i in 30:
				await physics_frame
			measured = not filming and cycle >= WARM
			if mode != 0:
				for fighter in battle.fighters:
					fighter.ask(Film.Moves.ALL[mode - 1], &"trial")
			var hits := 0
			var peak := 0
			for i in WINDOW:
				tick = i
				await physics_frame
				if i == 0:
					for fighter in battle.fighters:
						if (mode == 0 and fighter.run != null) or (mode != 0 and
								(fighter.run == null or fighter.run.def != Film.Moves.ALL[mode - 1])):
							failed = true
				for event in battle.events:
					hits += int(event.kind == &"hit")
				if mode == 3:
					var count := 0
					for actor in room.actors:
						count += actor.shades.count()
					peak = maxi(peak, count)
			tick = -1
			measured = false
			if (mode != 0 and hits == 0) or (mode == 3 and peak != 4 * crew) or not room.session.fighting():
				failed = true
			print("Round ", cycle, " ", NAMES[mode], " hits=", hits, " peak_shades=", peak)
	RenderingServer.frame_post_draw.disconnect(_frame)
	if not filming:
		for i in NAMES.size():
			if updates[i].size() < WINDOW * ROUNDS * 0.95:
				failed = true
			print("MOVES_MS ", NAMES[i], " all=", _stats(frames[i]), " updated=", _stats(updates[i]))
	room.queue_free()
	await process_frame
	await process_frame
	print("MUYE_HOST ", "INVALID" if failed else "OK")
	quit(int(failed))


func _start(slot: int) -> Vector3:
	return Vector3(-3.2, 0, -13.0 + (slot - (crew - 1) * 0.5) * 2.1)


func _place() -> void:
	for fighter in room.session.battle.fighters:
		fighter.relocate(_start(fighter.slot), 0)
		fighter.facing = Vector3.RIGHT
		room.actors[fighter.slot].snap()
	for foe: Node3D in targets:
		foe.global_position = targets[foe]
	room.camera.snap()


func _frame() -> void:
	var now := Time.get_ticks_usec()
	if tick >= 0 and measured:
		var ms := (now - previous) / 1000.0
		frames[mode].append(ms)
		if last_tick != tick:
			updates[mode].append(ms)
	elif tick >= 0 and not prefix.is_empty() and last_tick != tick:
		if root.get_texture().get_image().save_jpg("%s%s_%03d.jpg" % [prefix, NAMES[mode], tick], 0.97) != OK:
			failed = true
	previous = now
	last_tick = tick


func _stats(samples: Array) -> Dictionary:
	if samples.is_empty():
		failed = true
		return {}
	samples.sort()
	var n := samples.size()
	var total := 0.0
	var late := 0
	for ms: float in samples:
		total += ms
		late += int(ms > 1000.0 / 144.0)
	return {"n": n, "mean": total / n, "p50": samples[ceili(0.5 * n) - 1],
		"p95": samples[ceili(0.95 * n) - 1], "p99": samples[ceili(0.99 * n) - 1],
		"max": samples[-1], "over144": late}
