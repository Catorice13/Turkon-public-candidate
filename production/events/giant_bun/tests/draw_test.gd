extends SceneTree

const Draw = preload("../draw.gd")
var failures := 0


func check(condition: bool, reason: String) -> void:
	if not condition:
		failures += 1
		push_error(reason)


func _init() -> void:
	check(Draw.REVEAL >= 180, "rebound and thought must finish before dispensing")
	for index in 3:
		var counts := [0, 0, 0, 0]
		for roll in 100:
			counts[Draw.result(index, roll)] += 1
		check(counts == [[70,19,10,1], [54,25,20,1], [45,39,15,1]][index], "distribution")
	var run := Draw.new(22)
	for index in 3:
		check(run.hit(75), "fresh attack")
		check(not run.hit(99) and run.used == index + 1, "same tick collision")
		check(run.finale() == (index == 2), "third ink")
		for i in Draw.REVEAL:
			check(not run.take(), "early claim")
			run.step()
		check(not run.take() and not run.hit(0), "opening a chest is not claiming")
		check(run.take() and not run.take(), "single receipt")
	check(not run.hit(0) and run.paid == 3, "no fourth draw")
	for roll in [95, 99]:
		var battle := Draw.new(93)
		check(battle.hit(roll) and battle.locked(), "instant lock")
		for i in Draw.REVEAL:
			battle.step()
		var ready_ticks := 0
		while not battle.waiting() and ready_ticks < 600:
			check(battle.locked() and not battle.hit(0) and not battle.take(), "no reroll in preparation")
			battle.step()
			ready_ticks += 1
		check(ready_ticks >= 300, "at least five seconds after the reveal, before the flip")
		check(roll != 99 or ready_ticks > 300, "elite cameo is extra")
		_wait(battle,Draw.POOL)
		check(battle.phase == Draw.DIVE and not battle.take(), "no premature reward")
		battle.arrive()
		check(battle.phase == Draw.FIGHT and battle.locked(), "arena")
		battle.clear()
		check(battle.finale() == (roll == 99), "elite payoff")
		for i in Draw.CLEAR:
			battle.step()
		_wait(battle,Draw.HOME_POOL)
		check(battle.phase == Draw.RETURN and battle.locked(), "return is locked")
		battle.arrive()
		check(not battle.locked() and battle.take(), "home claim")
		check(not battle.hit(0) and not battle.take(), "no replay")
	print("giant bun: draw failures = ", failures)
	quit(int(failures > 0))


func _wait(battle: Draw, phase: int) -> void:
	for i in 1800:
		battle.step()
		battle.gather(false)
	battle.arrive()
	check(battle.phase == phase and battle.locked() and not battle.hit(99) and not battle.take(), "timer cannot depart, unlock or pay")
	for i in Draw.STAND - 1:
		battle.gather(true)
	battle.gather(false)
	for i in Draw.STAND - 1:
		battle.gather(true)
	check(battle.phase == phase, "leaving before departure cancels the hold")
	battle.gather(true)
