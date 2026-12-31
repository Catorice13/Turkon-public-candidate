extends "sushi.gd"
## 鳗鱼寿司。charge 翻身踩板冲锋，一刹住就掉头再冲一次，前面不够停就翻板掉料；
## slam 跳上传送带滑一段，再跃起拍下，朝前溅开一片月牙；
## surge 三连怒涛：横贯全场的浪，一次紧挨两层，跟着缺口走。最后一次站在浪尖上，浪过了扑下来。

const EelDef = preload("../data/eel_def.gd")
const Surge = preload("../surge.gd")

## 冲锋：还要冲多远，前面还有多远是场边，现在多快。画面照着画那条道。
var lane_long := 0.0
var speed_now := 0.0
## 踩过果汁了。
var slick := false
## 正在画预警、还没放出来的那两层浪。
var planned: Array[Surge] = []

var _left := 0.0
var _edge := 0.0
var _runs := 0
var _belt := 0.0
var _belt_turn := 1.0
var _ways: Array[Vector3] = []
var _crest: Surge


func let_go() -> void:
	planned.clear()
	_crest = null
	speed_now = 0.0
	super()


func contact_active() -> bool:
	return super() or rushing() or acting(&"surge")


func _begin(action: AttackRun.ActionDef) -> void:
	super(action)
	if action == def.attacks[0]:
		_runs = 0


func _act() -> void:
	match run.def.id:
		&"charge", &"charge_again":
			_charge()
		&"slam":
			_slam()
		&"surge":
			_raise()
		_:
			_to = global_position + _hop(_fresh())


## 已经在带上选好了人，起跳前不再换。
func _mark_prey() -> void:
	if target == null or not target.alive():
		chase_next()


func _finale(action: AttackRun.ActionDef) -> bool:
	return action == def.dive


## 这两招要跳上传送带，最后自己扑回场里。
func perched() -> bool:
	return super() or (state == State.ATTACK and run != null and run.def.id in [&"slam", &"surge", &"dive"])


# --- 踩板冲锋 -----------------------------------------------------------

## 正踩着板冲。
func rushing() -> bool:
	return speed_now > 0.0


func charging() -> bool:
	return state == State.ATTACK and run != null and (run.def == def.attacks[0] or run.def == def.charge_again)


## 冲完一次还要不要再来。
func _more() -> bool:
	return _runs + 1 < def.charges and next_prey() != null


## 前后两次算一招，第二次冲完才交棒。
func free_hands() -> bool:
	return super() and not (charging() and (speed_now > 0.0 or _runs + 1 < def.charges))


func _charge() -> void:
	var strike := run.def.strikes[0]
	var clock := run.clock
	var again: bool = run.def == def.charge_again
	if clock == 1:
		# 第二次还是冲着刚才那个人，他躲的那一下正好还没缓过来。
		if not again or target == null or not target.alive():
			chase_next()
		speed_now = 0.0
	if clock < strike.open_tick:
		var lock: float = def.again_aim if again else strike.open_tick * def.charge_lock
		if target != null and clock <= lock:
			# 冲过去大约要这么久，瞄他那时候会在的地方。第二次几步之内转过来认死，后面一直不动，看得清也走得开。
			var far := global_position.distance_to(target.global_position)
			_track_ahead(strike.open_tick - clock + far * 4.5, (1000.0 if clock == lock else 40.0) if again else 12.0)
			lane_long = minf(far + def.charge_past, def.charge_most)
			# 他身后离场边不远，就刹不住，一头撞上去。
			var room: float = counter.edge(global_position, facing, radius())
			if room < lane_long + def.charge_brake:
				lane_long = room + 1.0
		return
	if clock == strike.open_tick:
		speed_now = def.again_from if again else def.charge_from
		slick = false
		_left = lane_long
		_edge = counter.edge(global_position, facing, radius())
		battle.note(&"cast", {"foe": self, "move": &"charge", "at": global_position})
	if speed_now <= 0.0:
		return
	if not slick and battle.pools.any(func(pool: RefCounted) -> bool: return pool.covers(_to)):
		slick = true
		_left += def.slick_extra
		battle.note(&"slick", {"foe": self, "at": _to})
	var top: float = def.charge_top * (def.slick if slick else 1.0)
	speed_now = minf(speed_now + (top - def.charge_from) / def.charge_ramp, top)
	var go := minf(speed_now * DT, minf(_left, _edge))
	var before := _to
	_to += facing * go
	_left -= go
	_edge -= go
	battle.sweep(run, 0, before, _to, Vector2.ONE * strike.width)
	if _edge <= 0.001 and _left > 0.05:
		speed_now = 0.0
		battle.note(&"crash", {"foe": self, "at": _to})
		crack(&"crash")
	elif _left <= 0.001:
		speed_now = 0.0
		run.clock = run.def.total_ticks - def.again_skid if _more() else strike.close_tick


func recover() -> void:
	if charging():
		var more := _more()
		_runs += 1
		if more:
			_begin(def.charge_again)
			return
	super()


# --- 坐在传送带上：推出一排月牙浪 ---------------------------------------

## 每一片月牙朝哪边。画面照着画预警。
func crescent_ways() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in def.crescents:
		out.append(facing.rotated(Vector3.UP, deg_to_rad(def.crescent_step) * (i - (def.crescents - 1) * 0.5)))
	return out


func _ride_act() -> void:
	if not _ride_release(0.0):
		return
	for way in crescent_ways():
		var wave: RefCounted = battle.launch_wave(def.crescent, &"foes", global_position, run)
		wave.way = way


# --- 借浪跳劈 -----------------------------------------------------------

func _slam() -> void:
	var fresh := _fresh()
	match run.segment_index():
		0:
			if fresh:
				chase_next()
				takeoff = global_position
				_belt = counter.belt_near(global_position)
				landing = counter.belt_at(_belt)
				# 往离他近的那一头滑。
				_belt_turn = signf(counter.belt_way(_belt, counter.belt_near(target.global_position))) if target != null else 1.0
				if _belt_turn == 0.0:
					_belt_turn = 1.0
			_to = takeoff.lerp(landing, smoothstep(0.0, 1.0, float(run.segment_clock()) / run.segment_ticks()))
		1:
			_belt += _belt_turn * def.belt_speed * DT
			_slide_to(counter.belt_at(_belt))
		_:
			_to = global_position + _hop(fresh)
			# 落地到溅开之间转过来对着人，月牙才朝他去。
			if run.clock >= run.def.first_open() and run.clock <= run.def.last_close():
				track(20.0)


func _slide_to(at: Vector3) -> void:
	var way := at - global_position
	way.y = 0.0
	if way.length() > 0.01:
		_face(way.normalized(), 12.0)
	_to = at


# --- 三连怒涛 -----------------------------------------------------------

## 正站在浪尖上。
func cresting() -> bool:
	return _crest != null


func _raise() -> void:
	var own: EelDef.SurgeDef = def.surge
	var clock := run.clock
	if clock == 1:
		chase_next()
		_belt = counter.belt_near(global_position)
		takeoff = global_position
		_ways = [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]
		for i in range(3, 0, -1):
			var j: int = battle.rng.randi_range(0, i)
			var swap := _ways[i]
			_ways[i] = _ways[j]
			_ways[j] = swap
	if _crest != null:
		_ride_crest()
		return
	for i in own.count:
		var warn := own.first_tick + own.every_ticks * i
		if clock == warn:
			_plan(_ways[i % 4])
		elif clock == warn + own.warn_ticks:
			for surge in planned:
				surge.action_id = run.id
				battle.surges.append(surge)
			battle.note(&"surge", {"foe": self, "surges": planned.duplicate(), "nth": i})
			if i == own.count - 1:
				_crest = planned[-1]
			planned.clear()
	# 赶到浪要起来的那一边。
	var on := clampf(clock / 24.0, 0.0, 1.0)
	if not planned.is_empty():
		var goal: float = counter.belt_near(planned[0].way * planned[0].front + planned[0].side * _beside(planned[0]))
		_belt += clampf(counter.belt_way(_belt, goal), -def.rush_speed * DT, def.rush_speed * DT)
	_slide_to(takeoff.lerp(counter.belt_at(_belt), smoothstep(0.0, 1.0, on)))


## 缺口离人不远不近，偏哪边随机，偏出场外就换另一边。第二层再挪一点。
func _plan(way: Vector3) -> void:
	var own: EelDef.SurgeDef = def.surge
	if target == null or not target.alive():
		target = next_prey()
	if target == null:
		return
	var side := way.cross(Vector3.UP)
	var along: Vector2 = counter.extent(way)
	var across: Vector2 = counter.extent(side)
	var margin := own.gap_width * 0.5 + 1.0
	var at := target.global_position.dot(side)
	var turn := 1.0 if battle.rng.randf() < 0.5 else -1.0
	var gap: float = at + turn * battle.rng.randf_range(own.aside.x, own.aside.y)
	if gap < across.x + margin or gap > across.y - margin:
		turn = -turn
		gap = at + turn * battle.rng.randf_range(own.aside.x, own.aside.y)
	var bend := 1.0 if battle.rng.randf() < 0.5 else -1.0
	planned.clear()
	for i in own.layers:
		var surge := Surge.new(own)
		surge.owner = self
		surge.way = way
		surge.side = side
		surge.front = along.x
		surge.stop = along.y
		surge.span = across
		surge.gap = clampf(gap + bend * own.shift * i, across.x + margin, across.y - margin)
		surge.delay = own.layer_ticks * i
		planned.append(surge)
	battle.note(&"surge_warn", {"foe": self, "surges": planned.duplicate()})
	chase_next()


## 站在浪的哪个位置：缺口旁边、靠场子中间那一侧。
func _beside(surge: Surge) -> float:
	var middle := (surge.span.x + surge.span.y) * 0.5
	return surge.gap + (1.0 if middle >= surge.gap else -1.0) * (surge.def.gap_width * 0.5 + 1.6)


## 跟着浪走，两层都从人身上过去以后，朝他扑下来。
func _ride_crest() -> void:
	var at := _crest.way * _crest.front + _crest.side * _beside(_crest)
	_to = global_position.move_toward(counter.inside(at, radius() + 0.2), 14.0 * DT)
	_face(_crest.way, 8.0)
	if target == null or not target.alive():
		target = next_prey()
	if target != null and _crest.front < target.global_position.dot(_crest.way) + _crest.def.past and _crest.front < _crest.stop - 1.5:
		return
	_crest = null
	_begin(def.dive)
