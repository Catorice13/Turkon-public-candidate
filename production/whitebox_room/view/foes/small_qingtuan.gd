extends RefCounted
## 小青团的占位表演：巴掌大的一颗团子，头上顶着一小片花生酱结晶。从水里蹿出来，一蹦一蹦绕着人转，先蹲一下再扑过来碾。
## 碗撒芝麻时，它学着碗一起往后仰、往前泼，地上画出自己那一小把的扇面。

const Foe = preload("res://combat/foe.gd")
const ActionDef = preload("res://combat/data/action_def.gd")
const FoeDef = preload("res://combat/data/foe_def.gd")
const Models = preload("../models.gd")
const Flow = preload("pose_flow.gd")
const Dough = preload("dough.gd")
const Hops = preload("hops.gd")
const Crystal = preload("crystal.gd")
const Pour = preload("pour.gd")
const EYE = preload("eye.gdshader")

## 离地、高矮、前后倾、左右晃、底下坠了几成。
enum { UP, TALL, TILT, SWAY, LOW, CHANNELS }
const LAYERS: Array[StringName] = [&"low", &"high"]
const LIFT := 0.75
## 学着碗歪身子时歪得比碗还夸张，个子小也看得出来。
const MIMIC := 1.15
## 两粒芝麻眼：离中线多远、多高，按朝向的弧度；多大，按身子半径。看人时最多往旁边挪多少弧度。
const EYES := Vector2(0.34, 0.24)
const SESAME := Vector3(0.115, 0.175, 0.07)
const ASIDE := 0.7

## 隔多少步眨一次，一次几步。
const BLINK := Vector2i(80, 220)
const LID := 9.0
## 扑过来的落点圈仍由通用的预警圈画，这里只多画一把扇面。
var own_warning := false

var body := Node3D.new()
var pour := Pour.new()
var flow := Flow.new(PackedFloat32Array([0.0, 1.0, 0.0, 0.0, 0.0]))
var shown: PackedFloat32Array:
	get:
		return flow.shown

var _radius := 0.34
var _source: Array = []
var _curves := {}
var _eyes: Array[MeshInstance3D] = []
var _dough: MeshInstance3D
var _gem: MeshInstance3D
var _rng := RandomNumberGenerator.new()
var _tick := -1
var _blink := 0
var _next := 60
## 脸朝人偏了多少，闭了几成。
var _turn := 0.0
## 蹦到几成高，刚起步、刚停下时也不跳变。
var _step := 0.0
var _shut := 0.0

static var _meshes := {}


func _init(def: FoeDef) -> void:
	_radius = def.radius


func build() -> Node3D:
	if not _meshes.has(_radius):
		var size := _radius
		_meshes[_radius] = Dough.mesh(func(way: Vector3, key: StringName) -> Vector3: return Dough.ball(way) * size if key == &"" else Dough.layer(way, key, size), LAYERS)
	_dough = Models.part(_meshes[_radius], Dough.skin(0.0, true))
	_dough.name = "Dough"
	body.add_child(_dough)
	for side: float in [-1.0, 1.0]:
		var paint := ShaderMaterial.new()
		paint.shader = EYE
		paint.set_shader_parameter("spark", 0.30)
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		ball.radial_segments = 14
		ball.rings = 7
		var eye := Models.part(ball, paint)
		eye.name = "Eye_%d" % side
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye.set_meta(&"skip_overlay", true)
		body.add_child(eye)
		_eyes.append(eye)
	_gem = Models.part(Crystal.mesh(), Crystal.skin())
	_gem.name = "Crystal"
	_gem.set_meta(&"skip_edge", true)
	body.add_child(_gem)
	_show_eyes()
	return body


func ground() -> Array[MeshInstance3D]:
	return [pour.build()]


func show_off() -> void:
	pour.show_off()


func pose(foe: Foe, clock: float, gait: float) -> void:
	var source := [foe.state, foe.run.id if foe.run != null else 0]
	var want := _wanted(foe, clock, gait)
	if _source.is_empty():
		flow.snap(want)
	var changed := not _source.is_empty() and source != _source
	_source = source
	if foe.flash == 6:
		flow.kick(-2.2)
	flow.step(want, changed, {TALL: 0.3})
	flow.sag(shown[LOW])
	for i in LAYERS.size():
		_dough.set_blend_shape_value(i, [flow.low, flow.high][i])
	var even := Dough.even(flow.low, flow.high)
	var tall := maxf(shown[TALL] + flow.jelly, 0.3)
	var wide := even / sqrt(tall)
	tall *= even
	var facing := foe.facing
	body.transform = Transform3D(
		Basis(-facing.cross(Vector3.UP), Vector3.UP, facing) * Basis(Vector3.RIGHT, shown[TILT]) * Basis(Vector3.BACK, shown[SWAY]) * Basis.from_scale(Vector3(wide, tall, wide)),
		Vector3.UP * shown[UP])
	pour.present(foe)
	_look(foe)
	_show_eyes()


## 眼睛跟着人，隔一阵眨一下，挨打、落地时挤一下。规则停住时也停。
func _look(foe: Foe) -> void:
	if foe.battle.ticks == _tick or foe.frozen > 0 or foe.hold > 0:
		return
	if _tick < 0:
		# 几只不一起眨。
		_rng.seed = hash(foe.global_position)
	_tick = foe.battle.ticks
	_blink += 1
	if _blink > _next:
		_blink = 0
		_next = _rng.randi_range(BLINK.x, BLINK.y)
	var want := 0.0
	if is_instance_valid(foe.target):
		var way: Vector3 = foe.target.global_position - foe.global_position
		way.y = 0.0
		if way.length() > 0.1:
			want = clampf(foe.facing.signed_angle_to(way, Vector3.UP), -ASIDE, ASIDE)
	_turn = lerpf(_turn, want, 1.0 - exp(-10.0 * Flow.DT))
	var t := _blink / LID
	var shut := smoothstep(0.0, 0.35, t) * smoothstep(1.0, 0.5, t)
	if foe.state == Foe.State.STAGGER or shown[TALL] < 0.7:
		shut = maxf(shut, 0.75)
	_shut = lerpf(_shut, shut, 0.6)


## 皮上朝 way 的那一点现在在哪。
func _on(way: Vector3) -> Vector3:
	var at := Dough.ball(way) * _radius
	return at + Dough.low(at, Dough.TALL * _radius) * flow.low + Dough.high(at, Dough.TALL * _radius) * flow.high


## 眼睛和头顶的结晶跟着皮走。
func _show_eyes() -> void:
	_gem.transform = Transform3D(Basis(Vector3.BACK, 0.22) * Basis.from_scale(Vector3.ONE * _radius * 0.62), _on(Vector3.UP) + Vector3.UP * _radius * 0.2)
	for i in _eyes.size():
		var aside := EYES.x * (i * 2.0 - 1.0) + _turn
		var way := Vector3(sin(aside) * cos(EYES.y), sin(EYES.y), cos(aside) * cos(EYES.y))
		var right := Vector3.UP.cross(way).normalized()
		var size := SESAME * _radius
		size.y *= 1.0 - 0.86 * _shut
		size.x *= 1.0 + 0.25 * _shut
		_eyes[i].transform = Transform3D(Basis(right, way.cross(right), way).scaled_local(size), _on(way))


func _wanted(foe: Foe, clock: float, gait: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0, 1.0, 0.0, 0.0, 0.0])
	var t := foe.state_ticks
	match foe.state:
		Foe.State.ENTER:
			# 从水面下蹿出来，落地压扁，弹一下站住。
			out[UP] = Flow.along([[0, -0.85], [13, 0.6], [26, 0.0], [31, 0.08], [36, 0.0]], t)
			out[TALL] = Flow.along([[0, 1.03], [13, 0.97], [24, 0.80], [28, 0.60], [34, 0.99], [Foe.ENTER_TICKS, 1.0]], t)
			out[LOW] = Flow.along([[0, -0.95], [13, -0.3], [24, 0.8], [28, 1.2], [34, -0.4], [Foe.ENTER_TICKS, 0.1]], t)
		Foe.State.ATTACK:
			var def := foe.run.def
			var at := foe.run.clock
			if foe.echoing():
				if not _curves.has(def):
					_curves[def] = Pour.curves(def)
				out[TALL] = 1.0 + (Flow.along(_curves[def][0], at) - 1.0) * MIMIC
				out[TILT] = Flow.along(_curves[def][1], at) * MIMIC
				out[LOW] = Flow.along(_curves[def][2], at)
				return out
			var open := def.first_open()
			out[TALL] = Flow.along([[0, 1.0], [def.lunge_from * 0.7, 0.64], [def.lunge_from - 3, 0.60], [def.lunge_from + 4, 0.90], [open - 7, 0.95], [open - 1, 0.80], [open + 3, 0.56], [open + 11, 0.99], [open + 18, 0.94], [open + 24, 1.0]], at)
			out[LOW] = Flow.along([[0, 0.0], [def.lunge_from * 0.7, 0.35], [def.lunge_from - 3, 0.45], [def.lunge_from + 4, -0.95], [open - 7, 0.0], [open - 1, 0.70], [open + 3, 1.40], [open + 11, -0.45], [open + 18, 0.30], [open + 24, 0.0]], at)
			out[TILT] = Flow.along([[0, 0.0], [def.lunge_from - 3, -0.16], [def.lunge_from + 6, 0.2], [open, 0.0]], at)
			if at >= def.lunge_from and at < open:
				out[UP] = LIFT * Hops.arc(float(at - def.lunge_from + 1) / (open - def.lunge_from))
		Foe.State.STAGGER:
			var fade := 1.0 - t / float(foe.def.stagger_ticks)
			out[TALL] = 1.0 - 0.2 * fade
			out[SWAY] = 0.3 * sin(t * 0.8) * fade
		_:
			out[UP] = 0.2 * absf(gait)
			# 一蹦一蹦：离地时底下收着，落地时坐扁。
			out[TALL] = 0.93 + 0.05 * absf(gait) + 0.02 * sin(clock * 4.0)
			_step = lerpf(_step, absf(gait), 0.35)
			out[LOW] = 0.35 - 0.85 * _step
	return out
