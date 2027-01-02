extends RefCounted
## 把战斗里发生的事翻译成触发信号，并保管判断它们需要的记录：连续、出手是否落空、站立与移动。
## 它读的是战斗发给画面的同一批事件，所以画面看到的和道具听到的不会是两件事。

const Hub = preload("trigger_hub.gd")
const Fact = preload("fact.gd")
const Deed = preload("deed.gd")
const Tags = preload("tags.gd")
const Streak = preload("streak.gd")
const Fighter = preload("../fighter.gd")
const AttackRun = preload("../attack_run.gd")

var battle: Node
var hub: Hub
## [玩家] 武器 → 连续记录。
var attack_runs: Array[Dictionary] = [{}, {}, {}, {}]
var hit_runs: Array[Dictionary] = [{}, {}, {}, {}]

## 还没有结论的出手。
var _swings: Array[AttackRun] = []
var _standing: Array[bool] = [true, true, true, true]


func _init(world: Node, triggers: Hub) -> void:
	battle = world
	hub = triggers


func restart() -> void:
	for slot in Hub.MAX_SLOTS:
		attack_runs[slot].clear()
		hit_runs[slot].clear()
		_standing[slot] = true
	_swings.clear()


## 战斗的每个事件都经过这里。新信号要先在 signal_table.gd 登记，再在这里翻译。
func hear(kind: StringName, data: Dictionary) -> void:
	match kind:
		&"hit":
			_hit(data)
		&"status_bite":
			_bite(data)
		&"commit":
			var run: AttackRun = data.run
			if run.owner is Fighter:
				_streak(attack_runs, run.owner.slot, run.weapon_id).add(hub.tick)
				_swings.append(run)
				_act(&"attack", run.owner, run.deed)
		&"weapon_skill":
			_act(&"skill", data.fighter, data.fighter.run.deed)
		&"dodge":
			_act(&"dodge", data.fighter, data.fighter.trail.deed)
		&"perfect_dodge":
			_act(&"perfect_dodge", data.fighter, data.fighter.trail.deed)
		&"cut", &"reflect":
			data.deed.touched = true
			var fact := hub.tell(&"block", data.owner.slot, data.deed)
			if fact != null:
				fact.tags = data.deed.tags
				fact.weapon = data.deed.weapon
				fact.at = data.at
		&"revived":
			_act(&"revived", data.fighter, Deed.new(0, data.fighter.weapon.id))
		&"self_hurt", &"healed":
			var fact := hub.tell(kind, data.fighter.slot)
			if fact != null:
				fact.amount = data.amount
				fact.at = data.fighter.global_position


## 玩家自己的一个动作：没有目标，位置就是他站的地方。
func _act(kind: StringName, fighter: Fighter, deed: Deed) -> void:
	var fact := hub.tell(kind, fighter.slot, deed)
	if fact == null:
		return
	fact.tags = deed.tags
	fact.weapon = deed.weapon
	if kind == &"dodge" or kind == &"perfect_dodge":
		fact.weapon = fighter.weapon.id
	fact.base_damage = fighter.boons.edge(fighter).might()
	fact.at = fighter.global_position
	fact.way = fighter.facing
	if kind == &"attack":
		_count(fact, attack_runs)


# --- 命中、受击、击杀 ---------------------------------------------------

func _hit(e: Dictionary) -> void:
	if not e.dealt:
		return
	if e.target is Fighter:
		_struck(e)
		return
	var slot: int = e.owner.slot
	var killed: bool = not e.target.alive() and e.target.counts_as_kill()
	if e.get("transferred", false):
		if killed:
			_tell_hit(&"kill_reward", e, slot, null, Tags.FOOD)
		return
	var deed: Deed = e.get("deed")
	var tags := Tags.FOOD
	if hub.cause == null:
		# 武器自己打中的才算连续命中，道具造成的不算。
		if deed != null:
			deed.touched = true
			tags = deed.tags
		else:
			tags = Tags.of_attack(e.source, &"")
		var run := _streak(hit_runs, slot, e.weapon)
		run.add(hub.tick)
		if deed != null and not deed.landed:
			deed.landed = true
			run.landed += 1
	if e.has("shot"):
		tags |= Tags.SHOT
	_tell_hit(&"hit", e, slot, deed, tags)
	if killed:
		_tell_hit(&"kill", e, slot, deed, tags)
		_tell_hit(&"kill_reward", e, slot, deed, tags)


## 持续伤害跳了一下。不算命中，也不算受击；跳死的敌人算施加的人击杀，奖励照给，不带武器和道具的标签。
func _bite(e: Dictionary) -> void:
	if e.owner == null or e.target is Fighter or e.target.alive() or not e.target.counts_as_kill():
		return
	_tell_hit(&"kill", e, e.owner.slot, null, 0)
	_tell_hit(&"kill_reward", e, e.owner.slot, null, 0)


func _tell_hit(kind: StringName, e: Dictionary, slot: int, deed: Deed, tags: int) -> void:
	var fact := hub.tell(kind, slot, deed, e.target.def.practice)
	if fact == null:
		return
	fact.tags = tags
	fact.weapon = e.weapon
	fact.target = e.target
	fact.target_marks = e.target.marks
	fact.amount = e.amount
	fact.base_damage = e.edge.might() if e.get("edge") != null else 0.0
	fact.at = e.at
	if kind == &"hit":
		_count(fact, hit_runs)


## 受到外来攻击。真的掉了血才算受伤，也才会打断连续。
func _struck(e: Dictionary) -> void:
	var fighter: Fighter = e.target
	var hurt: bool = e.lost > 0.0
	if hurt:
		_snap(attack_runs, fighter.slot)
		_snap(hit_runs, fighter.slot)
	for kind: StringName in [&"struck", &"wounded"]:
		if kind == &"wounded" and not hurt:
			continue
		var fact := hub.tell(kind, fighter.slot)
		if fact != null:
			fact.amount = e.lost
			fact.at = e.at


# --- 连续 ---------------------------------------------------------------

## 某把武器的连续命中记录。
func hits_of(slot: int, weapon: int) -> Streak:
	return _streak(hit_runs, slot, weapon)


func _streak(runs: Array[Dictionary], slot: int, weapon: int) -> Streak:
	if not runs[slot].has(weapon):
		runs[slot][weapon] = Streak.new()
	return runs[slot][weapon]


func _snap(runs: Array[Dictionary], slot: int) -> void:
	for run: Streak in runs[slot].values():
		run.snap()


## 把当时的连续次数抄进事实里。道具造成的命中不推进连续，也不该让“第 n 次”再触发一回。
func _count(fact: Fact, runs: Array[Dictionary]) -> void:
	if fact.cause != null:
		return
	var run := _streak(runs, fact.slot, fact.weapon)
	fact.run = run.live(hub.tick)
	fact.run_began = run.began
	fact.run_ticks = hub.tick - run.began if fact.run > 0 else 0


# --- 每步收尾 -----------------------------------------------------------

func close_step() -> void:
	for fighter: Fighter in battle.fighters:
		_watch(fighter)
	if not _swings.is_empty():
		_close_swings()


func _watch(fighter: Fighter) -> void:
	var slot := fighter.slot
	var standing := fighter.standing()
	if standing != _standing[slot] and fighter.alive():
		_standing[slot] = standing
		var fact := hub.tell(&"stopped" if standing else &"moved", slot)
		if fact != null:
			fact.at = fighter.global_position
	hub.accrue(&"still", slot, 1.0 if standing else 0.0, fighter.global_position)
	# 自己不走了就清零头；贴着墙走、攻击中踏步都还算在走。
	if fighter.walking():
		if fighter.stride > 0.0:
			hub.accrue(&"moved_far", slot, fighter.stride, fighter.global_position)
	else:
		hub.accrue(&"moved_far", slot, 0.0, fighter.global_position)


## 一次出手的打击和飞行物都结束了，还是什么都没碰到，才算全部落空。
func _close_swings() -> void:
	var waiting: Array[AttackRun] = []
	var flying := {}
	var looked := false
	for run in _swings:
		if run.deed.touched:
			continue
		if run.owner.run != run:
			if not looked:
				looked = true
				for shot in battle.shots:
					if shot.cause == null and shot.deed != null:
						flying[shot.deed] = true
			if not flying.has(run.deed):
				_snap(hit_runs, run.owner.slot)
				_act(&"whiff", run.owner, run.deed)
				continue
		waiting.append(run)
	_swings = waiting
