extends SceneTree
const Kit = preload("../../../whitebox_room/tests/kit.gd")
const Room = preload("../service.gd")
var kit := Kit.new(self)


func room(seats := 1, ranged := false, variant := 0, change := 3) -> Room:
	var w := Room.new()
	root.add_child(w)
	w.setup(Room.Card.new(seats,variant,0,change))
	for slot in seats:
		var f := Room.Fighter.new()
		f.setup(slot,Kit.BODY,Kit.WeaponInstance.new(Kit.CORN if ranged else Kit.BAGUETTE))
		w.add_fighter(f,Room.point(0,Room.PAD))
		f.facing = Room.PartyFrame.ahead()
		f.aim = f.facing
	return w


func _initialize() -> void:
	await process_frame
	check_draws()
	check_menus()
	var w := room(4,false,2)
	await physics_frame
	w.fighters[3].relocate(Room.point(5,4),0)
	for t in 112:
		w.step([])
	kit.expect(w.phase == Room.WAIT,"can't take a distant teammate into the event")
	w.fighters[3].relocate(Room.point(0,Room.PAD),0)
	for t in 89:
		w.step([])
	kit.expect(w.phase == Room.WAIT,"full group hold")
	w.step([])
	kit.expect(w.phase == Room.RUN,"party start")
	while w.phase == Room.RUN and w.ticks < 3400:
		w.step([])
	kit.expect(w.phase == Room.RESULT and w.score == 0 and w.tier() == 0,"idle ends, no prize")
	kit.expect(w.dishes.all(func(d): return d.laps == 2),"each gets exactly one return")
	kit.expect(w.fighters.all(func(f): return f.hp == 100 and f.gold == 0),"no lost money or health")
	w.queue_free()
	for count in 9:
		var game := room()
		await physics_frame
		game.step([])
		kit.expect(game.phase == Room.RUN,"solo bell")
		var actions := 0
		var results := 0
		while game.phase == Room.RUN and game.ticks < 2400:
			for d in game.dishes:
				if d.state != Room.BELT or d.laps != 0:
					continue
				var gate: int = d.food if d.id < count else (d.food+1)%3
				if absf(d.pos.x-game.card.window_x(gate)) < 0.01 and absf(d.pos.y) < 0.01:
					kit.expect(game.push(d,0,d.id+100),"in lane")
					kit.expect(not game.push(d,0,d.id+1010),"second player can't steal a plate")
					actions += 1
			game.step([])
			results += game.events.filter(func(e): return e.kind == &"result").size()
		kit.expect(actions == 8 and results == 1,"one outcome per order")
		kit.expect(game.score == count and game.tier() == [0,0,0,1,1,1,2,2,3][count],"best tier only: %d" % count)
		kit.expect(game.dishes.all(func(d): return d.state == Room.DONE),"no return left on the pass")
		for t in 90:
			game.step([])
		var tap := kit.frame()
		tap.interact_held = true
		game.step([tap])
		kit.expect(game.events.filter(func(e): return e.kind == &"claimed").size() == int(count >= 3),"one receipt at most")
		game.step([])
		game.step([tap])
		kit.expect(not game.events.any(func(e): return e.kind == &"claimed"),"no repeat")
		game.queue_free()
	for ranged in [false,true]:
		await real_strike(ranged)
	await second_pass()
	for variant in range(2,8):
		await rotation(variant)
	await decoys()
	kit.finish("Pickup counter")


func check_draws() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12567
	for seats in [1,2,3,4]:
		var variants := {}
		var counts := [0,0,0,0]
		var repeat := false
		var last := -1
		for i in 5000:
			var card := Room.Card.draw(seats,rng,last)
			repeat = repeat or last == card.variant
			counts[card.mode] += 1
			variants[card.variant] = true
			last = card.variant
		print(seats,"P draws ",counts)
		var expected := [60,22,18,0] if seats == 1 else [0,42,34,24]
		kit.expect(not repeat and variants.size() == 6,"direction and mode rotate")
		for mode in expected.size():
			var target: int = 50*expected[mode]
			kit.expect(counts[mode] == 0 if target == 0 else absi(counts[mode]-target) < 150,
					"%dP mode %d draw frequency" % [seats,mode])


func check_menus() -> void:
	var base := Room.Card.new(2,2,0,3)
	for n in 13:
		kit.expect(base.tier(n) == [0,0,0,0,0,1,1,1,1,2,2,2,3][n],"party tier %d" % n)
	for seats in [2,3,4]:
		for menu in 3:
			for pivot in [3,4]:
				var card := Room.Card.new(seats,7,menu,pivot)
				var early := []
				var spread := true
				for i in card.times.size():
					if card.waves[i] < 3 and card.food[i] < card.ports:
						early.append(card.food[i])
					if i > 0 and card.times[i]-card.times[i-1] < Room.SPACE:
						spread = false
				for gate in card.ports:
					spread = spread and early.count(gate) == 1 and card.food.count(gate) == 3
				kit.expect(spread and card.food.count(4) == 1 and card.food.count(5) == 1,"balanced counter with two extra samples")


func rotation(variant: int) -> void:
	var w := room(2,false,variant)
	await physics_frame
	var sizes := [0,0,0,0,0,0]
	for d in w.dishes:
		if not d.fake:
			sizes[d.wave] += 1
	kit.expect(w.card.ports == 4 and sizes == [1,1,2,2,3,3],"twelve real plates")
	var turns := 0
	var direction := w.direction
	var spacing := true
	var movement := true
	var returns := 0
	var previous := {}
	for i in 3700:
		w.step([])
		if w.direction != direction:
			turns += 1
			direction = w.direction
		for e in w.events:
			if e.kind == &"again":
				returns += 1
		for d in w.dishes:
			if d.state != Room.BELT:
				continue
			if d.pos.y == 0 and d.progress > Room.BEND:
				movement = movement and signf(d.pos.x-previous[d.id]) == direction
			previous[d.id] = d.pos.x
			for o in w.dishes:
				if o.id > d.id and o.state == Room.BELT and d.pos.distance_to(o.pos) < 1.15:
					spacing = false
		if w.phase == Room.RESULT:
			break
	kit.expect(w.phase == Room.RESULT and returns == 12 and w.score == 0,"one extra lap per real plate")
	kit.expect(turns == int(w.card.reverses()) and movement,"belt and trays reverse together")
	kit.expect(spacing,"returning dishes clear new waves")
	kit.expect(w.dishes.all(func(d): return not d.fake or d.laps == 1),"ignored fakes leave quietly")
	w.queue_free()


func decoys() -> void:
	var w := room(2,false,7)
	await physics_frame
	var rejects := 0
	for i in 3500:
		for d in w.dishes:
			if d.state == Room.BELT and d.pos.y == 0 and absf(d.pos.x-w.card.window_x(0 if d.fake else d.food)) < 0.02:
				w.push(d,0,d.id+1)
		w.step([])
		for e in w.events:
			if e.kind == &"reject":
				rejects += 1
		if w.phase == Room.RESULT:
			break
	kit.expect(rejects == 2 and w.score == 12 and w.tier() == 3,"fake never counts as a real dish")
	kit.expect(w.bonus() == 0 and w.fighters[0].gold == 0,"lost bonus only, never deduct real gold")
	w.queue_free()


func real_strike(ranged: bool) -> void:
	var w := room(2,ranged,2)
	await physics_frame
	for t in 90:
		w.step([])
	var d = w.dishes[0]
	var x := w.card.window_x(d.food)
	for f in w.fighters:
		f.relocate(Room.point(x,3.9 if ranged else 1.55),0)
	for t in 400:
		var cmd := kit.frame(Vector3.ZERO,Room.PartyFrame.ahead())
		cmd.attack = d.state == Room.BELT and d.pos.y == 0 and absf(d.pos.x-x+(0.9 if ranged else 0.5)) < 0.02
		w.step([cmd,cmd])
		if w.score > 0:
			break
	kit.expect(w.score == 1 and d.slot == 0,"same-tick %s resolved once" % ("corn" if ranged else "swing"))
	kit.expect(w.foes.is_empty() and w.fighters.all(func(f): return f.weapon.actions_committed == 1),"no combat target or fake action")
	w.queue_free()


func second_pass() -> void:
	var w := room()
	await physics_frame
	w.step([])
	var d := w.dishes[0]
	var x := w.card.window_x(d.food)
	var f := w.fighters[0]
	var committed := -1
	f.relocate(Room.point(x,1.55),0)
	for t in 960:
		var cmd := kit.frame(Vector3.ZERO,Room.PartyFrame.ahead())
		cmd.attack = d.laps == 1 and d.state == Room.BELT and d.pos.y == 0 and absf(d.pos.x-x+0.5) < 0.02
		w.step([cmd])
		for e in w.events:
			if e.kind == &"commit":
				committed = e.run.id
		if w.score == 1:
			break
	kit.expect(d.laps == 1 and d.correct and f.weapon.actions_committed == 1,"real second lap catch")
	var other := w.dishes[5]
	for t in 140:
		if other.state == Room.BELT and other.pos.y == 0 and absf(other.pos.x) < 0.01:
			break
		w.step([])
	kit.expect(other.state == Room.BELT and absf(other.pos.x) < 0.01,"second tray reaches open gate")
	kit.expect(committed > 0 and not w.push(other,0,committed),"one action cannot divert two trays")
	kit.expect(w.push(other,0,committed+1),"fresh action still works")
	w.queue_free()
