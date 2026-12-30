extends RefCounted
## 两个身体搭档的首领：谁先出手、谁来接、什么时候一起累倒，几个倒地窗口怎么叠加，都只写在这里。
## 由领头的那个每步推动。两边各打各的招，招式和数值都在各自的定义里。
##
## 一轮：两边各把自己名单上的招打一次，一前一后交替排好，轮流开头。第一轮照名单，之后各自打乱。
## 接上：前一个打到一半，后一个才接；真正伤人的时刻错不开，就再等一等。
## 固定连招：领头的定义里 linked 写了的，前一招出过手以后，后一招的主人下一次出手一定是它，隔着一轮也算。
## 倒地：都打完就一起累倒。屏障打碎、韧性打空都会打断整轮，几样叠在一起时剩多久就加多久，先后顺序不影响。

const Foe = preload("../foe.gd")
const Barrier = preload("barrier.gd")
const State := Foe.State
## 打乱多少次还接不上就算了。四招里随便排，四次总有一次接得上。
const TRIES := 200

var lead: Node3D
var mate: Node3D
## 开过几轮。
var rounds := 0
## 这一轮还没打的招：[谁, 哪一招]。
var queue: Array[Array] = []
## 两边分着用的屏障。搭档那个往领头的身上给。
var barrier: Barrier

var _dealt := false
var _rest := 0
## 固定连招里接下来该出的那一招。没有就是空的。
var _owed: StringName


func _init(first: Node3D, second: Node3D) -> void:
	lead = first
	mate = second
	_rest = lead.def.gather_ticks
	barrier = Barrier.new(mate, lead)
	barrier.fill(lead.battle.fighters.size())


func step() -> void:
	if not lead.alive():
		return
	var standing: bool = _ready(lead) and _ready(mate) and not lead.battle.living().is_empty()
	barrier.step(standing)
	if not standing:
		return
	if not queue.is_empty():
		_follow_up()
	elif lead.state == State.ATTACK or mate.state == State.ATTACK:
		return
	elif _dealt:
		_tire()
	else:
		_rest -= 1
		if _rest <= 0:
			_deal()


## 站着，或正在出手。倒着、演着的时候不安排。
static func _ready(body: Node3D) -> bool:
	return body.state == State.ROAM or body.state == State.ATTACK


# --- 出招 ---------------------------------------------------------------

func _deal() -> void:
	var first := lead if rounds % 2 == 0 else mate
	var second := mate if first == lead else lead
	var lists := [first.def.attacks.duplicate(), second.def.attacks.duplicate()]
	_line_up(first, second, lists)
	# 打乱到固定连招都接得上为止。每种接得上的排法机会一样。
	for i in TRIES:
		if rounds == 0 or (i > 0 and _holds_links()):
			break
		_shuffle(lists)
		_line_up(first, second, lists)
	rounds += 1
	_dealt = true
	_follow_up()


func _shuffle(lists: Array) -> void:
	for list: Array in lists:
		for i in range(list.size() - 1, 0, -1):
			var j: int = lead.battle.rng.randi_range(0, i)
			var swap: Resource = list[i]
			list[i] = list[j]
			list[j] = swap


## 一前一后交替排好。
func _line_up(first: Node3D, second: Node3D, lists: Array) -> void:
	queue.clear()
	for i in maxi(lists[0].size(), lists[1].size()):
		if i < lists[0].size():
			queue.append([first, lists[0][i]])
		if i < lists[1].size():
			queue.append([second, lists[1][i]])


## 照现在的排法打下去，固定连招的后一招是不是都紧跟着它主人的下一次出手。
func _holds_links() -> bool:
	var owed := _owed
	for pair in queue:
		var action: Resource = pair[1]
		if owed != &"" and _owns(pair[0], owed):
			if action.id != owed:
				return false
			owed = &""
		owed = _after(action.id, owed)
	return true


static func _owns(body: Node3D, id: StringName) -> bool:
	return body.def.attacks.any(func(action: Resource) -> bool: return action.id == id)


## 出了 id 这一招以后，接下来欠着哪一招。
func _after(id: StringName, owed: StringName) -> StringName:
	var linked: Array[StringName] = lead.def.linked
	var at := linked.find(id)
	return linked[at + 1] if at >= 0 and at + 1 < linked.size() else owed


func _follow_up() -> void:
	var body: Node3D = queue[0][0]
	var action: Resource = queue[0][1]
	if body.state != State.ROAM:
		return
	if not body.can_use(action):
		queue.pop_front()
		return
	var other := mate if body == lead else lead
	if other.state == State.ATTACK and (other.run.clock < other.run.def.total_ticks * lead.def.overlap or _clashes(other.run, action)):
		return
	queue.pop_front()
	if action.id == _owed:
		_owed = &""
	_owed = _after(action.id, _owed)
	body._begin(action)


## 现在就接上的话，两边有没有哪一下几乎同时伤人。
func _clashes(running: RefCounted, action: Resource) -> bool:
	for one: Resource in running.def.strikes:
		var left: int = one.danger_tick() - running.clock
		if one.danger_tick() < 0 or left < 0:
			continue
		for other: Resource in action.strikes:
			if other.danger_tick() >= 0 and absi(left - other.danger_tick()) < lead.def.apart_ticks:
				return true
	return false


# --- 倒地与醒来 ---------------------------------------------------------

## 开场：两边一起演，由领头的喊开始。
func open() -> void:
	for body: Node3D in [lead, mate]:
		body._enter(State.OPENING)


func _tire() -> void:
	_dealt = false
	_lie(State.SPENT, lead.def.spent_ticks)
	lead.battle.note(&"spent", {"foe": lead, "ticks": lead.down_ticks})


## 两边的屏障都打光了。本来就躺着的，把剩下的时间加上；正在破韧的，倒得更久，增伤照旧。
func crack() -> void:
	var ticks: int = mate.def.crack_ticks
	mate.fall()
	if lead.state == State.BROKEN:
		lead.vitals.linger(ticks)
		_stop()
	else:
		_lie(State.CRACKED, ticks + lead._down_left())
	lead.battle.note(&"cracked", {"foe": mate, "ticks": lead.broken_left if lead.state == State.BROKEN else lead.down_ticks})


## 领头的刚破韧，搭档跟着停手。
func broke() -> void:
	_stop()
	mate._enter(State.BROKEN)


func _lie(how: State, ticks: int) -> void:
	_stop()
	for body: Node3D in [lead, mate]:
		body._lie_down(how, ticks)


## 这一轮作废，手上的招都放下。
func _stop() -> void:
	queue.clear()
	_dealt = false
	for body: Node3D in [lead, mate]:
		body.let_go()


func wake() -> void:
	_rest = lead.def.gather_ticks
	if barrier.broken():
		barrier.fill(lead.battle.fighters.size())
		lead.battle.note(&"shield_back", {"foe": mate, "layers": barrier.total()})
	for body: Node3D in [lead, mate]:
		body._enter(State.ROAM)
		body.awake()
