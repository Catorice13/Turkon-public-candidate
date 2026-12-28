extends SceneTree

const Kit = preload("../../../whitebox_room/tests/kit.gd")
var kit := Kit.new(self)


func _initialize() -> void:
	var path := "res://../production/events/food_slots/machine.gd"
	kit.expect(ResourceLoader.exists(path),"machine exists")
	if not kit.failures:
		_check(load(path))
	kit.finish("Food slots: odds")


func _check(m: Script) -> void:
	var expected := [[37,8,12,2,4,1,18,18],[30,13,14,2,4,1,18,18],
		[21,18,18,2,4,1,18,18],[0,18,80,2,0,0,0,0]]
	for i in 4:
		var counts := [0,0,0,0,0,0,0,0]
		for ticket in 100:
			counts[m.pick(i,ticket)] += 1
		kit.expect(counts == expected[i],"100 tickets, table %d: %s" % [i,counts])
	var device = m.new(21)
	var correct := true
	for result in 8:
		for i in 400:
			var row: Array = device.pattern(result,[0,2])
			var a: int = row[0]
			var same: bool = row.count(a) == 3
			match result:
				m.FOOD: correct = correct and same and a in [0,2]
				m.HEARTS: correct = correct and row.count(m.HEART) == 3
				m.JACKPOT: correct = correct and row.count(m.SEVEN) == 3
				m.BAD,m.GOOD: correct = correct and row.count(m.T) == 3
				m.PAIR_7: correct = correct and row.count(m.SEVEN) == 2
				m.PAIR_T: correct = correct and row.count(m.T) == 2
				m.MISS: correct = correct and not same and row.count(m.SEVEN) < 2 and row.count(m.T) < 2
	kit.expect(correct,"3,200 legal faces; excluded food never wins")
	var paid := 0
	var prizes := 0
	var packs := 0
	const TRIALS := 20000
	for seed_value in TRIALS:
		var d = m.new(seed_value)
		var menu := [0,1,2]
		var foods := 0
		for i in 5:
			if menu.is_empty():
				break
			paid += d.price()
			d.roll(menu)
			paid -= d.refund()
			if d.result == m.FOOD:
				foods += 1
				menu.erase(d.faces[0])
		prizes += int(d.won)
		packs += int(foods >= 2)
	var cost := float(paid)/TRIALS
	kit.expect(prizes == TRIALS,"fifth spin covers a dry run")
	kit.expect(absf(cost-12.12)<0.38,"mean five-spin net %.3f" % cost)
	kit.expect(absf(float(packs)/TRIALS-0.1101)<0.012,"two or more items: %.2f%%" % (100.0*packs/TRIALS))
