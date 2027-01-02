extends RefCounted
## 一个目标身上的全部状态。敌人的放在 vitals 里，共用一条血的几个身体就共用这一份；玩家各有一份。
## 每种只有一份：再挂一次是刷新或加长，不叠成两份。这里只管时间和每跳多重，挂上和扣血都由 battle.gd 做。
## 敌人的冻结时间仍记在 foe.frozen，各种敌人冻住时各有各的规矩；这里只替它记着解冻后的保护。

const StatusDef = preload("data/status_def.gd")
const Damage = preload("damage.gd")
const Edge = preload("edge.gd")
const FREEZE := &"freeze"
const FROSTBITE := &"frostbite"
const BURN := &"burn"
const POISON := &"poison"
const NAUSEA := &"nausea"
const ALL: Array[StatusDef] = [
	preload("content/statuses/freeze.tres"),
	preload("content/statuses/frostbite.tres"),
	preload("content/statuses/burn.tres"),
	preload("content/statuses/poison.tres"),
	preload("content/statuses/nausea.tres"),
]
## 身体的三类，减慢多少各不相同。
enum { FOE, BOSS, CREW }

class Ailment:
	var def: StatusDef
	## 还剩几步；这一次施加完以后一共有几步，画面按它算淡到几成。
	var left := 0
	var span := 0
	## 从挂上算起过了几步，刷新不清零。
	var age := 0
	## 再过几步跳一次。重新施加不重数，否则打得快反而一直不跳。
	var next := 0
	## 每跳多重，施加那一刻就定下来了，还没舍入。递减的那种是第一跳。
	var bite := 0.0
	## 递减的：这一轮一共几跳，已经跳了几次。
	var count := 0
	var nth := 0
	## 伤害算谁的。敌人或场地挂上的是空的。
	var from: Node3D
	var weapon := 0
	var edge: Edge
	## 每跳几成机会暴击。默认不会。
	var crit := 0.0

	## 接下来这一跳多重。
	func weight() -> float:
		if not def.fades:
			return bite
		return 1.0 if final() else lerpf(bite, 1.0, float(nth) / (count - 1))

	## 接下来这一跳是递减到头的那一跳，固定是 1。
	func final() -> bool:
		return def.fades and nth >= count - 1

	## 画面上还剩几成：递减的跟着伤害淡，别的最后一小段才退。
	func strength() -> float:
		var out := clampf(left / 24.0, 0.0, 1.0)
		if def.fades:
			out *= lerpf(0.45, 1.0, clampf(1.0 - float(nth) / maxi(count, 1), 0.0, 1.0))
		return out

## 状态名 → Ailment。
var on := {}
## 状态名 → 还要多久才能再挂上。
var _guards := {}
## 这个目标现在冻着多久了。只有敌人用，见 chill。
var _iced := 0


static func of(id: StringName) -> StatusDef:
	for def in ALL:
		if def.id == id:
			return def
	push_error("没有名为 %s 的状态" % id)
	return null


func has(id: StringName) -> bool:
	return on.has(id)


func left(id: StringName) -> int:
	return on[id].left if on.has(id) else 0


## 画面用：这种状态现在多明显，0 到 1。
func strength(id: StringName) -> float:
	return on[id].strength() if on.has(id) else 0.0


## 刚结束，还不能再挂。
func guarded(id: StringName) -> bool:
	return _guards.has(id)


## 时钟走多快。几种会减慢的同时在身上，只算最慢的一种。
func pace(body: int) -> float:
	var out := 1.0
	for one: Ailment in on.values():
		out = minf(out, [one.def.pace, one.def.boss_pace, one.def.crew_pace][body])
	return out


## 第 tick 步时钟走不走。只看步数和快慢，所以快慢相同的两个目标永远走在同一步上。
static func beats(tick: int, pace_now: float) -> bool:
	return pace_now >= 1.0 or floori(tick * pace_now) != floori((tick - 1) * pace_now)


## 射出去的弹最多偏几度。
func stray(party: bool) -> float:
	var out := 0.0
	for one: Ailment in on.values():
		out = maxf(out, one.def.stray_party_deg if party else one.def.stray_deg)
	return out


# --- 挂上 ---------------------------------------------------------------

## 挂上，或重新施加。fresh 是原来没有的那一份；已经有了的，伤害重的那份说了算，连同算谁的。返回是不是新挂上的。
func put(fresh: Ailment, ticks: int) -> bool:
	var def := fresh.def
	var one: Ailment = on.get(def.id)
	var added := one == null
	if added:
		one = fresh
		one.next = def.every_ticks
		on[def.id] = one
	elif fresh.bite > one.bite:
		for what: StringName in [&"bite", &"from", &"weapon", &"edge", &"crit"]:
			one.set(what, fresh.get(what))
	if def.adds:
		one.left += ticks
		if def.most_times > 0.0:
			one.left = mini(one.left, roundi(ticks * def.most_times))
	else:
		one.left = maxi(one.left, ticks)
		if def.most_times > 0.0:
			one.left = mini(one.left, roundi(ticks * def.most_times) - one.age)
	one.span = one.left
	if def.every_ticks > 0:
		# 递减的从头再来：下一跳回到最重，到最后一跳正好降到 1。
		one.nth = 0
		one.count = 1 + maxi(one.left - one.next, 0) / def.every_ticks
	return added


# --- 每步 ---------------------------------------------------------------

## 走一步。返回这一步该跳伤的几份；跳完由 battle.gd 把它的 nth 加一。
func step() -> Array[Ailment]:
	var due: Array[Ailment] = []
	for one: Ailment in on.values():
		one.left -= 1
		one.age += 1
		if one.def.every_ticks > 0:
			one.next -= 1
			if one.next <= 0:
				one.next = one.def.every_ticks
				due.append(one)
	return due


## 时间到了的收掉，返回收了哪几种。
func settle() -> Array[StringName]:
	var gone: Array[StringName] = []
	for id: StringName in on.keys():
		if on[id].left <= 0:
			_end(id)
			gone.append(id)
	return gone


## 现在就收掉一种。返回原来有没有。
func drop(id: StringName) -> bool:
	if not on.has(id):
		return false
	_end(id)
	return true


## 解冻后的保护倒数。
func cool() -> void:
	for id: StringName in _guards.keys():
		_guards[id] -= 1
		if _guards[id] <= 0:
			_guards.erase(id)


func _end(id: StringName) -> void:
	if on[id].def.guard_ticks > 0:
		_guards[id] = on[id].def.guard_ticks
	on.erase(id)


## 敌人每步报一次自己冻没冻着。返回是不是这一步刚冻上。
func chill(frozen: bool) -> bool:
	if frozen:
		_iced += 1
		return _iced == 1
	if _iced > 0:
		_iced = 0
		_guards[FREEZE] = of(FREEZE).guard_ticks
	return false


## 敌人这次最多还能冻多久：一直刷新也有个头。
func freeze_cap(ticks: int) -> int:
	var times := of(FREEZE).most_times
	return roundi(ticks * times) - _iced if times > 0.0 else ticks


func clear() -> void:
	on.clear()
	_guards.clear()
	_iced = 0
