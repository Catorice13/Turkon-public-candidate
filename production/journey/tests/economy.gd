extends SceneTree
const Kit = preload("../../whitebox_room/tests/kit.gd")
const Floor = preload("../floor.gd")
const Loot = Floor.Loot
const Piles = Loot.Piles
const Stock = preload("../shop_stock.gd")
var kit := Kit.new(self)


func _initialize() -> void:
	await process_frame
	_rates()
	await _party()
	_stock()
	kit.finish("经济规则")


func _rates() -> void:
	var low := [0, 0, 0]
	var high := [0, 0, 0]
	var box := {}
	for roll in 10000:
		low[Loot.enemy_amount(&"bun", roll)] += 1
		high[Loot.enemy_amount(&"ice", roll)] += 1
		var amount := Loot.chest_amount(roll)
		box[amount] = box.get(amount, 0) + 1
	kit.expect(low == [8000, 1800, 200] and high == [7500, 2250, 250], "两档普通敌精确概率")
	kit.expect(box == {3:2000, 4:4300, 5:2700, 7:1000}, "清场箱精确概率")
	kit.expect(Loot.enemy_amount(&"unknown", 9999) == 0, "不猜测未配置的掉金")


func _party() -> void:
	var session := Loot.Dungeon.new()
	root.add_child(session)
	var host := session.battle
	host.shared_view = false
	for slot in 4:
		var f := Kit.Fighter.new()
		f.setup(slot, Kit.BODY, Kit.WeaponInstance.new(Kit.BAGUETTE))
		host.add_fighter(f, Vector3.ZERO)
	var world := Floor.EventWorld.new()
	session.add_child(world)
	world.themes.assign([&"morning", &"mall"])
	var sheet := Floor.trip_sheet(33, false)
	Floor.Encounters.populate(sheet, world.themes)
	for job in world.jobs(sheet):
		job[1].call()
	session.enter(world)
	var wallet := Piles.Wallet.new([0, 2000, 5000, 10000], 5)
	var loot := Loot.new(session, wallet)
	var index: int = world.battle_rooms.keys()[0]
	var arena: Loot.Arena = world.battle_rooms[index]
	var parts := []
	for group in sheet.fittings[index].props:
		parts.append_array(world.parts.get(group, []))
	await physics_frame
	var at := arena._arrival(host.fighters[0], [])
	var practice := host.add_foe(Kit.Items.DUMMY, world.dummy_at)
	var extra := host.add_foe(Kit.BUN, at)
	practice.hp = 0.
	extra.hp = 0.
	session.step([])
	loot.step()
	kit.expect(loot.flights.is_empty() and loot.fields.is_empty(), "木桩和非波次成员死亡不发金币")
	wallet.break_bonus_bp.assign([-1500, 8500, 0, 0])
	for slot in 2:
		var p: Loot.Props.Piece = parts[slot]
		var way := p.shape.basis.z
		var origin: Vector3 = p.center - way * (p.shape.shape.size.z * .5 + .36)
		host._launch(Kit.Battle.ShotDef.new(), &"crew", origin, way, host.fighters[slot])
		for i in 4:
			session.step([])
			world.resolve_props(host)
			loot.step()
		kit.expect(p.broken_at >= 0 and loot.flights.size() == slot, "实际弹丸破坏者决定掉率，席 %d" % slot)
	var collector := host.fighters[2]
	var wall := world._body()
	world._box(wall, at + Vector3.UP, Vector3(.05, 2, 1.7), 0.)
	await physics_frame
	collector.relocate(at - Vector3.RIGHT * .46, 90)
	var field: Piles = loot.fields[index]
	var shared := field.drop(Floor.Dungeon.flat(at + Vector3.RIGHT * .46))
	var personal := field.drop(Floor.Dungeon.flat(at + Vector3.RIGHT * .46), 1)
	for i in 3:
		session.step([])
		loot.step()
	kit.expect(field.pieces.has(shared) and collector.gold == 5, "不到吸取半径也不能隔墙收款")
	wall.collision_layer = 0
	await physics_frame
	session.step([])
	loot.step()
	loot.step()
	kit.expect(not field.pieces.has(shared) and field.pieces.has(personal)
			and host.fighters.map(func(f): return f.gold) == [6, 6, 6, 7],
			"任意席吸取共享币，重复结算无效，个人币未被代领")
	host.fighters[1].relocate(at + Vector3.RIGHT * .46, 90)
	session.step([])
	loot.step()
	kit.expect(not field.pieces.has(personal) and wallet.balance(1) == 7 and wallet.balance(2) == 6,
			"个人币只有本人吸取")
	kit.expect(wallet.pay(1, 7) and not wallet.pay(1, 1) and wallet.collected(1) == 2, "个人交易不回扣累计收入")
	session.step([])
	loot.step()
	kit.expect(host.fighters[1].gold == 0 and host.fighters[0].gold == 6, "支出同步 HUD、队友余额不变")
	session.step([])
	var bounty := preload("../../whitebox_room/items/bounty.tres")
	host.triggers.hold(1, bounty)
	host.triggers.tell(&"kill_reward", 1)
	host.triggers.settle()
	loot.step()
	loot.step()
	kit.expect(host.fighters[1].gold == 6 and wallet.collected(1) == 8 and wallet.balance(0) == 6,
			"旧个人赏金只入账一次，吃本席加成")
	for spot in world.spots:
		if spot.kind == &"chest":
			session.step([])
			spot.used = true
			host.fighters[0].relocate(spot.at + Vector3.RIGHT * 1.5, 0)
			var receipt := {"spot": spot, "fighter": host.fighters[0]}
			host.note(&"spot_used", receipt)
			host.note(&"spot_used", receipt)
			var pending := loot.flights.size()
			loot.step()
			var expected := Loot.chest_amount(loot._roll(spot.index, &"chest", 0))
			kit.expect(loot.flights.size() == pending + expected and host.fighters[0].gold == 6,
					"剩余奖励位只吐出一份实体金币，不叠旧箱二十金")
			break
	session.queue_free()
	await process_frame


func _stock() -> void:
	var pool := {}
	for tier in [&"common", &"rare", &"precious", &"legend", &"sauce", &"special"]:
		pool[tier] = []
		for k in 12:
			pool[tier].append(StringName("%s%d" % [tier, k]))
	var accept := func(_offer): return true
	var refuse := func(_offer): return false
	var kinds := {}
	for seed_value in 60:
		var kind := Stock.kind_for(seed_value)
		kinds[kind] = true
	kit.expect(kinds.size() == 3 and kinds.has_all(Stock.KINDS), "公共店型池覆盖主食、食材、调味料")
	for seats in range(1, 5):
		var shop := Stock.new(&"ingredient", seats, 1, 255, pool)
		var item = shop.slots[3]
		var other = shop.slots[1]
		kit.expect(shop.slots.size() == 6 and shop.bottle != null and not shop.sell(item, refuse)
				and shop.slots[3] == item, "食材六格，拒付保留原货")
		kit.expect(shop.sell(shop.bottle, accept) and shop.refills == 2 * (seats - 1), "血瓶独立于补货")
		kit.expect(shop.sell(item, accept) and shop.slots[3] != item and shop.slots[1] == other
				and not shop.sell(item, accept), "只动原格，旧购买请求不可重复")
		var sold := 1
		for i in 6:
			while shop.slots[i] != null and sold < 20:
				if not shop.sell(shop.slots[i], accept):
					break
				sold += 1
		kit.expect(sold == 6 + 2 * (seats - 1) and shop.refills == 0, "%d 人总量 %d" % [seats, sold])
	var sauces := Stock.new(&"seasoning", 4, 2, 225, pool)
	var names := {}
	for offer in sauces.slots.duplicate():
		names[offer.id] = true
		sauces.sell(offer, accept)
	kit.expect(names.size() == 3 and sauces.slots == [null, null, null] and sauces.bottle != null, "三种不同酱，不补货")
	var small := Stock.new(&"ingredient", 4, 3, 255, {&"common":[&"a", &"a", &"b"]})
	kit.expect(small.slots.count(null) == 4 and small.refills == 0 and small.slots[0].id != small.slots[1].id,
			"内容池不足不造重复货、不凭空升档")
	var last: Array = []
	for floor_no in range(1, 4):
		var counts := [0, 0, 0, 0, 0]
		for roll in 100:
			counts[Stock.FOOD.find(Stock.grade(&"ingredient", floor_no, roll))] += 1
			counts[4] += int(Stock.grade(&"seasoning", floor_no, roll) == &"special")
		kit.expect(last.is_empty() or (counts[0] < last[0] and counts[1] > last[1] and counts[2] > last[2]
				and counts[3] == last[3] and counts[4] == last[4]), "层数只改变前三档：%s" % [counts])
		last = counts
