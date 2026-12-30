extends RefCounted
## 青团的神情和挨打时身子的反应，两个阶段共用。只读规则，不改规则：先看一眼再动手，眼神只会比出手早，不会比它晚，也不会看向红圈以外的方向。
## 每一样都是一根弹簧：这里只说现在想变成什么样，弹簧自己追过去，所以从什么时候打断都接得上。
## 规则没往前走的时候（顿帧、冻结、暂停），表情也停着。

const Foe = preload("res://combat/foe.gd")
const Hops = preload("hops.gd")

const DT := 1.0 / 60.0
## 左眼、右眼各闭几成；眯成缝、睁成豆眼、耷拉；整张脸往旁边、往上挪多少弧度；瞳光有多亮、散开几成；左右两侧的皮陷下去几成。
enum { LEFT, RIGHT, SQUINT, WIDE, DROOP, TURN, RISE, LIT, LOOSE, DENT_LEFT, DENT_RIGHT, CHANNELS }
## 每根弹簧 [多快, 多稳]。多稳小于 1 就会冲过头再弹回来。
const SPRINGS := [[31.0, 0.9], [31.0, 0.9], [17.0, 0.8], [22.0, 0.7], [7.0, 1.0], [14.0, 0.75], [13.0, 0.75], [16.0, 0.45], [8.0, 1.0], [24.0, 0.32], [24.0, 0.32]]
## 脸最多往旁边挪多少；看近处、看远处时往下、往上挪多少。
const ASIDE := 0.62
const LEVEL := Vector2(-0.20, 0.14)
## 身子转过去时，眼睛仍盯着原来看的地方，抵消掉几成。
const STEADY := 0.8
## 隔多少步眨一次眼，一次眨多少步。
const BLINK := Vector2i(110, 270)
const LID := 13.0
## 挨打以后那只眼先闭多少步，另一只慢几步跟上；隔多少步以内再挨打只算零碎，不重来一遍。
const WINCE := 9
const LATER := 4
const AGAIN := 26
## 被推歪以后回正的快慢和晃动。
const SHOVE := Vector2(13.0, 0.32)
## 血少到几成时一边眼皮开始抬不起来，到几成时最沉。
const TIRED := Vector2(0.45, 0.15)

var shown := PackedFloat32Array()
## 被推歪的方向和弧度，场地坐标，朝哪边就往哪边倒。
var shove := Vector3.ZERO
## 开口的软边比身子慢半拍，差了多少。
var lag := 0.0
## 别处要它闭着眼时调这个，比如开打前。0 是照常，1 是闭上。
var asleep := 0.0
## 一共走了几步。规则停住时不走。
var age := 0

var _speed := PackedFloat32Array()
var _shove_speed := Vector3.ZERO
var _soft := 0.0
var _soft_speed := 0.0
var _rng := RandomNumberGenerator.new()
var _tick := -1
## 这一步的事件看到第几条了：[第几步, 几条]。
var _heard := Vector2i(-1, 0)
var _blink := 0
var _next := 90
## 左右各多久以前挨的打。
var _hurt := [1000, 1000]
var _since := 1000
## 上一下挨打离现在几步，不管轻重。连着挨时每一下只算一点点，不会越晃越歪。
var _last := 1000
var _facing := Vector3.ZERO
var _hops := {}


func _init() -> void:
	shown.resize(CHANNELS)
	_speed.resize(CHANNELS)
	shown[LIT] = 1.0
	# 眨眼用自己的随机数，不碰规则的。
	_rng.seed = 7


## 每步一次。bounce 是身子现在比平时高几成，给慢半拍的软边用。
func step(foe: Foe, bounce := 0.0) -> void:
	_feel(foe)
	if foe.battle.ticks == _tick or foe.frozen > 0 or foe.hold > 0:
		return
	var first := _tick < 0
	_tick = foe.battle.ticks
	age += 1
	var want := _wanted(foe)
	if first:
		shown = want
		if foe.state == Foe.State.OPENING:
			# 接着上一个形态瞪圆的眼睛往下演。
			shown.fill(0.0)
			shown[WIDE] = 1.0
	else:
		shown[TURN] = clampf(shown[TURN] - _facing.signed_angle_to(foe.facing, Vector3.UP) * STEADY, -ASIDE, ASIDE)
	_facing = foe.facing
	for i in CHANNELS:
		var spring: Array = SPRINGS[i]
		_speed[i] += (spring[0] * spring[0] * (want[i] - shown[i]) - 2.0 * spring[1] * spring[0] * _speed[i]) * DT
		shown[i] += _speed[i] * DT
	_shove_speed += (-SHOVE.x * SHOVE.x * shove - 2.0 * SHOVE.y * SHOVE.x * _shove_speed) * DT
	shove += _shove_speed * DT
	_soft_speed += (150.0 * (bounce - _soft) - 8.0 * _soft_speed) * DT
	_soft += _soft_speed * DT
	lag = bounce - _soft
	_since += 1
	_last += 1
	for i in 2:
		_hurt[i] += 1
	_blink += 1
	if _blink > _next:
		_blink = 0
		# 偶尔连着眨两下。
		_next = 20 if _rng.randf() < 0.2 else _rng.randi_range(BLINK.x, BLINK.y)


## 第 index 只眼的眼皮，给 eyes.gd 的 show_lids。
func lids(index: int) -> Dictionary:
	var t := _blink / LID
	var blink := smoothstep(0.0, 0.35, t) * smoothstep(1.0, 0.5, t)
	var shut := clampf(maxf(shown[LEFT + index], blink), 0.0, 1.06)
	var open := 1.0 - minf(shut, 1.0)
	var out := {&"squint": maxf(shown[SQUINT], 0.0), &"wide": maxf(shown[WIDE], 0.0), &"droop": maxf(shown[DROOP], 0.0)}
	# 几样加起来不超过一份，眼皮才不会翻过去。
	var sum := 0.0
	for key: StringName in out:
		sum += out[key]
	for key: StringName in out:
		out[key] *= open / maxf(sum, 1.0)
	out[&"shut"] = shut
	return out


## 眼里那团光偏向哪里。
func gaze() -> Vector2:
	var roll := maxf(shown[LOOSE], 0.0) * 0.22
	return Vector2(shown[TURN] * 0.42, shown[RISE] * 0.9) + Vector2.from_angle(_tick * 0.07) * roll


## 被推歪的姿势，乘在身子最外面。
func tipped() -> Basis:
	var angle := shove.length()
	return Basis(Vector3.UP.cross(shove / angle), angle) if angle > 0.0005 else Basis.IDENTITY


# --- 挨打 ---------------------------------------------------------------

func _feel(foe: Foe) -> void:
	var mate := mate_of(foe)
	# 同一步画两回时，同一下只疼一次。
	var events: Array = foe.battle.events
	if foe.battle.ticks != _heard.x:
		_heard = Vector2i(foe.battle.ticks, 0)
	for i in range(_heard.y, events.size()):
		var e: Dictionary = events[i]
		if e.kind == &"both_hit" and (e.first == foe or e.second == foe):
			_speed[LIT] += 9.0
		elif e.kind != &"hit" or not e.dealt:
			continue
		elif e.target == foe:
			_struck(foe, e)
		elif e.target == mate and not e.has("shield"):
			# 花生之心疼，眼里的光也跟着晃。
			_speed[LIT] = -7.0
	_heard.y = events.size()


func _struck(foe: Foe, e: Dictionary) -> void:
	var who: Variant = e.get("owner")
	var from: Vector3 = who.global_position - foe.global_position if is_instance_valid(who) else foe.facing
	from.y = 0.0
	from = from.normalized() if from.length() > 0.05 else foe.facing
	var side := 1 if from.dot(Vector3.UP.cross(foe.facing)) > 0.0 else 0
	var small := _since < AGAIN
	var hard := 1.0
	if e.get("chipped", false):
		hard = 1.5 if e.shield == 0 else 1.0
	else:
		hard = (0.35 if e.has("shield") else 1.0) * clampf(_last / float(AGAIN), 0.04, 1.0)
	_last = 0
	if not small or e.get("chipped", false):
		_hurt[side] = 0
		_hurt[1 - side] = -LATER
		_since = 0
	_shove_speed = (_shove_speed - from * 2.5 * hard).limit_length(4.0)
	if not e.has("shield"):
		_speed[DENT_LEFT + side] = minf(_speed[DENT_LEFT + side] + 24.0 * hard, 26.0)
		if mate_of(foe) == null:
			_speed[LIT] = -5.0


static func mate_of(foe: Foe) -> Node3D:
	return foe.duo.mate if foe.get("duo") != null else null


# --- 想变成什么样 -------------------------------------------------------

func _wanted(foe: Foe) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(CHANNELS)
	out[LIT] = 1.0
	var t := foe.state_ticks
	var at := Vector3.INF
	var mate := mate_of(foe)
	match foe.state:
		Foe.State.ENTER:
			out[WIDE] = 0.8 if t < 26 else 0.0
			out[SQUINT] = 1.0 if t >= 26 and t < 36 else 0.0
		Foe.State.ROAM:
			if foe.target != null:
				at = foe.target.global_position
		Foe.State.ATTACK:
			at = _acting(foe, out)
		Foe.State.SPENT:
			# 累瘫：眼皮半垂，跟着喘气一沉一沉，快醒时猛地睁开。
			var left := foe.down_ticks - t
			out[DROOP] = 1.0 if left > 34 else 0.0
			out[LEFT] = 0.27 + 0.20 * sin(t * 0.085) if left > 34 else 0.0
			out[RIGHT] = out[LEFT]
			out[RISE] = -0.10
			out[WIDE] = 0.8 if left <= 30 and left > 10 else 0.0
			out[LIT] = 0.55
		Foe.State.CRACKED:
			# 破盾：一只眼睁不开，另一只勉强撑着。
			var left := foe.down_ticks - t
			out[LEFT] = 1.0 if left > 26 else 0.0
			out[RIGHT] = 0.8 if t < 12 else 0.0
			out[DROOP] = 0.75 if left > 20 else 0.0
			out[LIT] = 0.35 if left > 26 else 1.0
			out[RISE] = -0.08
		Foe.State.BROKEN:
			# 破韧：先瞪一下，光散掉，眼神没有着落。
			var left := foe.broken_left
			out[WIDE] = 0.9 if foe.broken_ticks - left < 22 or (left <= 24 and left > 8) else 0.35
			out[DROOP] = 0.3 if left > 30 else 0.0
			out[LOOSE] = 1.0 if left > 30 else 0.0
			out[LIT] = 0.45 if left > 30 else 1.0
			out[TURN] = 0.12 * sin((foe.broken_ticks - left) * 0.06) if left > 30 else 0.0
		Foe.State.CHANGING:
			# 一下比一下绷得紧，最后瞪圆。
			var k := float(t) / maxf(foe.def.change_ticks, 1.0)
			out[SQUINT] = 1.0 if k < 0.55 else 0.0
			out[WIDE] = smoothstep(0.62, 0.9, k)
			out[TURN] = 0.05 * sin(t * 0.55) * smoothstep(0.3, 0.8, k)
		Foe.State.OPENING:
			# 裂开时疼得闭紧，稳住以后慢慢睁开，看向人。
			out[LEFT] = 1.0 if t < 46 else 0.0
			out[RIGHT] = 1.0 if t < 52 else 0.0
			out[LIT] = smoothstep(46.0, 90.0, t)
			out[WIDE] = 0.6 if t >= 52 and t < 74 else 0.0
			if t > 60 and foe.target != null:
				at = foe.target.global_position
	if mate != null and mate.alive():
		if foe.state in [Foe.State.ROAM, Foe.State.ATTACK]:
			# 花生之心要从水里叫小青团，先往那片水面看一眼。
			var spots: Variant = mate.get("spots")
			if foe.state == Foe.State.ROAM and mate.run != null and spots != null and not spots.is_empty() and mate.run.clock < mate.run.def.first_open():
				at = _middle(spots)
				out[WIDE] = 0.35
		if mate.fallen:
			out[LIT] = minf(out[LIT], 0.35)
	if at.is_finite():
		_look(foe, at, out)
	if foe.def.max_hp > 0.0 and foe.state != Foe.State.CHANGING:
		var tired := smoothstep(TIRED.x, TIRED.y, foe.hp / foe.def.max_hp)
		out[RIGHT] = maxf(out[RIGHT], 0.42 * tired)
	for i in 2:
		if _hurt[i] >= 0 and _hurt[i] < WINCE:
			# 挨打那一侧先闭，闭得也更紧。
			out[LEFT + i] = 1.0 if _hurt[i] > _hurt[1 - i] else 0.7
	if _since < 20:
		out[SQUINT] = maxf(out[SQUINT], 0.45)
	out[LEFT] = maxf(out[LEFT], asleep)
	out[RIGHT] = maxf(out[RIGHT], asleep)
	return out


## 出招时的眼神，返回看着哪里。没有特别要看的就是无穷远，脸摆正。
func _acting(foe: Foe, out: PackedFloat32Array) -> Vector3:
	var run := foe.run
	var clock: int = run.clock
	match run.def.gesture:
		"slam":
			if not _hops.has(run.def):
				_hops[run.def] = Hops.read(run.def)
			for hop: Hops.Hop in _hops[run.def]:
				if clock >= hop.land:
					# 砸到地上那一下挤成一条缝。
					if clock < hop.land + 7:
						out[SQUINT] = 1.0
					continue
				if clock >= hop.takeoff:
					var left := hop.land - clock
					out[WIDE] = 1.0 if left > 6 else 0.5
				else:
					# 蹲下的头几步先睁大了瞟一眼落点，再眯起来使劲。
					var left := hop.takeoff - clock
					out[WIDE] = 1.0 if left >= 14 else 0.0
					out[SQUINT] = 0.7 if left < 14 else 0.0
				return foe.landing if foe.hopping() else Vector3.INF
			return foe.target.global_position if foe.target != null else Vector3.INF
		"thrust":
			match run.segment().gesture:
				"lob":
					out[WIDE] = 0.9
					return foe.landing
				"draw":
					out[SQUINT] = 0.85
					return foe.landing
				"thrust":
					out[WIDE] = 0.7
				"slam":
					out[SQUINT] = 1.0 if run.segment_clock() < 8 else 0.0
		"spin":
			var open: int = run.def.first_open()
			if clock < open:
				# 来回搓，一使劲就眯一下。
				out[SQUINT] = 0.55 + 0.35 * sin(clock * 0.19)
				# 搓长以前还看得着人，搓开以后脸摆正。
				if clock < open * 0.55 and foe.target != null:
					return foe.target.global_position
			elif clock <= run.def.last_close():
				out[SQUINT] = 0.9
			else:
				# 转晕了，缓一下。
				var after: int = clock - run.def.last_close()
				out[DROOP] = 0.6 if after < 34 else 0.0
				out[TURN] = 0.22 * sin(after * 0.22) * smoothstep(40.0, 16.0, after)
		"lob":
			var strikes: Array = run.def.strikes
			for i in strikes.size():
				var left: int = strikes[i].open_tick - clock
				if left < -8:
					continue
				# 往后仰的时候先看好往哪撒，泼出去那一下瞪开。
				out[WIDE] = 0.75 if left > 3 else 1.0
				var sum := Vector3.ZERO
				for way: Vector3 in strikes[i].fan.ways(foe.facing, foe.gap_of(i)):
					sum += way
				return foe.global_position + (sum.normalized() if sum.length() > 0.01 else foe.facing) * 5.0
			return foe.target.global_position if foe.target != null else Vector3.INF
	return Vector3.INF


static func _middle(spots: Variant) -> Vector3:
	var sum := Vector3.ZERO
	for spot: Vector3 in spots:
		sum += spot
	return sum / spots.size()


## 看着场地上的一点：往旁边、往上下挪多少。转到身后去的就不勉强看，免得从一边跳到另一边。
func _look(foe: Foe, at: Vector3, out: PackedFloat32Array) -> void:
	var way := at - foe.global_position
	way.y = 0.0
	var far := way.length()
	if far < 0.05:
		return
	var angle := foe.facing.signed_angle_to(way, Vector3.UP)
	out[TURN] += clampf(angle, -ASIDE, ASIDE) * smoothstep(PI, 2.0, absf(angle)) * smoothstep(0.1, 0.8, far)
	out[RISE] += lerpf(LEVEL.x, LEVEL.y, smoothstep(0.8, 7.0, far))
