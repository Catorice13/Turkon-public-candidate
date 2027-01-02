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
## 狂暴时，最后一下放出去以后又站了多久。
var _spare := 0
## 这一步该到哪里。招式每走一格就改它，最后一起走过去。
var _to := Vector3.ZERO
var _cruise := Vector3.ZERO
## 从柜台上高高跃回场里：从哪里跳、落在哪里、还有几步落地。
var _leap_from := Vector3.ZERO
var _leap_to := Vector3.ZERO
var _leap_left := 0


func setup(definition: FoeDef, rng: RandomNumberGenerator) -> void:
	super(definition, rng)
	# 要跳上柜台，所以不靠墙拦着；能走到哪里照调度给的圆角场地算，见 step。
	collision_mask = 0


# --- 给画面、日志和调度问的 ---------------------------------------------

## 正从柜台上跃回场里走到几成，1 是没在跃。
func leaping() -> float:
	return 1.0 - float(_leap_left) / counter.def.hop_ticks if _leap_left > 0 else 1.0


## 这会儿本来就该在柜台上面。
func perched() -> bool:
	return riding or _leap_left > 0


func lying() -> bool:
	return state == State.BROKEN or state == State.SPENT or state == State.CRACKED


## 罩在餐罩里：暖场，或坐在传送带上。从跳上去那一下到摔下来转晕之前都罩着。
func covered() -> bool:
	return state == State.OPENING or riding


## 罩着时一点也打不动：不掉血、不削韧、不破韧、不掉料，也不算玩家道具打中了什么。
func vulnerable() -> bool:
	return super() and not riding


## 现在能不能给全场减伤。只有芒果会。
func guarding() -> bool:
	return false


func acting(id: StringName) -> bool:
	return state == State.ATTACK and run != null and run.def.id == id


## 会打人的都放出去了，后面只是收招。绝技要从头到尾演完。
func free_hands() -> bool:
	return state != State.ATTACK or run == null or (run.def != def.ultimate and run.clock > _last_release())


func _last_release() -> int:
	return run.def.last_close()


func counts_as_kill() -> bool:
	return counter == null or counter.finishes(self)


## 只有真会砸人的跳才在地上画落点。
func hopping() -> bool:
	return super() and run.def.strikes.any(func(s: StrikeDef) -> bool: return s.shape == RingShape)


## 坐着传送带、正往回跃的时候跟着柜台的快慢走。
func drags() -> bool:
	return super() and not perched()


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


## 传送带停下：晕乎乎地高高跃下，落在场里。
func tumble() -> void:
	dizzy()
	_leap_home()


func _leap_home() -> void:
	_leap_from = global_position
	_leap_to = counter.inside(global_position, 2.2)
	_leap_left = counter.def.hop_ticks


func _drift() -> Vector3:
	if _leap_left <= 0:
		return Vector3.ZERO
	_leap_left -= 1
	return _leap_from.lerp(_leap_to, smoothstep(0.0, 1.0, leaping())) - global_position


## 场地只到柜台里侧。被挤到边上就拉回来；在柜台上被打断的，自己跃回场里。
func step() -> void:
	super()
	if counter == null or not alive() or perched():
		return
	var home: Vector3 = counter.inside(global_position, radius())
	var off := home.distance_to(global_position)
	if off > 0.6:
		_leap_home()
	elif off > 0.001:
		global_position = home


## 起跳的落点也落在场里。
func spot_for(goal: Vector3) -> Vector3:
	return counter.inside(super(goal), radius() + 0.1) if counter != null else super(goal)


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
	_spare = 0


## 坐在传送带上出一次手，各有各的招。
func ride_move() -> void:
	chase_next()
	_begin(def.ride)


func _attack() -> Vector3:
	_to = global_position
	if riding:
		_to = counter.ride_spot(self)
	for beat in run.beats():
		run.advance(battle)
		if riding:
			_ride_act()
		else:
			_act()
		if run == null:
			break
		if run.finished():
			recover()
			break
	# 只剩它一个时没有别人接手，自己收招就收得快些。
	if enraged and run != null and not _finale(run.def) and free_hands():
		_spare += 1
		if _spare > counter.def.rage_follow_ticks:
			recover()
	return _to - global_position


## 子脚本：这一招的这一格做什么。要走动就改 _to。
func _act() -> void:
	pass


## 子脚本：坐在传送带上的那一招，这一格做什么。人跟着带子走，不用自己挪。
func _ride_act() -> void:
	pass


## 这一格是不是正好放出去。放出去以前一直转着对准人。
func _ride_release(lead: float) -> bool:
	var open := run.def.first_open()
	if run.clock <= open:
		_track_ahead(open - run.clock + lead, 14.0)
	if run.clock != open:
		return false
	counter.thrown(def.ride_wait)
	battle.note(&"cast", {"foe": self, "move": run.def.id, "at": global_position})
	return true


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
