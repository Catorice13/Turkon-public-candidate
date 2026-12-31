extends "leaper.gd"
## 四只寿司共用的底子：坐着海苔滑板慢慢走位、被罩着的暖场、三种倒地窗口、狂暴。
## 什么时候出手由 sushi_counter.gd 安排，这里不自己决定。各自的招写在子脚本里的 _act。
## 倒地的三种：BROKEN 破韧，SPENT 转晕，CRACKED 掉料。叠在一起时，剩多久就加多久，先后不影响。

const SushiDef = preload("../data/sushi_def.gd")
const RingShape := StrikeDef.Shape.RING

var counter: RefCounted
## 罩着演多久，上场时由调度写进来。
var warm := 0
var enraged := false
## 出手快几倍。影分身打错两次以后会变快，到它下一次倒下为止。
var tempo := 1.0
## 头上的料飞出去了，还没站起来。
var bare := false
## 正坐在传送带上。
var riding := false
var last_turn := -1
## 最近一次挨打是哪一步、谁打的。
var struck_at := -9999
var struck_by: Node3D

var _turns := 0
## 这一步该到哪里。招式每走一格就改它，最后一起走过去。
var _to := Vector3.ZERO
var _cruise := Vector3.ZERO
var _roll_off := Vector3.ZERO


# --- 给画面、日志和调度问的 ---------------------------------------------

func lying() -> bool:
	return state == State.BROKEN or state == State.SPENT or state == State.CRACKED


## 罩在餐罩里。
func covered() -> bool:
	return state == State.OPENING


## 现在能不能给全场减伤。只有芒果会。
func guarding() -> bool:
	return false


func acting(id: StringName) -> bool:
	return state == State.ATTACK and run != null and run.def.id == id


func counts_as_kill() -> bool:
	return counter == null or counter.finishes(self)


## 只有真会砸人的跳才在地上画落点。
func hopping() -> bool:
	return super() and run.def.strikes.any(func(s: StrikeDef) -> bool: return s.shape == RingShape)


# --- 上场和狂暴 ---------------------------------------------------------

func _arrive() -> void:
	_enter(State.OPENING if warm > 0 else State.ROAM)


func _opening_ticks() -> int:
	return warm


## 整场只剩它了。正罩着就并进去演完，不重来一遍。
func enrage(ticks: int) -> void:
	enraged = true
	_turns = 2 if counter.def.ultimate_first else 0
	riding = false
	if state == State.ENTER:
		warm = maxi(warm, ticks)
	elif state == State.OPENING:
		warm = maxi(warm, state_ticks + ticks)
	else:
		let_go()
		warm = ticks
		_enter(State.OPENING)
	battle.note(&"enraged", {"foe": self, "ticks": ticks})


# --- 挨打 ---------------------------------------------------------------

func hurt(amount: float, away: Vector3, knockback: float, impact: float, info: Dictionary) -> bool:
	if not super(amount, away, knockback, impact, info):
		return false
	struck_at = battle.ticks
	struck_by = info.get("owner")
	return true


## 破韧增伤和芒果护盾减伤在同一个乘区里相加。
func _taken() -> float:
	return super() - counter.guard()


func _break() -> void:
	let_go()
	_settle()
	super()


## 掉料：拆招成功，头上的料飞出去，坐在地上发懵。
func crack(how: StringName) -> void:
	if not alive() or covered() or state == State.ENTER:
		return
	let_go()
	_settle()
	bare = true
	_fall_for(State.CRACKED, def.bare_ticks)
	battle.note(&"topping_off", {"foe": self, "ticks": def.bare_ticks, "how": how, "at": global_position})


## 转晕：转盘合击停下来，或狂暴时放完绝技。
func dizzy() -> void:
	if not alive():
		return
	let_go()
	_settle()
	_fall_for(State.SPENT, def.spent_ticks)
	battle.note(&"spent", {"foe": self, "ticks": def.spent_ticks})


func _fall_for(how: State, ticks: int) -> void:
	if state == State.BROKEN:
		vitals.linger(ticks)
	else:
		_lie_down(how, ticks + _down_left())


func _settle() -> void:
	tempo = 1.0
	riding = false
	_cruise = Vector3.ZERO


func _wake() -> void:
	bare = false
	super()


## 从传送带上摔下来，往场里滚一小段。
func tumble(middle: Vector3) -> void:
	dizzy()
	var way := middle - global_position
	way.y = 0.0
	_roll_off = way.normalized() * 6.5


func _drift() -> Vector3:
	if _roll_off == Vector3.ZERO:
		return Vector3.ZERO
	var now := _roll_off
	_roll_off = _roll_off.move_toward(Vector3.ZERO, 13.0 * DT)
	return now * DT


func on_down() -> void:
	let_go()
	super()
	counter.fell(self)


# --- 出手 ---------------------------------------------------------------

## 轮到它了。返回有没有真的出手。
func take_turn() -> bool:
	var action := _choose()
	if action == null:
		return false
	_begin(action)
	return true


## 两招换着来。大鱼籽在追人时，换成不宽的那招。狂暴时是基础、基础、绝技，绝技要等场上干净。
func _choose() -> AttackRun.ActionDef:
	var pick := _turns % def.attacks.size()
	if enraged:
		if _turns % 3 == 2:
			if not counter.roe_out():
				_turns += 1
				return def.ultimate
			return def.attacks[0] if counter.allows(def.attacks[0]) else null
		pick = 1 - _turns % 3
	for i in def.attacks.size():
		var action := def.attacks[(pick + i) % def.attacks.size()]
		if counter.allows(action):
			_turns += 1
			return action
	return null


func _begin(action: AttackRun.ActionDef) -> void:
	super(action)
	run.rate = tempo
	run.source = &"ranged"
	_cruise = Vector3.ZERO


## 坐在传送带上丢一样东西。
func throw(action: AttackRun.ActionDef) -> void:
	chase_next()
	_begin(action)


func _attack() -> Vector3:
	_to = global_position
	if riding:
		_to = counter.ride_spot(self)
	for beat in run.beats():
		run.advance(battle)
		if riding:
			_toss()
		else:
			_act()
		if run == null:
			break
		if run.finished():
			recover()
			break
	return _to - global_position


## 子脚本：这一招的这一格做什么。要走动就改 _to。
func _act() -> void:
	pass


## 丢出去之前落点跟着人，出手那一步定住。
func _toss() -> void:
	var strike := run.def.strikes[0]
	if run.clock > strike.open_tick:
		return
	track(12.0)
	if run.clock < strike.open_tick and target != null:
		landing = counter.inside(ahead_of(target, run.def.lead * strike.shot.life_ticks), 0.4)
	if run.clock == strike.open_tick:
		counter.thrown(strike.shot.life_ticks)


func recover() -> void:
	var last := enraged and _finale(run.def)
	run = null
	_enter(State.ROAM)
	if last:
		dizzy()


## 打完这一招，这一轮狂暴就到头了。
func _finale(action: AttackRun.ActionDef) -> bool:
	return action == def.ultimate


## 转向他 ticks 步以后会走到的地方，按这一招的 lead 打折。
func _track_ahead(ticks: float, rate := 9.0) -> void:
	if target == null or not target.alive():
		return
	var way := ahead_of(target, ticks * run.def.lead) - global_position
	way.y = 0.0
	if way.length() > 0.05:
		_face(way.normalized(), rate)


# --- 慢慢走位 -----------------------------------------------------------

func _roam() -> Vector3:
	if riding:
		if target != null:
			track(6.0)
		return counter.ride_spot(self) - global_position
	_retarget -= 1
	if _retarget <= 0 or target == null or not target.alive():
		target = battle.nearest_fighter(global_position)
		_retarget = 30
	if target == null:
		return Vector3.ZERO
	track(4.0)
	var away := target.global_position - global_position
	away.y = 0.0
	var distance := away.length()
	var toward := away / maxf(distance, 0.001)
	var want := toward.cross(Vector3.UP) * _side * 0.55
	if distance > def.keep_range.y:
		want += toward
	elif distance < def.keep_range.x:
		want -= toward
	for other: Node3D in counter.stage:
		if other == self:
			continue
		var apart: Vector3 = global_position - other.global_position
		apart.y = 0.0
		if apart.length() < def.elbow:
			want += apart.normalized() * (1.0 - apart.length() / def.elbow) * 3.0
	# 快到边上就换个方向绕，别一直贴着场边。
	var home: Vector3 = counter.inside(global_position, 2.4) - global_position
	if home.length() > 0.05:
		want += home.normalized() * 1.5
		if want.dot(toward.cross(Vector3.UP) * _side) < 0.0:
			_side = -_side
	_cruise = _cruise.move_toward(want.limit_length(1.0) * def.speed, 3.0 * DT)
	return _cruise * DT


## 飞出去的小东西打中人时，记在这一招名下。
func blow(action: int, move: StringName, safe := -1) -> Dictionary:
	return {"action": action, "strike": 0, "weapon": 0, "source": &"ranged", "owner": self, "safe_ticks": safe, "move": move}
