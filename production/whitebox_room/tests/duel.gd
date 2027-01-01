extends "../room.gd"
## 无画面地走一遍真正的对练入口：规则、姿势、预警、特效、血条和日志都照常更新。玩家站在场里打不死。

const SPOT := Vector3(-3, 0, -6)

var wants := PackedStringArray()
var log_book := PlayLog.new()
## 一共打中玩家几下、盾挡下几下。
var landed := 0
var blocked := 0


func _options() -> PackedStringArray:
	return wants


static func open(tree: SceneTree, options: PackedStringArray) -> Node3D:
	var room: Node3D = new()
	room.wants = options
	tree.root.add_child(room)
	room.set_physics_process(false)
	await tree.physics_frame
	await tree.physics_frame
	room.log_book.room = room
	room.session.battle.fighters[0].global_position = SPOT
	return room


## 推进一步，日志跟着记。
func tick() -> void:
	var man: Node3D = session.battle.fighters[0]
	man.hp = man.def.max_hp
	advance()
	record()


## 把这一步发生的事记进日志。两步之间由测试动手的，动完也调一次。
func record() -> void:
	var man: Node3D = session.battle.fighters[0]
	log_book.step(session.battle.events, 0.1)
	for e: Dictionary in session.battle.events:
		if e.kind == &"hit" and e.dealt:
			landed += 1 if e.target == man else 0
			blocked += 1 if e.has("plate") else 0


## 日志里各招命中的合计。
func logged(what: String) -> int:
	var sum := 0
	for row: Dictionary in log_book._bouts.values():
		sum += row.get(what, 0)
	return sum


func shut() -> void:
	log_book.free()
	queue_free()
