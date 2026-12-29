extends RefCounted
## 青团的占位表演：一团青绿色软团子。三招各有各的外形——跳起来是一团，弹出去拖成水滴，横扫时搓成长条。
## 姿势分成几条通道，招式里的每条都是一整根平滑曲线；换招、被打断、醒来时，把当下姿势和新姿势的差慢慢收掉，
## 所以从哪一刻切到哪一刻都接得上。它只读规则，不改规则。

const Foe = preload("res://combat/foe.gd")
const ActionDef = preload("res://combat/data/action_def.gd")
const StrikeDef = preload("res://combat/data/strike_def.gd")
const FoeDef = preload("res://combat/data/foe_def.gd")
const Models = preload("../models.gd")
const Marks = preload("qingtuan_marks.gd")

const DT := 1.0 / 60.0
const RINGS := 28
const AROUND := 44
## 姿势差收掉的快慢，约四分之一秒收完。
const SETTLE := 18.0
## 长条直的那一段占多少顶点，剩下的给两头的圆头。
const STRAIGHT := 0.6

## 离地、高矮、摊平、前后倾、左右晃、搓成长条、拖成水滴、整个身子往前挪多少米、整个鼓大几成、裂缝有多亮。
enum { UP, TALL, SAG, TILT, SWAY, ROLL, DART, PUSH, SWELL, GLOW, CHANNELS }
## 模型自带的整体形变 → 由哪条通道带动。以后加形状：写一个形状函数，加一条通道，登记在这里。
const SHAPES := {&"sag": SAG, &"roll": ROLL, &"dart": DART}
## 长条两头各再伸长一米。跟着判定的 arms 走，不另编动作。
const ENDS: Array[StringName] = [&"right", &"left"]

## 一跳里画面用得到的几个时刻。
class Hop:
	extends RefCounted
	var squash := 0
	var takeoff := 0
	var land := 0
	var lift := 0.0
	var reach := 0.0
	## 不带波时是 -1。
	var wave := -1
	var wave_def: Resource

var body := Node3D.new()
var dough: MeshInstance3D
## 现在的姿势，按上面的通道排。
var shown := _still()
var marks := Marks.new()

var _radius := 0.85
## 长条多长、多粗，弹射时身子多粗：都取自招式数据，和判定一致。
var _long := 3.4
var _thick := 0.36
var _slim := 0.6
var _arms := Vector2.ZERO
var _speed := _zeros()
var _gap := _zeros()
var _gap_speed := _zeros()
var _source: Array = []
var _was_down := false
var _jelly := 0.0
var _jelly_speed := 0.0
var _hops := {}
var _curves := {}
var _paint: StandardMaterial3D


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
	dough.mesh = _mesh()
	var paint := Models.paint(Color.WHITE, 0.42)
	paint.vertex_color_use_as_albedo = true
	paint.rim_enabled = true
	paint.rim = 0.35
	paint.rim_tint = 0.6
	# 裂缝一直贴着，平时不亮；转换阶段时只调亮度，不换材质。
	paint.emission_enabled = true
	paint.emission = Color("ffb04a")
	paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	paint.emission_texture = _cracks()
	paint.emission_energy_multiplier = 0.0
	_paint = paint
	dough.material_override = paint
	body.add_child(dough)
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
		shown = want.duplicate()
	elif source != _source:
		for i in CHANNELS:
			_gap[i] = shown[i] - want[i]
			_gap_speed[i] = _speed[i]
	_source = source
	if foe.flash == 6:
		_jelly_speed -= 0.9
	_jelly_speed += (-420.0 * _jelly - 14.0 * _jelly_speed) * DT
	_jelly += _jelly_speed * DT
	var fade := exp(-SETTLE * DT)
	for i in CHANNELS:
		var pull := _gap_speed[i] + SETTLE * _gap[i]
		_gap[i] = (_gap[i] + pull * DT) * fade
		_gap_speed[i] = (_gap_speed[i] - SETTLE * pull * DT) * fade
		var now := want[i] + _gap[i]
		if i == UP:
			now = maxf(now, 0.0)
		elif i == TALL:
			now = maxf(now, 0.3)
		_speed[i] = (now - shown[i]) / DT
		shown[i] = now
	var tall := shown[TALL] + _jelly
	var wide := 1.0 / sqrt(tall)
	var rolled := clampf(shown[ROLL], 0.0, 1.0)
	var facing := foe.facing
	# 搓成长条以后长短只听判定的，不跟着压扁拉长。
	body.transform = Transform3D(
		Basis(-facing.cross(Vector3.UP), Vector3.UP, facing) * Basis(Vector3.RIGHT, shown[TILT]) * Basis(Vector3.BACK, shown[SWAY]) * Basis.from_scale(Vector3(lerpf(wide, 1.0, rolled), tall, wide) * (1.0 + shown[SWELL])),
		Vector3.UP * shown[UP] + facing * shown[PUSH])
	_paint.emission_energy_multiplier = 3.2 * maxf(shown[GLOW], 0.0)
	for shape: StringName in SHAPES:
		dough.set_blend_shape_value(dough.find_blend_shape_by_name(shape), shown[SHAPES[shape]])
	if foe.rolling() and foe.run.clock > 0:
		_arms = foe.arms
	for i in ENDS.size():
		dough.set_blend_shape_value(dough.find_blend_shape_by_name(ENDS[i]), (_arms[i] - _long) * rolled)
	marks.present(foe, hops_of(foe.run.def) if foe.run != null else [], foe.global_position + facing * (shown[PUSH] + _slim) + Vector3.UP * 0.55)


func _wanted(foe: Foe, clock: float) -> PackedFloat32Array:
	var out := _still()
	match foe.state:
		Foe.State.ENTER:
			var k := clampf(foe.state_ticks / 32.0, 0.0, 1.0)
			out[UP] = 3.2 * (1.0 - k * k)
			out[TALL] = _along([[0, 1.1], [31, 1.22], [34, 0.62], [40, 1.0]], foe.state_ticks)
		Foe.State.ATTACK:
			var at := foe.run.clock
			var curves := _curves_of(foe.run.def)
			for channel: int in curves:
				out[channel] = _along(curves[channel], at)
			for hop: Hop in hops_of(foe.run.def):
				if at >= hop.takeoff and at < hop.land:
					out[UP] = hop.lift * _arc(float(at - hop.takeoff + 1) / (hop.land - hop.takeoff))
		Foe.State.SPENT:
			# 越蹲越矮，软软地摊开；快醒时先往回收，再伸一下。
			var last := foe.def.spent_ticks
			out[SAG] = _along([[0, 0.0], [20, 1.08], [32, 0.96], [44, 1.0], [last - 38, 1.0], [last - 13, -0.10], [last, 0.0]], foe.state_ticks)
			out[TALL] = _along([[0, 1.0], [last - 34, 1.0], [last - 12, 1.10], [last, 1.0]], foe.state_ticks) + 0.05 * out[SAG] * sin(foe.state_ticks * 0.085)
		Foe.State.BROKEN:
			var t := foe.broken_ticks - foe.broken_left
			var last := foe.broken_ticks
			# 本来就瘫着的，只被打得再扁一下。
			var fall := [[0, 1.0], [6, 1.16], [16, 0.97], [26, 1.0]] if _was_down else [[0, 0.0], [10, 1.16], [18, 0.93], [28, 1.0]]
			out[SAG] = _along(fall + [[last - 38, 1.0], [last - 13, -0.10], [last, 0.0]], t)
			out[TALL] = _along([[0, 1.0], [last - 34, 1.0], [last - 12, 1.10], [last, 1.0]], t) + 0.03 * out[SAG] * sin(t * 0.16)
			out[SWAY] = 0.09 * out[SAG] * sin(t * 0.11)
		Foe.State.CHANGING:
			# 先缩一下稳住，一下比一下鼓得大，裂缝跟着亮，最后绷到最满。
			var last := float(foe.def.change_ticks)
			var t := foe.state_ticks
			out[SWELL] = _along([[0, 0.0], [last * 0.2, -0.08], [last * 0.36, 0.12], [last * 0.46, 0.05], [last * 0.62, 0.24], [last * 0.72, 0.16], [last * 0.93, 0.46], [last, 0.5]], t)
			out[GLOW] = _along([[0, 0.0], [last * 0.2, 0.0], [last * 0.36, 0.3], [last * 0.46, 0.18], [last * 0.62, 0.6], [last * 0.72, 0.45], [last, 1.0]], t)
			out[SWAY] = 0.05 * smoothstep(0.2, 1.0, t / last) * sin(t * 0.3)
		_:
			out[TALL] = 1.0 + 0.015 * sin(clock * 3.0)
	return out


## 离地高度：蹿得快，顶上悬一下，砸得更快。
static func _arc(t: float) -> float:
	return 1.0 - pow(1.0 - t / 0.55, 2.0) if t < 0.55 else 1.0 - pow((t - 0.55) / 0.45, 2.2)


## 招式里有几跳，时刻全部从招式数据读。
func hops_of(def: ActionDef) -> Array:
	if _hops.has(def):
		return _hops[def]
	var out := []
	for i in range(1, def.segments.size()):
		var air := def.segments[i]
		if air.lift <= 0.0:
			continue
		var hop := Hop.new()
		hop.squash = def.segments[i - 1].from_tick
		hop.takeoff = air.from_tick
		hop.land = def.segments[i + 1].from_tick if i + 1 < def.segments.size() else def.total_ticks
		hop.lift = air.lift
		var after := def.total_ticks + 1
		for k in range(i + 1, def.segments.size()):
			if def.segments[k].lift > 0.0:
				after = def.segments[k].from_tick
				break
		for strike in def.strikes:
			if strike.open_tick < hop.land or strike.open_tick >= after:
				continue
			if strike.shape == StrikeDef.Shape.RING:
				hop.reach = strike.reach
			elif strike.shape == StrikeDef.Shape.WAVE:
				hop.wave = strike.open_tick
				hop.wave_def = strike.wave
		out.append(hop)
	_hops[def] = out
	return out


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


## 跳得越高，压得越扁。
func _hop_curves(def: ActionDef) -> Dictionary:
	var tall := [[0, 1.0]]
	var tilt := [[0, 0.0]]
	for hop: Hop in hops_of(def):
		var deep := clampf(1.02 - 0.17 * hop.lift, 0.42, 0.75)
		var flat := clampf(0.72 - 0.08 * hop.lift, 0.42, 0.6)
		var ready := hop.squash - 1 + 0.62 * (hop.takeoff - hop.squash)
		var top := hop.takeoff + 0.55 * (hop.land - hop.takeoff)
		tall += [[ready, deep * 1.04], [hop.takeoff - 4, deep], [hop.takeoff + 3, 1.26 + 0.04 * hop.lift], [top, 0.96],
			[hop.land - 3, 1.24], [hop.land - 1, 1.22], [hop.land + 2, flat], [hop.land + 9, 1.16 + 0.02 * hop.lift]]
		tilt += [[ready, -0.10], [hop.takeoff - 4, -0.12], [hop.takeoff + 4, 0.16], [top, 0.04], [hop.land - 2, -0.06], [hop.land + 4, 0.0]]
	var end: float = tall[-1][0]
	tall += [[end + 6, 0.95], [end + 12, 1.02], [end + 18, 1.0]]
	return {TALL: tall, TILT: tilt}


## 每一次：往后仰着瞄准，甩出去；丝绷紧时整个往后坐；弹出去拖成水滴，到头拍扁再鼓回来。
func _sling_curves(def: ActionDef) -> Dictionary:
	var tall := [[0, 1.0]]
	var tilt := [[0, 0.0]]
	var dart := [[0, 0.0]]
	var push := [[0, 0.0]]
	for i in def.segments.size():
		var at := def.segments[i].from_tick
		var next := def.segments[i + 1].from_tick if i + 1 < def.segments.size() else def.total_ticks
		match def.segments[i].gesture:
			"lob":
				var back := at + 0.62 * (next - at)
				tall.append([back, 0.86])
				tilt.append([back, -0.15])
			"draw":
				tall += [[at + 5, 1.10], [at + 13, 0.96], [next - 3, 0.80]]
				tilt += [[at + 5, 0.16], [at + 13, 0.02], [next - 3, -0.13]]
				push += [[at + 6, 0.0], [next - 4, -0.5], [next - 2, -0.55]]
				dart += [[next - 6, 0.0], [next - 2, 0.10]]
			"thrust":
				tall += [[at + 3, 1.0], [next - 1, 1.0]]
				tilt.append([at + 4, 0.0])
				push.append([at + 4, 0.0])
				dart += [[at + 4, 1.0], [next - 1, 1.0]]
			"slam":
				tall += [[at + 2, 0.62], [at + 8, 1.12]]
				dart.append([at + 5, 0.0])
	var end: float = tall[-1][0]
	tall += [[end + 6, 0.96], [end + 12, 1.0]]
	return {TALL: tall, TILT: tilt, DART: dart, PUSH: push}


## 来回搓三下，越搓越长；转的时候一点不变形，和判定对得上；刹住以后两头卷回来，又是一团。
func _roll_curves(def: ActionDef) -> Dictionary:
	var open := float(def.strikes[0].open_tick)
	var tall := [[0, 1.0], [open * 0.22, 0.9], [open * 0.34, 1.03], [open * 0.55, 0.92], [open * 0.67, 1.03], [open * 0.86, 0.95], [open - 1, 1.0]]
	var tilt := [[0, 0.0], [open * 0.18, 0.13], [open * 0.36, -0.13], [open * 0.54, 0.12], [open * 0.72, -0.10], [open * 0.9, 0.0]]
	var roll := [[0, 0.0], [open * 0.22, 0.27], [open * 0.34, 0.23], [open * 0.55, 0.62], [open * 0.67, 0.58], [open * 0.88, 1.04], [open - 1, 1.0]]
	var last := float(def.strikes[-1].close_tick)
	tall += [[last, 1.0], [last + 7, 0.9], [last + 18, 1.12], [last + 25, 0.98], [last + 30, 1.0]]
	roll += [[last, 1.0], [last + 20, -0.05], [last + 28, 0.0]]
	return {TALL: tall, TILT: tilt, ROLL: roll}


## 穿过每个 [时刻, 值] 的平滑曲线：速度也连续，两点之间不会冲过头。
static func _along(keys: Array, at: float) -> float:
	if at <= keys[0][0]:
		return keys[0][1]
	for i in range(1, keys.size()):
		if at <= keys[i][0]:
			var span: float = keys[i][0] - keys[i - 1][0]
			return _hermite(keys[i - 1][1], keys[i][1], _slope(keys, i - 1) * span, _slope(keys, i) * span, (at - keys[i - 1][0]) / span)
	return keys[-1][1]


static func _slope(keys: Array, i: int) -> float:
	if i == 0 or i == keys.size() - 1:
		return 0.0
	var before: float = (keys[i][1] - keys[i - 1][1]) / (keys[i][0] - keys[i - 1][0])
	var after: float = (keys[i + 1][1] - keys[i][1]) / (keys[i + 1][0] - keys[i][0])
	return 0.0 if before * after <= 0.0 else 2.0 * before * after / (before + after)


static func _hermite(a: float, b: float, a_out: float, b_in: float, t: float) -> float:
	var t2 := t * t
	var t3 := t2 * t
	return a * (2 * t3 - 3 * t2 + 1) + a_out * (t3 - 2 * t2 + t) + b * (3 * t2 - 2 * t3) + b_in * (t3 - t2)


# --- 模型 ---------------------------------------------------------------

static func _rest(way: Vector3) -> Vector3:
	# 底下压平一点，像搁在盘子里。
	var y := way.y if way.y > -0.5 else -0.5 - 0.32 * (1.0 - exp((way.y + 0.5) / 0.32))
	var wide := 1.0 + 0.05 * (1.0 - way.y)
	return Vector3(way.x * wide, y + 0.753, way.z * wide)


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


func _shape(key: StringName, way: Vector3) -> Vector3:
	match key:
		&"sag":
			return _sag(way) * _radius
		&"roll":
			return _bar(way, _long, _long)
		&"dart":
			return _dart(way)
		&"right":
			return _rest(way) * _radius + _bar(way, _long + 1.0, _long) - _bar(way, _long, _long)
		&"left":
			return _rest(way) * _radius + _bar(way, _long, _long + 1.0) - _bar(way, _long, _long)
	return _rest(way) * _radius


## 裂缝：细胞噪声里挨近边界的地方，其余全黑。
static func _cracks() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	noise.frequency = 0.035
	var image := noise.get_seamless_image(128, 64)
	for x in image.get_width():
		for y in image.get_height():
			var edge := smoothstep(0.13, 0.05, image.get_pixel(x, y).r)
			image.set_pixel(x, y, Color(edge, edge, edge))
	return ImageTexture.create_from_image(image)


func _mesh() -> ArrayMesh:
	var indices := PackedInt32Array()
	var row := AROUND + 1
	for i in RINGS:
		for j in AROUND:
			var a := i * row + j
			indices.append_array([a, a + row, a + 1, a + 1, a + row, a + row + 1])
	var tint := PackedColorArray()
	for i in RINGS + 1:
		for j in row:
			# 几点艾草碎，看得出它在转、在变形。
			var grain := fposmod(sin((i * 37 + (j % AROUND) * 91) * 12.9898) * 43758.5453, 1.0)
			tint.append(Color("86ab7c").lerp(Color("4f7a55"), 0.75 if grain > 0.93 else 0.18 * grain))
	var arrays := _surface(&"", indices)
	arrays[Mesh.ARRAY_COLOR] = tint
	var uv := PackedVector2Array()
	for i in RINGS + 1:
		for j in row:
			uv.append(Vector2(float(j) / AROUND, float(i) / RINGS))
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var shapes: Array[Array] = []
	for key: StringName in SHAPES.keys() + ENDS:
		mesh.add_blend_shape(key)
		var shape := _surface(key, indices)
		if key in ENDS:
			# 只是伸长缩短，明暗不变。
			shape[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
		shapes.append(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
	return mesh


## 一个形状的顶点和法线。
func _surface(key: StringName, indices: PackedInt32Array) -> Array:
	var points := PackedVector3Array()
	for i in RINGS + 1:
		var down := PI * i / RINGS
		for j in AROUND + 1:
			var turn := TAU * (j % AROUND) / AROUND
			points.append(_shape(key, Vector3(sin(down) * cos(turn), cos(down), sin(down) * sin(turn))))
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for t in range(0, indices.size(), 3):
		var a := points[indices[t]]
		var out := (points[indices[t + 2]] - a).cross(points[indices[t + 1]] - a)
		for k in 3:
			normals[indices[t + k]] += out
	# 接缝两侧和两极各自合成一个方向，不留折痕。
	for i in RINGS + 1:
		var first := i * (AROUND + 1)
		var seam := normals[first] + normals[first + AROUND]
		normals[first] = seam
		normals[first + AROUND] = seam
	for j in AROUND + 1:
		normals[j] = Vector3.UP
		normals[RINGS * (AROUND + 1) + j] = Vector3.DOWN
	for i in normals.size():
		normals[i] = normals[i].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	return arrays
