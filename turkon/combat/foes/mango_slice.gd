extends "morsel.gd"
## 一片芒果回旋镖：飞出去越来越慢，停一下，认准人这时候站的地方收拢着飞回来，去回各打一次。
## 只有回来的路上打得到，快到芒果手边就接住了。
## 坐在传送带上放的那种是一整排里的一片：直着飞过全场，掉头时横着挪半格再飞回去，随时打得掉，打掉不算拆招。

var returning := false

var _from := Vector3.ZERO
var _way := Vector3.FORWARD
var _reach := 7.0
var _hit := {}
## 成排飞的那种。
var row := false
var _shift := Vector3.ZERO
## 收拢的那一点，掉头时定死。
var _through := Vector3.ZERO


func send(way: Vector3, reach: float) -> void:
	_from = global_position
	_way = way
	_reach = reach


func send_row(way: Vector3, reach: float, shift: Vector3) -> void:
	send(way, reach)
	row = true
	_shift = shift


## 停在最远处，正要掉头。画面用。
func hovering() -> bool:
	return not row and not returning and boss != null and state_ticks > boss.def.slice_out_ticks


func untouchable() -> bool:
	if row:
		return boss == null or state_ticks < 6
	return not returning or boss == null or global_position.distance_to(boss.global_position) < boss.def.slice_catch


func _fly() -> void:
	var own: Resource = boss.def
	var before := global_position
	if row:
		_fly_row(own)
	else:
		_fly_home(own)
	if leaving:
		return
	flight = (global_position - before) / DT
	var hurts: float = own.row_damage if row else own.slice_damage
	for prey: Node3D in battle.living():
		if not _hit.has(prey) and _met(before, prey) and battle.deal(prey, before, hurts, own.slice_knockback, 0.0, boss.blow(action_id, &"ride_slices" if row else &"slices")):
			_hit[prey] = true


func _fly_home(own: Resource) -> void:
	var far: Vector3 = _from + _way * _reach
	if state_ticks <= own.slice_out_ticks:
		global_position = _from.lerp(far, 1.0 - pow(1.0 - float(state_ticks) / own.slice_out_ticks, 2.0))
		return
	var since: int = state_ticks - own.slice_out_ticks - own.slice_hover_ticks
	if since <= 0:
		return
	if not returning:
		returning = true
		_hit.clear()
		_through = _aim_at()
	var t: float = float(since) / own.slice_back_ticks
	if t >= 1.0:
		leaving = true
		return
	# 走一条弯道，走到一半时正好经过那一点。
	var home := boss.global_position
	var bend := _through * 2.0 - (far + home) * 0.5
	var u := pow(t, 1.4)
	global_position = far.lerp(bend, u).lerp(bend.lerp(home, u), u)


## 人这时候站在哪。离芒果太远的只追到飞得到的地方。
func _aim_at() -> Vector3:
	var prey: Node3D = boss.target
	if prey == null or not prey.alive():
		prey = battle.nearest_fighter(global_position)
	if prey == null:
		return boss.global_position
	var away := prey.global_position - boss.global_position
	away.y = 0.0
	return boss.global_position + away.limit_length(_reach + 1.5)


func _fly_row(own: Resource) -> void:
	var far: Vector3 = _way * _reach
	var side := smoothstep(own.row_out_ticks * 0.72, own.row_out_ticks * 1.15, float(state_ticks))
	if state_ticks <= own.row_out_ticks:
		global_position = _from + far * (1.0 - pow(1.0 - float(state_ticks) / own.row_out_ticks, 1.5)) + _shift * side
		return
	if not returning:
		returning = true
		_hit.clear()
	var t: float = float(state_ticks - own.row_out_ticks) / own.row_back_ticks
	if t >= 1.0:
		leaving = true
		return
	global_position = _from + far * (1.0 - pow(t, 1.5)) + _shift * side


func _struck(_amount: float, _away: Vector3, _info: Dictionary) -> bool:
	hp = 0.0
	battle.note(&"slice_down", {"foe": self, "at": global_position, "row": row})
	if not row:
		boss.slice_down()
	return true
