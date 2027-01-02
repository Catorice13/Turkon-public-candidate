extends "../foe.gd"
## 寿司放出来的小东西：鱼籽、芒果片、果核、炸弹、假身。武器碰得到，但不是一只敌人——
## 不占清场的数，没有击杀奖励，不和人互相推，也不吃任何状态。自己飞，不看墙。

const DUEL_BY := &"pit"

var counter: RefCounted
## 谁放出来的。它倒下，这些跟着散掉。
var boss: Node3D
## 记在哪一次出手名下。
var action_id := 0
## 画面用：离地多高，身子朝哪边滚。
var height := 0.6
var flight := Vector3.ZERO


func setup(definition: FoeDef, rng: RandomNumberGenerator) -> void:
	super(definition, rng)
	state = State.ROAM
	collision_layer = 0


func solid() -> bool:
	return false


func counts_as_kill() -> bool:
	return false


func tough() -> bool:
	return false


func jolts() -> bool:
	return false


func anchored() -> bool:
	return true


func freeze() -> void:
	pass


func resists(_id: StringName) -> bool:
	return true


func gone() -> bool:
	return leaving or (counter != null and counter.closed) or (counter != null and (not is_instance_valid(boss) or not boss.alive()))


func vulnerable() -> bool:
	return alive() and not untouchable()


func step() -> void:
	if not alive() or gone():
		return
	flash = maxi(flash - 1, 0)
	state_ticks += 1
	var before := global_position
	_fly()
	last_motion = global_position - before


## 子脚本：这一步飞到哪里。
func _fly() -> void:
	pass


func hurt(amount: float, away: Vector3, _knockback: float, _impact: float, info: Dictionary) -> bool:
	if not vulnerable():
		return false
	flash = 6
	return _struck(amount, away, info)


func _struck(amount: float, _away: Vector3, _info: Dictionary) -> bool:
	hp = maxf(hp - amount, 0.0)
	return true


## 是玩家手里的武器直接打的，不是道具带出来的。
static func by_hand(info: Dictionary) -> bool:
	return info.get("by", &"") == &"" and info.get("owner") != null and info.owner.team == &"crew"


## 从 from 走到现在，路上有没有碰到他。
func _met(from: Vector3, who: Node3D) -> bool:
	var at := who.global_position
	return Geometry3D.get_closest_point_to_segment(at, from, global_position).distance_to(at) <= def.radius + who.radius()


func _heading(to: Vector3) -> Vector3:
	var away := to - global_position
	away.y = 0.0
	return away.normalized() if away.length() > 0.01 else flight.normalized()
