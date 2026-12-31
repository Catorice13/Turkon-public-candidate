extends "sushi.gd"
## 芒果寿司。只要它的料还在头上，全场都有护盾。
## slices 甩头飞片：三片回旋镖，去回各打一次，回来时朝人站的地方收拢；guard 护驾：跳到挨打的同伴前面，把人推开；
## encore 安可独奏：护盾拆下来围成一圈，随节拍外扩内收，圈上有缺口，贴着它是安全的。

const MangoDef = preload("../data/mango_def.gd")
const Slice = preload("mango_slice.gd")

## 安可的圈：现在多大，缺口转到哪，第几拍。圈的中心就是它自己。
var ring_radius := 0.0
var ring_turn := 0.0
var beat := -1
## 这一拍扩到多远。
var ring_far := 0.0

var _slices: Array[Slice] = []
var _down := 0
var _glide_way := Vector3.ZERO
var _hit := {}


func guarding() -> bool:
	return alive() and state != State.ENTER and not bare and not acting(&"encore")


func let_go() -> void:
	for slice in _slices:
		if is_instance_valid(slice):
			slice.leaving = true
	_slices.clear()
	row_from.clear()
	ring_radius = 0.0
	beat = -1
	super()


func _act() -> void:
	match run.def.id:
		&"slices":
			_throw_slices()
		&"encore":
			_encore()
		_:
			_to = global_position + _hop(_fresh())


# --- 甩头飞片 -----------------------------------------------------------

## 三片各往哪边飞。画面照着画预警。
func slice_ways() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in 3:
		out.append(facing.rotated(Vector3.UP, deg_to_rad(def.slice_turn) * (i - 1)))
	return out


func _throw_slices() -> void:
	var open := run.def.first_open()
	if run.clock == 1:
		chase_next()
	if run.clock < open * 0.7:
		_track_ahead((open - run.clock) + 24.0)
	if run.clock != open:
		return
	_down = 0
	_slices.clear()
	for way in slice_ways():
		var slice: Slice = counter.serve(def.slice, global_position + way * 0.6, self)
		slice.send(way, minf(def.slice_reach, counter.edge(global_position, way, 0.3)))
		_slices.append(slice)
	battle.note(&"cast", {"foe": self, "move": &"slices", "at": global_position})


## 回来的路上被打落了一片。
func slice_down() -> void:
	_down += 1
	if _down >= def.slices_needed:
		crack(&"slices")


# --- 坐在传送带上：从场边飞出一整排 -------------------------------------

## 这一排从哪几处出发、往哪边飞、飞多远。画面照着画预警。没在放是空的。
var row_from: Array[Vector3] = []
var row_way := Vector3.ZERO
var row_long := 0.0


func _ride_act() -> void:
	var open := run.def.first_open()
	if run.clock == 1 and target != null:
		_line_row()
	_face(row_way, 12.0)
	if run.clock != open:
		return
	var turn := 1.0 if battle.rng.randf() < 0.5 else -1.0
	for from in row_from:
		var slice: Slice = counter.serve(def.slice, from, self)
		slice.send_row(row_way, row_long, row_way.cross(Vector3.UP) * turn * def.row_gap * 0.5)
	row_from.clear()
	counter.thrown(def.ride_wait)
	battle.note(&"cast", {"foe": self, "move": run.def.id, "at": global_position})


## 从离它最近的那条场边出发，隔 row_gap 米一片，正好有一片冲着人。
func _line_row() -> void:
	var side: Array[Vector3] = counter.side_near(global_position)
	var along := (side[1] - side[0]).normalized()
	var long := side[0].distance_to(side[1])
	row_way = side[2]
	var s := fposmod((target.global_position - side[0]).dot(along), def.row_gap)
	row_from.clear()
	while s < long - 0.6:
		if s > 0.6:
			row_from.append(side[0] + along * s + row_way * 0.55)
		s += def.row_gap
	row_long = counter.edge(side[0].lerp(side[1], 0.5) + row_way * 0.8, row_way, 0.5)


# --- 护驾 ---------------------------------------------------------------

func _hop_goal() -> Vector3:
	var friend: Node3D = counter.in_need(self, def.guard_memory)
	if friend == null:
		return super()
	var from: Vector3 = target.global_position
	if is_instance_valid(friend.struck_by) and friend.struck_by.alive():
		from = friend.struck_by.global_position
	var way := from - friend.global_position
	way.y = 0.0
	return friend.global_position + (way.normalized() if way.length() > 0.05 else friend.facing) * (friend.radius() + radius() + 0.35)


# --- 安可独奏 -----------------------------------------------------------

## 第几步开始最后一下飞出去。
func finale_tick() -> int:
	var at: int = def.encore_from
	for one: int in def.beats:
		at += one
	return at


## 圈还在外面伤人。
func ringing() -> bool:
	return acting(&"encore") and beat >= 0


## 这个方向是不是正对着缺口。
func in_gap(way: Vector3) -> bool:
	for i: int in def.gaps:
		if way.angle_to(gap_way(i)) <= deg_to_rad(def.gap_deg) * 0.5:
			return true
	return false


func gap_way(i: int) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, ring_turn + TAU * i / def.gaps)


func _encore() -> void:
	var clock := run.clock
	if clock == 1:
		chase_next()
		ring_turn = battle.rng.randf() * TAU
		_hit.clear()
	track(3.0)
	ring_turn += deg_to_rad(def.spin_deg) * DT
	if clock < def.encore_from:
		return
	var into: int = clock - def.encore_from
	var now := 0
	while now < def.beats.size() and into >= def.beats[now]:
		into -= def.beats[now]
		now += 1
	var before: float = ring_radius if beat >= 0 else def.ring.x
	var half := now * 2
	if now < def.beats.size():
		var t: float = float(into) / def.beats[now]
		half += 1 if t >= 0.5 else 0
		ring_radius = lerpf(def.ring.x, ring_far, 0.5 - 0.5 * cos(TAU * t))
		if now != beat:
			_glide_way = _next_glide()
			ring_far = _reach_for()
			battle.note(&"encore_beat", {"foe": self, "beat": now})
		_to = counter.inside(global_position + _glide_way * def.glide_speed * sin(PI * t) * DT, 2.2)
	elif into < def.last_out_ticks:
		if now != beat:
			ring_far = maxf(_reach_for(), def.last_reach)
			battle.note(&"encore_beat", {"foe": self, "beat": now})
		var t: float = float(into) / def.last_out_ticks
		ring_radius = lerpf(def.ring.x, ring_far, 1.0 - pow(1.0 - t, 1.6))
	elif into < def.last_out_ticks + def.last_back_ticks:
		half += 1
		ring_radius = lerpf(ring_far, 0.4, pow(float(into - def.last_out_ticks) / def.last_back_ticks, 1.5))
	else:
		beat = -1
		ring_radius = 0.0
		return
	beat = now
	_ring_hits(before, half)


func _reach_for() -> float:
	var far: float = def.ring.y
	for prey: Node3D in battle.living():
		far = maxf(far, global_position.distance_to(prey.global_position) + def.ring_beyond)
	return minf(far, def.ring_most)


## 圈外的人追过去；已经贴着它的，往旁边滑，要跟着走才一直在圈里。
func _next_glide() -> Vector3:
	target = battle.nearest_fighter(global_position)
	if target == null:
		return Vector3.ZERO
	var way := _flat_to(target.global_position)
	if global_position.distance_to(target.global_position) > def.ring.x:
		return way
	_side = -_side
	return way.rotated(Vector3.UP, _side * 1.9)


func _flat_to(at: Vector3) -> Vector3:
	var away := at - global_position
	away.y = 0.0
	return away.normalized() if away.length() > 0.05 else facing


## 每扩一次、每收一次，对一个人各算一次。
func _ring_hits(before: float, half: int) -> void:
	var least: float = minf(before, ring_radius) - def.ring_band * 0.5
	var most: float = maxf(before, ring_radius) + def.ring_band * 0.5
	for prey: Node3D in battle.living():
		if _hit.get(prey, -1) == half:
			continue
		var distance := Vector2(prey.global_position.x - global_position.x, prey.global_position.z - global_position.z).length()
		if distance + prey.radius() < least or distance - prey.radius() > most or in_gap(_flat_to(prey.global_position)):
			continue
		if battle.deal(prey, global_position, def.ring_damage, def.ring_knockback, 0.0, blow(run.id, &"encore")):
			_hit[prey] = half
