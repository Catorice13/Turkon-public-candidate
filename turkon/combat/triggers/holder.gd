extends RefCounted
## 某名玩家持有的一条规则，以及它自己的计数、间隔和随机数。

const Rule = preload("trigger_rule.gd")
const Fact = preload("fact.gd")

## 保险丝：同一次主动行为里，一件道具最多触发几次，超出的不出现。
const FUSE := 30

var rule: Rule
var slot := 0
## 连锁记账用的名字。不同玩家的同名道具是两件。
var key: StringName
## 效果属于带得走的好处。
var gain := false
var fired := 0
var blown := 0
## 持续状态攒到的零头。
var meter := 0.0

var _rng := RandomNumberGenerator.new()
var _seed := 0
var _count := {}
var _ready := {}
## 武器 → [这段连续从哪步开始, 已经给过几份]
var _shares := {}


func _init(definition: Rule, owner: int, seed_value: int, is_gain: bool) -> void:
	rule = definition
	slot = owner
	key = StringName("%d/%s" % [owner, definition.owner_item()])
	gain = is_gain
	# 只由种子、玩家和规则名决定，与捡到的先后无关。
	_seed = hash("%d/%d/%s" % [seed_value, owner, definition.id])
	restart()


func restart() -> void:
	_rng.seed = _seed
	fired = 0
	blown = 0
	meter = 0.0
	_count.clear()
	_ready.clear()
	_shares.clear()


## fact 是否让这条规则触发。只有全部条件都满足时才消耗间隔。
func accepts(fact: Fact, tick: int, reward: bool) -> bool:
	var r := rule
	var tags := fact.tags
	if tags & r.need != r.need or tags & r.ban != 0 or fact.target_marks & r.target_has != r.target_has:
		return false
	# 由打木桩引起的一切，都不给带得走的好处。
	if gain and fact.practice:
		return false
	# 奖励不受自触发和保险丝限制：每个敌人只死一次，本来就有限。
	if not reward:
		if fact.cause != null and fact.cause.holder.key == key:
			return false
		if fact.deed.fired.get(key, 0) >= FUSE:
			blown += 1
			return false
	var lane: int = fact.weapon if r.per_weapon else 0
	if r.wait_ticks > 0 and tick < _ready.get(lane, 0):
		return false
	if r.streak != "no" and not _streak_ok(fact, lane):
		return false
	if r.every > 1:
		_count[lane] = (_count.get(lane, 0) + 1) % r.every
		if _count[lane] != 0:
			return false
	if r.chance < 1.0 and _rng.randf() >= r.chance:
		return false
	if r.wait_ticks > 0:
		_ready[lane] = tick + r.wait_ticks
	return true


func _streak_ok(fact: Fact, lane: int) -> bool:
	var run := fact.run
	match rule.streak:
		"every":
			return run > 0 and run % rule.n == 0
		"from":
			return run >= rule.n
		"next":
			return run > 0 and run % (rule.n + 1) == 0
		"lasting":
			var given: Array = _shares.get(lane, [-1, 0])
			var before: int = given[1] if given[0] == fact.run_began else 0
			var share: int = fact.run_ticks / rule.n
			if share <= before:
				return false
			_shares[lane] = [fact.run_began, share]
	return true
