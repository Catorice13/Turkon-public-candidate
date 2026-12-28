extends SceneTree
## The loadout is granted after the curtain opens, with no mall_items command-line flag.
const Kit = preload("../../whitebox_room/tests/kit.gd")
const Preview = preload("../preview.gd")
const Chocolate = preload("res://combat/content/items/chocolate.tres")
const Snow = preload("res://combat/content/items/snow.tres")


func _initialize() -> void:
	if not preload("../../pressure_host.gd").allowed(false) or "mall_items" in OS.get_cmdline_user_args():
		quit(2)
		return
	await process_frame
	var kit := Kit.new(self)
	var room: Preview = load("res://../production/room_layouts/preview.tscn").instantiate()
	room.live = false
	room.crossing.least_seconds = 0
	root.add_child(room)
	room.set_physics_process(false)
	while room.crossing.busy or not room.curtain.opened():
		await process_frame
	var fx := room.effects
	var battle := room.dungeon.battle
	var before := fx.get_child_count()
	kit.expect(battle.triggers.holdings(0).is_empty(), "Preload does not grant items")
	for rule in [Chocolate, Snow]:
		var def: Resource = rule.duplicate().shot
		var stock: Array = fx._idle.get(def, [])
		kit.expect(not stock.is_empty() and stock.all(func(n): return not n.visible), "Ready and hidden: "+str(def.id))
		var shot := fx.stock(def,1)
		kit.expect(shot[0].visible and fx.get_child_count() == before, "First use needs no new nodes: "+str(def.id))
		if rule == Chocolate:
			kit.expect(shot[0].get_child(0).get_child_count() == 4, "All four phantom poses retained")
		fx.put_back(def,shot)
		kit.expect(not shot[0].visible and fx._idle[def].count(shot[0]) == 1, "Returns once: "+str(def.id))
	kit.expect(room.warm.gather([]).is_empty(), "No duplicate jobs on revisit")
	room.queue_free()
	await process_frame
	await process_frame
	kit.finish("Item warm-up")
