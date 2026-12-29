extends SceneTree
## Separate processes exercise the actual ConfigFile format, never the player's files.
const Kit = preload("../../whitebox_room/tests/kit.gd")
const Bento = preload("res://journey/departure.gd")
const Display = preload("res://journey/display.gd")
const Room = preload("../../whitebox_room/room.gd")
const PICK := {"guest": &"weaver", "weapon": &"corn", "item": &"snow", "sauce": &"sesame"}
const BOX := "user://journey_test_bento.cfg"
const SCREEN := "user://journey_test_display.cfg"


func _initialize() -> void:
	var kit := Kit.new(self)
	var box := Bento.new(Room.WEAPONS, Room.MALL_ITEMS, Room.Sauces.ALL, BOX)
	var options := Display.new(SCREEN)
	if "write" in OS.get_cmdline_user_args():
		box.begin()
		box.draft = PICK.duplicate()
		var copy := box.submit()
		copy.item = &"pearl"
		kit.expect(box.submit().is_empty() and box.serial == 0, "待入局不能重复提交，也不算已抵达")
		box.arrived()
		box.arrived()
		kit.expect(box.serial == 1 and box.last == PICK, "提交快照独立，抵达幂等")
		box.begin()
		box.change("weapon", 1)
		box.submit()
		box.cancel()
		box.arrived()
		kit.expect(box.serial == 1 and box.last == PICK, "入局中止不记录")
		options.cap = 144
		options.sync = false
		options.save()
	else:
		box.begin()
		kit.expect(box.draft == PICK and box.valid(), "重新启动后载入四格稳定 ID")
		kit.expect(options.cap == 144 and not options.sync, "显示偏好独立读取")
		box = Bento.new(Room.WEAPONS, [Room.MALL_ITEMS[0]], Room.Sauces.ALL, BOX)
		box.begin()
		var incomplete := PICK.duplicate()
		incomplete.item = &""
		kit.expect(box.draft == incomplete and box.submit().is_empty(), "移出池的食材只清空一格，缺项不能开局")
		box.change("item", 1)
		kit.expect(box.valid() and box.draft.item == &"layers" and box.last == PICK, "只补缺失格，不偷偷覆盖旧档")
	kit.finish("便当与偏好")
