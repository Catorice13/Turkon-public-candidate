extends "../foe.gd"
## 首领的出招顺序：一轮把名单上的招各打一次，招与招之间不停手，打完累瘫一次再开下一轮。
## 名单就是定义里的 attacks。第一轮照着写的顺序，第一招可以另换成 opener，之后每轮打乱；每招自己的节奏不变。
## 它不看 may_attack 和 attack_range，别的敌人在不在出手、玩家离得多远都不影响它。
## 定义里写了 change_ticks 的，血条最低锁在 1 滴，不算击杀，接着转换阶段。

## 开过几轮。
var rounds := 0
## 这一轮还没打的招。
var queue: Array[AttackRun.ActionDef] = []

## 转换过了没有。转换完血条才放开。
var changed := false

## 把血条打空的那一击是谁打的。
var _blow := {}
## 追过谁几次。人多时换着追。
var _chased := {}
var _stepping := false


func step() -> void:
	push = Vector3.ZERO
	swept = Vector3.ZERO
	_stepping = true
	super()
	_stepping = false
	if state == State.CHANGING and state_ticks >= def.change_ticks:
		_finish_change()


## 打不退也挤不动，只有自己走得动。落点和冲击波的中心才不会偏。
func anchored() -> bool:
	return not _stepping


# --- 转换阶段 -----------------------------------------------------------

func last_hp() -> float:
	return 1.0 if def.change_ticks > 0 and not changed else 0.0


func vulnerable() -> bool:
	return super() and state != State.CHANGING


func hurt(amount: float, away: Vector3, knockback: float, impact: float, info: Dictionary) -> bool:
	if not super(amount, away, knockback, impact, info):
		return false
	if last_hp() > 0.0 and hp <= last_hp():
		_blow = info
		_change()
	return true


## 血条打空：手上的招、放出去的波和弹全部收掉，不管正在出招、累瘫还是破韧，都直接接进转换。
func _change() -> void:
	run = null
	queue.clear()
	broken_left = 0
	battle.waves = battle.waves.filter(func(wave: RefCounted) -> bool: return wave.owner != self)
	for shot: RefCounted in battle.shots:
		if shot.owner == self:
			shot.over = true
	_enter(State.CHANGING)
	battle.note(&"changing", {"foe": self, "ticks": def.change_ticks})


## 转换演完了。【占位】第二阶段还没做，先在这里真正倒下，算作打空血条那个人的击杀。
## 以后把这个函数换成第二阶段的开场：换血条、换名单、换形态，再 _enter(State.ROAM)。
func _finish_change() -> void:
	changed = true
	_enter(State.ROAM)
	battle.deal(self, global_position, hp, 0.0, 0.0, {"action": 0, "strike": 0, "weapon": _blow.weapon,
		"source": _blow.source, "owner": _blow.owner, "deed": null})


# --- 出招顺序 -----------------------------------------------------------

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


## 他照现在这样走，ticks 步以后在哪里。只看他自己走的，不算被打飞；正在冲刺的按冲完接着跑算。
func ahead_of(prey: Node3D, ticks: float) -> Vector3:
	var pace: Vector3 = prey.steer
	if prey.state == prey.State.DODGE:
		pace = prey.dodge_dir * prey.def.walk * (1.0 + prey.def.run_bonus) if prey.input.move != Vector3.ZERO else Vector3.ZERO
	# 顶着墙走的人会贴着墙滑，不会走进墙里。
	var path := pace * ticks * DT
	var wall := KinematicCollision3D.new()
	if prey.test_move(Transform3D(Basis.IDENTITY, prey.global_position), path, wall):
		path = wall.get_travel() + wall.get_remainder().slide(wall.get_normal())
		path.y = 0.0
	return prey.global_position + path


## 换一个人追，并记上一次。
func chase_next() -> void:
	target = next_prey()
	if target != null:
		_chased[target] = _chased.get(target, 0) + 1
