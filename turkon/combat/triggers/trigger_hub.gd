extends RefCounted
## 触发中枢：按“玩家 + 信号”登记规则，按发生顺序结算。每场战斗一个，由主机推进。
## 它不认识具体道具，也不碰画面；事情由 reporter.gd 报告，效果由 effects.gd 执行。

const Signals = preload("signal_table.gd")
const Rule = preload("trigger_rule.gd")
const Holder = preload("holder.gd")
const Firing = preload("firing.gd")
const Fact = preload("fact.gd")
const Deed = preload("deed.gd")
const Boons = preload("../boons.gd")
const MAX_SLOTS := 4
## 每步最多执行多少个效果，超出的顺延到下一步。
const STEP_BUDGET := 100
const STREAK_KINDS := [&"attack", &"hit"]

## 正在生效的触发。期间报告的任何事、发出的任何飞行物都自动记在它名下。
var cause: Firing
var tick := 0
## 谁手上的规则变过一次就加一，护盾靠它知道要不要重新对。
var changes := 0
## 决定每条规则随机数的种子来源。
var seed_from: RandomNumberGenerator
## 每执行一次触发调用一次，交给画面和统计。
var fired: Callable

var _effects := {}
var _rewrites := {}
var _before: Array[Dictionary] = [{}, {}, {}, {}]
var _mine: Array[Dictionary] = [{}, {}, {}, {}]
var _others := {}
var _held: Array[Dictionary] = [{}, {}, {}, {}]
var _facts: Array[Fact] = []
var _next_fact := 0
var _line: Array[Firing] = []
var _next_line := 0

## 以下只供测试、压测和调试查看。
var refused := {}
var executed := 0
var late := 0
var backlog := 0


# --- 登记 ---------------------------------------------------------------

## gain 表示带得走的好处（金币、回血等）：能配奖励信号，打木桩时一律不给。
func add_effect(name: StringName, gain: bool, act: Callable) -> void:
	_effects[name] = [gain, act]


func add_rewrite(stage: StringName, effect: StringName, act: Callable) -> void:
	_rewrites.get_or_add(stage, {})[effect] = act


## 只同步改写待提交的值，不调用 tell、排队或改变当前因果来源。
func rewrite(stage: StringName, slot: int, weapon: int, value: Variant) -> Variant:
	for holder: Holder in _before[slot].get(stage, _NOBODY):
		if (holder.weapon == 0 or holder.weapon == weapon) and holder.roll():
			var result: Variant = _rewrites[stage][holder.rule.effect].call(holder, value)
			if result != value:
				holder.changed += 1
				value = result
	return value


## 玩家得到一条规则。weapon 不为 0 时只听那一把武器。填错的规则登记不上并报错，返回 null。
func hold(slot: int, rule: Rule, weapon := 0) -> Holder:
	var wrong := problem(rule)
	var name := Holder.name_of(rule.id, weapon)
	if wrong == "" and _held[slot].has(name):
		wrong = "同一名玩家不能重复持有"
	if wrong != "":
		push_error("触发规则 %s 没有登记：%s" % [rule.id, wrong])
		return null
	var holder := Holder.new(rule, slot, seed_from.seed if seed_from != null else 0, rule.on != &"" and _effects[rule.effect][0], weapon)
	_held[slot][name] = holder
	changes += 1
	if rule.before != &"":
		var rules: Array = _before[slot].get_or_add(rule.before, [])
		rules.append(holder)
		rules.sort_custom(func(a: Holder, b: Holder) -> bool: return a.key < b.key)
	elif rule.on != &"":
		var table: Dictionary = _mine[slot] if rule.whose == "mine" else _others
		var list: Array = table.get_or_add(rule.on, [])
		list.append(holder)
		# 按名字排队，结果与捡到道具的先后无关。
		list.sort_custom(func(a: Holder, b: Holder) -> bool:
			if a.slot != b.slot:
				return a.slot < b.slot
			return String(a.rule.id) < String(b.rule.id) if a.rule.id != b.rule.id else a.weapon < b.weapon)
	return holder


func drop(slot: int, id: StringName, weapon := 0) -> void:
	var name := Holder.name_of(id, weapon)
	var holder: Holder = _held[slot].get(name)
	if holder == null:
		return
	_held[slot].erase(name)
	changes += 1
	if holder.rule.before != &"":
		_before[slot][holder.rule.before].erase(holder)
		return
	for table: Dictionary in [_mine[slot], _others]:
		if table.has(holder.rule.on):
			table[holder.rule.on].erase(holder)
			if table[holder.rule.on].is_empty():
				table.erase(holder.rule.on)


## 收回绑在某把武器上的全部规则。
func strip(slot: int, weapon: int) -> void:
	for holder: Holder in _held[slot].values():
		if holder.weapon == weapon and weapon != 0:
			drop(slot, holder.rule.id, weapon)


func held(slot: int, id: StringName, weapon := 0) -> Holder:
	return _held[slot].get(Holder.name_of(id, weapon))


func holdings(slot: int) -> Array:
	return _held[slot].values()


## 是否持有某种被动能力。
func granted(slot: int, power: String) -> bool:
	return provider(slot, power) != null


func provider(slot: int, power: String) -> Holder:
	for holder: Holder in _held[slot].values():
		if holder.rule.grants == power:
			return holder
	return null


## 规则填得对不对，对的返回空串。
func problem(rule: Rule) -> String:
	if rule.id == &"":
		return "没有 id"
	for kind: StringName in rule.gives:
		if kind not in Boons.KINDS:
			return "没有名为 %s 的加成" % kind
	if rule.hp_below.size() != rule.hp_times.size():
		return "血量分档和倍数要一样多"
	if rule.before != &"":
		if rule.on != &"" or rule.grants != "none" or rule.whose != "mine":
			return "事前改写只能改自己，不能同时听信号或授予能力"
		if not _rewrites.get(rule.before, {}).has(rule.effect):
			return "未登记的事前改写"
		return ""
	if rule.grants == "convert" and rule.shot == null:
		return "转换能力要填 shot"
	if rule.on == &"":
		return "" if rule.passive() else "既不听信号，也没有被动能力"
	if not Signals.table.has(rule.on):
		return "信号 %s 不在登记表里" % rule.on
	if not _effects.has(rule.effect):
		return "没有名为 %s 的效果" % rule.effect
	var category: int = Signals.table[rule.on]
	if category == Signals.REWARD and not _effects[rule.effect][0]:
		return "奖励信号 %s 只能配给好处的效果，%s 不是" % [rule.on, rule.effect]
	if category == Signals.PULSE and (rule.portion <= 0.0 or rule.whose != "mine"):
		return "持续信号 %s 要填 portion，而且只能听自己的" % rule.on
	if rule.streak != "no" and rule.on not in STREAK_KINDS:
		return "连续条件只能配 attack 或 hit"
	if rule.every < 1 or rule.n < 1:
		return "次数至少为 1"
	if rule.effect in [&"shots", &"spray", &"snow"] and rule.shot == null:
		return "发射投射物要填 shot"
	if rule.effect == &"grow" and rule.grows not in Boons.KINDS:
		return "没有名为 %s 的加成" % rule.grows
	if rule.effect == &"waves" and rule.waves.is_empty():
		return "放冲击波要填 waves"
	if rule.effect == &"wheel" and rule.radius <= 0.0:
		return "转一圈要填 radius"
	if rule.effect == &"coat" and rule.radius <= 0.0:
		return "裹酱要填炸开的 radius"
	return ""


# --- 报告 ---------------------------------------------------------------

## 报告一件事。返回的 Fact 由调用方当场填好；没人听或按规矩不能再触发时返回 null，什么也不创建。
## deed 是它所属的主动行为，由道具引起时以道具那条连锁为准。
func tell(kind: StringName, slot: int, deed: Deed = null, practice := false) -> Fact:
	var category: int = Signals.table.get(kind, -1)
	if category < 0:
		if not refused.has(kind):
			push_error("信号 %s 没有登记，发不出去。先在 signal_table.gd 里给它选一类。" % kind)
		refused[kind] = refused.get(kind, 0) + 1
		return null
	var reward := category == Signals.REWARD
	if cause != null:
		if cause.paid or not (cause.chains or reward):
			return null
		deed = cause.fact.deed
		practice = practice or cause.fact.practice
	if reward and practice:
		return null
	if not _mine[slot].has(kind) and not _others.has(kind):
		return null
	var fact := _fact(kind, slot, deed)
	fact.cause = cause
	fact.practice = practice
	_facts.append(fact)
	return fact


## 持续状态又积累了一点；amount 为 0 表示状态断了，零头清掉。每满一份算一次新的主动行为。
func accrue(kind: StringName, slot: int, amount: float, at: Vector3) -> void:
	var list: Array = _mine[slot].get(kind, _NOBODY)
	for holder: Holder in list:
		holder.meter = holder.meter + amount if amount > 0.0 else 0.0
		while holder.meter >= holder.rule.portion:
			holder.meter -= holder.rule.portion
			pulse(holder, at)


const _NOBODY := []


func pulse(holder: Holder, at := Vector3.ZERO) -> void:
	var fact := _fact(holder.rule.on, holder.slot, null)
	fact.at = at
	if holder.accepts(fact, tick, false):
		_line_up(holder, fact, false)


func _fact(kind: StringName, slot: int, deed: Deed) -> Fact:
	var fact := Fact.new()
	fact.kind = kind
	fact.slot = slot
	fact.tick = tick
	fact.deed = deed if deed != null else Deed.new()
	return fact


# --- 结算 ---------------------------------------------------------------

func begin(now: int) -> void:
	tick = now


## 先收齐一件事的全部合格规则，再一起生效；效果引出的新事排到后面。
func settle() -> void:
	var spent := 0
	while true:
		while _next_line < _line.size():
			if spent >= STEP_BUDGET:
				_postpone()
				return
			cause = _line[_next_line]
			_next_line += 1
			spent += 1
			executed += 1
			cause.holder.fired += 1
			late = maxi(late, tick - cause.fact.tick)
			if fired.is_valid():
				fired.call(cause)
			_effects[cause.holder.rule.effect][1].call(cause.holder.rule, cause.fact, cause.holder.slot)
			cause = null
		_line.clear()
		_next_line = 0
		if _next_fact >= _facts.size():
			_facts.clear()
			_next_fact = 0
			return
		var fact := _facts[_next_fact]
		_next_fact += 1
		var reward: bool = Signals.table[fact.kind] == Signals.REWARD
		for holder: Holder in _mine[fact.slot].get(fact.kind, _NOBODY):
			if holder.accepts(fact, tick, reward):
				_line_up(holder, fact, reward)
		for holder: Holder in _others.get(fact.kind, _NOBODY):
			if holder.slot != fact.slot and holder.accepts(fact, tick, reward):
				_line_up(holder, fact, reward)


## 同一次主动行为里，一件道具第一次触发还能引出别的，之后只出效果。
func _line_up(holder: Holder, fact: Fact, reward: bool) -> void:
	_line.append(_book(holder, fact, reward))


func _book(holder: Holder, fact: Fact, reward: bool) -> Firing:
	var first := false
	if not reward:
		var times: int = fact.deed.fired.get(holder.key, 0)
		fact.deed.fired[holder.key] = times + 1
		first = times == 0
	return Firing.new(holder, fact, first, reward)


## 碰撞当步就要决定敌弹是否继续飞。共用本次闪避的账与冷却，不再广播一次完闪。
func intercept(holder: Holder, deed: Deed, weapon: int, base_damage: float, at: Vector3) -> Firing:
	var fact := _fact(&"perfect_dodge", holder.slot, deed)
	fact.weapon = weapon
	fact.base_damage = base_damage
	fact.at = at
	if not holder.accepts(fact, tick, false):
		return null
	var activation := _book(holder, fact, false)
	holder.fired += 1
	executed += 1
	if fired.is_valid():
		fired.call(activation)
	return activation


## 还没做完的留到下一步，顺便丢掉已经处理过的部分。
func _postpone() -> void:
	_line = _line.slice(_next_line)
	_next_line = 0
	_facts = _facts.slice(_next_fact)
	_next_fact = 0
	backlog = maxi(backlog, _line.size() + _facts.size())


func idle() -> bool:
	return _line.is_empty() and _facts.is_empty()


## 重新开局：道具还在，没结算的事、计数、间隔和随机数全部回到起点。
func restart() -> void:
	_facts.clear()
	_next_fact = 0
	_line.clear()
	_next_line = 0
	cause = null
	for slot in MAX_SLOTS:
		for holder: Holder in _held[slot].values():
			holder.restart()
