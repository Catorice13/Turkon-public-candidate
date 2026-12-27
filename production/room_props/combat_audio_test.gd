extends SceneTree
## Repeatable listening takes. Only pilot inputs and fixtures; Battle decides every result.
const Kit = preload("../whitebox_room/tests/kit.gd")
const ORIGIN := Vector3(-2, 0, -27)
const WAY := Vector3.RIGHT

class Pilot:
	extends "../whitebox_room/pilot.gd"
	var input := InputFrame.new()

	func drive(_s: Session, _f: Fighter, _t: int) -> InputFrame:
		return input

var pilot := Pilot.new()
var place: Node3D
var kit := Kit.new(self)
var battle: Kit.Battle
var fighter: Kit.Fighter


func _initialize() -> void:
	await process_frame
	place = load("res://../production/morning_room/room.tscn").instantiate()
	place.live = false
	place.crossing.least_seconds = 0.0
	root.add_child(place)
	place.set_physics_process(false)
	while place.crossing.busy or not place.curtain.opened():
		await process_frame
	# Movie Maker writes 800 samples/frame. Align to 512-sample mixer blocks
	# despite variable loading times so repeated takes can be compared directly.
	if DisplayServer.get_name() != "headless":
		for i in 16:
			if Engine.get_frames_drawn() % 16 == 0:
				break
			await process_frame
	place.hud.help_shown = false
	place.pilots.assign([pilot])
	battle = place.session.battle
	fighter = battle.fighters[0]
	for room in place.session.rooms:
		room.phase = room.Phase.CLEARED
	battle.triggers.hold(0, Kit.Items.LID)
	for label in ["sweep", "corn", "hurt", "dodge", "perfect", "cut", "reflect", "wind", "thread"]:
		await take(label)
	battle.clear_foes()
	for i in 8:
		await process_frame
	kit.finish("combat audio")


func take(label: String) -> void:
	for foe in place.foe_views.keys():
		place._drop(foe)
	battle.clear_foes()
	fighter.relocate(ORIGIN, 0)
	fighter.facing = WAY
	place._swap_weapon(1 if label == "corn" else 0)
	if label == "thread":
		place._dress(0, place.ActorView.Look.WEAVER)
	place.hud.say("")
	place.actors[0].snap()
	place.camera.snap()
	if label in ["sweep", "corn"]:
		var bun := battle.add_foe(Kit.BUN, ORIGIN + WAY * (2.9 if label == "corn" else 1.4))
		bun.state = bun.State.ROAM
		bun.rest = 1000
		bun.hp = 200
	for i in 30:
		await physics_frame
		pilot.input = kit.frame(Vector3.ZERO, WAY)
		place.advance()
	print("TAKE ", label, " ", Engine.get_frames_drawn())
	var results: Array[StringName] = []
	var audio: Array[String] = []
	var sound = place.scenery._breaks._foley
	for t in (150 if label == "sweep" else 90):
		await physics_frame
		var input := kit.frame(Vector3.ZERO, WAY)
		if t == 12 and label in ["hurt", "perfect", "cut", "reflect"]:
			var big := label == "reflect"
			var shot = Kit.JIAO.attacks[int(big)].strikes[0].shot
			battle._launch(shot, &"foes", ORIGIN + WAY * (2.9 if big else 2.4), -WAY)
			if big:
				fighter.weapon.idle_ticks = 0
				fighter.weapon.combo_index = 3
		input.dodge = t == 25 and label in ["perfect", "dodge"]
		input.attack = (label == "sweep" and t in [14,26,44,72]) or (
			t == 14 and label in ["cut", "reflect", "corn", "wind", "thread"])
		pilot.input = input
		place.advance()
		for key: String in sound._last:
			if sound._last[key] == battle.ticks and key not in sound.SCENE:
				audio.append(key)
		for e in battle.events:
			if e.kind == &"hit" and e.dealt:
				results.append(&"hurt" if e.target == fighter else &"hit")
			elif e.kind in [&"cut", &"reflect", &"perfect_dodge", &"dodge", &"commit", &"fire"]:
				results.append(e.kind)
			else:
				continue
			if e.kind in [&"dodge", &"perfect_dodge"] and DisplayServer.get_name() != "headless":
				var cue := "dodge" if e.kind == &"dodge" else "perfect"
				kit.expect(sound._last.get(cue) == battle.ticks, cue + " starts on event")
			print("EVENT ", label, " ", t, " ", results.back())
	print("END ", label, " ", Engine.get_frames_drawn())
	if DisplayServer.get_name() != "headless":
		var expected := {
			"sweep": ["gust", "crust", "gust", "crust", "gust", "thrust", "thrust", "gust", "smash"],
			"corn": ["launch", "kernel", "launch", "kernel", "launch", "kernel"],
			"hurt": ["wound"], "dodge": ["dodge"], "perfect": ["dodge", "perfect"],
			"cut": ["gust", "cut"], "reflect": ["gust", "reflect"], "wind": ["gust"], "thread": ["swing"],
		}
		kit.expect(audio == expected[label], "%s audio %s" % [label, audio])
	match label:
		"sweep": kit.expect(results.count(&"hit") == 5, "five contacts including double thrust")
		"corn": kit.expect(results.has(&"fire") and results.has(&"hit"), "kernel landed")
		"perfect": kit.expect(results.count(&"perfect_dodge") == 1 and not results.has(&"hurt"), label)
		"cut", "reflect", "hurt": kit.expect(results.count(StringName(label)) == 1, label)
		"dodge": kit.expect(results == [&"dodge"], "no false perfect dodge")
		_: kit.expect(results == [&"commit"], "empty swing " + label)
