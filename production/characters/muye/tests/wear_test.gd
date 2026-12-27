extends SceneTree
## 新木叶接进白盒房以后：四个人都能穿，V 切换新旧，C 换角色照旧，乘扶梯时脚跟着走。
## godot --headless --path turkon --script <本文件>

const Room = preload("res://../production/whitebox_room/room.tscn")
const Wear = preload("../wear.gd")
const Moves = preload("res://players/look/muye_moves.gd")
const OldMoves = preload("res://players/look/muye.gd")
const Weaver = preload("res://players/look/weaver.gd")
const InputFrame = preload("res://combat/input_frame.gd")
var failures := 0
var checks := 0


func _initialize() -> void:
	await process_frame
	var began := Time.get_ticks_msec()
	var room := Room.instantiate()
	room.live = false
	root.add_child(room)
	room.set_physics_process(false)
	print("开房用了 %d 毫秒，其中包括读新模型" % (Time.get_ticks_msec() - began))
	for slot in range(1, 4):
		room.devices.join(room.DeviceInput.Source.PAD, 100 + slot)
	room.play_log.room = room
	for slot in 4:
		room._dress(slot, 0)
	await physics_frame
	_expect(_all(room, Moves) and room.actors.all(func(a: Node3D) -> bool: return a.performer.skin.mantle != null), "默认四个人都是新版，各有一件墨披风")
	_expect(room.play_log._scene().begins_with("新版木叶"), "日志写着新版：%s" % room.play_log._scene())
	_expect(room.hud.help.contains("V 换新旧木叶"), "屏幕上的操作提示写了 V")
	_steps(room, 30)
	_press(room, KEY_V)
	_expect(_all(room, OldMoves) and not _all(room, Moves), "按 V 四个人都换回旧版")
	_expect(room.play_log._scene().begins_with("旧版木叶"), "日志跟着写旧版")
	_steps(room, 30)
	_press(room, KEY_V)
	_expect(_all(room, Moves), "再按 V 换回新版")
	_press(room, KEY_C)
	_expect(_all(room, Weaver) and room.actors.all(func(a: Node3D) -> bool: return a.look == 1), "按 C 四个人都换成织丝者")
	_press(room, KEY_V)
	_expect(_all(room, Weaver), "织丝者不受 V 影响")
	_press(room, KEY_V)
	_press(room, KEY_C)
	_steps(room, 60)
	_expect(_all(room, Moves), "再按 C 回到新木叶")

	# 商场扶梯的做法：每步把人和旧程序的脚一起搬一点。
	var actor: Node3D = room.actors[0]
	var fighter: Node3D = room.session.battle.fighters[0]
	var push := Vector3(0.01, 0, 0.004)
	var worst := 0.0
	var steps := 0
	for t in 90:
		fighter.global_position += push
		var before := [actor.performer._soles[0].ankle, actor.performer._soles[1].ankle]
		for foot in actor.performer._feet:
			foot.at += push
			foot.from += push
			foot.to += push
		actor.present(1.0 / 60.0, Vector3.BACK)
		for i in 2:
			worst = maxf(worst, (actor.performer._soles[i].ankle - before[i] - push).length())
			steps += int(not actor.performer._soles[i].planted)
	_expect(worst < 0.001 and steps == 0, "站着乘扶梯：两脚跟着梯级走，不倒腾步子（最多差 %.2f 毫米）" % (worst * 1000.0))
	# 房间在画面摆好后把整个人抬高，墨披风要跟着。
	var level: float = actor.performer.skin.mantle.global_position.y
	actor.position.y = 1.5
	_expect(absf(actor.performer.skin.mantle.global_position.y - level - 1.5) < 0.001, "整个人被抬高时墨披风一起抬高")
	actor.position.y = 0.0
	room.free()
	print("新木叶进房间：%d 项检查，%d 项失败" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _expect(ok: bool, what: String) -> void:
	checks += 1
	failures += 0 if ok else 1
	print("  %s %s" % ["通过" if ok else "失败", what])


func _all(room: Node, kind: Script) -> bool:
	return room.actors.size() == 4 and room.actors.all(func(a: Node3D) -> bool: return a.performer.get_script() == kind)


func _press(room: Node, key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	room._unhandled_input(event)


func _steps(room: Node, count: int) -> void:
	for t in count:
		room.advance()
