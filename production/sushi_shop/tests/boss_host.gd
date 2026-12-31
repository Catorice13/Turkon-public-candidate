extends "../room.gd"
## 测试和截图用的首领房：参数由调用的脚本给，玩家由自动玩家或替身操作，不看键盘。

const Kit = preload("../../whitebox_room/tests/sushi_kit.gd")

var asked := PackedStringArray()
var kit: Kit
## 进店以后换哪种打法：hugger、reader、still；空着就一直用自动玩家。
var play: Array[StringName] = []
## 每步补满血，只看画面和流程。
var immortal := true
var crew := 0
## 要塞给 1P 的输入，给“按住跳过”用。
var forced: Callable


func _init() -> void:
	super()
	live = false


func _crew(options: PackedStringArray) -> int:
	return crew if crew > 0 else super(options)


func _options() -> PackedStringArray:
	return asked


## 直接站到门里，等它关门开战。
func enter() -> void:
	var fighters := session.battle.fighters
	for i in fighters.size():
		fighters[i].global_position = Vector3(-3.0 + 2.0 * i, 0, -7.0)


func _let_through(frames: Array) -> Array:
	var out := []
	for fighter in session.battle.fighters:
		if immortal:
			fighter.hp = fighter.def.max_hp
		if session.fighting() and not play.is_empty() and session.battle.encounter != null:
			out.append(kit.call(play[fighter.slot % play.size()], session.battle, fighter))
		else:
			out.append(frames[fighter.slot] if fighter.slot < pilots.size() else InputFrame.new())
	if forced.is_valid():
		out[0] = forced.call()
	return super(out)


const InputFrame = preload("res://combat/input_frame.gd")
