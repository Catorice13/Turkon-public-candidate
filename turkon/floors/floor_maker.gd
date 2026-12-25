extends RefCounted
## 由种子生成一层地图。只做数据计算，不碰场景树，可以放到别的线程里跑。
## 做法：先抽数量和“首领是第几间”，再逐间接出最短路线和支路，最后补环路和暗门。
## 生成时第二地块总在第一地块的 +x 一侧，两边隔着一条分界线；完成后再随机转向和镜像。

const Plan = preload("floor_plan.gd")
const Rules = preload("floor_rules.gd")
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const MOST_RETRIES := 400
## 每接一间房试多少个位置，取最合适的。
const TRIES := 26
const TRIES_ONE_WAY := 60
## 走暗门抄近路时，首领也不能早于第几间。
const EARLIEST_BOSS := 4
## 门中心到这条边两端至少多远。
const DOOR_MARGIN := 3
## 走廊每一段至少多长，拐角两侧才放得下墙。
const LEAST_LEG := 5
const FAR := 1 << 20

var _rng := RandomNumberGenerator.new()
var _rules: Rules
var _plan: Plan
## 已经占用的矩形，和它们属于哪间房、哪条走廊。
var _rooms: Array[Rect2i] = []
var _room_of: Array[int] = []
var _lanes: Array[Rect2i] = []
## 房间左边界必须不小于它。第一地块不受限。
var _line := -FAR
var _box := Rect2i()


static func make(rules: Rules, seed_value: int) -> Plan:
	return new()._make(rules, seed_value)


func _make(rules: Rules, seed_value: int) -> Plan:
	_rules = rules
	_rng.seed = seed_value
	var lots := _draw_lots()
	for retry in MOST_RETRIES:
		_plan = Plan.new()
		_plan.seed_used = seed_value
		_plan.retries = retry
		_plan.door_width = rules.door_width
		if _build(lots):
			_finish()
			return _plan
	push_error("种子 %d 试了 %d 次仍排不下这一层，请放宽生成规则。" % [seed_value, MOST_RETRIES])
	return null


# --- 抽签 ---------------------------------------------------------------

func _pick(table: Dictionary) -> Variant:
	var sum := 0.0
	for key: Variant in table:
		sum += table[key]
	var roll := _rng.randf() * sum
	for key: Variant in table:
		roll -= table[key]
		if roll < 0.0:
			return key
	return table.keys()[-1]


## 每个地块一份：路线上依次有哪些房间，另外还有哪些支路房间。
func _draw_lots() -> Dictionary:
	var pool := {Plan.Kind.FIGHT: _pick(_rules.fights), Plan.Kind.REWARD: _pick(_rules.rewards), Plan.Kind.EVENT: _pick(_rules.events)}
	var total: int = 2 + pool[Plan.Kind.FIGHT] + pool[Plan.Kind.REWARD] + pool[Plan.Kind.EVENT]
	var orders := {}
	for order: int in _rules.boss_order:
		if order >= EARLIEST_BOSS and order <= total - _rules.least_spare:
			orders[order] = _rules.boss_order[order]
	var order: int = _pick(orders)
	var pull := {Plan.Kind.FIGHT: _rules.path_pull.x, Plan.Kind.REWARD: _rules.path_pull.y, Plan.Kind.EVENT: _rules.path_pull.z}
	var middle: Array[int] = []
	for i in order - 2:
		var left := {}
		for kind: int in pool:
			if pool[kind] > 0:
				left[kind] = pool[kind] * pull[kind]
		# 直奔首领也至少要打一场。
		var kind: int = Plan.Kind.FIGHT if i == order - 3 and not middle.has(Plan.Kind.FIGHT) else _pick(left)
		pool[kind] -= 1
		middle.append(kind)
	for i in range(middle.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var swap := middle[i]
		middle[i] = middle[j]
		middle[j] = swap
	# 单向门前至少两间（含起点），门后至少两间（含首领）。
	var cut := _rng.randi_range(1, order - 3)
	var path: Array = [[Plan.Kind.REST] + middle.slice(0, cut), middle.slice(cut) + [Plan.Kind.BOSS]]
	var spare: Array[int] = []
	for kind: int in pool:
		for i in pool[kind]:
			spare.append(kind)
	var side: Array = [[], []]
	while not spare.is_empty():
		var kind: int = spare.pop_at(_rng.randi_range(0, spare.size() - 1))
		var sizes := [path[0].size() + side[0].size(), path[1].size() + side[1].size()]
		var plot := 0 if _rng.randf() * (sizes[0] + sizes[1]) < sizes[1] else 1
		# 先保证两边都不低于下限。
		for p in 2:
			if sizes[p] < _rules.least_in_plot and sizes[p] <= sizes[1 - p]:
				plot = p
		side[plot].append(kind)
	return {"path": path, "side": side, "loops": [_pick(_rules.loops), _pick(_rules.loops)], "order": order}


# --- 排布 ---------------------------------------------------------------

func _build(lots: Dictionary) -> bool:
	_rooms.clear()
	_room_of.clear()
	_lanes.clear()
	_line = -FAR
	var first := _new_room(Plan.Kind.REST, 0)
	_shape(first)
	first.on_path = true
	_box = first.bounds
	_settle_room(first)
	var last := first
	for kind: int in lots.path[0].slice(1):
		last = _attach(last, kind, 0)
		if last == null:
			return false
		last.on_path = true
	if not _branch(lots.side[0], 0):
		return false
	# 分界线：第一地块最靠右的边再让开一段。
	_line = _box.end.x + _rules.room_gap
	var gate := last
	last = _attach_one_way(gate, lots.path[1][0])
	if last == null:
		return false
	last.on_path = true
	_box = last.bounds
	for kind: int in lots.path[1].slice(1):
		last = _attach(last, kind, 1)
		if last == null:
			return false
		last.on_path = true
	_plan.boss = last.index
	if not _branch(lots.side[1], 1):
		return false
	for plot in 2:
		_add_loops(plot, lots.loops[plot], lots.order)
	return _add_secret()


func _new_room(kind: Plan.Kind, plot: int) -> Plan.Room:
	var room := Plan.Room.new()
	room.index = _plan.rooms.size()
	room.kind = kind
	room.plot = plot
	_plan.rooms.append(room)
	return room


func _settle_room(room: Plan.Room) -> void:
	for rect in Plan.rects_of(room.bounds, room.cuts):
		_rooms.append(rect)
		_room_of.append(room.index)
	_box = _box.merge(room.bounds)


func _settle_link(a: int, b: int, points: Array[Vector2i], way: Plan.Way) -> void:
	var link := Plan.Link.new()
	link.index = _plan.links.size()
	link.way = way
	link.a = a
	link.b = b
	link.width = _rules.corridor_width
	link.points = PackedVector2Array(points)
	_plan.links.append(link)
	_plan.rooms[a].links.append(link.index)
	_plan.rooms[b].links.append(link.index)
	for i in points.size() - 1:
		_lanes.append(Plan.lane_rect(link, i))


## 支路房间接在同一地块的任意房间上，首领房除外。偏向门少的，也偏向刚接出来的支路。
func _branch(kinds: Array, plot: int) -> bool:
	for kind: int in kinds:
		var hosts := {}
		for room in _plan.rooms:
			if room.plot == plot and room.kind != Plan.Kind.BOSS and room.links.size() < 4:
				hosts[room] = (1.0 if room.on_path else 1.6) / (1 + room.links.size())
		var done := false
		while not done and not hosts.is_empty():
			var host: Plan.Room = _pick(hosts)
			hosts.erase(host)
			done = _attach(host, kind, plot) != null
		if not done:
			return false
	return true


# --- 接一间房 -----------------------------------------------------------

func _attach(from: Plan.Room, kind: Plan.Kind, plot: int) -> Plan.Room:
	var trial := Plan.Room.new()
	trial.kind = kind
	var best := INF
	var bounds := Rect2i()
	var cuts: Array[Vector3i] = []
	var lane: Array[Vector2i] = []
	var origin := _plan.rooms[0].center()
	for i in TRIES:
		var side := _rng.randi_range(0, 3)
		var out := _door_on(from.bounds, from.cuts, side)
		if out.x == FAR:
			continue
		var heading := DIRS[side]
		var points: Array[Vector2i] = [out]
		var at := out + heading * _leg()
		points.append(at)
		if _rng.randf() < _rules.bend_chance:
			var turn := Vector2i(-heading.y, heading.x) * (1 if _rng.randf() < 0.5 else -1)
			at += turn * _leg()
			points.append(at)
			if _rng.randf() < 0.5:
				at += heading * _leg()
				points.append(at)
			else:
				heading = turn
		if not _dock(trial, at, heading) or not _free(trial, points, from.index):
			continue
		var grown := _box.merge(trial.bounds)
		var score := float(grown.size.x + grown.size.y) + _rng.randf() * 22.0
		if kind == Plan.Kind.BOSS:
			# 首领房往远处摆。
			score = -trial.center().distance_to(origin) + _rng.randf() * 12.0
		if score < best:
			best = score
			bounds = trial.bounds
			cuts = trial.cuts
			lane = points
	return _accept(from, kind, plot, bounds, cuts, lane, Plan.Way.OPEN) if best < INF else null


## 单向门走廊要一直伸过分界线，所以可以长一些。
func _attach_one_way(from: Plan.Room, kind: Plan.Kind) -> Plan.Room:
	var trial := Plan.Room.new()
	trial.kind = kind
	var best := INF
	var bounds := Rect2i()
	var cuts: Array[Vector3i] = []
	var lane: Array[Vector2i] = []
	for i in TRIES_ONE_WAY:
		var side: int = [1, 1, 0, 2][_rng.randi_range(0, 3)]
		var out := _door_on(from.bounds, from.cuts, side)
		if out.x == FAR:
			continue
		var points: Array[Vector2i] = [out]
		var at := out
		var heading := Vector2i.RIGHT
		if side != 1:
			at += DIRS[side] * _rng.randi_range(LEAST_LEG, 16)
			points.append(at)
		elif _rng.randf() < 0.4:
			at += Vector2i(_rng.randi_range(LEAST_LEG, 12), 0)
			points.append(at)
			at += Vector2i(0, _rng.randi_range(LEAST_LEG, 16) * (1 if _rng.randf() < 0.5 else -1))
			points.append(at)
		at.x = maxi(_line, at.x + LEAST_LEG + 1) + _rng.randi_range(0, 4)
		points.append(at)
		var length := _length(points)
		if length > _rules.one_way_reach or not _dock(trial, at, heading) or not _free(trial, points, from.index):
			continue
		# 短一点，并且靠近第一地块的中线，暗门才容易接上。
		var score := length + 0.5 * absf(trial.center().y - _box.get_center().y) + _rng.randf() * 14.0
		if score < best:
			best = score
			bounds = trial.bounds
			cuts = trial.cuts
			lane = points
	return _accept(from, kind, 1, bounds, cuts, lane, Plan.Way.ONE_WAY) if best < INF else null


func _accept(from: Plan.Room, kind: Plan.Kind, plot: int, bounds: Rect2i, cuts: Array[Vector3i], lane: Array[Vector2i], way: Plan.Way) -> Plan.Room:
	var room := _new_room(kind, plot)
	room.bounds = bounds
	room.cuts = cuts
	_settle_link(from.index, room.index, lane, way)
	_settle_room(room)
	return room


func _leg() -> int:
	return _rng.randi_range(maxi(_rules.corridor_length.x, LEAST_LEG), _rules.corridor_length.y)


## 把房间摆到走廊尽头：门开在迎面那条边上。
func _dock(room: Plan.Room, at: Vector2i, heading: Vector2i) -> bool:
	_shape(room)
	var side := DIRS.find(-heading)
	var door := _door_on(room.bounds, room.cuts, side)
	if door.x == FAR:
		return false
	room.bounds.position += at - door
	return room.bounds.position.x >= _line


## 这条边上随机一个能开门的位置，放不下时 x 为 FAR。
func _door_on(bounds: Rect2i, cuts: Array[Vector3i], side: int) -> Vector2i:
	var span := _span(bounds, cuts, side)
	if span.y < span.x:
		return Vector2i(FAR, FAR)
	return _on_side(bounds, side, _rng.randi_range(span.x, span.y))


static func _span(bounds: Rect2i, cuts: Array[Vector3i], side: int) -> Vector2i:
	match side:
		0:
			return Vector2i(bounds.position.x + cuts[0].x + DOOR_MARGIN, bounds.end.x - cuts[1].x - DOOR_MARGIN)
		1:
			return Vector2i(bounds.position.y + cuts[1].y + DOOR_MARGIN, bounds.end.y - cuts[2].y - DOOR_MARGIN)
		2:
			return Vector2i(bounds.position.x + cuts[3].x + DOOR_MARGIN, bounds.end.x - cuts[2].x - DOOR_MARGIN)
	return Vector2i(bounds.position.y + cuts[0].y + DOOR_MARGIN, bounds.end.y - cuts[3].y - DOOR_MARGIN)


static func _on_side(bounds: Rect2i, side: int, along: int) -> Vector2i:
	match side:
		0:
			return Vector2i(along, bounds.position.y)
		1:
			return Vector2i(bounds.end.x, along)
		2:
			return Vector2i(along, bounds.end.y)
	return Vector2i(bounds.position.x, along)


# --- 形状 ---------------------------------------------------------------

func _shape(room: Plan.Room) -> void:
	var size := _rules.fight_size
	var shapes := _rules.big_shapes
	match room.kind:
		Plan.Kind.REST:
			size = _rules.rest_size
			shapes = _rules.small_shapes
		Plan.Kind.REWARD:
			size = _rules.reward_size
			shapes = _rules.small_shapes
		Plan.Kind.EVENT:
			size = _rules.event_size
			shapes = _rules.small_shapes
		Plan.Kind.BOSS:
			size = _rules.boss_size
			shapes = _rules.boss_shapes
	var w := _rng.randi_range(size.x, size.y)
	var h := _rng.randi_range(size.z, size.w)
	if _rng.randf() < 0.5:
		var swap := w
		w = h
		h = swap
	room.bounds = Rect2i(0, 0, w, h)
	var cuts: Array[Vector3i] = [Plan.NO_CUT, Plan.NO_CUT, Plan.NO_CUT, Plan.NO_CUT]
	var corner := _rng.randi_range(0, 3)
	match _pick(shapes):
		&"ell":
			cuts[corner] = _notch(w, h, 0.32, 0.48)
		&"octagon":
			var slope := _rng.randi_range(2, maxi(2, mini(w, h) / 4))
			for i in 4:
				cuts[i] = Vector3i(slope, slope, Plan.CHAMFER)
		&"tee":
			var notch := _notch(w, h, 0.22, 0.30)
			cuts[corner] = notch
			cuts[(corner + 1) % 4] = notch
		&"zed":
			cuts[corner] = _notch(w, h, 0.24, 0.36)
			cuts[(corner + 2) % 4] = _notch(w, h, 0.24, 0.36)
		&"cross":
			var notch := _notch(w, h, 0.12, 0.20)
			for i in 4:
				cuts[i] = notch
	room.cuts = cuts


func _notch(w: int, h: int, least: float, most: float) -> Vector3i:
	return Vector3i(maxi(2, roundi(w * _rng.randf_range(least, most))), maxi(2, roundi(h * _rng.randf_range(least, most))), Plan.STEP)


# --- 避让 ---------------------------------------------------------------

## 新房间和通向它的走廊都不能碰到别的东西。from 是走廊的起点房间。
func _free(room: Plan.Room, points: Array[Vector2i], from: int) -> bool:
	var rects := Plan.rects_of(room.bounds, room.cuts)
	for rect in rects:
		var wide := rect.grow(_rules.room_gap)
		for taken in _rooms:
			if wide.intersects(taken):
				return false
		wide = rect.grow(_rules.corridor_gap)
		for taken in _lanes:
			if wide.intersects(taken):
				return false
	return _lane_free(points, from, -1) and _lane_clear(points, rects)


## 走廊不碰其他房间和走廊；和两端的房间只在门口相接。
func _lane_free(points: Array[Vector2i], a: int, b: int) -> bool:
	var line := PackedVector2Array(points)
	for i in points.size() - 1:
		var rect := Plan.segment_rect(line, i, _rules.corridor_width)
		var wide := rect.grow(_rules.corridor_gap)
		for taken in _lanes:
			if wide.intersects(taken):
				return false
		for k in _rooms.size():
			if _room_of[k] != a and _room_of[k] != b and wide.intersects(_rooms[k]):
				return false
	for end: int in [a, b]:
		if end >= 0:
			var own: Array[Rect2i] = []
			for k in _rooms.size():
				if _room_of[k] == end:
					own.append(_rooms[k])
			if not _lane_clear(points, own):
				return false
	return true


## 去掉门口那一截以后，走廊不贴着自己连接的房间走。
func _lane_clear(points: Array[Vector2i], rects: Array[Rect2i]) -> bool:
	var trimmed := points.duplicate()
	trimmed[0] += (points[1] - points[0]).sign() * 2
	trimmed[-1] += (points[-2] - points[-1]).sign() * 2
	var line := PackedVector2Array(trimmed)
	for i in line.size() - 1:
		var wide := Plan.segment_rect(line, i, _rules.corridor_width).grow(1)
		for rect in rects:
			if wide.intersects(rect):
				return false
	return true


# --- 环路与暗门 ---------------------------------------------------------

func _add_loops(plot: int, wanted: int, order: int) -> void:
	var pairs: Array[Array] = []
	for a in _plan.rooms:
		for b in _plan.rooms:
			if a.index < b.index and a.plot == plot and b.plot == plot and a.index != _plan.boss and b.index != _plan.boss \
					and a.links.size() < 4 and b.links.size() < 4 and not _linked(a.index, b.index):
				pairs.append([a.index, b.index])
	while wanted > 0 and not pairs.is_empty():
		var pair: Array = pairs.pop_at(_rng.randi_range(0, pairs.size() - 1))
		var lane := _lane_between(_plan.rooms[pair[0]], _plan.rooms[pair[1]], _rules.loop_reach)
		if lane.is_empty():
			continue
		_settle_link(pair[0], pair[1], lane, Plan.Way.OPEN)
		if _plan.boss_order() < order:
			# 环路抄了近路，首领就不是抽中的第几间了。
			_drop_last_link()
			continue
		wanted -= 1


func _add_secret() -> bool:
	var pass_way := _plan.one_way()
	var from_start := _plan.orders(_plan.start)
	var best := INF
	var chosen: Array[Vector2i] = []
	var ends := Vector2i.ZERO
	for a in _plan.rooms:
		if a.plot != 0 or a.links.size() >= 4:
			continue
		for b in _plan.rooms:
			if b.plot != 1 or b.index == _plan.boss or b.links.size() >= 4:
				continue
			if from_start[a.index] + _plan.orders(b.index)[_plan.boss] < EARLIEST_BOSS:
				continue
			# 和单向门连着同样两间就没有意义了。
			if a.index == pass_way.a and b.index == pass_way.b:
				continue
			var gap := b.bounds.position.x - a.bounds.end.x
			if gap > _rules.secret_reach or gap > best:
				continue
			var lane := _lane_between(a, b, _rules.secret_reach)
			if lane.is_empty():
				continue
			var length := _length(lane) + _rng.randf() * 12.0
			if length < best:
				best = length
				chosen = lane
				ends = Vector2i(a.index, b.index)
	if chosen.is_empty():
		return false
	_settle_link(ends.x, ends.y, chosen, Plan.Way.SECRET)
	return true


func _linked(a: int, b: int) -> bool:
	for i in _plan.rooms[a].links:
		if _plan.links[i].other(a) == b:
			return true
	return false


func _drop_last_link() -> void:
	var link: Plan.Link = _plan.links.pop_back()
	_plan.rooms[link.a].links.erase(link.index)
	_plan.rooms[link.b].links.erase(link.index)
	_lanes.resize(_lanes.size() - (link.points.size() - 1))


## 在两间已经摆好的房之间找一条走得通的走廊，找不到为空。
func _lane_between(a: Plan.Room, b: Plan.Room, reach: int) -> Array[Vector2i]:
	var best := reach + 1
	var out: Array[Vector2i] = []
	for side_a in 4:
		for side_b in 4:
			if side_a == side_b:
				continue
			var da := DIRS[side_a]
			var db := DIRS[side_b]
			var facing := da == -db
			# 朝着对方的那一面才有可能。
			var span_a := _span(a.bounds, a.cuts, side_a)
			var span_b := _span(b.bounds, b.cuts, side_b)
			if span_a.y < span_a.x or span_b.y < span_b.x:
				continue
			var away := _on_side(b.bounds, side_b, span_b.x) - _on_side(a.bounds, side_a, span_a.x)
			if facing and away.x * da.x + away.y * da.y < LEAST_LEG:
				continue
			for i in 5:
				var ta := _rng.randi_range(span_a.x, span_a.y)
				var tb := _rng.randi_range(span_b.x, span_b.y)
				var low := maxi(span_a.x, span_b.x)
				var high := mini(span_a.y, span_b.y)
				if facing and low <= high and i < 3:
					ta = _rng.randi_range(low, high)
					tb = ta
				var points := _join(_on_side(a.bounds, side_a, ta), da, _on_side(b.bounds, side_b, tb), db)
				if points.is_empty():
					continue
				var length := _length(points)
				if length < best and _lane_free(points, a.index, b.index):
					best = length
					out = points
	return out


static func _length(points: Array[Vector2i]) -> int:
	var sum := 0
	for i in points.size() - 1:
		sum += absi(points[i + 1].x - points[i].x) + absi(points[i + 1].y - points[i].y)
	return sum


## 两个门口之间的折线：直通、拐一次或拐两次。
func _join(from: Vector2i, da: Vector2i, to: Vector2i, db: Vector2i) -> Array[Vector2i]:
	var none: Array[Vector2i] = []
	var gap := to - from
	var ahead := gap.x * da.x + gap.y * da.y
	if da == -db:
		var shift := gap - da * ahead
		var off := absi(shift.x) + absi(shift.y)
		if off == 0:
			if ahead < LEAST_LEG:
				return none
			return [from, to]
		if off < LEAST_LEG or ahead < LEAST_LEG * 2:
			return none
		var half := from + da * _rng.randi_range(LEAST_LEG, ahead - LEAST_LEG)
		return [from, half, half + shift, to]
	var back := -(gap.x * db.x + gap.y * db.y)
	if ahead < LEAST_LEG or back < LEAST_LEG:
		return none
	return [from, from + da * ahead, to]


# --- 收尾 ---------------------------------------------------------------

## 随机转向和镜像，再把整层移到原点附近，最后算出轮廓。
func _finish() -> void:
	var swap := _rng.randf() < 0.5
	var flip := Vector2i(1 if _rng.randf() < 0.5 else -1, 1 if _rng.randf() < 0.5 else -1)
	var all := Rect2i()
	for room in _plan.rooms:
		var low := _turn(room.bounds.position, swap, flip)
		var high := _turn(room.bounds.end, swap, flip)
		room.bounds = Rect2i(Vector2i(mini(low.x, high.x), mini(low.y, high.y)), (high - low).abs())
		var cuts := room.cuts
		if swap:
			cuts = [_across(cuts[0]), _across(cuts[3]), _across(cuts[2]), _across(cuts[1])]
		if flip.x < 0:
			cuts = [cuts[1], cuts[0], cuts[3], cuts[2]]
		if flip.y < 0:
			cuts = [cuts[3], cuts[2], cuts[1], cuts[0]]
		room.cuts = cuts
		all = room.bounds if room.index == 0 else all.merge(room.bounds)
	var middle := all.get_center()
	for room in _plan.rooms:
		room.bounds.position -= middle
		room.outline = Plan.outline_of(room.bounds, room.cuts)
	for link in _plan.links:
		for i in link.points.size():
			link.points[i] = Vector2(_turn(Vector2i(link.points[i]), swap, flip) - middle)


static func _turn(p: Vector2i, swap: bool, flip: Vector2i) -> Vector2i:
	return (Vector2i(p.y, p.x) if swap else p) * flip


static func _across(cut: Vector3i) -> Vector3i:
	return Vector3i(cut.y, cut.x, cut.z)
