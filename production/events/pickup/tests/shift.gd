extends SceneTree
const Kit = preload("../../../whitebox_room/tests/kit.gd")
const W = preload("../service.gd")
const Pilot = preload("pilot.gd")
var kit := Kit.new(self)
var reaction := 30
var jitter := 0
var full := 0
var points := 0
var prizes := 0


func _initialize() -> void:
	await process_frame
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("jitter="):
			jitter = int(arg.trim_prefix("jitter="))
		if arg.begins_with("reaction="):
			reaction = int(arg.trim_prefix("reaction="))
	for seats in [1,2,3,4]:
		var runs := 0
		var perfect := 0
		full = 0
		points = 0
		prizes = 0
		for variant in (range(6) if seats == 1 else range(2,8)):
			for order in 3:
				var pivot := 2+int(seats > 1)
				var card := W.Card.new(seats,variant,order,pivot)
				for choice in (2 if card.reverses() else 1):
					runs += 1
					if await run(W.Card.new(seats,variant,order,pivot+choice)):
						perfect += 1
		print(seats,"P first pass ",perfect,"/",runs," reaction=",reaction," jitter=",jitter,
				" full=",full," prizes=",prizes," avg=",snappedf(float(points)/runs,0.01))
	kit.finish("Pickup input")


func run(card: W.Card) -> bool:
	var w := W.new()
	root.add_child(w)
	w.setup(card)
	for slot in card.seats:
		var f := W.Fighter.new()
		f.setup(slot,Kit.BODY,Kit.WeaponInstance.new(Kit.BAGUETTE))
		w.add_fighter(f,W.point((slot-(card.seats-1)*0.5)*1.28,5.63))
		f.facing = W.PartyFrame.ahead()
		f.aim = f.facing
	await physics_frame
	var pilot := Pilot.new()
	pilot.reaction = reaction
	pilot.jitter = jitter
	pilot.rng.seed = card.seats*1000000+card.variant*100000+card.menu*10000+card.turn_at
	var returns := []
	var claims := 0
	var wrong := 0
	var bonus := -1
	var turn := 0
	var players := {}
	for t in 3800:
		var frames := w.fighters.map(func(f): return pilot.input(w,f))
		w.step(frames)
		for e in w.events:
			match e.kind:
				&"again": returns.append(e.id)
				&"claimed":
					claims += 1
					bonus = e.bonus
				&"reverse": turn += 1
				&"wrong": wrong += 1
				&"push": players[e.slot] = true
		if w.phase == W.TAKEN or w.phase == W.RESULT and w.tier() == 0:
			break
	var perfect := w.score == card.total and returns.is_empty() and not wrong
	points += w.score
	full += int(w.score == card.total)
	prizes += claims
	if not perfect and jitter == 0:
		print("gap ",card.seats,"P variant=",card.variant," menu=",card.menu," switch=",card.turn_at,
				" score=",w.score," returns=",returns," wrong=",wrong)
	if jitter == 0:
		kit.expect(perfect,"perfect first pass")
		kit.expect(players.size() == card.seats,"everyone participated")
		kit.expect(bonus == [0,1,1,2][card.mode],"correct bonus")
	kit.expect(turn == int(card.reverses()),"right switch count")
	kit.expect(w.phase in [W.TAKEN,W.RESULT] and claims == int(w.tier() > 0),"one receipt if eligible")
	w.queue_free()
	await process_frame
	return perfect
