extends Node3D
## 角色表演的公共部分：脚步、重心、上身转动。
## 只读战斗状态。各角色在子类里决定“怎样操控武器”，见 _arms()。

const Fighter = preload("res://combat/fighter.gd")
const Pose = preload("pose.gd")
const Build = preload("build.gd")
const WeaponView = preload("weapon_view.gd")
const Flight = preload("flight.gd")
## 身体动作的词表，与招式数据里的 gesture 相同。角色做得出哪些写在各自的 can() 里，
## 做不出的由 plain() 顶上。
const ACTIONS := ["swing", "thrust", "slam", "spin", "fire", "lob", "vault", "draw", "rise"]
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
## 分段招式的腾空：离地多高、向前翻了多少。算好整个姿势以后一起搬上去。
var lofted := 0.0
var tumbled := 0.0
## 这一帧是不是用普通版顶的，测试用。
var plainly := false
## 演出接管身体：每步把算好的姿势交给它改完，再给身体。空着就照常。
var guide := Callable()

var _arm_part := Vector2i(0, -1)
var _arm_from := PackedVector3Array()
var _arm_last := PackedVector3Array()
var _arm_t := 1.0

var _feet: Array[Foot] = [Foot.new(), Foot.new()]
var _velocity := Vector3.ZERO
var _lean := Vector3.ZERO
var _crouch := 0.0
var _twist := 0.0
var _hip_yaw := 0.0
var _flinch := 0.0
## 出手时前后开步的幅度，0 为平常站姿。
var _brace := 0.0
## 空中收腿，和落地时往下一沉。
var _tuck := 0.0
var _impact := 0.0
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
	lofted = 0.0
	tumbled = 0.0
	if skin.has_method(&"snap"):
		skin.snap()


## 演出里已经站稳了，从这一刻接着自己走，不再从趴着的样子慢慢直起来。
func stand(facing: Vector3) -> void:
	_velocity = Vector3.ZERO
	_lean = Vector3.ZERO
	_crouch = 0.0
	_twist = 0.0
	_hip_yaw = 0.0
	_brace = 0.0
	_flinch = 0.0
	air = 0.0
	forward = facing
	right = forward.cross(Vector3.UP)
	for i in 2:
		_feet[i].at = _home(i, fighter.global_position)
		_feet[i].t = 1.0
		_feet[i].lift = 0.0
		_feet[i].pitch = 0.0


func present(delta: float) -> void:
	_compose(delta)
	if lofted != 0.0 or tumbled != 0.0:
		_lift_pose()
	if guide.is_valid():
		guide.call(pose)
	skin.apply(pose)
	if skin.has_method(&"flow"):
		skin.flow(delta)


## 算出这一帧的姿势，写进 pose。
func _compose(delta: float) -> void:
	clock += delta
	_fly(delta)
	plainly = false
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
	_link_arms(delta)


## 角色操控武器的方式。子类改写 pose.wrist 与 pose.elbow。
func _arms() -> void:
	for i in 2:
		hang(i, 0.0)


# --- 身体动作 -----------------------------------------------------------

## 现在这一段是什么身体动作。没在出手时为空。
func gesture() -> String:
	return fighter.run.gesture() if fighter.run != null else ""


## 这名角色自己做得出哪些动作。
func can() -> Array:
	return []


## 公共的普通版：谁都能用，手跟着武器走，不出错，也没有个性。
func plain(what: String) -> void:
	plainly = true
	var hub := grounded(weapon.hub)
	var tip := grounded(weapon.tip)
	var chest := pose.chest
	match what:
		"vault":
			# 撑地时双手压向武器，腾空时抱成一团。
			var near := clampf(1.0 - lofted * 2.0, 0.0, 1.0)
			for i in 2:
				var ball := chest * Vector3(_side(i) * 0.17, -0.22, -0.28)
				reach_to(i, ball.lerp(hub + chest.basis.x * _side(i) * 0.10 + Vector3.UP * 0.08, near), Vector3.DOWN + chest.basis.x * _side(i))
		"draw", "rise":
			reach_to(1, pose.shoulder[1] + (tip - pose.shoulder[1]).normalized() * arm_length() * 0.92, Vector3.DOWN + chest.basis.x)
			reach_to(0, chest * Vector3(-0.16, -0.10, -0.20), Vector3.DOWN - chest.basis.x)
		_:
			for i in 2:
				reach_to(i, pose.shoulder[i] + (hub.lerp(tip, 0.3) - pose.shoulder[i]).normalized() * arm_length() * 0.85, Vector3.DOWN + chest.basis.x * _side(i) * 0.6)


# --- 离地 ---------------------------------------------------------------

func _fly(delta: float) -> void:
	var run := fighter.run if fighter.state == Fighter.State.ATTACK else null
	_impact = maxf(_impact - delta * 3.4, 0.0)
	if Flight.aloft(run):
		lofted = Flight.height(run)
		tumbled = Flight.turn(run)
	elif lofted != 0.0 or tumbled != 0.0:
		# 正常落地已经翻完整圈；半空被打断就顺势转完、掉下来。
		if run != null:
			_impact = 1.0
			lofted = 0.0
			tumbled = 0.0
		lofted = move_toward(lofted, 0.0, delta * 9.0)
		tumbled = lerpf(tumbled, roundf(tumbled / TAU) * TAU, 1.0 - exp(-24.0 * delta))
		if lofted == 0.0 and absf(angle_difference(tumbled, 0.0)) < 0.02:
			tumbled = 0.0


func _lift() -> Transform3D:
	return Flight.carry(fighter.global_position, right, lofted, tumbled)


## 武器在世界里已经跟着翻了，手臂却是按站在地上算的：先把武器搬回地上再去够。
func grounded(spot: Vector3) -> Vector3:
	return spot if lofted == 0.0 and tumbled == 0.0 else _lift().affine_inverse() * spot


func _lift_pose() -> void:
	var up := _lift()
	pose.hips = up * pose.hips
	pose.chest = up * pose.chest
	pose.head = up.basis * pose.head
	for i in 2:
		pose.hip[i] = up * pose.hip[i]
		pose.knee[i] = up * pose.knee[i]
		pose.ankle[i] = up * pose.ankle[i]
		pose.sole[i] = up.basis * pose.sole[i]
		pose.shoulder[i] = up * pose.shoulder[i]
		pose.elbow[i] = up * pose.elbow[i]
		pose.wrist[i] = up * pose.wrist[i]


## 正在往哪边冲：闪避，或招式里打不中的那段短冲。没在冲就是零。
func rush() -> Vector3:
	if fighter.state == Fighter.State.DODGE:
		return fighter.dodge_dir
	return fighter.run.way if fighter.run != null and fighter.run.passing() else Vector3.ZERO


## 这一冲一共几步。
func rush_ticks() -> int:
	return fighter.def.dodge_ticks if fighter.state == Fighter.State.DODGE else fighter.run.segment_ticks()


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
	var dodging := rush() != Vector3.ZERO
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
		want_lean = rush() * 0.55
		want_crouch = 0.20
	elif down:
		want_lean = forward * 0.75
		want_crouch = 0.42
	elif state == Fighter.State.CHARGE:
		want_crouch = 0.07 + 0.08 * fighter.charge_ratio()
		want_twist = weapon.bearing() * twist_share * 0.6
	elif state == Fighter.State.ATTACK:
		want_twist = weapon.bearing() * twist_share if gesture() != "spin" else 0.0
		var effort := weapon.effort()
		want_crouch = 0.07 + 0.08 * effort
		want_lean += forward * (0.10 + 0.24 * effort)
		if gesture() == "slam":
			want_air = weapon.leap() * 0.34
			want_crouch *= 1.0 - weapon.leap()
		elif gesture() == "vault":
			# 撑地时先蹲，离地后团身。
			want_crouch = 0.20 if lofted == 0.0 else 0.10
			want_lean = forward * (0.42 if lofted == 0.0 else 0.62)
		elif gesture() == "draw":
			want_crouch += 0.09
		elif gesture() == "rise":
			# 先沉下去，再顺着武器往上一拔，脚尖离地一点。
			var up := weapon.drive(weapon.current_strike())
			want_crouch = lerpf(0.24, 0.0, up * up)
			want_lean = forward * lerpf(0.38, -0.12, up * up)
			want_air = 0.10 * clampf(1.0 - (fighter.run.clock - fighter.run.def.last_close()) / 7.0, 0.0, 1.0) if up >= 1.0 else 0.0
		want_crouch += 0.17 * _impact
	_tuck = lerpf(_tuck, 0.0 if lofted < 0.12 else (1.0 if gesture() == "vault" else 0.3), 1.0 - exp(-22.0 * delta))
	_lean = _lean.lerp(want_lean - forward * _flinch * 0.35, 1.0 - exp(-14.0 * delta))
	_crouch = lerpf(_crouch, want_crouch, 1.0 - exp(-(9.0 if down else 20.0) * delta))
	_twist = lerp_angle(_twist, clampf(want_twist, -1.15, 1.15), 1.0 - exp(-24.0 * delta))
	air = lerpf(air, want_air, 1.0 - exp(-26.0 * delta))
	# 武器带着人急退时也按滑步处理，不然两脚会被拉成一字。
	_step_feet(at, delta, dodging or speed > GLIDE, down)
	_place(at)


func _step_feet(at: Vector3, delta: float, dodging: bool, down: bool) -> void:
	if dodging or air > 0.06 or _tuck > 0.05:
		# 御风滑步或腾空：脚随身体，不落地。
		for i in 2:
			var trail := _velocity.normalized() * (-0.22 if i == 0 else 0.10) if dodging else forward * (-0.12 if i == 0 else 0.05)
			trail += forward * 0.20 * _tuck
			_feet[i].at = _feet[i].at.lerp(_home(i, at) + trail, 1.0 - exp(-30.0 * delta))
			_feet[i].t = 1.0
			_feet[i].lift = lerpf(_feet[i].lift, 0.07 + air * 1.2 + _tuck * (0.36 + 0.05 * _side(i)), 1.0 - exp(-24.0 * delta))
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


## 分段的招换段、收招时，手从上一段停下的地方接过去。不分段的招不经过这里。
func _link_arms(delta: float) -> void:
	var run := fighter.run
	var now := Vector2i(run.id, run.segment_index()) if run != null and run.segment_index() >= 0 else Vector2i(0, -1)
	if now != _arm_part:
		_arm_part = now
		_arm_from = _arm_last.duplicate()
		_arm_t = 0.0
	_arm_t = minf(_arm_t + delta * 60.0 / (5.0 if now.y >= 0 else 9.0), 1.0)
	if _arm_t < 1.0 and _arm_from.size() == 2:
		for i in 2:
			var hint := pose.elbow[i] - (pose.shoulder[i] + pose.wrist[i]) * 0.5
			reach_to(i, pose.chest * _arm_from[i].lerp(pose.chest.affine_inverse() * pose.wrist[i], smoothstep(0.0, 1.0, _arm_t)), hint)
	_arm_last = PackedVector3Array([pose.chest.affine_inverse() * pose.wrist[0], pose.chest.affine_inverse() * pose.wrist[1]])


func arm_length() -> float:
	return build.upper_arm + build.forearm
