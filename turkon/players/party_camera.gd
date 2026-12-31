extends Camera3D
## 共用镜头。非战斗 13°，战斗 32°，随队伍跨度拉远并有上限。
## members 决定它看谁：共用时放全队；以后左右分屏时，每个 SubViewport 各放一台，
## 各自只写一名成员即可，取景规则不用改。

const Fighter = preload("res://combat/fighter.gd")
const PartyFrame = preload("res://combat/party_frame.gd")
const TURN_SECONDS := 0.9
const FOLLOW := 7.0
const DAMPING := 0.86
const ZOOM := 3.2
const DISTANCE := 40.0
## 非战斗时单人偏在画面左下，给前方留景；多人时随跨度收回。
const CALM_OFFSET := Vector2(0.9, 0.95)

var members: Array[Fighter] = []
var fighting := false

## 战斗中往哪些东西那边偏一点，写它们在地面上的位置；空着就完全不偏。几个就看正中。
## 只借玩家占剩的空档：拉多远仍只看玩家，玩家散得越开偏得越少，拉到最远时不偏。
var lures: Array[Vector3] = []
## 最多偏多少米，按地面算：左右、上方、下方。
var lure_most := Vector3(1.5, 3.0, 1.5)
## 偏掉两者距离的几成；该偏的地方挪动不到这么多米就不跟。
var lure_share := 0.45
var lure_slack := 0.3
## 追得多紧，最快每秒偏几米。鼠标瞄准跟着镜头走，偏快了准星会漂。
var lure_rate := 1.8
var lure_speed := 1.2

## 演出用的临时取景：画面正中对着哪一点、画面多高（米），和占几成。占 0 成时不起作用，降回 0 就自然回到玩家身上。
var shot_at := Vector3.ZERO
var shot_size := PartyFrame.SIZE_CALM
var shot_mix := 0.0

## 这一会儿非看见不可的东西，写它们在地面上的位置，比如正在传送带上出手的那只。空着就完全不起作用。
## 只挪、只放宽到刚好看得见：先用玩家身边的富余，不够再拉远，最多到 guest_most。玩家的位置永远优先，
## 几名玩家已经把镜头拉到最远时它自动让开。
var guests: Array[Vector3] = []
var guest_most := 12.6
## 玩家、它们各离画面边缘至少留几成；它们上面再空出多高（米，按画面量），放得下身子和顶上的血条。
var guest_margin := Vector2(0.11, 0.06)
var guest_head := 3.0

var mix := 0.0
## 取景高度（米）。Camera3D.size 会随窗口比例换算，规则一律用这个值。
var height := PartyFrame.SIZE_CALM
var _center := Vector2.ZERO
var _drift := Vector2.ZERO
var _shake := 0.0
var _shake_age := 0.0
var _placed := false
## 该偏多少、现在偏了多少、偏得多快。
var _pull := Vector2.ZERO
var _bias := Vector2.ZERO
var _bias_speed := Vector2.ZERO
## 为了看见 guests，现在多挪了多少、多拉远了几倍。
var _made_way := Vector2.ZERO
var _made_wide := 1.0


func _init() -> void:
	projection = Camera3D.PROJECTION_ORTHOGONAL
	size = height
	near = 0.1
	far = 160.0


func snap() -> void:
	_placed = false
	_pull = Vector2.ZERO
	_bias = Vector2.ZERO
	_bias_speed = Vector2.ZERO
	_made_way = Vector2.ZERO
	_made_wide = 1.0


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)
	_shake_age = 0.0


func pitch() -> float:
	return lerpf(PartyFrame.PITCH_CALM, PartyFrame.PITCH_FIGHT, smoothstep(0.0, 1.0, mix))


func advance(delta: float) -> void:
	if members.is_empty():
		return
	mix = move_toward(mix, 1.0 if fighting else 0.0, delta / TURN_SECONDS)
	var points: Array[Vector3] = []
	for fighter in members:
		points.append(fighter.global_position)
	var span := PartyFrame.spread(points)
	var angle := pitch()
	var base := lerpf(PartyFrame.SIZE_CALM, PartyFrame.SIZE_FIGHT, smoothstep(0.0, 1.0, mix))
	var want := PartyFrame.size_for(span.z, span.w, angle, base)
	var middle := Vector2(span.x, span.y)
	if not _placed:
		_placed = true
		_center = middle
		_drift = Vector2.ZERO
		height = want
	else:
		_drift += ((middle - _center) * FOLLOW * FOLLOW - _drift * 2.0 * DAMPING * FOLLOW) * delta
		_center += _drift * delta
		height = lerpf(height, want, 1.0 - exp(-ZOOM * delta * (2.0 if want > height else 1.0)))
		# 拉远可以慢半拍，但不能慢到有人已经出画。
		height = clampf(maxf(span.z / PartyFrame.ASPECT, span.w * sin(angle)), height, PartyFrame.SIZE_MAX)
	var room := clampf(1.0 - maxf(span.z / 6.0, span.w / 10.0), 0.0, 1.0) * (1.0 - mix)
	var lean := CALM_OFFSET * room
	_center = _keep_inside(points, _center, lean, angle)
	var up := Vector3.UP * cos(angle) + PartyFrame.ahead() * sin(angle)
	var back := Vector3.UP * sin(angle) - PartyFrame.ahead() * cos(angle)
	var center := _center
	_lean_in(delta)
	if _bias != Vector2.ZERO:
		center = _keep_inside(points, center + _spare(points, center, maxf(want, height), angle), lean, angle)
	_make_way(points, center, maxf(want, height), angle, delta)
	if _made_way != Vector2.ZERO:
		center = _keep_inside(points, center + _made_way, lean, angle)
	var focus := PartyFrame.right() * center.x + PartyFrame.ahead() * center.y + Vector3.UP * 0.84
	focus += PartyFrame.right() * lean.x + up * lean.y
	var tall := height * _made_wide
	if shot_mix > 0.0:
		focus = focus.lerp(shot_at, shot_mix)
		# 按倍数过渡，推近和拉远的快慢看起来才均匀。
		tall *= pow(shot_size / tall, shot_mix)
	_shake_age += delta
	var tremble := _shake * exp(-_shake_age * 14.0)
	h_offset = tremble * sin(_shake_age * 71.0)
	v_offset = tremble * cos(_shake_age * 63.0)
	global_transform = Transform3D(Basis(PartyFrame.right(), up, back), focus + back * DISTANCE)
	# 窗口比 16:9 窄时改按宽度取景，保证左右可见范围与规则一致。
	var window := get_viewport().get_visible_rect().size
	if window.x / maxf(window.y, 1.0) < PartyFrame.ASPECT:
		keep_aspect = Camera3D.KEEP_WIDTH
		size = tall * PartyFrame.ASPECT
	else:
		keep_aspect = Camera3D.KEEP_HEIGHT
		size = tall


## 慢慢把偏移追到该偏的地方。全程不碰玩家自己的取景。
func _lean_in(delta: float) -> void:
	if lures.is_empty():
		_pull = Vector2.ZERO
		if _bias.length() < 0.002 and _bias_speed.length() < 0.01:
			_bias = Vector2.ZERO
			_bias_speed = Vector2.ZERO
			return
	else:
		var at := Vector3.ZERO
		for p in lures:
			at += p / lures.size()
		var goal := (Vector2(at.dot(PartyFrame.right()), at.dot(PartyFrame.ahead())) - _center) * lure_share
		var most := Vector2(lure_most.x, lure_most.y if goal.y > 0.0 else lure_most.z)
		goal = (goal / most).limit_length(1.0) * most
		_pull = goal - (goal - _pull).limit_length(lure_slack)
	# 演出把画面整个占住时没人看得见，直接摆好，镜头回来时就不再挪。
	if shot_mix >= 1.0:
		_bias = _pull
		_bias_speed = Vector2.ZERO
		return
	_bias_speed += (lure_rate * lure_rate * (_pull - _bias) - 2.0 * lure_rate * _bias_speed) * delta
	_bias_speed = _bias_speed.limit_length(lure_speed)
	_bias += _bias_speed * delta


## 偏移能用掉多少：每个人离画面边缘至少留出 MARGIN，已经不够的那一边就不往那边挤。
func _spare(points: Array[Vector3], center: Vector2, widest: float, angle: float) -> Vector2:
	var half := Vector2(height * PartyFrame.ASPECT, height / sin(angle)) * (0.5 - PartyFrame.MARGIN)
	var low := Vector2(-INF, -INF)
	var high := Vector2(INF, INF)
	for p in points:
		var q := Vector2(p.dot(PartyFrame.right()), p.dot(PartyFrame.ahead()))
		low = low.max(q - half)
		high = high.min(q + half)
	var out := _bias * smoothstep(0.0, 1.0, mix) * clampf(inverse_lerp(PartyFrame.SIZE_MAX, PartyFrame.SIZE_FIGHT, widest), 0.0, 1.0)
	return out.clamp((low - center).min(Vector2.ZERO), (high - center).max(Vector2.ZERO))


## 为 guests 腾地方：算出刚好看得见它们、又不把玩家挤到边上的取景，慢慢挪过去；没有了就慢慢还回来。
func _make_way(points: Array[Vector3], center: Vector2, widest: float, angle: float, delta: float) -> void:
	var goal := Vector2.ZERO
	var wide := 1.0
	var free := clampf(inverse_lerp(PartyFrame.SIZE_MAX, PartyFrame.SIZE_FIGHT, widest), 0.0, 1.0) if not guests.is_empty() else 0.0
	if free > 0.0:
		# 每一点：[在镜头两轴上的位置, 离画面正中最多几成]。
		var spots: Array[Array] = []
		for p in points:
			spots.append([Vector2(p.dot(PartyFrame.right()), p.dot(PartyFrame.ahead())), 1.0 - guest_margin.x * 2.0])
		for p in guests:
			for head: float in [guest_head / sin(angle), 0.0]:
				spots.append([Vector2(p.dot(PartyFrame.right()), p.dot(PartyFrame.ahead()) + head), 1.0 - guest_margin.y * 2.0])
		var unit := Vector2(PartyFrame.ASPECT, 1.0 / sin(angle)) * 0.5
		var tall := height
		for a in spots:
			for b in spots:
				var gap: Vector2 = ((a[0] - b[0]) as Vector2).abs() / (unit * (a[1] + b[1]))
				tall = maxf(tall, maxf(gap.x, gap.y))
		tall = minf(tall, lerpf(height, maxf(guest_most, height), free))
		var at := center
		for k in range(spots.size() - 1, -1, -1):
			# 玩家排在后面算，两边顾不全时听玩家的。
			var half: Vector2 = unit * tall * float(spots[k][1])
			at = at.clamp(spots[k][0] - half, spots[k][0] + half)
		goal = (at - center) * free
		wide = tall / height
	elif _made_way.length() < 0.004 and _made_wide < 1.001:
		_made_way = Vector2.ZERO
		_made_wide = 1.0
		return
	var pace := 5.0 if free > 0.0 else 2.2
	_made_way += ((goal - _made_way) * (1.0 - exp(-pace * delta))).limit_length(12.0 * delta)
	_made_wide = lerpf(_made_wide, wide, 1.0 - exp(-pace * delta))


## 弹簧跟随会滞后。滞后再大，也不能让任何人的身体中心越过画面边缘。
func _keep_inside(points: Array[Vector3], center: Vector2, lean: Vector2, angle: float) -> Vector2:
	var half := Vector2(height * PartyFrame.ASPECT, height / sin(angle)) * 0.5
	var shift := Vector2(lean.x, lean.y / sin(angle))
	var low := Vector2(-INF, -INF)
	var high := Vector2(INF, INF)
	for p in points:
		var q := Vector2(p.dot(PartyFrame.right()), p.dot(PartyFrame.ahead())) - shift
		low = low.max(q - half)
		high = high.min(q + half)
	return Vector2(
		clampf(center.x, low.x, high.x) if low.x <= high.x else (low.x + high.x) * 0.5,
		clampf(center.y, low.y, high.y) if low.y <= high.y else (low.y + high.y) * 0.5)


## 鼠标射线与地面的交点。
func ground_point(screen: Vector2) -> Vector3:
	var hit: Variant = Plane(Vector3.UP, 0.4).intersects_ray(project_ray_origin(screen), project_ray_normal(screen))
	return hit if hit != null else Vector3.ZERO
