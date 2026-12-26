extends Node3D
## 角色表演的公共部分：脚步、重心、上身转动。
## 只读战斗状态。各角色在子类里决定“怎样操控武器”，见 _arms()。

const Fighter = preload("res://combat/fighter.gd")
const Pose = preload("pose.gd")
const Build = preload("build.gd")
const WeaponView = preload("weapon_view.gd")
## 超过这个速度（米/秒）脚就离地滑行，奔跑上限约 4.2。
const GLIDE := 5.0

class Foot:
	extends RefCounted
	var at := Vector3.ZERO
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var t := 1.0
	var span := 0.2
	var lift := 0.0
	var pitch := 0.0

var fighter: Fighter
var weapon: WeaponView
## 需要实现 apply(pose: Pose)。
var skin: Node3D
var build := Build.new()
## 上身跟随武器方位的比例。负数表示反向牵引。
var twist_share := 0.65
var pose := Pose.new()

var forward := Vector3.FORWARD
var right := Vector3.RIGHT
var speed := 0.0
## 视觉离地高度，只在表演里使用。
var air := 0.0
var clock := 0.0

var _feet: Array[Foot] = [Foot.new(), Foot.new()]
var _velocity := Vector3.ZERO
var _lean := Vector3.ZERO
var _crouch := 0.0
var _twist := 0.0
var _hip_yaw := 0.0
var _flinch := 0.0
## 出手时前后开步的幅度，0 为平常站姿。
var _brace := 0.0
var _placed := false


func setup(owner_fighter: Fighter, view: WeaponView, body: Node3D) -> void:
	fighter = owner_fighter
	weapon = view
	skin = body
	add_child(body)


func flinch() -> void:
	_flinch = 1.0


func snap() -> void:
	_placed = false
	if skin.has_method(&"snap"):
		skin.snap()


func present(delta: float) -> void:
	_compose(delta)
	skin.apply(pose)
	if skin.has_method(&"flow"):
		skin.flow(delta)


## 算出这一帧的姿势，写进 pose。
func _compose(delta: float) -> void:
	clock += delta
	var at := fighter.global_position
	var raw := fighter.last_motion / maxf(delta, 0.001)
	if raw.length() > 20.0:
		raw = Vector3.ZERO
	_velocity = _velocity.lerp(raw, 1.0 - exp(-18.0 * delta))
	speed = _velocity.length()
	var turn := forward.signed_angle_to(fighter.facing, Vector3.UP)
	forward = forward.rotated(Vector3.UP, turn * (1.0 - exp(-22.0 * delta))).normalized()
	right = forward.cross(Vector3.UP)
	_flinch = maxf(_flinch - delta * 4.5, 0.0)
	if not _placed:
		_placed = true
		forward = fighter.facing
		right = forward.cross(Vector3.UP)
		for i in 2:
			_feet[i].at = _home(i, at)
			_feet[i].t = 1.0
	_body(at, delta)
	_arms()


## 角色操控武器的方式。子类改写 pose.wrist 与 pose.elbow。
func _arms() -> void:
	for i in 2:
		hang(i, 0.0)


# --- 身体 ---------------------------------------------------------------

func _side(i: int) -> float:
	return -1.0 if i == 0 else 1.0


func _hip_forward() -> Vector3:
	return forward.rotated(Vector3.UP, _hip_yaw)


func _home(i: int, at: Vector3) -> Vector3:
	var hip_forward := _hip_forward()
	return at + hip_forward.cross(Vector3.UP) * _side(i) * build.stance_half - hip_forward * _side(i) * _brace * 0.23


func _body(at: Vector3, delta: float) -> void:
	var state := fighter.state
	var dodging := state == Fighter.State.DODGE
	var down := state == Fighter.State.DOWN
	# 髋朝移动方向，上身朝瞄准方向；倒退时髋反向，不拧腰。
	var want_hip := 0.0
	if speed > 0.5 and not down:
		var heading := _velocity.normalized()
		if heading.dot(forward) < -0.25:
			heading = -heading
		want_hip = clampf(forward.signed_angle_to(heading, Vector3.UP), -1.0, 1.0)
	if state == Fighter.State.ATTACK or state == Fighter.State.CHARGE:
		want_hip = clampf(weapon.bearing() * twist_share * 0.35, -0.45, 0.45)
	_brace = lerpf(_brace, 1.0 if state == Fighter.State.ATTACK else (0.8 if state == Fighter.State.CHARGE else 0.0), 1.0 - exp(-16.0 * delta))
	_hip_yaw = lerpf(_hip_yaw, want_hip, 1.0 - exp(-12.0 * delta))
	var want_lean := _velocity.limit_length(5.0) * 0.045
	var want_crouch := 0.0
	var want_twist := 0.0
	var want_air := 0.0
	if dodging:
		want_lean = fighter.dodge_dir * 0.55
		want_crouch = 0.20
	elif down:
		want_lean = forward * 0.75
		want_crouch = 0.42
	elif state == Fighter.State.CHARGE:
		want_crouch = 0.07 + 0.08 * fighter.charge_ratio()
		want_twist = weapon.bearing() * twist_share * 0.6
	elif state == Fighter.State.ATTACK:
		want_twist = weapon.bearing() * twist_share if fighter.run.def.gesture != "spin" else 0.0
		var effort := weapon.effort()
		want_crouch = 0.07 + 0.08 * effort
		want_lean += forward * (0.10 + 0.24 * effort)
		if fighter.run.def.gesture == "slam":
			want_air = weapon.leap() * 0.34
			want_crouch *= 1.0 - weapon.leap()
	_lean = _lean.lerp(want_lean - forward * _flinch * 0.35, 1.0 - exp(-14.0 * delta))
	_crouch = lerpf(_crouch, want_crouch, 1.0 - exp(-(9.0 if down else 20.0) * delta))
	_twist = lerp_angle(_twist, clampf(want_twist, -1.15, 1.15), 1.0 - exp(-24.0 * delta))
	air = lerpf(air, want_air, 1.0 - exp(-26.0 * delta))
	# 武器带着人急退时也按滑步处理，不然两脚会被拉成一字。
	_step_feet(at, delta, dodging or speed > GLIDE, down)
	_place(at)


func _step_feet(at: Vector3, delta: float, dodging: bool, down: bool) -> void:
	if dodging or air > 0.06:
		# 御风滑步或腾空：脚随身体，不落地。
		for i in 2:
			var trail := _velocity.normalized() * (-0.22 if i == 0 else 0.10) if dodging else forward * (-0.12 if i == 0 else 0.05)
			_feet[i].at = _feet[i].at.lerp(_home(i, at) + trail, 1.0 - exp(-30.0 * delta))
			_feet[i].t = 1.0
			_feet[i].lift = lerpf(_feet[i].lift, 0.07 + air * 1.2, 1.0 - exp(-24.0 * delta))
			_feet[i].pitch = lerpf(_feet[i].pitch, 0.5, 1.0 - exp(-20.0 * delta))
		return
	var span := minf(lerpf(0.26, 0.165, clampf(speed / 4.2, 0.0, 1.0)), 0.26 - 0.13 * _brace)
	var reach := maxf(speed * span * 0.45, 0.09)
	for i in 2:
		var foot := _feet[i]
		var other := _feet[1 - i]
		var home := _home(i, at)
		if foot.t < 1.0:
			foot.t = minf(foot.t + delta / foot.span, 1.0)
			if foot.t < 0.75:
				foot.to = home + _velocity * foot.span * (0.5 + 1.0 - foot.t)
			var ease := smoothstep(0.0, 1.0, foot.t)
			foot.at = foot.from.lerp(foot.to, ease)
			foot.lift = sin(foot.t * PI) * (0.05 + 0.025 * speed)
			foot.pitch = lerpf(0.55, -0.25, foot.t) * clampf(speed / 2.0, 0.0, 1.0)
		else:
			foot.lift = lerpf(foot.lift, 0.0, 1.0 - exp(-30.0 * delta))
			foot.pitch = lerpf(foot.pitch, 0.0, 1.0 - exp(-24.0 * delta))
			var gap := foot.at - home
			var due := gap.length()
			var ready := other.t >= 1.0 or (speed > 3.2 and other.t > 0.72)
			# 离原位更远的脚先迈，两脚不会同时离地。
			if ready and due > reach and due >= (other.at - _home(1 - i, at)).length() - 0.01 and not down:
				foot.from = foot.at
				foot.to = home + _velocity * span * 1.5
				foot.span = span
				foot.t = 0.0


func _place(at: Vector3) -> void:
	var hip_forward := _hip_forward()
	var hip_right := hip_forward.cross(Vector3.UP)
	var breath := sin(clock * 2.3) * 0.006
	var stride := absf((_feet[0].at - _feet[1].at).dot(hip_forward))
	var height := build.hip_height - _crouch - 0.035 - stride * 0.10 + breath + air
	var hips := at + Vector3.UP * height + _lean * 0.10
	# 髋太高、腿够不着落地的脚时，压低重心而不是让脚打滑。
	for i in 2:
		var root := hips + hip_right * _side(i) * build.hip_half
		var target := _feet[i].at + Vector3.UP * (build.ankle + _feet[i].lift)
		var flat := Vector2(target.x - root.x, target.z - root.z).length()
		var leg := build.thigh + build.shin - 0.01
		if _feet[i].t >= 1.0 and air < 0.02 and flat < leg:
			hips.y = maxf(minf(hips.y, target.y + sqrt(leg * leg - flat * flat)), at.y + build.hip_height - _crouch - 0.20)
	var tilt := _tilt(_lean * 0.35)
	pose.hips = Transform3D(tilt * Basis(hip_right, Vector3.UP, -hip_forward), hips)
	var chest_forward := forward.rotated(Vector3.UP, _twist)
	var chest_basis := _tilt(_lean) * Basis(chest_forward.cross(Vector3.UP), Vector3.UP, -chest_forward)
	pose.chest = Transform3D(chest_basis, hips + chest_basis.y * (build.chest_height - build.hip_height))
	var look := forward.rotated(Vector3.UP, _twist * 0.25)
	pose.head = _tilt(_lean * (0.9 if fighter.state == Fighter.State.DOWN else 0.3)) * Basis(look.cross(Vector3.UP), Vector3.UP, -look)
	for i in 2:
		pose.hip[i] = pose.hips * Vector3(_side(i) * build.hip_half, 0.0, 0.0)
		var target := _feet[i].at + Vector3.UP * (build.ankle + _feet[i].lift)
		var solved := Pose.bend(pose.hip[i], target, build.thigh, build.shin, hip_forward + hip_right * _side(i) * 0.15)
		pose.knee[i] = solved[0]
		pose.ankle[i] = solved[1]
		pose.sole[i] = Basis(hip_right, Vector3.UP, -hip_forward) * Basis(Vector3.RIGHT, -_feet[i].pitch)
		pose.shoulder[i] = pose.chest * Vector3(build.shoulder.x * _side(i), build.shoulder.y, build.shoulder.z)


static func _tilt(lean: Vector3) -> Basis:
	var angle := lean.length()
	return Basis(Vector3.UP.cross(lean).normalized(), angle) if angle > 0.001 else Basis.IDENTITY


# --- 手臂工具 -----------------------------------------------------------

## 自然垂手，随步伐摆动。
func hang(i: int, lift: float) -> void:
	var swing := (_feet[1 - i].at - _feet[i].at).dot(forward) * 0.42
	var out := pose.chest.basis.x * _side(i)
	reach_to(i, pose.shoulder[i] + Vector3.DOWN * (0.405 - lift) + out * 0.07 + forward * (0.05 + swing), -forward + out * 0.15)


func reach_to(i: int, target: Vector3, hint: Vector3) -> void:
	var solved := Pose.bend(pose.shoulder[i], target, build.upper_arm, build.forearm, hint)
	pose.elbow[i] = solved[0]
	pose.wrist[i] = solved[1]


func arm_length() -> float:
	return build.upper_arm + build.forearm
