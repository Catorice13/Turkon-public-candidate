extends "res://floors/dungeon_session.gd"
## 样板房的规则：单向门换成“踩进积水，世界翻过来”。
## 这里只判断有没有人踩进去、翻转期间停下规则、翻完把全队放到目的地；画面由 view/flip.gd 负责。
## 事件：flip（开始翻）、one_way_passed（到了）。

## 在积水里站这么久才算数，跑过去擦到边不算。
const STAND := 14
const REACH := 1.15

var turning := false

var _wet := 0
## 刚落地，还没报出去。
var _landed := false


func enter(next: World) -> void:
	turning = false
	_wet = 0
	_landed = false
	super.enter(next)


func step(frames: Array) -> void:
	if turning:
		battle.events.clear()
		return
	super.step(frames)
	if world != null and not left and wiped_ticks < 0:
		world.resolve_props(battle)
	# 落地发生在画面阶段，当时就记的话，下一步开头会被清掉，日志和界面都听不到。
	if _landed:
		_landed = false
		battle.note(&"one_way_passed", {"fighter": battle.fighters[0]})


func restart() -> void:
	turning = false
	_wet = 0
	_landed = false
	super.restart()


## 和整层地牢的单向门一样，一个人踩进去，全队（包括倒地的）一起走。
func _one_way() -> void:
	if fighting():
		_wet = 0
		return
	var pool: Vector3 = world.pool_at()
	var first: Fighter
	for fighter in battle.living():
		if fighter.global_position.distance_to(pool) <= REACH:
			first = fighter
			break
	_wet = _wet + 1 if first != null else 0
	if _wet < STAND:
		return
	_wet = 0
	turning = true
	battle.note(&"flip", {"fighter": first})


## 翻完了。spots 是各人的落脚点，与 battle.fighters 同序。
func arrive(spots: Array[Vector3]) -> void:
	turning = false
	for fighter in battle.fighters:
		fighter.relocate(spots[fighter.slot], BattleRoom.ARRIVE_SAFE)
	_landed = true


func _secret() -> void:
	pass


func _exit() -> void:
	pass
