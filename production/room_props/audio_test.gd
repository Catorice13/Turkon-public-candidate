extends SceneTree
## Run with --fixed-fps 60 --write-movie ... . WAVs and actual Godot mixing are required.
const Foley = preload("foley.gd")
const Battle = preload("res://combat/battle.gd")
const Camera = preload("res://players/party_camera.gd")

var failed := false
var sound := Foley.new()
var battle := Battle.new()
var camera := Camera.new()


func check(ok: bool, text: String) -> void:
	print("PASS " if ok else "FAIL ", text)
	failed = failed or not ok


func advance(count: int) -> void:
	for i in count:
		await physics_frame
		battle.ticks += 1
		sound.frame(battle)


func _initialize() -> void:
	await process_frame
	if DisplayServer.get_name() == "headless":
		printerr("Audio test requires a rendering driver.")
		quit(1)
		return
	var buses := AudioServer.bus_count
	root.add_child(camera)
	root.add_child(battle)
	battle.add_fighter(Battle.Fighter.new(), Vector3.ZERO)
	camera.members = battle.fighters
	camera.make_current()
	camera.advance(Battle.DT)
	sound.setup(battle, "morning" in OS.get_cmdline_user_args())
	await advance(4)
	for key in Foley.LIBRARY:
		check(sound._bank[key].size() == Foley.LIBRARY[key], "bank " + key)
	check(sound._focus == Vector3.ZERO, "single listener at fighter")
	check(AudioServer.bus_count == buses + 3 and AudioServer.get_bus_send(
		AudioServer.get_bus_index(sound._combat_bus)) == sound._bus, "combat into shared room reverb")
	var output := AudioServer.get_bus_index(sound._output_bus)
	check(AudioServer.get_bus_send(AudioServer.get_bus_index(sound._bus)) == sound._output_bus
		and AudioServer.get_bus_send(output) == &"Master" and AudioServer.get_bus_effect_count(output) == 1
		and AudioServer.get_bus_effect(output, 0) is AudioEffectHardLimiter, "dry return only limits peaks")
	var here := Vector3.ZERO
	check(sound.play("ceramic",here,-15.0), "first event")
	await advance(2)
	check(not sound.play("ceramic",here,-15.0), "reject within 50 ms")
	for i in 3:
		await advance(1 if i == 0 else 3)
		check(sound.play("ceramic",here,-15.0), "accept after 50 ms")
	await advance(3)
	check(not sound.play("ceramic",here,-15.0), "fifth voice suppressed")
	check(sound.play("skill",here,-9.0), "other key still available")
	await advance(2)
	check(sound._duck == Foley.DUCK_DB and sound._voices[0].player.volume_db < -18.0
		and is_equal_approx(sound._voices[4].player.volume_db,-9.0), "duck ordinary, protect priority")
	await advance(85)
	check(sound._duck == 0.0, "smooth recovery")
	sound.reset()
	await advance(15)
	print("START frame ",Engine.get_frames_drawn())
	for material in ["", "wood", "ceramic"]:
		for i in 4:
			sound.foot(here, 0.95, 0, material)
			var v = sound._voices[0]
			print("STEP ",material," gain ",v.player.volume_db," pitch ",v.player.pitch_scale)
			check(is_equal_approx(v.player.volume_db, Foley.STEP_DB + (0.0 if material == "" else 1.0)),
				"step level " + material)
			await advance(30)
	for side: float in [-1.0,1.0]:
		var pos := camera.global_basis.x * side * 3.6
		sound.play("ceramic",pos,-5.0)
		var voice := sound._voices[0].player
		check((voice.position.x - root.get_visible_rect().size.x*0.5)*side > 0.0, "pan follows screen")
		check(voice.volume_db < -7.0, "distance attenuation")
		await advance(90)
	battle.add_fighter(Battle.Fighter.new(), Vector3(4,0,2))
	camera.advance(Battle.DT)
	await advance(1)
	var center := camera.ground_point(root.get_visible_rect().size * 0.5)
	check(sound._focus.is_equal_approx(center), "multiplayer screen center")
	sound.play("wood",center,-5.0)
	await advance(90)
	print("END frame ",Engine.get_frames_drawn())
	sound.reset()
	await check_dry(center)
	await check_feedback()
	battle.queue_free()
	for i in 6:
		await process_frame
	check(AudioServer.bus_count == buses, "room bus removed")
	quit(int(failed))


func check_dry(center: Vector3) -> void:
	await advance(45)
	print("DRY frame ", Engine.get_frames_drawn())
	for label in ["dodge", "perfect", "cut", "reflect"]:
		var at := center if label == "dodge" else center + sound._right * 6.0
		var db := Foley.DODGE_DB if label == "dodge" else Foley.PERFECT_DB
		check(sound.play(label, at, db, 1.0, 1.0 if label == "dodge" else 0.0), "play " + label)
		var player = sound._voices[0].player
		check(player.bus == sound._output_bus and is_equal_approx(player.volume_db, db), "dry " + label)
		var middle := root.get_visible_rect().size.x * 0.5
		var before: float = player.position.x
		await advance(11)
		if label == "dodge":
			check(before < middle and player.position.x > middle, "flyby crosses listener")
			check(sound._duck == 0.0 and sound._emphasis_until == -1, "ordinary dodge never ducks")
		else:
			check(before > middle and is_equal_approx(before, player.position.x), "shared screen side " + label)
		await advance(49)
	print("DRY_END frame ", Engine.get_frames_drawn())
	sound.reset()


func check_feedback() -> void:
	await advance(1)
	var fighter := battle.fighters[0]
	var here := fighter.global_position
	var hit := {"kind": &"hit", "target": fighter, "at": here, "dealt": false, "lost": 0.0}
	battle.events.assign([hit])
	await advance(1)
	check(sound._last.is_empty(), "immune contact stays silent")
	hit.dealt = true
	await advance(1)
	check(sound._last.has("hit") and not sound._last.has("wound"), "shield is not HP loss")
	hit.lost = 7.0
	await advance(1)
	check(sound._last.has("wound"), "HP damage triggers wound")
	battle.events.clear()
	sound.reset()
	await advance(1)
	for i in 4:
		for key in ["ceramic", "wood", "furniture", "board", "shards"]:
			sound.play(key, here, -22.0)
		await advance(3)
	check(sound._voices.all(func(v): return v.player.playing and v.player.bus == sound._bus), "pool full of scenery")
	check(not sound.play("dodge", here, Foley.DODGE_DB), "ordinary dodge cannot preempt")
	check(sound.play("perfect", here, Foley.PERFECT_DB), "perfect takes priority over a saturated pool")
	await advance(2)
	check(sound._duck == Foley.DUCK_DB and sound._voices.any(func(v):
		return v.key == "perfect" and v.player.playing and v.player.bus == sound._output_bus),
		"brief emphasis on dry perfect")
	await advance(25)
	check(sound._duck == 0.0, "background recovers after confirmation")
	sound.reset()
	check(sound._duck == 0.0 and sound._contacts.is_empty() and sound._last.is_empty(), "clear on restart")
