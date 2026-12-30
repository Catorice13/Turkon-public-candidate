extends RefCounted
## 两个身体搭档的首领：谁先出手、谁来接、什么时候一起累倒，几个倒地窗口怎么叠加，都只写在这里。
## 由领头的那个每步推动。两边各打各的招，招式和数值都在各自的定义里。
##
## 一轮：两边各把自己名单上的招打一次，一前一后交替排好，轮流开头。第一轮照名单，之后各自打乱。
## 接上：前一个打到一半，后一个才接；真正伤人的时刻错不开，就再等一等。
## 倒地：都打完就一起累倒。屏障打碎、韧性打空都会打断整轮，几样叠在一起时剩多久就加多久，先后顺序不影响。

const Foe = preload("../foe.gd")
const State := Foe.State

var lead: Node3D
var mate: Node3D
## 开过几轮。
var rounds := 0
## 这一轮还没打的招：[谁, 哪一招]。
var queue: Array[Array] = []

var _dealt := false
var _rest := 0


func _init(first: Node3D, second: Node3D) -> void:
	lead = first
	mate = second
	_rest = lead.def.gather_ticks


func step() -> void:
	if not lead.alive() or not _ready(lead) or not _ready(mate) or lead.battle.living().is_empty():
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
	if rounds > 0:
		for list: Array in lists:
			for i in range(list.size() - 1, 0, -1):
				var j: int = lead.battle.rng.randi_range(0, i)
				var swap: Resource = list[i]
				list[i] = list[j]
				list[j] = swap
	queue.clear()
	for i in maxi(lists[0].size(), lists[1].size()):
		if i < lists[0].size():
			queue.append([first, lists[0][i]])
		if i < lists[1].size():
			queue.append([second, lists[1][i]])
	rounds += 1
	_dealt = true
	_follow_up()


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


## 屏障碎了。本来就躺着的，把剩下的时间加上；正在破韧的，倒得更久，增伤照旧。
func crack() -> void:
	var ticks: int = mate.def.crack_ticks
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
	for body: Node3D in [lead, mate]:
		body._enter(State.ROAM)
		body.awake()
