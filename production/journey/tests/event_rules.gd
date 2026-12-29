extends SceneTree
const Kit = preload("../../whitebox_room/tests/kit.gd")
const Tide = preload("../../events/mirror_tide/tide.gd")
const Slots = preload("../../events/food_slots/encounter.gd")
const Bun = preload("../../events/giant_bun/encounter.gd")
const Pickup = preload("../../events/pickup/service.gd")
const Sauces = preload("res://combat/content/sauces/all.gd")
var kit := Kit.new(self)


func _initialize() -> void:
	# move_and_slide uses the render delta outside a physics frame.
	await physics_frame
	var tide := Tide.new()
	root.add_child(tide)
	tide.setup(Tide.CATCH, 1, 0)
	var hero := Kit.Fighter.new()
	hero.setup(0, Kit.BODY, Kit.WeaponInstance.new(Kit.CORN))
	tide.add_fighter(hero, Vector3.ZERO)
	for i in 90:
		tide.step([])
	var aim := Tide.point(tide.hunt.target).normalized()
	hero.facing = aim
	for i in 200:
		var cmd := kit.frame(Vector3.ZERO, aim)
		cmd.attack = tide.hunt.elapsed() == Tide.Chase.RISE
		tide.step([cmd])
	kit.expect(tide.hunt.score == 1, "一次主动玉米射击能敲中真笼，且不重复加分")
	tide.free()
	_projectiles()
	for weapon in [Kit.CORN, Kit.BAGUETTE]:
		_trays(weapon)
		_draws(weapon)
		for sauce in Sauces.ALL:
			_basket(weapon, sauce)
			if sauce.id == &"cola":
				_basket(weapon, sauce, true)
	var machine := Slots.new()
	root.add_child(machine)
	machine.trial = true
	machine.setup(313128)
	hero = _add(machine, Kit.BAGUETTE, Slots.spawn(0))
	var paid := {}
	var valid := true
	for i in 1800:
		var cmd := kit.frame()
		if not machine.near(hero):
			cmd.move = hero.position.direction_to(Slots.spawn(0))
		cmd.interact_held = i % 4 == 0
		machine.step([cmd])
		for e in machine.events:
			if e.kind == &"claimed":
				valid = valid and not paid.has(e.pull) and e.pull == machine.m.used
				paid[e.pull] = e.result
	kit.expect(valid and not paid.is_empty(), "占位奖按抽次只记一次")
	kit.expect(machine.m.used == 5 and machine.closed(), "零余额也能完成五次，不能抽第六次")
	kit.expect(hero.gold == 0 and machine.pets.is_empty() and machine.drinks[0] == 0 and
			machine.triggers.holdings(0).is_empty(), "占位奖不增减钱、饮品、伙伴或持有物")
	machine.free()
	kit.finish("事件与便当")


func _add(room: Node, weapon: Resource, at: Vector3) -> Kit.Fighter:
	var hero := Kit.Fighter.new()
	hero.setup(0, Kit.BODY, Kit.WeaponInstance.new(weapon))
	room.add_fighter(hero, at)
	hero.facing = Kit.PartyFrame.ahead()
	hero.aim = hero.facing
	return hero


func _basket(weapon: Resource, sauce: Resource, full := false) -> void:
	var t := Tide.new()
	root.add_child(t)
	t.setup(Tide.CATCH, 1, 0)
	var f := _add(t, weapon, Vector3.ZERO)
	var ok := t.battle.pantry.fit(f, [sauce]).is_empty()
	for i in 320:
		if t.hunt.open():
			break
		t.step([])
	if full:
		var streak := t.battle._reporter.hits_of(0, f.weapon.id)
		streak.add(t.ticks)
		streak.landed = 6
	f.relocate(Tide.point(t.hunt.pos) - f.facing * (4.3 if full else 1.62), 0)
	var beam := false
	for i in 68:
		var frame := kit.frame(Vector3.ZERO, Kit.PartyFrame.ahead())
		frame.attack = i == 0
		t.step([frame])
		beam = beam or not t.battle.beams.is_empty()
	kit.expect(ok and beam == full and t.hunt.score == 1 and t.hunt.spent.size() == 1,
			"%s · %s 直击只计一次" % [weapon.label, "满层光束" if full else sauce.label])
	t.free()


func _projectiles() -> void:
	var t := Tide.new()
	root.add_child(t)
	t.setup(Tide.CATCH, 1, 0)
	var f := _add(t, Kit.CORN, Vector3.ZERO)
	for i in 320:
		if t.hunt.open():
			break
		t.step([])
	for i in 16:
		var cmd := kit.frame(Vector3.ZERO, Kit.PartyFrame.ahead())
		cmd.attack = i == 0
		t.step([cmd])
		if not t.shots.is_empty():
			break
	var first := t.shots[0]
	var child := Kit.Battle.Shot.new(first.def)
	child.team = &"crew"
	t.battle._inherit(child, first)
	child.at = Tide.point(t.hunt.pos)
	child.flight = first.flight
	t.shots.append(child)
	kit.expect(t.direct_shot(first) and not t.direct_shot(child), "分裂弹即使继承同一次武器账本，也不属于原弹")
	first.at = child.at
	first.returned = true
	t.before_shots()
	kit.expect(t.hunt.score == 0 and not t.direct_shot(first), "反弹与分裂弹穿过真笼均不计分")
	first.returned = false
	first.cause = Kit.Battle.Firing.new(null, null, false, false)
	t.before_shots()
	kit.expect(t.hunt.score == 0 and not t.direct_shot(first), "道具触发不可代敲")
	first.cause = null
	t.forget_attacks()
	t.before_shots()
	kit.expect(t.hunt.score == 0 and not t.direct_shot(first), "失效窗口留下的旧弹不得补分")
	t.free()


func _trays(weapon: Resource) -> void:
	var w := Pickup.new()
	root.add_child(w)
	w.setup(Pickup.Card.new(1, 0, 0, 2))
	var f := _add(w, weapon, Pickup.point(0, Pickup.PAD))
	w.step([])
	var dish := w.dishes[0]
	f.relocate(Pickup.point(0, 1.5), 0)
	var committed := false
	for i in 54:
		dish.state = Pickup.BELT
		dish.pos = Vector2.ZERO
		var cmd := kit.frame(Vector3.ZERO, Kit.PartyFrame.ahead())
		cmd.skill = i == 0
		w.step([cmd])
		for e in w.events:
			if e.kind == &"commit" and e.run.kind == &"skill":
				committed = true
		if not w._spent.is_empty():
			break
	kit.expect(committed and w._spent.is_empty(), "%s 真实技能不能把餐盘送进窗口" % weapon.label)
	f.relocate(Pickup.point(0, 1.5), 0)
	for i in 50:
		dish.state = Pickup.BELT
		dish.pos = Vector2.ZERO
		var cmd := kit.frame(Vector3.ZERO, Kit.PartyFrame.ahead())
		cmd.attack = i == 0
		w.step([cmd])
		if not w._spent.is_empty():
			break
	kit.expect(w._spent.size() == 1, "%s 同一站位改用普攻能推餐" % weapon.label)
	w.free()


func _draws(weapon: Resource) -> void:
	var w := Bun.new()
	root.add_child(w)
	w.setup(88, "gifts")
	var f := _add(w, weapon, -Kit.PartyFrame.ahead() * (w.idol.radius() + 1.1))
	var start := f.position
	for i in 64:
		var cmd := kit.frame(Vector3.ZERO, Kit.PartyFrame.ahead())
		cmd.skill = i == 0
		w.advance([cmd])
	kit.expect(w.draw.used == 0 and f.weapon.actions_committed == 1, "%s 技能不抽签" % weapon.label)
	f.relocate(start, 0)
	for i in 112:
		var cmd := kit.frame(Vector3.ZERO, Kit.PartyFrame.ahead())
		cmd.attack = i == 0
		cmd.attack_held = i < 57
		w.advance([cmd])
	kit.expect(w.draw.used == 1 and f.weapon.actions_committed == 2, "%s 蓄力直击只抽一签" % weapon.label)
	w.free()
