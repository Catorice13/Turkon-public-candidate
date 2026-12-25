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

var mix := 0.0
## 取景高度（米）。Camera3D.size 会随窗口比例换算，规则一律用这个值。
var height := PartyFrame.SIZE_CALM
var _center := Vector2.ZERO
var _drift := Vector2.ZERO
var _shake := 0.0
var _shake_age := 0.0
var _placed := false


func _init() -> void:
	projection = Camera3D.PROJECTION_ORTHOGONAL
	size = height
	near = 0.1
	far = 160.0


func snap() -> void:
	_placed = false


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
	var focus := PartyFrame.right() * _center.x + PartyFrame.ahead() * _center.y + Vector3.UP * 0.84
	focus += PartyFrame.right() * lean.x + up * lean.y
	_shake_age += delta
	var tremble := _shake * exp(-_shake_age * 14.0)
	h_offset = tremble * sin(_shake_age * 71.0)
	v_offset = tremble * cos(_shake_age * 63.0)
	global_transform = Transform3D(Basis(PartyFrame.right(), up, back), focus + back * DISTANCE)
	# 窗口比 16:9 窄时改按宽度取景，保证左右可见范围与规则一致。
	var window := get_viewport().get_visible_rect().size
	if window.x / maxf(window.y, 1.0) < PartyFrame.ASPECT:
		keep_aspect = Camera3D.KEEP_WIDTH
		size = height * PartyFrame.ASPECT
	else:
		keep_aspect = Camera3D.KEEP_HEIGHT
		size = height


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
