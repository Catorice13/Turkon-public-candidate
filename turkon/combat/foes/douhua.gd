extends "../foe.gd"
## 甜咸豆花：两只一起上场，血条各管各的。先隔着玩家对泼两拨扇形，豆花块穿过对方继续飞，不伤自己人；
## 之后一前一后朝玩家泼窄弹道。对泼到一半倒下一只，另一只愣一秒就朝玩家泼，以后只用窄弹道。不留地面效果。
## 两只怎么配合写在 douhua_pair.gd。领头的定义里 bodies 写着另一只，所以总是一次出两只。

const Pair = preload("douhua_pair.gd")
const StrikeDef = preload("../data/strike_def.gd")
## 上场时另一只站在旁边多远，依次试这些方向。
const APART := 2.6
const SIDES := [PI * 0.5, -PI * 0.5, PI * 0.25, -PI * 0.25, PI * 0.75, -PI * 0.75, PI, 0.0]

var pair: Pair
## 另一只刚倒下，还要愣几步。
var shocked := 0
## 这一次出手已经泼了几下。
var poured := 0


## 不共用血条：各拿各的血，只结成一对，并排站开。
func join(lead: Node3D) -> void:
	pair = Pair.new(lead, self)
	lead.pair = pair
	var best := Vector3.ZERO
	var most := -INF
	for turn: float in SIDES:
		var way := Vector3.BACK.rotated(Vector3.UP, turn) * APART
		var hit := KinematicCollision3D.new()
		var free := hit.get_travel() if test_move(global_transform, way, hit) else way
		free.y = 0.0
		free *= 0.97
		# 墙让出的地方越大越好，但不能压着同一波别的敌人，也别贴到玩家脸上。
		var worth := free.length() - (10.0 if _crowded(global_position + free) else 0.0)
		if worth > most + 0.05:
			most = worth
			best = free
	global_position += best


func _crowded(at: Vector3) -> bool:
	for other in battle.foes:
		if other != self and other.alive() and at.distance_to(other.global_position) < radius() + other.radius() + 0.05:
			return true
	for fighter in battle.fighters:
		if fighter.alive() and at.distance_to(fighter.global_position) < radius() + fighter.radius() + 1.5:
			return true
	return false


func move(id: StringName) -> AttackRun.ActionDef:
	for action in def.attacks:
		if action.id == id:
			return action
	return def.attacks[0]


## 成对的时候两只走一样快，照慢的那只算，对泼才总是同一步出手。
func clock_pace() -> float:
	if pair == null:
		return super()
	var mate := pair.other(self)
	return minf(super(), mate.statuses.pace(Statuses.FOE)) if drags() and mate.drags() else 1.0


func step() -> void:
	super()
	if pair != null and pair.mate == self:
		pair.step()


func on_down() -> void:
	if pair == null:
		return
	var other := pair.other(self)
	var mid := pair.quarrelling()
	pair = null
	if is_instance_valid(other):
		other.left_alone(mid)


## 另一只倒下了。对泼到一半的，手上的停下，愣一会儿马上找玩家；别的时候照常打自己的。
func left_alone(mid_quarrel: bool) -> void:
	pair = null
	if not mid_quarrel or not alive():
		return
	shocked = def.shock_ticks
	rest = 0
	if state == State.ATTACK:
		run = null
		_enter(State.ROAM)
	battle.note(&"shocked", {"foe": self, "ticks": shocked})


# --- 走位与出手 ---------------------------------------------------------

func sees_prey() -> bool:
	target = battle.nearest_fighter(global_position)
	return target != null and global_position.distance_to(target.global_position) <= def.attack_range and battle.clear_line(global_position, target.global_position)


func _roam() -> Vector3:
	if shocked > 0:
		shocked -= 1
		rest = 0
		if shocked == 0 and sees_prey():
			begin(&"pour")
		return Vector3.ZERO
	if pair == null:
		return super()
	# 成对的时候什么时候出手由 pair 定。
	rest = maxi(rest, 2)
	if not pair.spots.has(self):
		return super()
	var goal: Vector3 = pair.spots[self] - global_position
	goal.y = 0.0
	var mate := pair.other(self)
	_face(global_position.direction_to(mate.global_position), 7.0)
	if goal.length() < 0.15:
		return Vector3.ZERO
	return _steer(goal.normalized()) * minf(def.speed * 1.35 * DT, goal.length())


## 只剩自己时不再对泼。
func choose_attack(_distance: float) -> AttackRun.ActionDef:
	poured = 0
	return move(&"pour")


func begin(id: StringName) -> void:
	poured = 0
	run = AttackRun.new(move(id), self)
	run.kind = &"foe"
	run.source = &"ranged"
	_enter(State.ATTACK)


func _attack() -> Vector3:
	var quarrel := run.def.id == &"quarrel"
	if quarrel and pair != null and run.clock < run.def.first_open():
		var away := pair.other(self).global_position - global_position
		away.y = 0.0
		if away.length() > 0.05:
			_face(away.normalized(), 9.0)
		# 父类的跟踪会转向玩家，这里只推进时间线。
		run.advance(battle)
		_pour_now()
		return Vector3.ZERO
	var on := run
	var motion := Vector3.ZERO
	if quarrel:
		run.advance(battle)
		if run.finished():
			recover()
	else:
		motion = super()
	if run == on:
		_pour_now()
	return motion


## 到了该泼的那一步就泼。
func _pour_now() -> void:
	var s := run.def.strikes[0]
	if run.clock < s.open_tick or run.clock > s.close_tick or (run.clock - s.open_tick) % maxi(s.every_ticks, 1) != 0:
		return
	if run.def.id == &"quarrel":
		_splash(s)
	else:
		_stream(s)
	poured += 1
	battle.note(&"fire", {"owner": self, "at": global_position, "facing": facing, "shot": s.shot})


## 一大把：分成几格，空出相连的几格，每块前后错开一点。
func _splash(s: StrikeDef) -> void:
	var gap: int = battle.rng.randi_range(1, def.slots - def.open_slots - 1)
	var cell: float = deg_to_rad(s.spread_deg) / def.slots
	for i in def.slots:
		if i >= gap and i < gap + def.open_slots:
			continue
		var turn: float = (i + 0.5 - def.slots * 0.5) * cell
		_throw(s, facing.rotated(Vector3.UP, turn), Vector3.ZERO, s.reach - battle.rng.randf() * def.stagger_far)
	battle.note(&"splash", {"foe": self, "at": global_position, "way": facing, "nth": poured})


## 一串：方向都一样，左右错开，合起来正好是预警那么宽。
func _stream(s: StrikeDef) -> void:
	var loose: float = def.lane_width * 0.5 - s.shot.radius
	var aside: float = [0.0, 0.8, -0.7, 0.35, -1.0, 1.0][poured % 6]
	_throw(s, facing, facing.cross(Vector3.UP) * aside * loose, s.reach)


## 贴着墙时从身子里出来，不会生在墙后面。
func _throw(s: StrikeDef, way: Vector3, aside: Vector3, reach: float) -> void:
	var from: Vector3 = battle._muzzle(global_position, (way * reach + aside).normalized(), (way * reach + aside).length())
	battle._sign(battle._launch(s.shot, team, from, way, self), run)


## 出手前地上画多大一块。
func warned_area() -> Dictionary:
	var s := run.def.strikes[0]
	var far := s.reach + s.shot.speed * s.shot.life_ticks * DT
	if run.def.id == &"quarrel":
		return {"shape": &"fan", "length": far, "half": deg_to_rad(s.spread_deg * 0.5)}
	return {"shape": &"lane", "from": 0.0, "length": minf(far, battle.reach_to_wall(global_position, facing, far)), "width": def.lane_width}
