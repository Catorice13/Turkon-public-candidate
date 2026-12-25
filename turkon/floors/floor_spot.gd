extends RefCounted
## 地上一处按住互动键使用的东西：灶台、宝箱、签筒，或一面可疑的墙。
## 这里只判断“谁用成了”，用完得到什么由内容决定。

const Fighter = preload("res://combat/fighter.gd")
const REACH := 1.9
const HOLD_TICKS := 30

var kind: StringName
## 所在房间；暗门为走廊编号。
var index := 0
var at := Vector3.ZERO
var used := false
## 各玩家已经按住多久。
var held := {}


func _init(what: StringName, where: Vector3, number: int) -> void:
	kind = what
	at = where
	index = number


func near(fighter: Fighter) -> bool:
	return not used and fighter.alive() and fighter.global_position.distance_to(at) <= REACH


## 每步对每名玩家调用一次，返回这一步是否用成。救援优先。
func step(fighter: Fighter) -> bool:
	var busy := fighter.state != Fighter.State.FREE or fighter.input.move != Vector3.ZERO or fighter.rescue_target != null
	if busy or not fighter.input.interact_held or not near(fighter):
		held.erase(fighter.slot)
		return false
	held[fighter.slot] = held.get(fighter.slot, 0) + 1
	if held[fighter.slot] < HOLD_TICKS:
		return false
	held.clear()
	used = true
	return true


func restore() -> void:
	used = false
	held.clear()
