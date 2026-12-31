extends "morsel.gd"
## 一片芒果回旋镖：飞出去越来越慢，停一下再越飞越快地回来，去回各打一次。
## 只有回来的路上打得到，快到芒果手边就接住了。

var returning := false

var _from := Vector3.ZERO
var _way := Vector3.FORWARD
var _reach := 7.0
var _hit := {}


func send(way: Vector3, reach: float) -> void:
	_from = global_position
	_way = way
	_reach = reach


func untouchable() -> bool:
	return not returning or boss == null or global_position.distance_to(boss.global_position) < boss.def.slice_catch


func _fly() -> void:
	var own: Resource = boss.def
	var before := global_position
	var far: Vector3 = _from + _way * _reach
	if state_ticks <= own.slice_out_ticks:
		global_position = _from.lerp(far, 1.0 - pow(1.0 - float(state_ticks) / own.slice_out_ticks, 2.0))
	else:
		if not returning:
			returning = true
			_hit.clear()
		var t: float = float(state_ticks - own.slice_out_ticks) / own.slice_back_ticks
		if t >= 1.0:
			leaving = true
			return
		global_position = far.lerp(boss.global_position, pow(t, 1.7))
	flight = (global_position - before) / DT
	for prey: Node3D in battle.living():
		if not _hit.has(prey) and _met(before, prey) and battle.deal(prey, before, own.slice_damage, own.slice_knockback, 0.0, boss.blow(action_id, &"slices")):
			_hit[prey] = true


func _struck(_amount: float, _away: Vector3, _info: Dictionary) -> bool:
	hp = 0.0
	battle.note(&"slice_down", {"foe": self, "at": global_position})
	boss.slice_down()
	return true
