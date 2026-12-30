extends RefCounted
## 青团的占位表演：一团青绿色软团子。三招各有各的外形——跳起来是一团，弹出去拖成水滴，横扫时搓成长条。
## 姿势分成几条通道，招式里的每条都是一整根平滑曲线；换招、被打断、醒来时，把当下姿势和新姿势的差慢慢收掉，
## 所以从哪一刻切到哪一刻都接得上。它只读规则，不改规则。

const Foe = preload("res://combat/foe.gd")
const ActionDef = preload("res://combat/data/action_def.gd")
const StrikeDef = preload("res://combat/data/strike_def.gd")
const FoeDef = preload("res://combat/data/foe_def.gd")
const Marks = preload("qingtuan_marks.gd")
const Flow = preload("pose_flow.gd")
const Dough = preload("dough.gd")
const Hops = preload("hops.gd")
const Eyes = preload("eyes.gd")
const Mood = preload("mood.gd")

const DT := 1.0 / 60.0
## 长条直的那一段占多少顶点，剩下的给两头的圆头。
const STRAIGHT := 0.6
## 眼睛从正前方往头顶抬多少弧度；搓成长条以后两眼收到几成远。背对镜头时看不见就看不见，不翻上头顶。
const EYES_HIGH := 0.27
const EYES_ROLLED := 0.26
## 眼睛的大小按半径多大的团子定的。团子大了跟着大，搓成长条时粗细不变，眼睛也不变。
const EYED := 0.85
## 瘫成一摊时再往上抬多少弧度。
const EYES_FLAT := 0.42

## 离地、高矮、摊平、前后倾、左右晃、搓成长条、拖成水滴、整个身子往前挪多少米、整个鼓大几成、裂缝有多亮、底下坠了几成。
enum { UP, TALL, SAG, TILT, SWAY, ROLL, DART, PUSH, SWELL, GLOW, LOW, CHANNELS }
## 模型自带的整体形变 → 由哪条通道带动。以后加形状：写一个形状函数，加一条通道，登记在这里。
const SHAPES := {&"sag": SAG, &"roll": ROLL, &"dart": DART}
## 长条两头各再伸长一米。跟着判定的 arms 走，不另编动作。
const ENDS: Array[StringName] = [&"right", &"left"]
## 挨打那一侧陷下去。
const DENTS: Array[StringName] = [&"dent_left", &"dent_right"]
## 底下摊开、顶上坠下来。各坠多少由 pose_flow.gd 算，顶上慢半拍。
const LAYERS: Array[StringName] = [&"low", &"high"]

var body := Node3D.new()
var dough: MeshInstance3D
var flow := Flow.new(_still())
## 现在的姿势，按上面的通道排。
var shown: PackedFloat32Array:
	get:
		return flow.shown
var marks := Marks.new()
var eyes := Eyes.new()
var mood := Mood.new()
## 开场打盹那只自己定身子坠多少，加在姿势上。
var heft := 0.0

var _radius := 0.95
## 长条多长、多粗，弹射时身子多粗：都取自招式数据，和判定一致。
var _long := 3.4
var _thick := 0.36
var _slim := 0.6
var _arms := Vector2.ZERO
var _source: Array = []
var _was_down := false
var _hops := {}
var _curves := {}
var _paint: ShaderMaterial

static var _meshes := {}


func _init(def: FoeDef) -> void:
	_radius = def.radius
	for action in def.attacks:
		for strike in action.strikes:
			if strike.shape != StrikeDef.Shape.SWEEP:
				continue
			if action.gesture == "spin":
				_long = strike.reach
				_thick = strike.width * 0.5
			else:
				_slim = strike.width_at(0.0) * 0.5
	_arms = Vector2(_long, _long)


static func _zeros() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(CHANNELS)
	return out


static func _still() -> PackedFloat32Array:
	var out := _zeros()
	out[TALL] = 1.0
	return out


func build() -> Node3D:
	dough = MeshInstance3D.new()
	dough.name = "Dough"
	var keys: Array[StringName] = []
	keys.assign(SHAPES.keys() + ENDS + DENTS + LAYERS)
	# 同样大小的只做一次，预热时做好，真上场时不用再做。
	var key := [_radius, _long, _thick, _slim]
	if not _meshes.has(key):
		_meshes[key] = Dough.mesh(_shape, keys, ENDS)
	dough.mesh = _meshes[key]
	_paint = Dough.skin()
	dough.material_override = _paint
	body.add_child(dough)
	body.add_child(eyes)
	return body


## 地上的提示，挂在敌人画面下，不跟着团子变形。
func ground() -> Array[MeshInstance3D]:
	return marks.build()


func show_off() -> void:
	marks.show_off()


# --- 姿势 ---------------------------------------------------------------

func pose(foe: Foe, clock: float, _gait: float) -> void:
	var source := [foe.state, foe.run.id if foe.run != null else 0]
	if source != _source:
		_was_down = not _source.is_empty() and _source[0] == Foe.State.SPENT
	var want := _wanted(foe, clock)
	if _source.is_empty():
		flow.snap(want)
	var changed := not _source.is_empty() and source != _source
	_source = source
	if foe.flash == 6:
		flow.kick(-0.9)
	flow.step(want, changed, {UP: 0.0, TALL: 0.3})
	var tall := shown[TALL] + flow.jelly
	var wide := 1.0 / sqrt(tall)
	var rolled := clampf(shown[ROLL], 0.0, 1.0)
	flow.sag(shown[LOW] + heft, 1.0 - rolled)
	# 底下摊开、收拢都不让整团变多变少。
	var even := Dough.even(flow.low, flow.high)
	mood.step(foe, tall - 1.0)
	# 搓成长条转起来以后，身子要和判定对得上，不跟着歪。
	var tip := Basis.IDENTITY.slerp(mood.tipped(), 1.0 - rolled)
	var facing := foe.facing
	# 搓成长条以后长短只听判定的，不跟着压扁拉长。
	body.transform = Transform3D(
		tip * Basis(-facing.cross(Vector3.UP), Vector3.UP, facing) * Basis(Vector3.RIGHT, shown[TILT]) * Basis(Vector3.BACK, shown[SWAY]) * Basis.from_scale(Vector3(lerpf(wide, 1.0, rolled), tall, wide) * (1.0 + shown[SWELL]) * even),
		Vector3.UP * (shown[UP] + 0.45 * sin(mood.shove.length()) * (1.0 - rolled)) + facing * shown[PUSH])
	_paint.set_shader_parameter("rolled", rolled)
	_paint.set_shader_parameter("crack", 3.2 * maxf(shown[GLOW], 0.0))
	for shape: StringName in SHAPES:
		dough.set_blend_shape_value(dough.find_blend_shape_by_name(shape), shown[SHAPES[shape]])
	if foe.rolling() and foe.run.clock > 0:
		_arms = foe.arms
	for i in ENDS.size():
		dough.set_blend_shape_value(dough.find_blend_shape_by_name(ENDS[i]), (_arms[i] - _long) * rolled)
	for i in DENTS.size():
		dough.set_blend_shape_value(dough.find_blend_shape_by_name(DENTS[i]), _dented(i))
	for i in LAYERS.size():
		dough.set_blend_shape_value(dough.find_blend_shape_by_name(LAYERS[i]), [flow.low, flow.high][i])
	eyes.ride(body.position.y + _radius * tall * even, mood.age)
	_show_eyes()
	marks.present(foe, hops_of(foe.run.def) if foe.run != null else [], foe.global_position + facing * (shown[PUSH] + _slim) + Vector3.UP * 0.55)


## 眼睛贴在皮上。
func _show_eyes() -> void:
	var weights := {DENTS[0]: _dented(0), DENTS[1]: _dented(1), LAYERS[0]: flow.low, LAYERS[1]: flow.high}
	for shape: StringName in SHAPES:
		weights[shape] = shown[SHAPES[shape]]
	var rolled := clampf(shown[ROLL], 0.0, 1.0)
	var free := 1.0 - rolled
	# 瘫成一摊时眼睛浮到上面来，朝着天，不挂在边上。
	var flat := clampf(shown[SAG], 0.0, 1.0)
	eyes.place(func(way: Vector3) -> Vector3: return Dough.at(_shape, way, weights),
		EYES_HIGH + mood.shown[Mood.RISE] * free + EYES_FLAT * flat, mood.shown[Mood.TURN] * free, lerpf(1.0, EYES_ROLLED, rolled) * lerpf(1.0, 0.8, flat), lerpf(_radius / EYED, 0.85, rolled) * (1.0 + 0.08 * mood.shown[Mood.WIDE]))
	eyes.wear(mood, 0.0)


func _dented(side: int) -> float:
	return mood.shown[Mood.DENT_LEFT + side] * (1.0 - clampf(shown[ROLL], 0.0, 1.0))


func _wanted(foe: Foe, clock: float) -> PackedFloat32Array:
	var out := _still()
	match foe.state:
		Foe.State.ENTER:
			var k := clampf(foe.state_ticks / 32.0, 0.0, 1.0)
			out[UP] = 3.2 * (1.0 - k * k)
			# 弹回来时顶上那层还会冲过头，先只抬到九成，坐稳了再回满，全程不高过自己的宽。
			out[TALL] = Flow.along([[0, 0.98], [16, 0.93], [31, 0.80], [34, 0.56], [41, 0.91], [58, 1.0]], foe.state_ticks)
			out[LOW] = Flow.along([[0, -0.35], [14, 0.25], [31, 0.70], [34, 1.40], [41, 0.0]], foe.state_ticks)
		Foe.State.ATTACK:
			var at := foe.run.clock
			var curves := _curves_of(foe.run.def)
			for channel: int in curves:
				out[channel] = Flow.along(curves[channel], at)
			for hop: Hops.Hop in hops_of(foe.run.def):
				if at >= hop.takeoff and at < hop.land:
					out[UP] = hop.lift * Hops.arc(float(at - hop.takeoff + 1) / (hop.land - hop.takeoff))
		Foe.State.SPENT:
			# 越蹲越矮，软软地摊开；快醒时先往回收，再伸一下。
			var last := foe.def.spent_ticks
			out[SAG] = Flow.along([[0, 0.0], [20, 1.08], [32, 0.96], [44, 1.0], [last - 38, 1.0], [last - 13, 0.0], [last, 0.0]], foe.state_ticks)
			out[TALL] = Flow.along(_rise(last), foe.state_ticks) + 0.05 * out[SAG] * sin(foe.state_ticks * 0.085)
			out[LOW] = Flow.along([[0, 0.0], [9, 0.55], [26, 0.0]] + _gather(last), foe.state_ticks)
		Foe.State.BROKEN:
			var t := foe.broken_ticks - foe.broken_left
			var last := foe.broken_ticks
			# 本来就瘫着的，只被打得再扁一下。
			var fall := [[0, 1.0], [6, 1.16], [16, 0.97], [26, 1.0]] if _was_down else [[0, 0.0], [10, 1.16], [18, 0.93], [28, 1.0]]
			out[SAG] = Flow.along(fall + [[last - 38, 1.0], [last - 13, 0.0], [last, 0.0]], t)
			out[TALL] = Flow.along(_rise(last), t) + 0.03 * out[SAG] * sin(t * 0.16)
			out[LOW] = Flow.along([[0, 0.0], [9, 0.55], [26, 0.0]] + _gather(last), t)
			out[SWAY] = 0.09 * out[SAG] * sin(t * 0.11)
		Foe.State.CHANGING:
			# 先缩一下稳住，一下比一下鼓得大，裂缝跟着亮，最后绷到最满。
			var last := float(foe.def.change_ticks)
			var t := foe.state_ticks
			out[SWELL] = Flow.along([[0, 0.0], [last * 0.2, -0.08], [last * 0.36, 0.12], [last * 0.46, 0.05], [last * 0.62, 0.24], [last * 0.72, 0.16], [last * 0.93, 0.46], [last, 0.5]], t)
			out[GLOW] = Flow.along([[0, 0.0], [last * 0.2, 0.0], [last * 0.36, 0.3], [last * 0.46, 0.18], [last * 0.62, 0.6], [last * 0.72, 0.45], [last, 1.0]], t)
			out[SWAY] = 0.05 * smoothstep(0.2, 0.8, t / last) * smoothstep(1.0, 0.9, t / last) * sin(t * 0.3)
		_:
			out[TALL] = 1.0 + 0.015 * sin(clock * 3.0)
			out[LOW] = -0.07 * sin(clock * 3.0)
	return out


## 躺到第 last 步站起来时的高矮：底下先收拢，把身子拱起来，再坐稳晃两下。
static func _rise(last: int) -> Array:
	return [[0, 1.0], [last - 34, 1.0], [last - 13, 1.0], [last - 6, 0.92], [last, 1.0]]


static func _gather(last: int) -> Array:
	return [[last - 36, 0.0], [last - 26, 0.30], [last - 13, -0.55], [last - 6, 0.35], [last, 0.0]]


## 招式里有几跳。
func hops_of(def: ActionDef) -> Array:
	if not _hops.has(def):
		_hops[def] = Hops.read(def)
	return _hops[def]


## 通道 → 曲线。没写到的通道保持平时的样子。
func _curves_of(def: ActionDef) -> Dictionary:
	if not _curves.has(def):
		match def.gesture:
			"thrust":
				_curves[def] = _sling_curves(def)
			"spin":
				_curves[def] = _roll_curves(def)
			_:
				_curves[def] = _hop_curves(def)
	return _curves[def]


func _hop_curves(def: ActionDef) -> Dictionary:
	var curves := Hops.curves(hops_of(def))
	return {TALL: curves[0], TILT: curves[1], LOW: curves[2]}


## 每一次：往后仰着瞄准，甩出去；丝绷紧时整个往后坐；弹出去拖成水滴，到头拍扁再鼓回来。
func _sling_curves(def: ActionDef) -> Dictionary:
	var tall := [[0, 1.0]]
	var tilt := [[0, 0.0]]
	var dart := [[0, 0.0]]
	var push := [[0, 0.0]]
	var low := [[0, 0.0]]
	for i in def.segments.size():
		var at := def.segments[i].from_tick
		var next := def.segments[i + 1].from_tick if i + 1 < def.segments.size() else def.total_ticks
		match def.segments[i].gesture:
			"lob":
				var back := at + 0.62 * (next - at)
				tall.append([back, 0.86])
				tilt.append([back, -0.15])
				low.append([back, 0.35])
			"draw":
				tall += [[at + 5, 0.93], [at + 13, 0.95], [next - 3, 0.80]]
				low += [[at + 5, -0.35], [at + 13, 0.10], [next - 3, 0.60]]
				tilt += [[at + 5, 0.16], [at + 13, 0.02], [next - 3, -0.13]]
				push += [[at + 6, 0.0], [next - 4, -0.5], [next - 2, -0.55]]
				dart += [[next - 6, 0.0], [next - 2, 0.10]]
			"thrust":
				tall += [[at + 3, 1.0], [next - 1, 1.0]]
				tilt.append([at + 4, 0.0])
				push.append([at + 4, 0.0])
				dart += [[at + 4, 1.0], [next - 1, 1.0]]
				low += [[at + 4, 0.0], [next - 1, 0.0]]
			"slam":
				tall += [[at + 2, 0.60], [at + 8, 0.98]]
				low += [[at + 3, 1.15], [at + 9, -0.45]]
				dart.append([at + 5, 0.0])
	var end: float = tall[-1][0]
	tall += [[end + 6, 0.94], [end + 12, 1.0]]
	low += [[end + 7, 0.25], [end + 12, 0.0]]
	return {TALL: tall, TILT: tilt, DART: dart, PUSH: push, LOW: low}


## 来回搓三下，越搓越长；转的时候一点不变形，和判定对得上；刹住以后两头卷回来，又是一团。
func _roll_curves(def: ActionDef) -> Dictionary:
	var open := float(def.strikes[0].open_tick)
	var tall := [[0, 1.0], [open * 0.22, 0.9], [open * 0.34, 1.03], [open * 0.55, 0.92], [open * 0.67, 1.03], [open * 0.86, 0.95], [open - 1, 1.0]]
	var tilt := [[0, 0.0], [open * 0.18, 0.13], [open * 0.36, -0.13], [open * 0.54, 0.12], [open * 0.72, -0.10], [open * 0.9, 0.0]]
	var roll := [[0, 0.0], [open * 0.22, 0.27], [open * 0.34, 0.23], [open * 0.55, 0.62], [open * 0.67, 0.58], [open * 0.88, 1.04], [open - 1, 1.0]]
	var last := float(def.strikes[-1].close_tick)
	tall += [[last, 1.0], [last + 7, 0.9], [last + 17, 1.0], [last + 24, 0.92], [last + 30, 1.0]]
	roll += [[last, 1.0], [last + 19, 0.0]]
	var low := [[0, 0.0], [open * 0.22, 0.30], [open * 0.34, -0.20], [open * 0.55, 0.0], [last, 0.0], [last + 10, 0.8], [last + 18, -0.45], [last + 24, 0.35], [last + 30, 0.0]]
	return {TALL: tall, TILT: tilt, ROLL: roll, LOW: low}


# --- 模型 ---------------------------------------------------------------

## 瘫成一摊：矮下去，往四周淌开，胖瘦加起来差不多还是那么多。
static func _sag(way: Vector3) -> Vector3:
	var h := (way.y + 1.0) * 0.5
	var wide := 1.5 + 0.12 * (1.0 - h)
	return Vector3(way.x * wide, 0.72 * pow(h, 1.8), way.z * wide)


## 搓成长条：从中间到两头等粗，两头是半球。right 和 left 是两头各自伸多远。
func _bar(way: Vector3, right: float, left: float) -> Vector3:
	var along := asin(clampf(way.x, -1.0, 1.0)) / (PI * 0.5)
	var cap := maxf(absf(along) - STRAIGHT, 0.0) / (1.0 - STRAIGHT) * PI * 0.5
	var end := (right if along > 0.0 else left) - _thick
	var x := signf(along) * (end * minf(absf(along) / STRAIGHT, 1.0) + _thick * sin(cap))
	var around := Vector2(way.y, way.z)
	around = around.normalized() * _thick * cos(cap) if around.length() > 0.0001 else Vector2.ZERO
	return Vector3(x, _thick + around.x, around.y)


## 弹出去时拖成水滴：前头是圆的，和判定一样粗，尾巴往后收细。
func _dart(way: Vector3) -> Vector3:
	var thin := 1.0 if way.z > 0.0 else lerpf(1.0, 0.45, -way.z)
	return Vector3(way.x * _slim * thin, 0.7 + way.y * 0.7 * thin, way.z * (_slim if way.z > 0.0 else 2.3))


func _shape(way: Vector3, key: StringName) -> Vector3:
	match key:
		&"sag":
			return _sag(way) * _radius
		&"roll":
			return _bar(way, _long, _long)
		&"dart":
			return _dart(way)
		&"right":
			return Dough.ball(way) * _radius + _bar(way, _long + 1.0, _long) - _bar(way, _long, _long)
		&"left":
			return Dough.ball(way) * _radius + _bar(way, _long, _long + 1.0) - _bar(way, _long, _long)
		&"dent_left":
			return Dough.ball(way) * _radius + Dough.dent(way, -1.0, 0.18)
		&"dent_right":
			return Dough.ball(way) * _radius + Dough.dent(way, 1.0, 0.18)
		&"low", &"high":
			return Dough.layer(way, key, _radius)
	return Dough.ball(way) * _radius
