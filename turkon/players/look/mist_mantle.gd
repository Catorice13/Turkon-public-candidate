extends MeshInstance3D
## 背后的墨雾披风。领口贴着披肩和两肩，下摆慢半拍才动，停下以后过一会儿才落回原样。
## 绿叶是墨里的一块绿色颜料：站定了才慢慢聚成叶子，一动就跟黑墨一起散开。
## 只负责好看，不影响移动和判定。

const Trail = preload("ink_trail.gd")
const PAINT = preload("mist_mantle.gdshader")
const SHEET = preload("mist_mantle_sheet.res")
const LEAF = preload("mist_mantle_leaf.res")
## 披风竖向分几段读历史，要和着色器里一致。
const ROWS := 16
## 最下沿晚多少秒。越往上越少，按平方减。
const LATE := 0.5
## 站定多久以后开始聚、聚成要多久、散开要多久（秒）。
const REST_BEFORE := 0.35
const GATHER := 1.7
const SCATTER := 0.22

var trail := Trail.new()
## 0 是散开的绿墨，1 是一片完整的叶子。
var gathered := 0.0
## 演出里吹着下摆的风，米。平时是零。
var breeze := Vector3.ZERO

var _skeleton: Skeleton3D
var _paint := ShaderMaterial.new()
var _bones := {}
var _still := 0.0
var _clock := 0.0
var _flow := 0.0
var _fling := 0.0
var _placed := false


func setup(skeleton: Skeleton3D, style := {}) -> void:
	_skeleton = skeleton
	for bone: String in ["chest", "clavicle.L", "clavicle.R", "pelvis", "thigh.L", "thigh.R", "shin.L", "shin.R"]:
		_bones[bone] = skeleton.find_bone(bone)
	mesh = SHEET
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-2.2, -1.8, -2.2), Vector3(4.4, 2.8, 4.4))
	_paint.shader = PAINT
	_paint.set_shader_parameter("leaf_map", LEAF)
	for key: String in style:
		_paint.set_shader_parameter(key, style[key])
	material_override = _paint


func snap() -> void:
	_placed = false


## 姿势摆好以后每帧调一次。
func present(delta: float) -> void:
	var chest := _moved("chest")
	var at := chest * _skeleton.get_bone_global_rest(_bones["chest"]).origin
	# 翻跟头倒过来时，胸口朝哪不能看前后轴，要看左右轴。
	var facing := atan2(chest.basis.z.x, chest.basis.z.z) if chest.basis.y.y > 0.35 else atan2(-chest.basis.x.z, chest.basis.x.x)
	if not _placed or at.distance_to(trail.center) > maxf(1.0, delta * 30.0):
		_placed = true
		trail.reset(at, facing)
		_still = 9.0
		_fling = 0.0
		gathered = 1.0
	trail.push(delta, at, facing)
	_clock += delta
	# 墨纹往下淌，跑得越快淌得越快。
	_flow += delta * (0.10 + 0.55 * trail.wind.length())
	_gather(delta)
	# 冲刺那种速度才把墨整条拉出去，慢下来再收回。
	var rush := smoothstep(5.0, 10.0, (trail.velocity * Vector3(1, 0, 1)).length())
	_fling = lerpf(_fling, rush, 1.0 - exp(-delta * (22.0 if rush > _fling else 5.0)))
	global_transform = Transform3D(Basis.IDENTITY, at)
	var lag := PackedVector3Array()
	var gust := PackedVector3Array()
	var turn := PackedVector2Array()
	for row in ROWS:
		var t := row / (ROWS - 1.0)
		var old := trail.sample(LATE * t * t)
		lag.append(((old.center - at) * 0.42).limit_length(lerpf(0.42, 1.10, _fling)) + breeze * t * t)
		gust.append(old.wind)
		# 领口始终贴肩，急转身时下摆最多落后一百多度的一部分。
		var swing: float = trail.yaw + clampf(old.yaw - trail.yaw, -1.1, 1.1) * t
		turn.append(Vector2(cos(swing), sin(swing)))
	_paint.set_shader_parameter("lag", lag)
	_paint.set_shader_parameter("gust", gust)
	_paint.set_shader_parameter("turn", turn)
	var home := Transform3D(Basis.IDENTITY, -at)
	_paint.set_shader_parameter("chest", Projection(home * chest))
	_paint.set_shader_parameter("clavicle_l", Projection(home * _moved("clavicle.L")))
	_paint.set_shader_parameter("clavicle_r", Projection(home * _moved("clavicle.R")))
	_paint.set_shader_parameter("ground", _skeleton.global_position.y - at.y)
	# 腰和两条腿，让披风绕开。
	var from := PackedVector4Array()
	var to := PackedVector4Array()
	for limb: Array in [["pelvis", "chest", 0.180], ["thigh.L", "shin.L", 0.110], ["thigh.R", "shin.R", 0.110]]:
		var a := _spot(limb[0]) - at
		var b := _spot(limb[1]) - at
		if limb[0] == "pelvis":
			# 臀部比骨头低一截，往下多护一点。
			a -= (b - a) * 0.4
		from.append(Vector4(a.x, a.y, a.z, limb[2]))
		to.append(Vector4(b.x, b.y, b.z, 0.0))
	_paint.set_shader_parameter("limb_from", from)
	_paint.set_shader_parameter("limb_to", to)
	_paint.set_shader_parameter("clock", _clock)
	_paint.set_shader_parameter("flow", _flow)
	_paint.set_shader_parameter("gathered", smoothstep(0.0, 1.0, gathered))


func _gather(delta: float) -> void:
	var moving := (trail.velocity * Vector3(1, 0, 1)).length() > 0.35 or absf(trail.spin) > 2.5 or trail.wind.length() > 0.22
	_still = 0.0 if moving else _still + delta
	if moving:
		gathered = maxf(gathered - delta / SCATTER, 0.0)
	elif _still > REST_BEFORE:
		gathered = minf(gathered + delta / GATHER, 1.0)


## 骨头从静止姿势到现在的变换（世界坐标）。
func _moved(bone: String) -> Transform3D:
	var i: int = _bones[bone]
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(i) * _skeleton.get_bone_global_rest(i).affine_inverse()


func _spot(bone: String) -> Vector3:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones[bone]).origin
