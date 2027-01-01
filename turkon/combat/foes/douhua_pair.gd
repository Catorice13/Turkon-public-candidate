extends RefCounted
## 甜咸豆花这一对的安排：什么时候站到玩家两边对泼、对泼完轮到谁朝玩家泼，都只写在这里。
## 每步由后入场的那只推动，两只都走完这一步再安排，对泼才是同一步出手。有一只倒下就散伙。

const Foe = preload("../foe.gd")
enum Phase { REST, STANCE, QUARREL, TURNS }

var lead: Node3D
var mate: Node3D
var phase := Phase.REST
## 这个阶段走了几步，或还要歇几步。
var clock := 0
var wait := 0
## 接下来还有几次朝玩家泼，下一个轮到谁。
var left := 0
var turn: Node3D
## 对泼时站到哪里：身体 → 位置。
var spots := {}


func _init(first: Node3D, second: Node3D) -> void:
	lead = first
	mate = second
	turn = lead
	wait = lead.def.turn_gap


func other(body: Node3D) -> Node3D:
	return mate if body == lead else lead


func quarrelling() -> bool:
	return phase == Phase.STANCE or phase == Phase.QUARREL


func step() -> void:
	clock += 1
	match phase:
		Phase.REST:
			wait -= 1
			if wait <= 0 and _free(lead) and _free(mate) and not lead.battle.living().is_empty():
				_go(Phase.STANCE)
		Phase.STANCE:
			_stand()
			if _in_place() or clock >= lead.def.stance_ticks:
				_quarrel()
		Phase.QUARREL:
			if not _busy(lead) and not _busy(mate):
				_take_turns()
		Phase.TURNS:
			_next_turn()


func _go(next: Phase) -> void:
	phase = next
	clock = 0


## 站着，能安排。
static func _free(body: Node3D) -> bool:
	return body.state == Foe.State.ROAM and body.frozen == 0


static func _busy(body: Node3D) -> bool:
	return body.state == Foe.State.ATTACK


# --- 对泼 ---------------------------------------------------------------

## 玩家夹在中间，两只各站一边。玩家在走，位置也跟着换。
func _stand() -> void:
	var middle := lead.global_position.lerp(mate.global_position, 0.5)
	var prey: Node3D = lead.battle.nearest_fighter(middle)
	if prey == null:
		return
	var across := mate.global_position - lead.global_position
	across.y = 0.0
	across = across.normalized() if across.length() > 0.1 else Vector3.RIGHT
	spots = {lead: prey.global_position - across * lead.def.stance_far, mate: prey.global_position + across * lead.def.stance_far}


func _in_place() -> bool:
	if spots.is_empty():
		return false
	for body: Node3D in spots:
		if not _free(body) or body.global_position.distance_to(spots[body]) > 0.5:
			return false
	return lead.battle.clear_line(lead.global_position, mate.global_position)


func _quarrel() -> void:
	spots.clear()
	if not _free(lead) or not _free(mate):
		# 有一只正躺着或冻着，等它站起来再说。
		_rest(lead.def.turn_gap)
		return
	if lead.global_position.distance_to(mate.global_position) < lead.def.quarrel_least or not lead.battle.clear_line(lead.global_position, mate.global_position):
		_take_turns()
		return
	_go(Phase.QUARREL)
	lead.begin(&"quarrel")
	mate.begin(&"quarrel")


# --- 轮流朝玩家泼 -------------------------------------------------------

func _take_turns() -> void:
	_go(Phase.TURNS)
	left = lead.def.turns_each * 2
	wait = lead.def.turn_gap


## 一只完全泼完，另一只才起手。轮到的那只正躺着、冻着或被挡住，就让另一只先来。
func _next_turn() -> void:
	if _busy(lead) or _busy(mate):
		wait = lead.def.turn_gap
		return
	wait -= 1
	if wait > 0:
		return
	if left <= 0:
		_rest(lead.def.round_gap)
		return
	for body: Node3D in [turn, other(turn)]:
		if _free(body) and body.sees_prey():
			left -= 1
			turn = other(body)
			body.begin(&"pour")
			return
	# 两只都泼不着，走几步再看；老是泼不着就算这一次过了。
	wait = 6
	if clock > 240:
		_rest(lead.def.turn_gap)


func _rest(ticks: int) -> void:
	_go(Phase.REST)
	wait = ticks
