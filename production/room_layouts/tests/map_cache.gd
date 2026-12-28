extends SceneTree
## Windowed: compare the same map states against a baseline from the old renderer.
const Kit = preload("../../dungeon_floor/tests/kit.gd")
const MiniMap = preload("../../dungeon_floor/view/mini_map.gd")
const Hud = preload("../../whitebox_room/view/hud.gd")
var kit := Kit.new(self)
var map := MiniMap.new()
var prefix := ""
var record := false
var plans := 0
var pins := 0


func _initialize() -> void:
	await process_frame
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			prefix = arg.trim_prefix("out=")
		if arg == "record":
			record = true
	var session := kit.dungeon([Kit.BAGUETTE, Kit.CORN, Kit.CORN, Kit.BAGUETTE], 21)
	var panel := Control.new()
	root.add_child(panel)
	panel.size = Vector2(1280, 720)
	map.session = session
	map.tints = Hud.COLORS.duplicate()
	if not record:
		var ink: Node2D = map.get("_ink")
		var markers: Node2D = map.get("_pins")
		ink.draw.connect(func(): plans += 1)
		markers.draw.connect(func(): pins += 1)
	panel.add_child(map)
	await _sample("start")
	for i in session.world.plan.rooms.size():
		session.seen_rooms[i] = true
	var secret := session.world.plan.secret().index
	await _sample("explored")
	kit.expect(secret not in map.drawn_links, "Secret remains hidden")
	var before := Vector2i(plans, pins)
	for i in 3:
		await RenderingServer.frame_post_draw
	if not record:
		kit.expect(before.x > 0 and before.y > 0 and Vector2i(plans, pins) == before, "Stationary map retains both layers")
	for fighter in session.battle.fighters:
		fighter.global_position += Vector3(1.234, 0, -2.54) * (fighter.slot+1)
	await _sample("move")
	if not record:
		kit.expect(plans == before.x and pins == before.y+1, "Movement only redraws markers and names")
	map.large = true
	await _sample("large")
	session.world.open_secret()
	await _sample("secret")
	kit.expect(secret in map.drawn_links, "Stationary party discovers secret")
	var hero := session.battle.fighters[1]
	hero.safe = 0
	hero.hurt(9999.0, Vector3.FORWARD, 0.0, 0.0, {})
	kit.expect(not hero.alive(), "Downed player fixture")
	map.tints[2] = Color.FUCHSIA
	await _sample("down")
	panel.size = Vector2(1060, 608)
	await _sample("resize")
	kit.expect(map.size.is_equal_approx(panel.size * 0.72), "Large map follows parent")
	session.restart()
	await _sample("reset")
	kit.expect(secret not in map.drawn_links and map.drawn_rooms.size() == session.known_rooms().size(), "Restart forgets exploration")
	var old := session.world
	session.leave()
	old.free()
	await _sample("empty")
	kit.expect(map.drawn_links.is_empty() and map.drawn_rooms.is_empty(), "Floor detached")
	session.enter(kit.world(43, session))
	map.large = false
	await _sample("next")
	kit.expect(map.drawn_rooms.size() == session.known_rooms().size(), "New floor")
	panel.free()
	kit.close(session)
	await process_frame
	kit.finish("Map")


func _sample(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	if prefix.is_empty():
		return
	var current := root.get_texture().get_image()
	var path := prefix + "_" + label + ".png"
	if record:
		kit.expect(current.save_png(path) == OK, "Recorded " + label)
		return
	var original := Image.load_from_file(path)
	if original == null or original.get_size() != current.get_size():
		kit.expect(false, "Missing or incompatible baseline " + label)
		return
	original.convert(current.get_format())
	var changes := 0
	if original.get_data() != current.get_data():
		for y in current.get_height():
			for x in current.get_width():
				changes += int(original.get_pixel(x,y) != current.get_pixel(x,y))
	kit.expect(changes == 0, "%s: changed pixels = %d" % [label, changes])
