extends SceneTree

const Room = preload("../room.gd")
const Draw = Room.Draw
const Kit = preload("../../../whitebox_room/tests/kit.gd")
const Edge = preload("../../../whitebox_room/view/foe_edge.gd")
var kit := Kit.new(self)


func _initialize() -> void:
	await process_frame
	await _wait_for_party()
	for route in ["gifts","battle","elite"]:
		await _play(route)
	kit.finish("Giant bun")


func _wait_for_party() -> void:
	Room.override_route = "elite"
	var room := Room.new()
	room.live = false
	root.add_child(room)
	room.set_physics_process(false)
	var world := room.world
	var draw := world.draw
	room.devices.join(Room.Devices.Source.KEYBOARD_ARROWS)
	var a := world.fighters[0]
	var b := world.fighters[1]
	await physics_frame
	draw.hit(99)
	for i in Draw.REVEAL + Draw.PREPARE + Draw.CLOSEUP:
		room.step([kit.frame(),kit.frame()])
	var ashore := b.global_position
	a.relocate(Vector3.LEFT,0)
	for i in 420:
		room.step([kit.frame(),kit.frame()])
	kit.expect(draw.locked() and not room.flip.busy() and not world.below and world.foes.is_empty(), "no timeout or threat with only one of two in the pool")
	kit.expect(ashore.is_equal_approx(b.global_position) and room.devices.is_processing_unhandled_input(), "waiting leaves the other player ashore in control")
	b.relocate(Vector3.RIGHT,0)
	for i in Draw.STAND-1:
		room.step([kit.frame(),kit.frame()])
	kit.expect(draw.together == Draw.STAND-1 and not room.flip.busy(), "standing together can still be cancelled on the last step")
	b.relocate(Vector3.RIGHT*(Room.Encounter.POOL_RADIUS+0.05),0)
	room.step([kit.frame(),kit.frame()])
	kit.expect(draw.together == 0 and draw.waiting(), "stepping off the water cancels immediately")
	b.relocate(Vector3.RIGHT,0)
	for i in 10:
		room.step([kit.frame(),kit.frame()])
	room.devices.join(Room.Devices.Source.PAD,10)
	var late := world.fighters[2]
	var idle := [kit.frame(),kit.frame(),kit.frame()]
	for i in Draw.STAND:
		room.step(idle)
	kit.expect(draw.together == 0 and draw.waiting(), "new arrival ashore joins the vote")
	late.relocate(Vector3.LEFT*2.35,0)
	late.hurt(1e9,Vector3.ZERO,0.0,0.0,{})
	idle[0].interact_held = true
	for i in Draw.STAND+1:
		room.step(idle)
	kit.expect(a.rescue_target == late and draw.waiting() and draw.together == 0, "rescue in progress blocks departure")
	idle[0].interact_held = false
	late.revive(0.4,0)
	for i in Draw.STAND:
		room.step(idle)
	kit.expect(draw.waiting() and draw.together == 0, "revived player must step in too")
	late.relocate(Vector3.FORWARD,0)
	for i in Draw.STAND:
		room.step(idle)
	kit.expect(draw.phase == Draw.DIVE and room.flip.busy() and not room.devices.is_processing_unhandled_input(), "depart once and lock joins after consent")
	for i in 21:
		room.step(idle)
	kit.expect(a.position.is_equal_approx(Vector3.LEFT) and b.position.is_equal_approx(Vector3.RIGHT), "no visible slot swap as the party goes underwater")
	for i in 61:
		room.step(idle)
	kit.expect(draw.phase == Draw.FIGHT and world.below, "normal arrival after voluntary entry")
	draw.clear()
	for i in Draw.CLEAR+300:
		room.step(idle)
	kit.expect(draw.phase == Draw.HOME_POOL and draw.locked() and draw.paid == 0 and not room.flip.busy(), "no automatic return or reward after combat")
	for player in world.fighters:
		player.safe = 0
		player.hurt(1e9,Vector3.ZERO,0.0,0.0,{})
	for i in Draw.STAND+1:
		room.step(idle)
	kit.expect(world.living().is_empty() and draw.waiting() and not room.flip.busy(), "no empty party departure")
	room.queue_free()
	await process_frame


func _play(route: String) -> void:
	Room.override_route = route
	var room := Room.new()
	room.live = false
	root.add_child(room)
	room.set_physics_process(false)
	var world := room.world
	var draw := world.draw
	var f := world.fighters[0]
	if route == "battle":
		for i in 3:
			room.devices.join(Room.Devices.Source.PAD, 10+i)
		world.fighters[3].hurt(1e9, Vector3.FORWARD, 0.0, 0.0, {})
		world.fighters[3].position = Vector3(-world.half-1.5,0,0)
	await physics_frame
	kit.expect(draw.diameter >= 3.5 and draw.diameter <= 4.5 and is_equal_approx(world.half-draw.diameter*0.5,1.9), "diameter and clear ring")
	var edge := Edge.new()
	edge.present(world.idol)
	kit.expect(edge.current == Edge.NEAR, "white in range")
	world.knock({"owner":f,"by":&"trigger"})
	world.knock({"owner":null})
	kit.expect(draw.used == 0, "no indirect draw")
	var old_hit := {}
	var outbound := false
	var inbound := false
	var landings := 0
	var answers := 0
	var missed := false
	var windups := [false,false]
	var white_after := false
	var locked := Vector3.ZERO
	var frozen := false
	var first_hp: float = world.idol.hp
	var playable := 0
	var insert := 0
	var knock_tick := 0
	var prep_tick := 0
	var prep_ok := true
	var contacts: Array[int] = []
	room.flip.water_contact.connect(func(_at: Vector3): contacts.append(room.ticks))
	var falling := 0
	var wet := 0
	for tick in 2200:
		var frames := []
		for player in world.fighters:
			var input := room.pilot(player)
			if route == "battle" and draw.phase in [Draw.REVEALING, Draw.PREP]:
				input.move = Vector3.LEFT
				input.dodge = true
			frames.append(input)
		var was := draw.phase
		room.step(frames)
		if draw.phase == Draw.REVEALING and draw.age == 0:
			knock_tick = tick
			if old_hit.is_empty():
				for e in world.events:
					if e.kind == &"hit":
						old_hit = e
						break
				kit.expect(not old_hit.is_empty() and not old_hit.dealt and world.idol.hp == first_hp, "no weapon damage on event")
				kit.expect(draw.used == 1 and world.idol.position.is_zero_approx(), "one stick for simultaneous hits; no knockback")
			if route == "battle":
				kit.expect(draw.locked() and world.on_island(world.fighters[3].position), "pier locked and party pulled in on hit")
		if draw.phase == Draw.PREP:
			if draw.age == 0:
				prep_tick = tick
			playable += 1
			prep_ok = prep_ok and draw.locked() and not world.below and not room.flip.busy() and world.enemies_left() == 0 and room.devices.is_processing_unhandled_input()
		if draw.phase == Draw.CAMEO:
			insert += 1
		if draw.phase != was and was == Draw.REVEALING:
			kit.expect(tick-knock_tick == 210, "3.5 seconds from hit to outcome")
		if draw.phase == Draw.DIVE and was != Draw.DIVE:
			kit.expect(tick-prep_tick >= 300 and playable == 300 and prep_ok, "five playable seconds before gather")
			kit.expect(insert == (150 if route == "elite" else 0), "only elite has a separate insert")
		if draw.phase in [Draw.REVEALING, Draw.PREP] and route == "battle":
			for player in world.fighters:
				missed = missed or not world.on_island(player.position)
		if draw.phase == Draw.READY and was == Draw.PRIZE:
			world.knock(old_hit)
			kit.expect(draw.phase == Draw.READY, "old shot cannot draw after claim")
		if room.flip.stage == Room.Flip.Stage.TURN:
			outbound = outbound or room.weather.spin > 0.1 and draw.phase == Draw.DIVE
			inbound = inbound or room.weather.spin < -0.1 and draw.phase == Draw.RETURN
			if room.flip._sheet.visible:
				if room.flip._runoff.visible:
					wet += 1
				else:
					falling += 1
		if was in [Draw.DIVE,Draw.RETURN] and was != draw.phase:
			landings += 1
			kit.expect(falling >= 10 and wet >= 6 and contacts.size() == landings and room.ticks-contacts.back() == wet, "one overhead pour reaches the floor before the party")
			kit.expect(room.flip._sheet.visible and room.flip._runoff.visible and room.flip._runoff.material_override.get_shader_parameter("age") > 0.09, "runoff continues across relocation without restarting")
			falling = 0
			wet = 0
			var spots_ok := true
			for i in world.fighters.size():
				var at := Room.Encounter.entry() if world.below else Vector3.ZERO
				at += Room.Flip.ring_spot(i,world.fighters.size())
				spots_ok = spots_ok and at.distance_to(world.fighters[i].position) < 0.001
			kit.expect(spots_ok and not room.flip._glass.visible, "all slots land, screen refocused")
			kit.expect(world.foes.is_empty() and world.shots.is_empty(), "no active threats on landing")
		if route == "elite" and draw.phase == Draw.FIGHT and not world.foes.is_empty():
			var big := world.foes[0] as Room.Encounter.Champion
			edge.present(big)
			if big.run != null:
				var k := big.run.clock
				if k == 25:
					locked = big.landing
					windups[int(big.second)] = edge.current == Edge.WARNING
				if k == 52:
					kit.expect(locked.distance_to(big.position)<0.001, "telegraph matches actual impact")
					answers += 1
				if k > 54 and not Edge.dangerous(big):
					white_after = white_after or edge.current == Edge.NEAR
				if answers >= 2 and k > 54 and not frozen:
					big.freeze()
					kit.expect(big.frozen == 120 and big.run == null, "elite two-second freeze")
					frozen = true
		if draw.phase == Draw.DONE:
			break
		if draw.phase == Draw.FIGHT and draw.age == 60:
			kit.expect(not room.flip._sheet.visible and not room.flip._runoff.visible, "no water remaining during combat")
		if tick%40 == 0:
			await physics_frame
	if route == "battle":
		kit.expect(not missed and not world.fighters[3].alive(), "no dash escape; downed member preserved")
	if route == "elite":
		kit.expect(windups[0] and windups[1] and white_after and frozen, "two red windups and white recovery")
	if route != "gifts":
		kit.expect(landings == 2 and outbound and inbound and not world.below and not draw.locked(), "reverse trip then release")
	kit.expect(draw.phase == Draw.DONE and draw.paid == (3 if route == "gifts" else 1),route+" complete")
	room.queue_free()
	await process_frame
