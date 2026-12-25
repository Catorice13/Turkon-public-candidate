extends "res://players/party_camera.gd"
## 会跟着地面升降的共用镜头。平面上的取景完全沿用原来的规则，这里只整体抬高，
## 并在几个人站得一高一低时再拉远一点，保证人人都在画面里。

const Ground = preload("../../rules/ground.gd")
const SeeThrough = preload("../../see_through/see_through.gd")
const RISE := 7.0
## 画面底部被状态栏占掉的比例，和头顶要留的比例。
const BAR := 0.17
const HEAD := 0.05

var ground: Ground
## 此刻抬了多高。
var lift := 0.0
## 瞄准用的平面高度：用键盘鼠标的人脚下。
var aim_level := 0.0

var _rise := 0.0
var _extra := 0.0
## 有高低差时整体往上让，免得最低的人被底部的状态栏压住。
var _tip := 0.0
var _set := false


func _init() -> void:
	super()
	cull_mask &= ~SeeThrough.MIRROR_LAYER


func snap() -> void:
	super.snap()
	_set = false


func advance(delta: float) -> void:
	height = maxf(height - _extra, PartyFrame.SIZE_CALM)
	super.advance(delta)
	if ground == null or members.is_empty():
		return
	var tilt := pitch()
	var low := INF
	var high := -INF
	# 纵深和高低合在一起，算出每个人在画面上的上下位置。
	var bottom := INF
	var top := -INF
	for fighter in members:
		var tall := ground.height(fighter.global_position)
		low = minf(low, tall)
		high = maxf(high, tall)
		var up := fighter.global_position.dot(PartyFrame.ahead()) * sin(tilt) + tall * cos(tilt)
		bottom = minf(bottom, up)
		top = maxf(top, up)
	aim_level = ground.height(members[0].global_position)
	var want := (low + high) * 0.5
	var more := clampf((top - bottom) / (1.0 - PartyFrame.MARGIN * 2.0), 0.0, PartyFrame.SIZE_MAX)
	more = maxf(more - height, 0.0)
	var first := not _set
	if first:
		_set = true
		lift = want
		_rise = 0.0
		_extra = more
	else:
		_rise += ((want - lift) * RISE * RISE - _rise * 2.0 * RISE) * delta
		lift += _rise * delta
		_extra = lerpf(_extra, more, 1.0 - exp(-ZOOM * delta * (2.0 if more > _extra else 1.0)))
	height += _extra
	size = height * PartyFrame.ASPECT if keep_aspect == Camera3D.KEEP_WIDTH else height
	global_position += Vector3.UP * lift
	# 弹簧慢半拍也不能让谁出画。
	var middle := global_position - global_basis.z * DISTANCE
	var feet := INF
	var crown := -INF
	for fighter in members:
		var stand := (ground.lifted(fighter.global_position) - middle).dot(global_basis.y)
		feet = minf(feet, stand)
		crown = maxf(crown, stand + 1.75 * cos(tilt))
	var tip := minf(maxf(height * (BAR - 0.5) - feet, 0.0), maxf(height * (0.5 - HEAD) - crown, 0.0)) * clampf((high - low) / 0.6, 0.0, 1.0)
	_tip = tip if first else lerpf(_tip, tip, 1.0 - exp(-ZOOM * delta))
	global_position -= global_basis.y * _tip
	middle -= global_basis.y * _tip
	var over := 0.0
	for fighter in members:
		var gap := (ground.lifted(fighter.global_position) + Vector3.UP * 0.84 - middle).dot(global_basis.y)
		var edge := height * 0.5
		if absf(gap) > edge:
			over = gap - signf(gap) * edge if absf(gap - signf(gap) * edge) > absf(over) else over
	global_position += global_basis.y * over


func ground_point(screen: Vector2) -> Vector3:
	var hit: Variant = Plane(Vector3.UP, 0.4 + aim_level).intersects_ray(project_ray_origin(screen), project_ray_normal(screen))
	return hit - Vector3.UP * aim_level if hit != null else Vector3.ZERO
