extends "../foe.gd"
## 首领的出招顺序：一轮把名单上的招各打一次，招与招之间不停手，打完累瘫一次再开下一轮。
## 名单就是定义里的 attacks。第一轮照着写的顺序，第一招可以另换成 opener，之后每轮打乱；每招自己的节奏不变。
## 定义里 linked 写了的几招永远连着打，别的招只会排在它们前面或后面。
## 它不看 may_attack 和 attack_range，别的敌人在不在出手、玩家离得多远都不影响它。
## 定义里写了 next_phase 的，血条最低锁在 1 滴，不算击杀，演完转换就换下一个形态上场。
## 有搭档的（见 duo.gd），出招顺序、累倒和醒来都由两边共同的 duo 安排，这里的名单和轮次用不上。

## 开场时血条从几成的时候开始涨，几成的时候涨满。剩下的是开打前的空档。
const FILL := Vector2(0.2, 0.72)

## 开过几轮。
var rounds := 0
## 这一轮还没打的招。
var queue: Array[AttackRun.ActionDef] = []

## 和另一个身体搭档时的共同安排。自己一个时是空的。
var duo: RefCounted
## 身上还剩几层屏障、长满时几层。都记在 duo.barrier 里，这里只是转述。
var shield: int:
	get:
		return duo.barrier.left(self) if duo != null else 0
var full_shield: int:
	get:
		return duo.barrier.full(self) if duo != null else 0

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
	elif state == State.OPENING and state_ticks >= _opening_ticks():
		_wake()
	if duo != null and duo.lead == self:
		duo.step()


## 打不退也挤不动，只有自己走得动。落点和冲击波的中心才不会偏。
func anchored() -> bool:
	return not _stepping


# --- 转换阶段 -----------------------------------------------------------

func last_hp() -> float:
	return 1.0 if def.next_phase != null else 0.0


func vulnerable() -> bool:
	return super() and state != State.CHANGING and state != State.OPENING


## 开场时血条从空慢慢涨满。
func hp_shown() -> float:
	if def.opening_ticks == 0 or (state != State.ENTER and state != State.OPENING):
		return hp
	return hp * smoothstep(FILL.x, FILL.y, float(state_ticks) / def.opening_ticks) if state == State.OPENING else 0.0


## 罩着不能打的那段演多久。
func _opening_ticks() -> int:
	return def.opening_ticks


## 上场落地：有开场的先演开场。搭档的等领头的一起。
func _arrive() -> void:
	if duo != null:
		if duo.lead == self:
			duo.open()
	elif def.opening_ticks > 0:
		_enter(State.OPENING)
	else:
		super()


func hurt(amount: float, away: Vector3, knockback: float, impact: float, info: Dictionary) -> bool:
	if shield > 0:
		if not vulnerable():
			return false
		if duo.barrier.block(self, info):
			duo.crack()
		return true
	if not super(amount, away, knockback, impact, info):
		return false
	if last_hp() > 0.0 and hp <= last_hp():
		_change()
	return true


## 有屏障护着就不掉血；跳到头一样换阶段。
func wither(amount: float) -> bool:
	if shield > 0 or not super(amount):
		return false
	if last_hp() > 0.0 and hp <= last_hp():
		_change()
	return true


## 血条打空：不管正在出招、累瘫还是破韧，都直接接进转换。
func _change() -> void:
	run = null
	queue.clear()
	broken_left = 0
	_call_off()
	_enter(State.CHANGING)
	battle.note(&"changing", {"foe": self, "ticks": def.change_ticks})


## 转换演完了：下一个形态原地上场，接着演它的开场；自己这一步结束时离场，不算倒下。
func _finish_change() -> void:
	var next: Node3D = battle.add_foe(def.next_phase, global_position)
	next.facing = facing
	next._arrive()
	leaving = true


## 把自己放出去的波、弹和地毯全部收掉。
func _call_off() -> void:
	battle.waves = battle.waves.filter(func(wave: RefCounted) -> bool: return wave.owner != self)
	battle.goos = battle.goos.filter(func(goo: RefCounted) -> bool: return goo.owner != self)
	for shot: RefCounted in battle.shots:
		if shot.owner == self:
			shot.over = true


func on_down() -> void:
	_call_off()


# --- 搭档 ---------------------------------------------------------------

## 现在用这一招有没有意义。没有就跳过，直接打下一招。
func can_use(_action: AttackRun.ActionDef) -> bool:
	return true


## 被打断或倒下时放下手上的招。已经放出去的波和弹照样往前走。
func let_go() -> void:
	run = null


## 开场演完，或躺够了站起来。
func awake() -> void:
	pass


## 两边的屏障都碎了，飘着的从空中掉下来。
func fall() -> void:
	pass


# --- 出招顺序 -----------------------------------------------------------

func _roam() -> Vector3:
	if target == null or not target.alive():
		target = next_prey()
	if target == null:
		return Vector3.ZERO
	track(4.0)
	if duo != null:
		return Vector3.ZERO
	rest -= 1
	if rest <= 0:
		if queue.is_empty():
			_deal_round()
		_begin(queue.pop_front())
	return Vector3.ZERO


## 一招打完当步就接下一招，名单打空才累瘫。没人可打就站着等。
func recover() -> void:
	run = null
	if duo != null:
		_enter(State.ROAM)
	elif queue.is_empty():
		_lie_down(State.SPENT, def.spent_ticks)
		battle.note(&"spent", {"foe": self, "ticks": def.spent_ticks})
	elif next_prey() == null:
		_enter(State.ROAM)
	else:
		_begin(queue.pop_front())


## 破韧打断整轮，醒来从新的一轮开始。搭档的不管打空的是哪边，都由领头的破韧。
func _break() -> void:
	if duo != null and duo.lead != self:
		duo.lead._break()
		return
	queue.clear()
	super()
	if duo != null:
		duo.broke()


func _wake() -> void:
	if duo == null:
		super()
	elif duo.lead == self:
		duo.wake()


func _deal_round() -> void:
	queue.assign(def.attacks)
	if rounds == 0:
		if def.opener != null:
			queue[0] = def.opener
	else:
		_shuffle()
	rounds += 1


## 连着打的几招先捆成一捆，再打乱。
func _shuffle() -> void:
	var packs: Array[Array] = []
	var bundle := []
	for action in queue:
		if action.id in def.linked:
			bundle.append(action)
		else:
			packs.append([action])
	if not bundle.is_empty():
		bundle.sort_custom(func(a: Resource, b: Resource) -> bool: return def.linked.find(a.id) < def.linked.find(b.id))
		packs.append(bundle)
	for i in range(packs.size() - 1, 0, -1):
		var j: int = battle.rng.randi_range(0, i)
		var swap := packs[i]
		packs[i] = packs[j]
		packs[j] = swap
	queue.clear()
	for pack in packs:
		queue.append_array(pack)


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


## 他现在自己走得多快、往哪边。不算被打飞；正在冲刺的按冲完接着跑算。
func pace_of(prey: Node3D) -> Vector3:
	if prey.state == prey.State.DODGE:
		return prey.dodge_dir * prey.def.walk * (1.0 + prey.def.run_bonus) if prey.input.move != Vector3.ZERO else Vector3.ZERO
	return prey.steer


## 他照现在这样走，ticks 步以后在哪里。
func ahead_of(prey: Node3D, ticks: float) -> Vector3:
	var pace := pace_of(prey)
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
