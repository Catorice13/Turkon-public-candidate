extends Node3D
## 绕着身体转的一圈结晶小片：身上剩几层屏障就有几片。花生之心和碗各有一圈，都从这里画，层数只读规则。
## 打掉一层：挨打那一侧的一片崩飞出去，在半空碎掉，剩下的慢慢匀开。
## 挪给碗：那一片从花生之心这一圈脱出来飞过去，飞到的那一步，正好从落下的地方并进碗的那一圈。

const Foe = preload("res://combat/foe.gd")
const Toss = preload("../toss.gd")
const Crystal = preload("crystal.gd")

const DT := 1.0 / 60.0
## 一片有身子的几成大。
const SIZE := 0.24
## 转多快，掉了一片以后匀开多快，都是每秒。
const TURN := 0.55
const EVEN := 5.0
## 冒出来要几步，挨个冒时每片隔几步。
const GROW := 14.0
const APART := 3
## 崩出去飞几步才碎，多快、多沉。
const LOOSE := 15
const FLING := Vector2(3.0, 2.6)
const HEAVY := 9.0
## 飞向碗的路上最高拱起多少。
const ARCH := 1.5
## 开场演到第几步才罩上。
const OPENS := 84
const MOST := 64

class Shard:
	extends RefCounted
	var angle := 0.0
	var size := 1.0
	## 还要等几步才冒。
	var wait := 0
	var flare := 0.0


## 崩出去的一片。
class Loose:
	extends RefCounted
	var at := Vector3.ZERO
	var speed := Vector3.ZERO
	var age := 0


## 敌人 → 它的那一圈，飞过去的那一片靠它找到落在哪里。
static var _rings := {}

## 转一圈按顺序排好，角度一直往上加，不绕回。
var ring: Array[Shard] = []
var loose: Array[Loose] = []
## 圈的中心和半径，场地坐标。
var middle := Vector3.ZERO
var wide := 1.0
## 正飞向碗的那一片从哪里出发。
var flight := Vector3.INF
var chips := Toss.new(Crystal.mesh(), 48, {"pale": Color("f7d08c"), "dark": Color("a8682a"), "gravity": 11.0, "bounce": 0.3, "spin": 14.0, "roughness": 0.2, "glow": 0.35})

var _many := MultiMesh.new()
var _drawn := 0
var _beat := 0.0
var _owner := 0


func _init() -> void:
	top_level = true
	_many.transform_format = MultiMesh.TRANSFORM_3D
	_many.use_colors = true
	_many.mesh = Crystal.mesh()
	_many.instance_count = MOST
	_many.visible_instance_count = 0
	_many.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800))
	var node := MultiMeshInstance3D.new()
	node.multimesh = _many
	node.material_override = Crystal.skin()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	add_child(chips)


func _exit_tree() -> void:
	_rings.erase(_owner)


## 预热用：一片结晶和几粒碎渣。
func show_off() -> void:
	_drawn = 0
	_put(Transform3D(Basis.from_scale(Vector3.ONE * SIZE), get_parent().global_position + Vector3.UP), 1.0)
	_many.visible_instance_count = _drawn
	chips.throw(get_parent().global_position + Vector3.UP, Vector3.UP, 0.08, 9.0)
	chips.present(DT)


## 每步一次。at 是圈的中心，场地坐标；far 是半径。
func present(foe: Foe, at: Vector3, far: float) -> void:
	middle = at
	wide = far
	_beat += DT
	if _owner == 0:
		_owner = foe.get_instance_id()
	_rings[_owner] = self
	var barrier: RefCounted = foe.duo.barrier if foe.duo != null else null
	var going: bool = barrier != null and barrier.giver == foe and barrier.flying > 0
	for e: Dictionary in foe.battle.events:
		match e.kind:
			&"hit":
				if e.target == foe and e.dealt and e.has("shield"):
					_struck(e)
			&"shield_leaves":
				if e.foe == foe:
					flight = _take_from(e.to.global_position)
			&"shield_moved":
				if e.to == foe:
					_join(e.foe.global_position)
			&"shield_lost":
				if e.foe == foe and flight.is_finite():
					_crumble(_on_way(barrier))
	if not going:
		flight = Vector3.INF
	_match(_wanted(foe) - (1 if going else 0))
	_spread()
	_draw(barrier if going else null)


## 现在该看见几片。还没开打时藏着，开场演到一半才挨个冒出来。
static func _wanted(foe: Foe) -> int:
	var early: bool = foe.state == Foe.State.ENTER or (foe.state == Foe.State.OPENING and foe.state_ticks < OPENS)
	return 0 if early else foe.shield


## 第 i 片现在在哪里。
func place(shard: Shard) -> Vector3:
	var out := Vector3.RIGHT.rotated(Vector3.UP, shard.angle)
	return middle + out * wide + Vector3.UP * (0.10 * sin(shard.angle) + 0.035 * sin(_beat * 2.2 + shard.angle * 3.0))


# --- 多一片，少一片 -----------------------------------------------------

## 被挡下来的一下：整圈亮一下；真打掉了一层，挨打那一侧的一片崩飞。
func _struck(e: Dictionary) -> void:
	for shard in ring:
		shard.flare = maxf(shard.flare, 0.35)
	if not e.get("chipped", false) or ring.is_empty():
		return
	var who: Variant = e.get("owner")
	var from: Vector3 = who.global_position if is_instance_valid(who) else middle + Vector3.BACK
	var gone := Loose.new()
	gone.at = _take_from(from)
	# 往挨打那一侧的旁边崩，迎着人飞会挡住视线。
	var out := gone.at - middle
	out.y = 0.0
	gone.speed = (out.normalized() + out.normalized().cross(Vector3.UP) * (0.8 if loose.size() % 2 == 0 else -0.8)).normalized() * FLING.x + Vector3.UP * FLING.y
	loose.append(gone)
	chips.ring(gone.at, 0.05, 3, 1.4, 1.6, 0.05, 0.5)


## 拿走最靠近 toward 那一侧的一片，返回它原来在哪里。
func _take_from(toward: Vector3) -> Vector3:
	if ring.is_empty():
		return middle
	var want := middle.direction_to(Vector3(toward.x, middle.y, toward.z))
	var best := 0
	for i in ring.size():
		if (place(ring[i]) - middle).dot(want) > (place(ring[best]) - middle).dot(want):
			best = i
	var at := place(ring[best])
	ring.remove_at(best)
	return at


## 飞来的一片并进来：就在它落下的那个角度，左右给它让出位置。
func _join(from: Vector3) -> void:
	var shard := Shard.new()
	shard.angle = _angle_to(from)
	shard.flare = 1.0
	_insert(shard)


func _insert(shard: Shard) -> void:
	if ring.is_empty():
		ring.append(shard)
		return
	shard.angle = ring[0].angle + fposmod(shard.angle - ring[0].angle, TAU)
	var i := 0
	while i < ring.size() and ring[i].angle <= shard.angle:
		i += 1
	ring.insert(i, shard)


func _angle_to(from: Vector3) -> float:
	return atan2(-(from.z - middle.z), from.x - middle.x)


## 和规则里的层数对齐。事件没说清楚的，多的悄悄收掉，少的挨个冒出来。
func _match(count: int) -> void:
	while ring.size() > maxi(count, 0):
		ring.pop_back()
	if ring.size() >= count:
		return
	var missing := count - ring.size()
	var start := ring[-1].angle if not ring.is_empty() else _beat * TURN
	var room := TAU - (ring[-1].angle - ring[0].angle if not ring.is_empty() else 0.0)
	for i in missing:
		var shard := Shard.new()
		shard.angle = start + room * (i + 1) / (missing + 1)
		shard.size = 0.0
		shard.wait = i * APART
		ring.append(shard)


## 一边转一边匀开。
func _spread() -> void:
	var count := ring.size()
	if count == 0:
		return
	var first := 0.0
	for i in count:
		first += (ring[i].angle - TAU * i / count) / count
	for i in count:
		var shard := ring[i]
		shard.angle += (first + TAU * i / count - shard.angle) * (1.0 - exp(-EVEN * DT)) + TURN * DT
		shard.flare = move_toward(shard.flare, 0.0, DT * 4.0)
		if shard.wait > 0:
			shard.wait -= 1
		else:
			shard.size = move_toward(shard.size, 1.0, 1.0 / GROW)


# --- 画 -----------------------------------------------------------------

func _draw(barrier: RefCounted) -> void:
	_drawn = 0
	# 片数多时每片窄一点，不挤在一起。
	var room := minf(1.0, TAU * wide * 0.86 / maxf(ring.size() * SIZE * Crystal.WIDE * 2.0, 0.01))
	for shard in ring:
		if shard.size > 0.0:
			var grown := smoothstep(0.0, 1.0, shard.size) * (1.0 + 0.35 * sin(shard.size * PI))
			var turn := Basis(Vector3.UP, shard.angle + _beat * 0.9) * Basis(Vector3.BACK, 0.16)
			_put(Transform3D(turn * Basis.from_scale(Vector3.ONE * SIZE * room * maxf(grown, 0.001)), place(shard)), 1.0 + shard.flare)
	if barrier != null and flight.is_finite():
		var t := _part(barrier)
		_put(Transform3D(Basis(Vector3(0.3, 1.0, 0.1).normalized(), _beat * 9.0) * Basis.from_scale(Vector3.ONE * SIZE * (1.0 + 0.7 * sin(t * PI))), _on_way(barrier)), 1.7)
		if barrier.flying % 3 == 0:
			chips.throw(_on_way(barrier), Vector3.UP * 0.3, 0.035, 0.4)
	for one: Loose in loose.duplicate():
		one.age += 1
		one.speed.y -= HEAVY * DT
		one.at += one.speed * DT
		if one.age >= LOOSE:
			_crumble(one.at)
			loose.erase(one)
			continue
		_put(Transform3D(Basis(Vector3(0.8, 0.2, 0.5).normalized(), one.age * 0.42) * Basis.from_scale(Vector3.ONE * SIZE * 1.15), one.at), 1.0 + 0.9 * exp(-one.age * 0.2))
	_many.visible_instance_count = _drawn
	chips.present(DT)


static func _part(barrier: RefCounted) -> float:
	return clampf(float(barrier.flying) / (barrier.def.shift_fly_ticks + 1), 0.0, 1.0)


## 飞向碗的那一片现在在哪里。碗自己在动，终点一直跟着碗的那一圈。
func _on_way(barrier: RefCounted) -> Vector3:
	var goal: Vector3 = barrier.taker.global_position + Vector3.UP * 0.8
	var other: Variant = _rings.get(barrier.taker.get_instance_id())
	if is_instance_valid(other):
		var way := Vector3.RIGHT.rotated(Vector3.UP, other._angle_to(barrier.giver.global_position))
		goal = other.middle + way * other.wide
	var t := smoothstep(0.0, 1.0, _part(barrier))
	return flight.lerp(goal, t) + Vector3.UP * ARCH * 4.0 * t * (1.0 - t)


## 在半空碎成一把小渣。
func _crumble(at: Vector3) -> void:
	chips.ring(at, 0.06, 7, 1.7, 1.5, 0.075, 0.6)


func _put(at: Transform3D, bright: float) -> void:
	if _drawn < MOST:
		_many.set_instance_transform(_drawn, at)
		_many.set_instance_color(_drawn, Color(1, 1, 1, bright))
		_drawn += 1
