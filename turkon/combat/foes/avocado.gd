extends "sushi.gd"
## 牛油果寿司。bombs 三颗果汁炸弹，爆开留下一滩拖慢出手的果汁；
## bowl 滚出两颗果核，在场里弹八次，越弹越快越疼，打回去撞到它就掉料；
## duel 果核对攻：砸过来的大果核要打回去，它再顶回来，越来越快，撑过四个来回它就接不住。

const AvocadoDef = preload("../data/avocado_def.gd")
const DuelPit = preload("duel_pit.gd")

## 正瞄着往哪滚、第几颗，画面照着画那条道。没在瞄是空的。
var bowl_way := Vector3.ZERO
## 对攻：这颗在路上的大果核，已经掏过几颗，下一颗还有几步扔出来。
var pit: DuelPit
var pits := 0
var wind := 0

var _nth := 0
## 狂暴时，果核还没弹完，先多扔过几次炸弹。
var _stalls := 0


func let_go() -> void:
	if is_instance_valid(pit):
		pit.leaving = true
	pit = null
	bowl_way = Vector3.ZERO
	wind = 0
	super()


func _act() -> void:
	match run.def.id:
		&"bombs":
			_bombs()
		&"bowl":
			_bowl()
		&"duel":
			_duel()


## 果核还在场里弹就先不放绝技，最多多扔两次炸弹让它弹，大果核出手时剩下的一起碎掉。
func _choose() -> AttackRun.ActionDef:
	if enraged and _turns % 3 == 2 and counter.pits_out() > 0 and _stalls < 2:
		_stalls += 1
		return def.attacks[0]
	var action := super()
	if action == def.ultimate:
		_stalls = 0
	return action


func _open_index() -> int:
	for i in run.def.strikes.size():
		if run.clock == run.def.strikes[i].open_tick:
			return i
	return -1


# --- 果汁炸弹 -----------------------------------------------------------

## 一颗丢在他脚下，一颗丢在他要去的地方，一颗丢在另一边。
func _bombs() -> void:
	if run.clock == 1:
		chase_next()
		_nth = 0
	track(8.0)
	if _open_index() < 0 or target == null:
		return
	var at := target.global_position
	match _nth:
		1:
			at = ahead_of(target, (def.bomb_fly_ticks + def.bomb_fuse_ticks) * 0.7)
			if at.distance_to(target.global_position) < 1.0:
				at += facing.cross(Vector3.UP) * 2.4
		2:
			var way := pace_of(target).normalized() if pace_of(target).length() > 0.5 else facing.cross(Vector3.UP)
			at -= way * 2.4
	_nth += 1
	var bomb: Node3D = counter.serve(def.bomb, global_position, self)
	bomb.send(counter.inside(at, 0.8))
	battle.note(&"cast", {"foe": self, "move": &"bombs", "at": global_position})


# --- 滚核保龄 -----------------------------------------------------------

## 每一颗出手前的一段时间瞄着他会走到的地方，最后一小段不再转。
func _bowl() -> void:
	if run.clock == 1:
		chase_next()
		_nth = 0
	if _nth >= run.def.strikes.size() or target == null:
		bowl_way = Vector3.ZERO
		return
	var left := run.def.strikes[_nth].open_tick - run.clock
	if left > 12:
		var goal := ahead_of(target, (left + global_position.distance_to(target.global_position) / def.pit_speed * 60.0) * (0.85 if _nth > 0 else 0.0))
		var way := goal - global_position
		way.y = 0.0
		if way.length() > 0.05:
			_face(way.normalized(), 7.0)
	bowl_way = facing
	if left > 0:
		return
	_nth += 1
	var ball: Node3D = counter.serve(def.pit, global_position + facing * 0.9, self)
	ball.send(facing)
	battle.note(&"cast", {"foe": self, "move": &"bowl", "at": global_position})


# --- 坐在传送带上：滚一颗快的 -------------------------------------------

func _ride_act() -> void:
	var far := global_position.distance_to(target.global_position) if target != null else 8.0
	bowl_way = facing
	if not _ride_release(far * 3.0):
		return
	bowl_way = Vector3.ZERO
	var ball: Node3D = counter.serve(def.pit, global_position + facing * 0.9, self)
	ball.move = run.def.id
	ball.send(facing, def.pit_bounces - def.ride_bounces)


# --- 果核对攻 -----------------------------------------------------------

func _hop_goal() -> Vector3:
	return counter.far_spot(global_position, run.def.aim_reach)


func _duel() -> void:
	if run.clock == 1:
		pits = 0
		wind = def.duel_wind_ticks
	_to = global_position + _hop(_fresh())
	if run.segment_index() < run.def.segments.size() - 1:
		return
	track(10.0)
	if is_instance_valid(pit) and not pit.leaving:
		return
	if pits >= def.duel_pits:
		run.clock = run.def.total_ticks
		return
	wind -= 1
	if wind > 0:
		return
	chase_next()
	if target == null:
		run.clock = run.def.total_ticks
		return
	pits += 1
	wind = def.duel_wind_ticks
	counter.sweep_pits()
	pit = counter.serve(def.duel_pit, global_position + facing * 1.0, self)
	pit.send(target)
	battle.note(&"cast", {"foe": self, "move": &"duel", "at": global_position})


## 果核飞回来了。撑过规定的来回就接不住，返回 false。
func parry(returns: int) -> Node3D:
	if returns >= def.duel_returns:
		return null
	chase_next()
	battle.note(&"parry", {"foe": self, "at": global_position, "returns": returns})
	return target


## 被自己的果核砸翻。
func bowled_over(who: Node3D) -> void:
	battle.deal(self, global_position + facing, def.duel_self_damage, 0.0, 0.0, {"action": 0, "strike": -1, "weapon": 0, "source": &"ranged", "owner": who, "by": &"pit"})
	crack(&"duel")
