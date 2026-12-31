extends "kit.gd"
## 泗寿司专用：开一场、四种打法的替身玩家、数一数谁挨了什么。

const Party = preload("res://combat/content/sushi/sushi.tres")
const Sushi = preload("res://combat/foes/sushi.gd")
const Morsel = preload("res://combat/foes/morsel.gd")
const Surge = preload("res://combat/surge.gd")
const HALF := Vector2(11.4, 9.4)

## 每一招打中几下、躲过几下、掉多少血。
var landed := {}
var slipped := {}
var pain := {}
var tally := {}
var swing := 0
var _last_slip := {}


func party(order: Array[StringName] = [], last := false, ultimate := false) -> Resource:
	var def := Party.duplicate()
	def.order = order
	def.only_last = last
	def.ultimate_first = ultimate
	return def


## 墙在这里，里面一圈柜台，走得到的地方是 24×20 的圆角矩形。
const WALLS := Vector2(14.2, 12.2)


## 只练一只的某一招：场上就它一个，不进狂暴，由测试自己叫它出手。
func duel(def: Resource, weapons: Array, seed_value := 7) -> Battle:
	var battle := field(weapons, 2.0, seed_value)
	battle.open_encounter(def, PackedVector2Array([Vector2(-WALLS.x, -WALLS.y), Vector2(WALLS.x, -WALLS.y), WALLS, Vector2(-WALLS.x, WALLS.y)]))
	return battle


func clear_tally() -> void:
	landed.clear()
	slipped.clear()
	pain.clear()
	tally.clear()


func count(battle: Battle) -> void:
	for e in battle.events:
		tally[e.kind] = tally.get(e.kind, 0) + 1
		if e.kind == &"hit" and e.target is Fighter:
			var move: StringName = move_of(e)
			if not e.dealt:
				# 同一下擦过去会连着报好几步，隔开半秒以上才算又一次。
				if battle.ticks - _last_slip.get([battle, move, e.target], -100) > 30 and e.target.dodging():
					slipped[move] = slipped.get(move, 0) + 1
					_last_slip[[battle, move, e.target]] = battle.ticks
				continue
			landed[move] = landed.get(move, 0) + 1
			pain[move] = pain.get(move, 0.0) + e.amount


func move_of(e: Dictionary) -> StringName:
	if e.has("move"):
		return e.move
	if e.has("surge"):
		return &"surge"
	var foe: Node3D = e.get("owner")
	if is_instance_valid(foe) and foe.run != null and foe.run.id == e.get("action", 0):
		return foe.run.def.id
	return &"other"


## 场子有边。空场没有墙，走出去就拉回来。
func fence(battle: Battle) -> void:
	for f in battle.fighters:
		f.global_position = Vector3(clampf(f.global_position.x, -HALF.x, HALF.x), 0, clampf(f.global_position.z, -HALF.y, HALF.y))


func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func toward(from: Vector3, to: Vector3) -> Vector3:
	return flat(to - from).normalized()


func boss_near(battle: Battle, me: Fighter) -> Node3D:
	var best: Node3D
	for one: Node3D in battle.encounter.stage if battle.encounter != null else []:
		if one.alive() and not one.covered() and (best == null or one.global_position.distance_to(me.global_position) < best.global_position.distance_to(me.global_position)):
			best = one
	return best


# --- 四种打法 -----------------------------------------------------------

func still(_battle: Battle, _me: Fighter) -> InputFrame:
	return frame()


## 只会连按冲刺，方向固定往一边绕。
func dasher(battle: Battle, me: Fighter) -> InputFrame:
	var foe := boss_near(battle, me)
	var away := toward(foe.global_position, me.global_position) if foe != null else Vector3.RIGHT
	var f := frame(away.rotated(Vector3.UP, 1.3) if (battle.ticks / 200) % 2 == 0 else away.rotated(Vector3.UP, -1.3))
	f.dodge = true
	return f


func hugger(battle: Battle, me: Fighter) -> InputFrame:
	var foe := boss_near(battle, me)
	if foe == null:
		return frame()
	# 不认真假，哪个近打哪个。
	for one in battle.foes:
		if one.def.id == &"roe_shade" and one.global_position.distance_to(me.global_position) < foe.global_position.distance_to(me.global_position):
			foe = one
	var way := toward(me.global_position, foe.global_position)
	var near: bool = me.global_position.distance_to(foe.global_position) < foe.radius() + me.radius() + 0.5
	var f := frame(Vector3.ZERO if near else way, way)
	press(f, near or me.global_position.distance_to(foe.global_position) < 2.4)
	return f


func press(f: InputFrame, on: bool) -> void:
	swing += 1
	f.attack = on and swing % 4 == 0
	f.attack_held = on and swing % 4 < 2


## 会看的人：每样东西按它该怎么拆来应对。
func reader(battle: Battle, me: Fighter) -> InputFrame:
	var party_now: RefCounted = battle.encounter
	var here := me.global_position
	var foe := boss_near(battle, me)
	# 一、眼前有能打掉的，转过去打掉。
	var piece := threat(battle, me)
	if piece != null:
		var way := toward(here, piece.global_position)
		var gap: float = here.distance_to(piece.global_position) - piece.radius()
		var f := frame(Vector3.ZERO, way)
		var close: float = (piece.last_motion.length() + 0.001) * 8.0
		press(f, gap < 1.7 + close)
		if piece.def.id == &"duel_pit":
			# 法棍连招的第四下抬手慢，要早一点挥。
			f.attack = gap < 1.5 + piece.speed() / 60.0 * (16.0 if piece.returns == 3 else 9.0) and me.state == me.State.FREE
			f.attack_held = false
		if piece.def.id == &"small_roe":
			f.move = -way * 0.6
		return f
	# 地上的一圈浪推过来，迎着冲过去。
	for wave in battle.waves:
		var far: float = here.distance_to(wave.at)
		if wave.def.arc_deg < 360.0 and toward(wave.at, here).angle_to(wave.way) > deg_to_rad(wave.def.arc_deg) * 0.5 + 0.03:
			continue
		if far > wave.radius and far - wave.radius < 1.1:
			var f := frame(toward(here, wave.at))
			f.dodge = true
			return f
	# 二、浪：往缺口走。
	for surge in upcoming(battle):
		var ahead: float = here.dot(surge.way) + 0.6 - surge.front
		if ahead < 0.0:
			continue
		var off: float = surge.gap - here.dot(surge.side)
		if absf(off) > 0.35:
			return frame(surge.side * signf(off))
		return frame()
	if foe == null:
		# 都坐在传送带上，打不动，只管走位。
		return frame(step_out(battle, me))
	# 飞片：站到两片的路中间等它们回来。回来的那几片在上面第一条里打。
	if foe.acting(&"slices"):
		var lane: Vector3 = foe.facing.rotated(Vector3.UP, deg_to_rad(foe.def.slice_turn) * 0.5)
		var spot: Vector3 = foe.global_position + lane * 4.6
		var f := frame(flat(spot - here) if here.distance_to(spot) > 0.15 else Vector3.ZERO, lane)
		f.dodge = foe.run.clock > 30 and foe.run.clock < 46 and here.distance_to(spot) > 0.35
		if here.distance_to(foe.global_position) < 3.4:
			f.dodge = f.dodge and foe.run.clock > 38
		return f
	# 三、正在瞄自己的直线，横着让开；落点和引信，走出去。
	var step := step_out(battle, me)
	if step != Vector3.ZERO:
		var f := frame(step)
		f.dodge = panic(battle, me)
		return f
	# 四、安可：钻进圈里贴着走。
	if foe.acting(&"encore"):
		var far: float = here.distance_to(foe.global_position)
		var in_way := toward(here, foe.global_position)
		var f := frame(in_way if far > 1.35 else Vector3.ZERO, in_way)
		if far > 2.2 and foe.ringing() and absf(far - foe.ring_radius) < 1.0 and not foe.in_gap(-in_way):
			f.dodge = true
		press(f, far < 2.2)
		return f
	# 大鱼籽还在头上：冲过去打掉。
	if foe.acting(&"big_roe") and foe.rubbing() > 0.0:
		var in_way := toward(here, foe.global_position)
		var far: float = here.distance_to(foe.global_position)
		var f := frame(in_way if far > 1.6 else Vector3.ZERO, in_way)
		f.dodge = far > 3.0
		press(f, far < 2.6)
		return f
	# 果核滚过来或对攻时，先站远一点，等它飞到再打。
	if foe.acting(&"bowl") or foe.acting(&"duel"):
		var out := toward(foe.global_position, here)
		var far: float = here.distance_to(foe.global_position)
		return frame(out if far < 5.0 else (-out if far > 7.0 else Vector3.ZERO), -out)
	var real := foe
	if foe.acting(&"shades") or battle.foes.any(func(o: Node3D) -> bool: return o.def.id == &"roe_shade"):
		for one in party_now.stage:
			if one.acting(&"shades"):
				real = one
	var way := toward(here, real.global_position)
	var gap: float = here.distance_to(real.global_position)
	var f := frame(way if gap > 1.9 else Vector3.ZERO, way)
	press(f, gap < 2.5)
	return f


func upcoming(battle: Battle) -> Array:
	var out := []
	for one in battle.encounter.stage if battle.encounter != null else []:
		if one.acting(&"surge"):
			out.append_array(one.planned)
	out.append_array(battle.surges.filter(func(s: RefCounted) -> bool: return true))
	return out


func threat(battle: Battle, me: Fighter) -> Node3D:
	var best: Node3D
	var near := 4.6
	for one in battle.foes:
		if not one is Morsel or one.def.id in [&"roe_shade", &"juice_bomb"] or one.def.id == &"mango_slice" and one.row or one.untouchable() and one.def.id != &"duel_pit":
			continue
		if one.def.id == &"duel_pit" and (one.homeward or one.prey != me):
			continue
		if one.def.id == &"big_roe_piece" and one.on_head():
			continue
		var gap: float = one.global_position.distance_to(me.global_position)
		var reach := near + one.last_motion.length() * 12.0
		if gap < reach and (best == null or gap < best.global_position.distance_to(me.global_position)):
			best = one
	return best


## 脚下危险就挑一个最近的安全处走。
func step_out(battle: Battle, me: Fighter) -> Vector3:
	var here := me.global_position
	if danger(battle, here) <= 0.0:
		return Vector3.ZERO
	var best := Vector3.ZERO
	var least := INF
	for ring: float in [0.8, 1.6, 2.4]:
		for i in 16:
			var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
			var at := here + way * ring
			var cost := danger(battle, at) * 10.0 + ring + (20.0 if absf(at.x) > HALF.x or absf(at.z) > HALF.y else 0.0)
			if cost < least:
				least = cost
				best = way
	return best


## 站在这里会挨几样东西。
func danger(battle: Battle, here: Vector3) -> float:
	var sum := 0.0
	for one in battle.foes:
		if one.def.id == &"juice_bomb" and one.landing.distance_to(here) < 2.15:
			sum += 1.0
		if not one is Sushi or one.state != one.State.ATTACK or one.run == null:
			continue
		var off := flat(here - one.global_position)
		if one.def.id == &"eel_sushi" and one.charging() and (one.run.clock < one.run.def.first_open() or one.rushing()):
			if off.dot(one.facing) > -0.5 and off.dot(one.facing) < one.lane_long + 1.0 and absf(off.dot(one.facing.cross(Vector3.UP))) < 1.25:
				sum += 1.0
		if one.hopping() and one.landing.distance_to(here) < one.run.def.strikes[0].reach + 0.4 and one.run.clock < one.run.def.first_open() + 3:
			sum += 1.0
		if one.acting(&"ride_slices"):
			for from: Vector3 in one.row_from:
				if passes(from, one.row_way * 20.0, here, 0.8):
					sum += 1.0
		if one.acting(&"ride_waves") and one.run.clock < one.run.def.first_open():
			for way: Vector3 in one.crescent_ways():
				if toward(one.global_position, here).angle_to(way) < deg_to_rad(one.def.crescent.arc_deg) * 0.5 + 0.05:
					sum += 1.0
		if one.acting(&"slices") and one.run.clock < 60:
			for way in one.slice_ways():
				if off.dot(way) > 0.0 and absf(off.dot(way.cross(Vector3.UP))) < 0.85:
					sum += 1.0
	for wave in battle.waves:
		if wave.def.arc_deg < 360.0 and here.distance_to(wave.at) > wave.radius - 0.3 and toward(wave.at, here).angle_to(wave.way) < deg_to_rad(wave.def.arc_deg) * 0.5 + 0.05:
			sum += 1.0
	for shot in battle.shots:
		if shot.def.arc_height > 0.0 and shot.landing.distance_to(here) < 2.0:
			sum += 1.0
		elif shot.def.arc_height <= 0.0 and shot.team == &"foes" and passes(shot.at, shot.flight, here, shot.def.radius + 0.36):
			sum += 1.0
	for one in battle.foes:
		if one.def.id == &"mango_slice" and one.row and passes(one.global_position, one.flight, here, 0.8):
			sum += 1.0
	return sum


## 照现在的方向飞，一秒内会不会擦到这里。
func passes(at: Vector3, flight: Vector3, here: Vector3, wide: float) -> bool:
	var way := flat(flight).normalized()
	var off := flat(here - at)
	var ahead := off.dot(way)
	return ahead > -0.4 and ahead < flight.length() + 0.5 and (off - way * ahead).length() < wide


func panic(battle: Battle, me: Fighter) -> bool:
	for one in battle.foes:
		if one.def.id == &"eel_sushi" and one.charging() and one.rushing() and one.global_position.distance_to(me.global_position) < 3.5:
			return true
		if one is Sushi and one.airborne() and one.hopping() and one.run.def.first_open() - one.run.clock < 9:
			return true
	return false
