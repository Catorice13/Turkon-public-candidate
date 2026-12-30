extends Node3D
## 贴着身体立着的一圈水晶片：身上剩几层屏障就有几片。花生之心和碗各有一圈，都从这里画，层数只读规则。
## 打掉一层：离武器最近的一片抢到武器和身体之间，裂纹先亮起来，再当场碎成六大块，顺着挥击的方向飞走；最后一片碎得最重。
## 打中了但没掉层：那一片被顶得往里一缩，迸几点火星，留一道划痕。
## 挪给碗：一片从花生之心这一圈脱出来飞过去，飞到的那一步，正好从落下的地方并进碗的那一圈。

const Foe = preload("res://combat/foe.gd")
const StrikeDef = preload("res://combat/data/strike_def.gd")
const WeaponPath = preload("res://combat/weapon_path.gd")
const Toss = preload("../toss.gd")
const Crystal = preload("crystal.gd")
const Plate = preload("plate.gd")

const DT := 1.0 / 60.0
## 转多快，掉了一片以后匀开多快，都是每秒。
const TURN := 0.20
const EVEN := 5.0
## 冒出来要几步，挨个冒时每片隔几步。
const GROW := 14.0
const APART := 3
## 抢到前面以后顶几步才碎，往外顶出多少米；碎块飞几步。最后一片的在后面。
const GUARD := Vector2i(4, 6)
const AHEAD := 0.12
const LOOSE := 26
const LAST := 34
## 碎块往挥击那边、往外、往上多快，多沉，飞着慢下来多快。
const FLING := Vector3(3.4, 1.0, 2.0)
const HEAVY := 7.5
const DRAG := 1.6
## 朝镜头飞的那一份只留几成，不糊住人。
const TOWARD_CAMERA := 0.3
## 打的人在身子后面时，碎块正好挡在人和镜头中间：往两边快几成，往上、往外少几成，早收掉几成。
const BEHIND := Vector3(0.7, 1.0, 0.45)
## 挨了一下往里缩、弹回来：多硬、多稳。
const PRESS := Vector2(620.0, 17.0)
## 脸前面空出多少弧度。
const GAP := 1.75
## 没掉层的火星隔多少步才再迸一次，免得可乐那样连着打时糊成一片。
const SPARKS := 5
## 飞向碗的路上最高拱起多少。
const ARCH := 1.5
## 开场演到第几步才罩上。
const OPENS := 84
const MOST := 128
const PALE := Color(1.0, 1.0, 1.0)

class Shard:
	extends RefCounted
	var angle := 0.0
	var size := 1.0
	## 还要等几步才冒。
	var wait := 0
	var flare := 0.0
	## 划了几道。
	var marks := 0.0
	## 往外偏了多少米，还有多快。
	var push := 0.0
	var speed := 0.0


## 掉下来的一片：先顶在前面，再碎开。
class Loose:
	extends RefCounted
	var from := Transform3D.IDENTITY
	var guard := Transform3D.IDENTITY
	var age := 0
	## 第几步碎，碎了以后飞几步。
	var holds := 0
	var lasts := LOOSE
	var flings: Array[Vector3] = []
	var spins: Array[Vector3] = []
	var last := false


## 敌人 → 它的那一圈，飞过去的那一片靠它找到落在哪里。
static var _rings := {}

## 一片多宽多高；片数多了会收窄。往里靠多少弧度，顺着身子的坡。
var fit := Vector2(0.62, 0.84)
var lean := 0.0
## 脸朝哪边，场地方向；没有脸就是零。有脸的，水晶片跟着脸转，脸前面空着，不挡眼睛；没脸的自己慢慢转。
var face := Vector3.ZERO
## 转一圈按顺序排好，角度一直往上加，不绕回。
var ring: Array[Shard] = []
var loose: Array[Loose] = []
## 圈的中心和半径，场地坐标。
var middle := Vector3.ZERO
var wide := 1.0
## 正飞向碗的那一片从哪里出发。
var flight := Vector3.INF
var chips := Toss.new(Crystal.mesh(), 64, {"pale": Color("ffe2a0"), "dark": Color("c07a30"), "gravity": 11.0, "bounce": 0.3, "spin": 14.0, "roughness": 0.2, "glow": 0.6})

var _many := MultiMesh.new()
var _drawn := 0
var _beat := 0.0
var _owner := 0
## 身子歪了多少，整圈跟着歪。
var _tip := Basis.IDENTITY
var _sparked := -100


func _init() -> void:
	top_level = true
	_many.transform_format = MultiMesh.TRANSFORM_3D
	_many.use_colors = true
	_many.use_custom_data = true
	_many.mesh = Plate.mesh()
	_many.instance_count = MOST
	_many.visible_instance_count = 0
	_many.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800))
	var node := MultiMeshInstance3D.new()
	node.name = "Plates"
	node.multimesh = _many
	node.material_override = Plate.skin()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	add_child(chips)


func _exit_tree() -> void:
	_rings.erase(_owner)


## 预热用：一片整的、一块碎的和几粒碎渣。
func show_off() -> void:
	_drawn = 0
	var at := Transform3D(Basis.from_scale(Vector3(fit.x, fit.y, 1.0)), get_parent().global_position + Vector3.UP)
	_put(at, 1.0)
	_put(at, 1.0, 1)
	_many.visible_instance_count = _drawn
	chips.throw(get_parent().global_position + Vector3.UP, Vector3.UP, 0.08, 9.0)
	chips.present(DT)


## 每步一次。at 是圈的中心，场地坐标；far 是半径；tip 是身子歪了多少。
func present(foe: Foe, at: Vector3, far: float, tip := Basis.IDENTITY) -> void:
	middle = at
	wide = far
	_tip = tip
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
					flight = _leave(e.to.global_position)
			&"shield_moved":
				if e.to == foe:
					_join(e.foe.global_position)
			&"shield_lost":
				if e.foe == foe and flight.is_finite():
					_crumble(Transform3D(_whirl(), _on_way(barrier)))
	if not going:
		flight = Vector3.INF
	_match(_wanted(foe) - (1 if going else 0))
	_spread()
	_draw(barrier if going else null)


## 现在该看见几片。还没开打时藏着，开场演到一半才挨个冒出来。
static func _wanted(foe: Foe) -> int:
	var early: bool = foe.state == Foe.State.ENTER or (foe.state == Foe.State.OPENING and foe.state_ticks < OPENS)
	return 0 if early else foe.shield


## 这一片现在在哪里。
func place(shard: Shard) -> Vector3:
	return _stand(shard, 1.0).origin


## 这一片站着的样子，带着高宽。grown 是长出来几成；脚一直踩在同样高的地方。
func _stand(shard: Shard, grown: float) -> Transform3D:
	var at := _seat(shard.angle, shard.push + 0.02 * sin(_beat * 1.7 + shard.angle * 2.0))
	at.origin -= _tip.y * fit.y * 0.5 * (1.0 - minf(grown, 1.0))
	return at.scaled_local(Vector3(fit.x * _room() * lerpf(0.6, 1.0, minf(grown, 1.0)), fit.y * maxf(grown, 0.001), 1.0))


## 贴着身子立在这个角度上，多往外 more 米。
func _seat(angle: float, more := 0.0) -> Transform3D:
	var out := Vector3.RIGHT.rotated(Vector3.UP, angle)
	return Transform3D(_tip * Basis(Vector3.UP, angle + PI * 0.5) * Basis(Vector3.RIGHT, lean), middle + _tip * (out * (wide + more)))


## 片数多时每片窄一点，不挤在一起。
func _room() -> float:
	return minf(1.0, (TAU - (GAP if face != Vector3.ZERO else 0.0)) * wide * 0.90 / maxf(ring.size() * fit.x, 0.01))


# --- 挨打 ---------------------------------------------------------------

func _struck(e: Dictionary) -> void:
	if ring.is_empty():
		return
	var who: Variant = e.get("owner")
	var from: Vector3 = who.global_position if is_instance_valid(who) else middle + Vector3.BACK
	var hit := _nearest(from)
	if not e.get("chipped", false):
		_scratch(ring[hit], from, e.target.battle.ticks)
		return
	# 旁边几片都被震得一颤。
	for shard in ring:
		shard.flare = maxf(shard.flare, 0.30)
		shard.speed -= 0.9
	var gone := Loose.new()
	gone.last = e.shield == 0
	gone.holds = GUARD.y if gone.last else GUARD.x
	gone.lasts = LAST if gone.last else LOOSE
	gone.from = _stand(ring[hit], 1.0)
	gone.guard = _seat(_angle_to(from), AHEAD).scaled_local(Vector3(fit.x, fit.y, 1.0) * 1.12)
	ring.remove_at(hit)
	var out := gone.guard.basis.z.normalized()
	_fling(gone, _swing(e, out), out, 1.35 if gone.last else 1.0)
	loose.append(gone)


## 没掉层：顶得往里一缩，迸火星，留一道划痕。
func _scratch(shard: Shard, from: Vector3, now: int) -> void:
	if now - _sparked < SPARKS:
		shard.flare = maxf(shard.flare, 0.25)
		return
	_sparked = now
	shard.flare = 0.7
	shard.speed = -1.6
	shard.marks = minf(shard.marks + 1.0, 3.0)
	var at := _seat(shard.angle).origin.lerp(_seat(_angle_to(from)).origin, 0.5)
	chips.ring(at + middle.direction_to(at) * 0.1, 0.02, 4, 1.7, 1.9, 0.026, 0.28)


## 武器这一下往哪边扫。不是横扫的，就往旁边让。
func _swing(e: Dictionary, out: Vector3) -> Vector3:
	var aside := out.cross(Vector3.UP).normalized() * (1.0 if loose.size() % 2 == 0 else -1.0)
	var who: Variant = e.get("owner")
	if not is_instance_valid(who) or who.get("run") == null or who.run.id != e.get("action", -1):
		return aside
	var strikes: Array = who.run.def.strikes
	var index: int = e.get("strike", -1)
	if index < 0 or index >= strikes.size() or strikes[index].shape != StrikeDef.Shape.ARC:
		return aside
	var turned: float = WeaponPath.angle(strikes[index], 0.9) - WeaponPath.angle(strikes[index], 0.1)
	return -out.rotated(Vector3.UP, PI * 0.5 * signf(turned)) if absf(turned) > 0.1 else aside


## 写好六块各往哪飞、怎么翻。
func _fling(gone: Loose, swing: Vector3, out: Vector3, power: float) -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var back := camera.global_basis.z if camera != null else Vector3(0.567, 0.530, 0.630)
	back = Vector3(back.x, 0.0, back.z).normalized()
	var behind := smoothstep(-0.2, 0.7, -out.dot(back))
	gone.lasts = roundi(gone.lasts * (1.0 - BEHIND.z * behind))
	var fast := FLING * Vector3(1.0 + BEHIND.x * behind, 1.0 - BEHIND.y * behind, 1.0 - BEHIND.y * behind)
	for k in Plate.PIECES:
		var off := gone.guard.basis * Plate.heart(k)
		var way := (swing * fast.x * (0.75 + 0.5 * chips.odd(k)) + out * fast.y * (0.4 + 1.2 * chips.odd(k + 9)) + Vector3.UP * fast.z * (0.4 + 1.1 * chips.odd(k + 17)) + off * 3.2) * power
		var near := way.dot(back)
		if near > 0.0:
			way -= back * near * (1.0 - TOWARD_CAMERA)
		gone.flings.append(way)
		gone.spins.append(Vector3(chips.odd(k + 3) - 0.5, chips.odd(k + 5) - 0.5, chips.odd(k + 7) - 0.5).normalized() * lerpf(5.0, 11.0, chips.odd(k + 21)))


## 顶在前面那一片，碎了多久。还没碎是负的，按秒。
func _since(gone: Loose) -> float:
	return (gone.age - gone.holds) * DT


# --- 多一片，少一片 -----------------------------------------------------

## 离 toward 那一侧最近的是第几片。
func _nearest(toward: Vector3) -> int:
	var want := _angle_to(toward)
	var best := 0
	for i in ring.size():
		if absf(angle_difference(ring[i].angle, want)) < absf(angle_difference(ring[best].angle, want)):
			best = i
	return best


## 拿走最靠近 toward 那一侧的一片，返回它原来在哪里。
func _leave(toward: Vector3) -> Vector3:
	if ring.is_empty():
		return middle
	var best := _nearest(toward)
	var at := place(ring[best])
	ring.remove_at(best)
	return at


## 飞来的一片并进来：就在它落下的那个角度，左右给它让出位置。
func _join(from: Vector3) -> void:
	var shard := Shard.new()
	shard.angle = _angle_to(from)
	shard.flare = 1.0
	shard.speed = -1.4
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
		var slot := ring.size()
		if face == Vector3.ZERO:
			shard.angle = start + room * (i + 1) / (missing + 1)
		elif slot < 2:
			shard.angle = _edge() + (TAU - GAP) / maxf(count - 1, 1.0) * slot
		else:
			# 脸前面要空着，只往两片之间最宽的地方插。
			slot = 1
			for k in range(2, ring.size()):
				if ring[k].angle - ring[k - 1].angle > ring[slot].angle - ring[slot - 1].angle + 0.001:
					slot = k
			shard.angle = (ring[slot].angle + ring[slot - 1].angle) * 0.5
		shard.size = 0.0
		shard.wait = i * APART
		ring.insert(slot, shard)


## 有脸的那一只，第一片站在脸边上的哪个角度。
func _edge() -> float:
	return atan2(-face.z, face.x) + GAP * 0.5


## 匀开，被打得往里缩的弹回来。
func _spread() -> void:
	var count := ring.size()
	if count == 0:
		return
	var first := 0.0
	var apart := TAU / count
	var turn := TURN * DT
	if face == Vector3.ZERO:
		for i in count:
			first += (ring[i].angle - apart * i) / count
	else:
		first = _edge()
		first += TAU * roundf((ring[0].angle - first) / TAU)
		apart = (TAU - GAP) / maxf(count - 1, 1.0)
		turn = 0.0
	for i in count:
		var shard := ring[i]
		shard.angle += (first + apart * i - shard.angle) * (1.0 - exp(-EVEN * DT)) + turn
		shard.flare = move_toward(shard.flare, 0.0, DT * 4.0)
		shard.speed += (-PRESS.x * shard.push - PRESS.y * shard.speed) * DT
		shard.push = maxf(shard.push + shard.speed * DT, -0.07)
		if shard.wait > 0:
			shard.wait -= 1
		else:
			shard.size = move_toward(shard.size, 1.0, 1.0 / GROW)


# --- 画 -----------------------------------------------------------------

func _draw(barrier: RefCounted) -> void:
	_drawn = 0
	for shard in ring:
		if shard.size > 0.0:
			# 从脚边冒上来，冲过头一点再落回去。
			var grown := smoothstep(0.0, 1.0, shard.size) * (1.0 + 0.30 * sin(shard.size * PI))
			_put(_stand(shard, grown), 1.0 + shard.flare, 0, 0.0, shard.marks)
	if barrier != null and flight.is_finite():
		_put(Transform3D(_whirl(), _on_way(barrier)), 1.5)
		if barrier.flying % 3 == 0:
			chips.throw(_on_way(barrier), Vector3.UP * 0.3, 0.035, 0.4)
	for one: Loose in loose.duplicate():
		one.age += 1
		if one.age <= one.holds:
			# 一步抢到前面，裂纹越来越亮。
			var t := 1.0 - pow(1.0 - float(one.age) / one.holds, 3.0)
			_put(one.from.interpolate_with(one.guard, t), 1.25, 0, 0.55 + 0.45 * t)
			if one.age == one.holds:
				chips.ring(one.guard.origin, 0.12, 14 if one.last else 7, 2.6, 2.2, 0.045, 0.45)
			continue
		var past := _since(one)
		var fade := (one.age - one.holds) / float(one.lasts)
		if fade >= 1.0:
			loose.erase(one)
			continue
		# 空气拖着，越飞越慢。
		var far := (1.0 - exp(-DRAG * past)) / DRAG
		var small := 1.0 - smoothstep(0.62, 1.0, fade)
		for k in Plate.PIECES:
			var heart := Plate.heart(k)
			var turn := Basis(one.spins[k].normalized(), one.spins[k].length() * far)
			var at := one.guard * heart + one.flings[k] * far + Vector3.DOWN * 0.5 * HEAVY * past * past
			_put(Transform3D(turn * one.guard.basis * maxf(small, 0.001), at).translated_local(-heart), 1.0 + 0.8 * exp(-past * 9.0), k + 1, exp(-past * 5.0))
	_many.visible_instance_count = _drawn
	chips.present(DT)


static func _part(barrier: RefCounted) -> float:
	return clampf(float(barrier.flying) / (barrier.def.shift_fly_ticks + 1), 0.0, 1.0)


## 飞着的那一片一路翻。
func _whirl() -> Basis:
	return Basis(Vector3(0.3, 1.0, 0.1).normalized(), _beat * 9.0).scaled_local(Vector3(fit.x, fit.y, 1.0))


## 飞向碗的那一片现在在哪里。碗自己在动，终点一直跟着碗的那一圈。
func _on_way(barrier: RefCounted) -> Vector3:
	var goal: Vector3 = barrier.taker.global_position + Vector3.UP * 0.8
	var other: Variant = _rings.get(barrier.taker.get_instance_id())
	if is_instance_valid(other):
		goal = other._seat(other._angle_to(barrier.giver.global_position)).origin
	var t := smoothstep(0.0, 1.0, _part(barrier))
	return flight.lerp(goal, t) + Vector3.UP * ARCH * 4.0 * t * (1.0 - t)


## 没人打它，自己碎在原地：不顶上去，也不往一边飞。
func _crumble(at: Transform3D) -> void:
	var gone := Loose.new()
	gone.guard = at
	gone.from = at
	_fling(gone, Vector3.ZERO, Vector3.ZERO, 0.8)
	loose.append(gone)


## piece 是第几块，0 是整片；heat 是裂纹多亮；marks 是划了几道。
func _put(at: Transform3D, bright: float, piece := 0, heat := 0.0, marks := 0.0) -> void:
	if _drawn < MOST:
		_many.set_instance_transform(_drawn, at)
		_many.set_instance_color(_drawn, Color(PALE, bright))
		_many.set_instance_custom_data(_drawn, Color(piece, heat, marks, 1.0))
		_drawn += 1
