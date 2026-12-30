extends RefCounted
## 花生之心的占位表演：一颗飘着的花生，外面罩一层透明的屏障，身边绕着一圈小片，剩几层就有几片。
## 从青团里迸出来飞远；累倒时跳回碗里；屏障碎了掉在地上弹两下；破韧时低头悬着。只读规则，不改规则。

const Foe = preload("res://combat/foe.gd")
const StrikeDef = preload("res://combat/data/strike_def.gd")
const ActionDef = preload("res://combat/data/action_def.gd")
const FoeDef = preload("res://combat/data/foe_def.gd")
const Models = preload("../models.gd")
const Flow = preload("pose_flow.gd")
const Peanut = preload("peanut.gd")
const WaterMirror = preload("water_mirror.gd")
const Openings = preload("openings.gd")
const SHELL = preload("shell.gdshader")

const DT := 1.0 / 60.0
## 中心离地多高、高矮、前后倾、左右歪、自己转了多少、整个有多大、屏障有多厚。
enum { UP, TALL, TILT, SWAY, SPIN, SIZE, SHIELD, CHANNELS }
## 平时飘多高，掉在地上、待在碗里时中心多高。
const FLOAT := 1.15
const FLOOR := 0.36
const NEST := 0.60
## 一圈小片离中心多远、一片多大，掉一片要几步。
const ORBIT := 0.98
const PLATE := Vector3(0.19, 0.24, 0.05)
const SNAP := 9.0
## 飘起来身子最多斜多少，跟上的快慢。
const LEAN := 0.35
const LEAN_RATE := 7.0

var body := Node3D.new()
var shell: MeshInstance3D
var ring := MultiMeshInstance3D.new()
var flow := Flow.new(_still())
var shown: PackedFloat32Array:
	get:
		return flow.shown
var mirror := WaterMirror.new()
var openings := Openings.new()
var shade: MeshInstance3D

var _nut: MeshInstance3D
var _source: Array = []
## 掉下来、跳回碗里各过了几步，没有就是 -1。
var _fallen := -1
var _nested := -1
var _left := PackedFloat32Array()
var _turn := 0.0
var _lit := 0.0
## 往哪边飘就往哪边斜，慢慢跟上，不一下子歪过去。
var _lean := Vector2.ZERO
var _curves := {}


static func _still() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(CHANNELS)
	out[UP] = FLOAT
	out[TALL] = 1.0
	out[SIZE] = 1.0
	out[SHIELD] = 1.0
	return out


func build() -> Node3D:
	_nut = Models.part(Peanut.mesh(), Peanut.skin())
	_nut.name = "Peanut"
	body.add_child(_nut)
	var film := ShaderMaterial.new()
	film.shader = SHELL
	shell = Models.part(Peanut.mesh(), film)
	shell.name = "Shell"
	shell.scale = Vector3.ONE * 1.2
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.set_meta(&"skip_edge", true)
	shell.set_meta(&"skip_overlay", true)
	body.add_child(shell)
	var plate := BoxMesh.new()
	plate.size = PLATE
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = plate
	ring.multimesh = many
	var gold := Models.paint(Color.WHITE, 0.3, 0.0)
	gold.vertex_color_use_as_albedo = true
	gold.emission_enabled = true
	gold.emission = Color("7a4d12")
	ring.material_override = gold
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return body


## 不跟着身子变形的几样：一圈小片、脚下的影子、水镜花生和召唤的水纹。
func ground() -> Array[Node3D]:
	var disc := CylinderMesh.new()
	disc.top_radius = 0.5
	disc.bottom_radius = 0.5
	disc.height = 0.004
	disc.radial_segments = 32
	var dim := Models.paint(Color(0.10, 0.16, 0.17, 0.26))
	dim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dim.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade = Models.part(disc, dim, Vector3.UP * 0.02)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return [ring, shade, mirror, openings]


func show_off() -> void:
	ring.multimesh.instance_count = 1
	ring.multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3.UP))
	ring.multimesh.set_instance_color(0, Color.WHITE)
	mirror.show_off()
	openings.show_off()


# --- 姿势 ---------------------------------------------------------------

func pose(foe: Foe, clock: float, _gait: float) -> void:
	_fallen = _fallen + 1 if foe.fallen else -1
	_nested = _nested + 1 if foe.nested else -1
	var source := [foe.state, foe.run.id if foe.run != null else 0, foe.fallen, foe.nested, foe.shield > 0]
	var way := foe.last_motion / DT * 0.07
	_lean = _lean.lerp(Vector2(way.dot(foe.facing), way.dot(foe.facing.cross(Vector3.UP))).limit_length(LEAN), 1.0 - exp(-LEAN_RATE * DT))
	var want := _wanted(foe, clock)
	if _source.is_empty():
		flow.snap(want)
	var changed := not _source.is_empty() and source != _source
	_source = source
	if changed:
		# 转了整圈和没转是一个样子，不往回倒着转。
		flow.shown[SPIN] = want[SPIN] + wrapf(flow.shown[SPIN] - want[SPIN], -PI, PI)
	if foe.flash == 6:
		flow.kick(-0.9 if foe.shield == 0 else -0.35)
		_lit = 1.0
	_lit = move_toward(_lit, 0.0, DT * 7.0)
	flow.step(want, changed, {UP: 0.2, TALL: 0.3, SIZE: 0.05, SHIELD: 0.0})
	var tall := shown[TALL] + flow.jelly
	var wide := 1.0 / sqrt(tall)
	var facing := foe.facing
	body.visible = foe.state != Foe.State.ENTER
	body.transform = Transform3D(
		Basis(-facing.cross(Vector3.UP), Vector3.UP, facing) * Basis(Vector3.UP, shown[SPIN]) * Basis(Vector3.RIGHT, shown[TILT]) * Basis(Vector3.BACK, shown[SWAY]) * Basis.from_scale(Vector3(wide, tall, wide) * shown[SIZE]),
		Vector3.UP * shown[UP])
	var film: ShaderMaterial = shell.material_override
	shell.visible = shown[SHIELD] > 0.01
	film.set_shader_parameter("strength", minf(shown[SHIELD], 1.0))
	film.set_shader_parameter("left", float(foe.shield) / maxi(foe.full_shield, 1))
	film.set_shader_parameter("flash", _lit)
	shade.visible = body.visible and not foe.nested
	shade.scale = Vector3(1.0, 1.0, 1.0) * lerpf(1.1, 0.8, clampf((shown[UP] - FLOOR) / FLOAT, 0.0, 1.0))
	_plates(foe)
	mirror.present(foe.seeds)
	openings.present(foe.spots, foe.global_position + Vector3.UP * shown[UP])


## 剩几层就有几片。掉一片时它往外一崩，缩没了；长回来时挨个冒出来。
func _plates(foe: Foe) -> void:
	var many := ring.multimesh
	if _left.size() != foe.full_shield:
		_left.resize(foe.full_shield)
		many.instance_count = foe.full_shield
	_turn += DT * 0.5
	ring.visible = body.visible
	var wide := minf(1.0, TAU * ORBIT * 0.82 / maxf(PLATE.x * _left.size(), 0.01))
	var lean := Basis(Vector3.RIGHT, 0.22)
	for i in _left.size():
		var on: bool = i < foe.shield and (foe.state != Foe.State.OPENING or foe.state_ticks > 84 + i * 40 / _left.size())
		_left[i] = move_toward(_left[i], 1.0 if on else 0.0, 1.0 / SNAP)
		var out := Vector3.RIGHT.rotated(Vector3.UP, _turn + TAU * i / _left.size())
		var size := _left[i] * (2.0 - _left[i]) if not on else smoothstep(0.0, 1.0, _left[i])
		var far := ORBIT + (0.0 if on else 0.5 * (1.0 - _left[i]))
		many.set_instance_transform(i, Transform3D(lean * Basis(out.cross(Vector3.UP), Vector3.UP, out) * Basis.from_scale(Vector3(wide, 1, 1) * maxf(size, 0.001)), Vector3.UP * shown[UP] + lean * out * far))
		many.set_instance_color(i, Color("f0b445") if on else Color("fff6dc"))


func _wanted(foe: Foe, clock: float) -> PackedFloat32Array:
	var out := _still()
	var t := foe.state_ticks
	out[SHIELD] = 1.0 if foe.shield > 0 else 0.0
	out[UP] = _height()
	match foe.state:
		Foe.State.ENTER:
			out[UP] = 0.7
			out[SIZE] = 0.45
			out[SHIELD] = 0.0
		Foe.State.OPENING:
			# 从裂口里蹿起来，一边转一边飞远，落到平时的高度晃两下，屏障这才罩上。
			out[UP] = Flow.along([[0, 0.7], [18, 2.6], [32, 2.45], [62, 1.0], [74, 1.24], [86, FLOAT]], t)
			out[SIZE] = Flow.along([[0, 0.45], [13, 1.14], [21, 0.95], [29, 1.0]], t)
			out[TALL] = Flow.along([[0, 1.0], [9, 1.28], [22, 0.92], [34, 1.03], [44, 1.0]], t)
			out[SPIN] = Flow.along([[0, -2.0 * TAU], [70, 0.0]], t)
			out[SHIELD] = Flow.along([[0, 0.0], [74, 0.0], [92, 1.15], [104, 1.0]], t)
		Foe.State.ATTACK:
			var at := foe.run.clock
			var curves := _curves_of(foe.run.def)
			for channel: int in curves:
				var add: float = Flow.along(curves[channel], at)
				out[channel] = out[channel] + add if channel == UP else add
		Foe.State.BROKEN:
			if _fallen < 0 and _nested < 0:
				t = foe.broken_ticks - foe.broken_left
				var last := foe.broken_ticks
				var hang := Flow.along([[0, 0.0], [14, 1.15], [24, 0.92], [34, 1.0], [last - 30, 1.0], [last - 10, -0.1], [last, 0.0]], t)
				out[UP] -= 0.22 * hang
				out[TILT] = 0.42 * hang
				out[SWAY] = 0.10 * hang * sin(t * 0.06)
	if _fallen >= 0:
		# 躺在地上歪着，轻轻晃。
		var still := smoothstep(0.0, 30.0, _fallen)
		out[SWAY] = 0.16 * still + 0.03 * sin(clock * 2.6)
		out[TILT] = 0.10 * still
	elif _nested < 0 and foe.state in [Foe.State.ROAM, Foe.State.ATTACK]:
		out[UP] += 0.05 * sin(clock * 2.3)
		out[TILT] += _lean.x
		out[SWAY] += _lean.y
	return out


## 平时飘着；屏障碎了掉到地上弹两下；累倒时先往上一跳，再落进碗里弹一下。
func _height() -> float:
	if _nested >= 0:
		return NEST + Flow.along([[0, FLOAT - NEST], [22, 1.25], [50, -0.08], [58, 0.13], [66, -0.02], [73, 0.0]], _nested)
	if _fallen >= 0:
		return FLOOR + Flow.along([[0, FLOAT - FLOOR], [14, 0.0], [21, 0.30], [28, 0.0], [33, 0.08], [38, 0.0]], _fallen)
	return FLOAT


## 每条曲线都是“比平时多出来多少”。
func _curves_of(def: ActionDef) -> Dictionary:
	if not _curves.has(def):
		var up := [[0, 0.0]]
		var tall := [[0, 1.0]]
		var tilt := [[0, 0.0]]
		var spin := [[0, 0.0]]
		for strike in def.strikes:
			var at := strike.open_tick
			if strike.shape == StrikeDef.Shape.SEED:
				# 每放一颗：往上一提，点一下头。
				up += [[at - 16, 0.0], [at - 6, 0.22], [at + 3, -0.24], [at + 12, 0.06], [at + 22, 0.0]]
				tilt += [[at - 16, 0.0], [at - 6, -0.24], [at + 3, 0.42], [at + 13, -0.06], [at + 22, 0.0]]
				tall += [[at - 16, 1.0], [at - 6, 1.14], [at + 3, 0.84], [at + 11, 1.06], [at + 20, 1.0]]
			else:
				# 召唤：转一圈，把碎末撒出去。
				var from: int = at - strike.summon.warn_ticks
				up += [[from - 6, 0.0], [from + 4, 0.35], [at, 0.30], [at + 14, -0.05], [at + 24, 0.0]]
				spin += [[from - 8, 0.0], [at, TAU]]
				tall += [[from - 6, 0.88], [from + 4, 1.14], [at, 1.0]]
		_curves[def] = {UP: up, TALL: tall, TILT: tilt, SPIN: spin}
	return _curves[def]
