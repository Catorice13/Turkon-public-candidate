extends SceneTree
## Check the assembled floor, not the standalone theme tours.
const Kit = preload("../../whitebox_room/tests/kit.gd")
const Floor = preload("../floor.gd")
const Rooms = Floor.EventWorld
const Kind = Floor.Plan.Kind
const VARIANTS := {
	&"morning": [0, 1, 2, 3, 4, 5, 9, 10, 11, 12, 13, 14],
	&"mall": [0, 1, 2, 6, 7, 8, 15, 16, 17, 18, 19, 20],
}
const FOES := {
	&"morning": [&"bun", &"jiao", &"soy", &"stick", &"milk", &"egg", &"guokui", &"sweet_douhua", &"chunjuan", &"tangsanjiao", &"roujiamo"],
	&"mall": [&"chocolate", &"ice", &"tea", &"lasagna"],
}
const EVENTS := {&"morning": [&"catch", &"shadow", &"bun"], &"mall": [&"slots", &"pickup"]}
var kit := Kit.new(self)
var variants := {&"morning": {}, &"mall": {}}
var foes := {&"morning": {}, &"mall": {}}
var events := {&"morning": {}, &"mall": {}}
var rewards := [0, 0]
var fallback := {&"morning": 0, &"mall": 0}
var fights := {&"morning": 0, &"mall": 0}
var tea := [{}, {}]


func _initialize() -> void:
	await process_frame
	# 294 has the two open banks needed for the bend after the reception check.
	for s in range(1, 129) + [294]:
		_check(s)
	print("Tea by plot: ", tea)
	for theme in VARIANTS:
		print(theme, " variant -> first seed: ", variants[theme])
		kit.expect(variants[theme].size() == 12, "%s 十二款战斗布局" % theme)
		kit.expect(foes[theme].size() == FOES[theme].size(), "%s 普通敌池" % theme)
		kit.expect(events[theme].size() == EVENTS[theme].size(), "%s 常规事件池" % theme)
	print("Scale floors by plot: ", rewards, "; plain combat fittings: ", fallback, " of ", fights)
	kit.expect(rewards.min() > 0, "早市在前或在后都可遇到扁担秤")
	kit.finish("整合图纸")


func _check(s: int) -> void:
	var world := Rooms.new()
	root.add_child(world)
	world.themes.assign([&"morning", &"mall"] if s % 2 else [&"mall", &"morning"])
	var sheet := Floor.trip_sheet(s, s % 2 == 0)
	Floor.Encounters.populate(sheet, world.themes)
	for job in world.jobs(sheet):
		job[1].call()
	var expected_scale := false
	var scales := 0
	var valid := true
	var stops := {}
	for spot in world.spots:
		valid = valid and not stops.has(spot.index)
		stops[spot.index] = spot
	for room in world.plan.rooms:
		var theme := world.themes[room.plot]
		var fit := sheet.fittings[room.index]
		var spot = stops.get(room.index)
		match room.kind:
			Kind.FIGHT:
				fights[theme] += 1
				if fit is Floor.Layout:
					valid = valid and fit.variant in VARIANTS[theme]
					variants[theme].get_or_add(fit.variant, s)
					if fit is Floor.Tea:
						tea[room.plot][fit.variant] = tea[room.plot].get(fit.variant, 0) + 1
				else:
					fallback[theme] += 1
				var arena: Node = world.battle_rooms[room.index]
				valid = valid and not arena.waves.is_empty() and not spot
				for wave in arena.waves:
					for foe in wave:
						valid = valid and foe.id in FOES[theme]
						foes[theme][foe.id] = true
			Kind.EVENT:
				valid = valid and spot is Rooms.Invitation and spot.id in EVENTS[theme]
				if spot is Rooms.Invitation:
					events[theme][spot.id] = true
			Kind.REWARD:
				expected_scale = expected_scale or theme == &"morning"
				if spot is Rooms.Invitation:
					valid = valid and theme == &"morning" and spot.id == &"morning.reward.scale.01"
					scales += 1
					rewards[room.plot] += 1
				else:
					valid = valid and spot != null and spot.kind == &"chest"
			Kind.REST:
				valid = valid and spot != null and spot.kind == &"stove"
			Kind.BOSS:
				valid = valid and not spot and world.boss_room().waves.size() == 2
	kit.expect(valid and scales == int(expected_scale), "种子 %d 主题、遭遇和唯一互动点" % s)
	world.free()
