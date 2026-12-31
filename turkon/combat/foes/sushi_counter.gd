extends RefCounted
## 泗寿司这一场的总调度，画面和日志也从这里问。四只寿司、补位、轮次全记在这一处，别处不另记。
## 平时一只接一只出手；每只打过几轮，一起跳上传送带，罩着餐罩轮着各放一招，停下后全部转晕；整场只剩一只时它进狂暴。
## “场上还有没有敌人”把候补也算在内，见 battle.enemies_left，所以补位的空当不会开门。

const PartyDef = preload("../data/sushi_party_def.gd")
const Sushi = preload("sushi.gd")
const Morsel = preload("morsel.gd")
const DT := 1.0 / 60.0
## 没有房间时当作走得到的地方有这么大，外面照样围一圈柜台。
const PLAIN := Vector2(24.0, 20.0)
## 四个角的圆弧分成几段：场地粗一点，每一步都要拿它算；传送带细一点，坐在上面看得出顺不顺。
const FIELD_ARC := 6
const BELT_ARC := 18
## 贴着场边留的缝。
const GAP := 0.1

enum Part { TURNS, RIDE }

var battle: Node
var def: PartyDef
## 房间的轮廓（到墙）、走得到的场地（到柜台里侧，圆角）和传送带的中线（圆角），x、z 平面。
var outline := PackedVector2Array()
var shape := PackedVector2Array()
var belt := PackedVector2Array()
var belt_long := 0.0
var part := Part.TURNS
## 还没上场的，按顺序。
var waiting: Array[Resource] = []
## 在场而且还活着的。
var stage: Array[Sushi] = []
## 已经倒下的，和它们的 id（身子收走以后还查得到）。
var felled: Array[Node3D] = []
var beaten: Array[StringName] = []
var total := 0
## 正轮到谁出手。
var turn: Sushi
var pause := 24
var big_roe: Morsel
var closed := false
## 传送带走到了哪里，给画面转带子用。
var rolled := 0.0

var _spot: Callable
var _first := true
var _moves := 0
var _insets := {}
## 还没倒圆角的场地，和传送带每一点走了多远。
var _square := PackedVector2Array()
var _marks := PackedFloat32Array()
## 骑在带上的每一只：[在带上的位置, 跳上去走了几步, 从哪里跳的]。
var _riders := {}
var _throws := 0
var _thrower := 0
var _wait := 0
var _landing := 0
## 正出手的那只，最后一下放出去多久了。
var _since := 0


func _init(world: Node, definition: PartyDef, floor_shape: PackedVector2Array, spot: Callable) -> void:
	battle = world
	def = definition
	outline = floor_shape
	_spot = spot


func open() -> void:
	if outline.is_empty():
		var middle := Vector3.ZERO
		for fighter: Node3D in battle.fighters:
			middle += fighter.global_position / battle.fighters.size()
		var half := PLAIN * 0.5 + Vector2.ONE * def.counter_inset
		outline = [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]
		for i in outline.size():
			outline[i] += Vector2(middle.x, middle.z)
	_square = _shrink(outline, def.counter_inset)
	shape = rounded(_square, def.corner, FIELD_ARC)
	belt = rounded(_shrink(outline, def.belt_inset), def.corner + def.counter_inset - def.belt_inset, BELT_ARC)
	_marks = PackedFloat32Array([0.0])
	for i in belt.size():
		belt_long += belt[i].distance_to(belt[(i + 1) % belt.size()])
		_marks.append(belt_long)
	var line := def.roster.duplicate()
	for i in range(line.size() - 1, 0, -1):
		var j: int = battle.rng.randi_range(0, i)
		var swap: Resource = line[i]
		line[i] = line[j]
		line[j] = swap
	for i in def.order.size():
		for one: Resource in line:
			if one.id == def.order[i]:
				line.erase(one)
				line.insert(mini(i, line.size()), one)
				break
	if def.only_last:
		line.resize(1)
	waiting.assign(line)
	total = waiting.size()
	battle.note(&"encounter_open", {"encounter": self})
	_fill()
	_check_last()


func close() -> void:
	closed = true
	waiting.clear()


# --- 每一步 -------------------------------------------------------------

func step() -> void:
	rolled += (def.belt_speed if part == Part.RIDE else def.belt_idle) * DT
	_fill()
	_check_last()
	if part == Part.RIDE:
		_ride()
		return
	if turn != null:
		if turn.alive() and turn.state == Sushi.State.ATTACK and not _handed_on():
			return
		turn = null
		pause = _gap()
	if pause > 0:
		pause -= 1
		return
	if battle.living().is_empty():
		return
	if _ride_due():
		_board()
		return
	for next in _line_up():
		if next.take_turn():
			turn = next
			_since = 0
			_moves += 1
			next.last_turn = battle.ticks
			return


## 按人数写的一排数里取这一场用的那个。
func _by_crew(numbers: Array[int]) -> int:
	return numbers[clampi(battle.fighters.size(), 1, numbers.size()) - 1]


func _gap() -> int:
	if stage.size() == 1 and stage[0].enraged:
		return roundi(def.rage_gap_ticks / stage[0].tempo)
	return _by_crew(def.gap_ticks)


## 它要打人的都放出去了，后面只是收招，可以交给下一只。
func _handed_on() -> bool:
	var follow := _by_crew(def.follow_ticks)
	if follow < 0 or stage.size() < 2 or not turn.free_hands():
		return false
	_since += 1
	return _since > follow


## 站着的，最久没出手的排前面。前一个这会儿没有合适的招，就让给后一个。
func _line_up() -> Array[Sushi]:
	var line: Array[Sushi] = stage.filter(func(one: Sushi) -> bool: return one.state == Sushi.State.ROAM)
	line.sort_custom(func(a: Sushi, b: Sushi) -> bool: return a.last_turn < b.last_turn)
	return line


## 大鱼籽正在追人，或还在头上搓。
func roe_out() -> bool:
	return is_instance_valid(big_roe) and big_roe.alive() and not big_roe.gone()


## 还在场上弹、会伤人的滚地果核有几颗。
func pits_out() -> int:
	var count := 0
	for foe: Node3D in battle.foes:
		if foe is Morsel and foe.def.id == &"bowl_pit" and not foe.returned and not foe.gone():
			count += 1
	return count


## 滚地的果核碎掉收场。
func sweep_pits() -> void:
	for foe: Node3D in battle.foes:
		if foe is Morsel and foe.def.id == &"bowl_pit" and not foe.gone():
			foe.leaving = true
			battle.note(&"pit_break", {"at": foe.global_position})


## 果核一次滚两颗，前两颗还在就不再滚，同屏最多两颗；快上传送带了也不滚，免得弹到一半收走。
func allows(action: Resource) -> bool:
	if action.id == &"bowl" and (pits_out() > 0 or (stage.size() > 1 and _moves >= _by_crew(def.ride_after) * stage.size())):
		return false
	return not roe_out() or not action.id in def.wide


## 场上的人现在少受几成伤。
func guard() -> float:
	for one in stage:
		if one.guarding():
			return def.guard
	return 0.0


## 最近挨过打的同伴，没有就是空的。
func in_need(me: Sushi, memory: int) -> Sushi:
	var best: Sushi
	for one in stage:
		if one != me and one.alive() and battle.ticks - one.struck_at <= memory and (best == null or one.struck_at > best.struck_at):
			best = one
	return best


# --- 上场、倒下、最后一只 -----------------------------------------------

func _fill() -> void:
	var want: int = def.on_stage[clampi(battle.fighters.size(), 1, def.on_stage.size()) - 1]
	while stage.size() < want and not waiting.is_empty():
		var next: Resource = waiting.pop_front()
		var one: Sushi = battle.add_foe(next, _entry(next.radius))
		one.counter = self
		one.warm = def.opening_ticks if _first else def.entry_ticks
		stage.append(one)
	_first = false


func fell(one: Sushi) -> void:
	felled.append(one)
	beaten.append(one.def.id)
	stage.erase(one)
	_riders.erase(one)
	if turn == one:
		turn = null
		pause = _gap()
	battle.note(&"sushi_down", {"foe": one, "at": one.global_position, "left": stage.size() + waiting.size()})


## 它倒下时整场是不是就结束了。两只同一步倒下，只有后清走的那只算。
func finishes(one: Sushi) -> bool:
	if one in felled:
		return felled.size() == total
	return waiting.is_empty() and stage.all(func(other: Sushi) -> bool: return other == one or not other.alive())


## 整场只剩它一个。正倒着就让人先打完这个窗口，等它站起来再进狂暴。
func _check_last() -> void:
	if stage.size() != 1 or not waiting.is_empty() or stage[0].enraged or not stage[0].alive():
		return
	if stage[0].lying():
		return
	if part == Part.RIDE:
		part = Part.TURNS
		_riders.clear()
	turn = null
	pause = def.rage_gap_ticks
	stage[0].enrage(def.rage_ticks)


func _entry(body: float) -> Vector3:
	if _spot.is_valid():
		return inside(_spot.call(battle, body), body + 0.4)
	var best := Vector3.ZERO
	var most := -INF
	for i in 24:
		var at := inside(centre() + Vector3.FORWARD.rotated(Vector3.UP, battle.rng.randf() * TAU) * battle.rng.randf_range(1.0, 7.0), 2.0)
		var room := 6.0
		for other: Node3D in battle.living() + stage:
			room = minf(room, at.distance_to(other.global_position))
		if room > most:
			most = room
			best = at
	return best


# --- 转盘合击 -----------------------------------------------------------

## 每只都出过几次手，就等大家都站着的时候一起上。有谁老是倒着，多打两招以后不等它了。
func _ride_due() -> bool:
	var need := _by_crew(def.ride_after) * stage.size()
	if stage.size() < 2 or _moves < need or roe_out():
		return false
	# 果核让它弹完，多等几招；再久就不等了。
	if pits_out() > 0 and _moves < need + 4:
		return false
	var up := 0
	for one in stage:
		if one.state == Sushi.State.ENTER or one.state == Sushi.State.OPENING:
			return false
		# 东西已经放出去、只剩收招的，跳上去时直接收掉。
		up += 1 if one.state == Sushi.State.ROAM or (one.state == Sushi.State.ATTACK and one.free_hands()) else 0
	return up == stage.size() or (up > 0 and _moves >= need + 2)


func _board() -> void:
	part = Part.RIDE
	_moves = 0
	_throws = 0
	_thrower = 0
	_wait = def.hop_ticks + 6
	_landing = 0
	_riders.clear()
	sweep_pits()
	for one in stage:
		if one.state == Sushi.State.ATTACK and one.free_hands():
			one.recover()
		if one.state == Sushi.State.ROAM:
			_riders[one] = [belt_near(one.global_position), 0, one.global_position]
			one.riding = true
	battle.note(&"ride", {"encounter": self})


func _ride() -> void:
	for one: Sushi in _riders.keys():
		# 罩着餐罩打不倒。只防着别处把它放倒。
		if not one.alive() or one.lying():
			one.riding = false
			_riders.erase(one)
			continue
		var place: Array = _riders[one]
		place[0] = fposmod(place[0] + def.belt_speed * DT, belt_long)
		place[1] += 1
	if _riders.is_empty():
		_stop()
		return
	if turn != null:
		if turn.alive() and turn.state == Sushi.State.ATTACK:
			return
		turn = null
	if _landing > 0:
		_landing -= 1
		return
	if _wait > 0:
		_wait -= 1
		return
	if _throws >= maxi(def.least_throws, _riders.size()):
		_stop()
		return
	if battle.living().is_empty():
		return
	var line := _riders.keys()
	turn = line[_thrower % line.size()]
	_thrower += 1
	_throws += 1
	turn.ride_move()


## 刚放出去的东西还要多久才从人身边过去。过去以后下一只才抬手。
func thrown(flight: int) -> void:
	_landing = flight
	_wait = def.throw_gap_ticks if _throws < maxi(def.least_throws, _riders.size()) else def.stop_ticks


func _stop() -> void:
	part = Part.TURNS
	turn = null
	pause = _by_crew(def.gap_ticks)
	battle.note(&"ride_over", {"encounter": self})
	for one: Sushi in _riders:
		one.tumble()
	_riders.clear()


## 骑在带上的这一步该在哪里。前一小段是从地上跳上去。
func ride_spot(one: Sushi) -> Vector3:
	var place: Array = _riders[one]
	return place[2].lerp(belt_at(place[0]), smoothstep(0.0, 1.0, float(place[1]) / def.hop_ticks))


## 跳上带的那一下走到几成，1 是已经坐稳。
func ride_hop(one: Sushi) -> float:
	return clampf(float(_riders[one][1]) / def.hop_ticks, 0.0, 1.0) if _riders.has(one) else 1.0


# --- 飞出来的小东西 -----------------------------------------------------

func serve(piece: Resource, at: Vector3, boss: Sushi) -> Morsel:
	var one: Morsel = battle.add_foe(piece, Vector3(at.x, 0.0, at.z))
	one.counter = self
	one.boss = boss
	one.action_id = boss.run.id if boss.run != null else 0
	return one


# --- 场地 ---------------------------------------------------------------

func centre() -> Vector3:
	var middle := Vector2.ZERO
	for p in shape:
		middle += p / shape.size()
	return Vector3(middle.x, 0.0, middle.y)


func _inset(by: float) -> PackedVector2Array:
	if not _insets.has(by):
		_insets[by] = _shrink(shape, by)
	return _insets[by]


## 整圈往里缩 by 米，缩碎了就留最大的一块。
static func _shrink(line: PackedVector2Array, by: float) -> PackedVector2Array:
	var best := line
	var most := -1.0
	for one in Geometry2D.offset_polygon(line, -by, Geometry2D.JOIN_MITER):
		var size := 0.0
		for i in one.size():
			size += one[i].cross(one[(i + 1) % one.size()])
		if absf(size) > most:
			most = absf(size)
			best = one
	return best


## 把每个角换成半径 radius 的圆弧，一个角分成 pieces 段。画面砌柜台和墙也用它。
static func rounded(line: PackedVector2Array, radius: float, pieces: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in line.size():
		var here := line[i]
		var back := here.direction_to(line[posmod(i - 1, line.size())])
		var on := here.direction_to(line[(i + 1) % line.size()])
		var half := absf(back.angle_to(on)) * 0.5
		# 本来就几乎是直的，不用动。
		if half > deg_to_rad(80.0) or radius <= 0.0:
			out.append(here)
			continue
		var reach := radius / tan(half)
		var middle := here + (back + on).normalized() * radius / sin(half)
		var from := (here + back * reach) - middle
		var turn := from.angle_to((here + on * reach) - middle)
		for k in pieces + 1:
			out.append(middle + from.rotated(turn * k / pieces))
	return out


## 从 from 往 way 走多远碰到对面的场边，身子有 body 那么宽。
## 从柜台上（场地外面）往里出发也行，先进场再碰到对面才算；朝外走就是零。
func edge(from: Vector3, way: Vector3, body: float) -> float:
	var line := _inset(body + GAP)
	var a := Vector2(from.x, from.z)
	var within := Geometry2D.is_point_in_polygon(a, line)
	var b := a + Vector2(way.x, way.z) * 100.0
	var near := INF
	var next := INF
	for i in line.size():
		var hit: Variant = Geometry2D.segment_intersects_segment(a, b, line[i], line[(i + 1) % line.size()])
		if hit == null:
			continue
		var far := a.distance_to(hit)
		if far < near - 0.001:
			next = near
			near = far
		elif far > near + 0.001:
			next = minf(next, far)
	if within:
		return near if near < INF else 0.0
	return next if next < INF else 0.0


## 离 at 最近的那条直边，按没倒圆角的长度算：[一头, 另一头, 朝里的方向]。
func side_near(at: Vector3) -> Array[Vector3]:
	var p := Vector2(at.x, at.z)
	var near := INF
	var out: Array[Vector3] = []
	for i in _square.size():
		var a := _square[i]
		var b := _square[(i + 1) % _square.size()]
		var far := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
		if far < near:
			near = far
			var n := (b - a).orthogonal().normalized()
			var inward := Vector3(n.x, 0.0, n.y)
			if inward.dot(centre() - Vector3(a.x, 0.0, a.y)) < 0.0:
				inward = -inward
			out = [Vector3(a.x, 0.0, a.y), Vector3(b.x, 0.0, b.y), inward]
	return out


## 碰到的那段场边朝里的方向，用来反弹。
func edge_normal(from: Vector3, way: Vector3, body: float) -> Vector3:
	var line := _inset(body + GAP)
	var a := Vector2(from.x, from.z) - Vector2(way.x, way.z) * 0.3
	var b := a + Vector2(way.x, way.z) * 100.0
	var near := INF
	var out := -way
	for i in line.size():
		var p := line[i]
		var q := line[(i + 1) % line.size()]
		var hit: Variant = Geometry2D.segment_intersects_segment(a, b, p, q)
		if hit != null and a.distance_to(hit) < near:
			near = a.distance_to(hit)
			var n := (q - p).orthogonal().normalized()
			out = Vector3(n.x, 0.0, n.y)
			if out.dot(way) > 0.0:
				out = -out
	return out


## 不在场里的点拉回场里，离边至少 margin。
func inside(at: Vector3, margin: float) -> Vector3:
	var line := _inset(margin)
	var p := Vector2(at.x, at.z)
	if Geometry2D.is_point_in_polygon(p, line):
		return at
	var best := p
	var near := INF
	for i in line.size():
		var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[(i + 1) % line.size()])
		if p.distance_to(q) < near:
			near = p.distance_to(q)
			best = q
	return Vector3(best.x, 0.0, best.y)


## 沿着某个方向量，场地从哪到哪。
func extent(way: Vector3) -> Vector2:
	var out := Vector2(INF, -INF)
	for p in shape:
		var d := p.x * way.x + p.y * way.z
		out = Vector2(minf(out.x, d), maxf(out.y, d))
	return out


## 往后跳开的落脚点：离玩家越远越好，但不超过 far_most，再远就跳出画面、看不见它在准备什么了。
func far_spot(from: Vector3, reach: float) -> Vector3:
	var best := from
	var most := -INF
	for i in 16:
		var at := inside(from + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0) * reach, 1.8)
		var room := INF
		for fighter: Node3D in battle.living():
			room = minf(room, at.distance_to(fighter.global_position))
		room = minf(room, 2.0 * def.far_most - room)
		if room > most:
			most = room
			best = at
	return best


func belt_at(s: float) -> Vector3:
	s = fposmod(s, belt_long)
	var i := clampi(_marks.bsearch(s) - 1, 0, belt.size() - 1)
	var p := belt[i].lerp(belt[(i + 1) % belt.size()], (s - _marks[i]) / maxf(_marks[i + 1] - _marks[i], 0.001))
	return Vector3(p.x, 0.0, p.y)


func belt_near(at: Vector3) -> float:
	var p := Vector2(at.x, at.z)
	var near := INF
	var best := 0.0
	var gone := 0.0
	for i in belt.size():
		var a := belt[i]
		var b := belt[(i + 1) % belt.size()]
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		if p.distance_to(q) < near:
			near = p.distance_to(q)
			best = gone + a.distance_to(q)
		gone += a.distance_to(b)
	return best


## 从 from 到 to 沿带走哪边近：正是顺着，负是倒着，大小是还差多远。
func belt_way(from: float, to: float) -> float:
	var ahead := fposmod(to - from, belt_long)
	return ahead if ahead <= belt_long * 0.5 else ahead - belt_long
