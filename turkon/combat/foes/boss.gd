extends "../foe.gd"
## 首领的出招顺序：一轮把名单上的招各打一次，招与招之间不停手，打完累瘫一次再开下一轮。
## 名单就是定义里的 attacks。第一轮照着写的顺序，第一招可以另换成 opener，之后每轮打乱；每招自己的节奏不变。
## 它不看 may_attack 和 attack_range，别的敌人在不在出手、玩家离得多远都不影响它。

## 开过几轮。
var rounds := 0
## 这一轮还没打的招。
var queue: Array[AttackRun.ActionDef] = []

## 追过谁几次。人多时换着追。
var _chased := {}
var _stepping := false


func step() -> void:
	push = Vector3.ZERO
	swept = Vector3.ZERO
	_stepping = true
	super()
	_stepping = false


## 打不退也挤不动，只有自己走得动。落点和冲击波的中心才不会偏。
func anchored() -> bool:
	return not _stepping


func _roam() -> Vector3:
	if target == null or not target.alive():
		target = next_prey()
	if target == null:
		return Vector3.ZERO
	track(4.0)
	rest -= 1
	if rest <= 0:
		if queue.is_empty():
			_deal_round()
		_begin(queue.pop_front())
	return Vector3.ZERO


## 一招打完当步就接下一招，名单打空才累瘫。没人可打就站着等。
func recover() -> void:
	run = null
	if queue.is_empty():
		_enter(State.SPENT)
		battle.note(&"spent", {"foe": self, "ticks": def.spent_ticks})
	elif next_prey() == null:
		_enter(State.ROAM)
	else:
		_begin(queue.pop_front())


## 破韧打断整轮，醒来从新的一轮开始。
func _break() -> void:
	queue.clear()
	super()


func _deal_round() -> void:
	queue.assign(def.attacks)
	if rounds == 0:
		if def.opener != null:
			queue[0] = def.opener
	else:
		for i in range(queue.size() - 1, 0, -1):
			var j: int = battle.rng.randi_range(0, i)
			var swap := queue[i]
			queue[i] = queue[j]
			queue[j] = swap
	rounds += 1


func _begin(action: AttackRun.ActionDef) -> void:
	run = AttackRun.new(action, self)
	run.kind = &"foe"
	_enter(State.ATTACK)


## 接下来追谁：追得最少的先来，一样多就挑近的。
func next_prey() -> Node3D:
	var best: Node3D
	var least := INF
	for fighter: Node3D in battle.living():
		var score: float = _chased.get(fighter, 0) * 1000.0 + global_position.distance_to(fighter.global_position)
		if score < least:
			least = score
			best = fighter
	return best


## 换一个人追，并记上一次。
func chase_next() -> void:
	target = next_prey()
	if target != null:
		_chased[target] = _chased.get(target, 0) + 1
