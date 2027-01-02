extends Node3D
## 镜水臼的外观：一整池镜面水，四周半没在水里的矮石沿，外面是早市的雾、云水和倒挂的港城。
## 天光、雾、倒影和外面的水全部用早市样板房的 Weather，这里只添自己的池子和摆件。

const PartyFrame = preload("res://combat/party_frame.gd")
const Session = preload("res://rooms/floor_session.gd")
const Stage = preload("../stage.gd")
const Models = preload("../../whitebox_room/view/models.gd")
const Weather = preload("../../morning_room/view/weather.gd")
const Mirror = preload("../../morning_room/view/mirror.gd")
const Far = preload("../../morning_room/view/far.gd")
const Shape = preload("../../morning_room/view/shape.gd")
const SOLID = preload("../../morning_room/view/solid.gdshader")
const STONE = preload("../../morning_room/view/stone.gdshader")
const Pond = preload("pond.gd")
const Props = preload("props.gd")
const Truth = preload("truth.gd")
const WardView = preload("ward_view.gd")
const Sleeper = preload("sleeper.gd")
const Crown = preload("crown.gd")
const Arena = preload("../arena.gd")
const STEAM = preload("../../morning_room/view/steam.gdshader")
const BASIN = preload("basin.gdshader")
const LEAF = preload("leaf.gdshader")
const REED = preload("reed.gdshader")
const PUFF = preload("puff.gdshader")
const RUNOFF = preload("runoff.gdshader")
const DEPTH := 1.6
## 脚印图每米几格，四周多留多少。
const MASK := 3
const MASK_EDGE := 14.0
## 石碓在门口左手边，大蒸笼在西北角，都在石沿外面。
const PESTLE := Vector3(-12.9, 0, 9.5)
const STEAMER := Vector3(-13.3, 0, -10.6)
## 竹笕从西边引水进来，水从近侧两处缺口漫出去，池里的水就这样慢慢转。[落水点]
const SPOUT := Vector3(-11.1, 0, -1.4)
## 缺口：[所在边的起点序号, 离起点多远, 多宽]
const NOTCHES := [[2, 3.4, 1.5], [3, 3.1, 1.3]]
## 漂着的大箬叶：[x, z, 长, 转角, 枯的程度]。前五片叠成青团的坐垫。
const FRONDS := [[-0.35, -0.65, 3.5, 0.62, 0.45], [0.4, 0.7, 3.4, 0.98, 0.25], [-0.5, 0.35, 3.9, 0.70, 0.05], [0.6, -0.25, 3.8, 0.88, 0.30], [0.05, 0.05, 4.1, 0.80, 0.12],
	[-0.6, 8.1, 2.7, 0.4, 0.5], [7.9, -3.1, 3.0, 2.2, 0.2], [-1.4, -7.2, 2.6, 1.0, 0.6], [-9.7, -3.4, 2.3, 2.7, 0.4], [9.2, 5.1, 2.1, 1.3, 0.3]]
const BITS := 130
## 前几片是青团的坐垫；它跳起来时翻几秒、翻多高。
const CUSHION := 5
const FLIP := 0.95
const FLIP_HIGH := 1.15
## 醒来前那滴水：第几步开始落、第几步落到水面、从多高。落在倒影的脸上，也就是坐垫往镜头这边 4 米多。
const DRIP := Vector3(26, 48, 3.4)
const DRIP_AWAY := 4.3
## 锁门时竹闸从水里升起来，要几秒；多高。
const SHUT_TIME := 0.42
const SHUT_TALL := 0.52

var weather := Weather.new()
var pond := Pond.new()
var truth := Truth.new()
var crown := Crown.new()
var basin := ShaderMaterial.new()

var _solid := ShaderMaterial.new()
var _stone := ShaderMaterial.new()
var _rng := RandomNumberGenerator.new()
var _steam := ShaderMaterial.new()
var _reed := ShaderMaterial.new()
var _frond_paint := ShaderMaterial.new()
var _fronds := MultiMesh.new()
## 每片大叶子现在在哪、往哪漂、转到多少：[位置, 速度, 转角, 转速]
var _afloat: Array[Array] = []
var _drip := 0.0
var wards := {&"boss": WardView.new(), &"heart": WardView.new()}
var _sleeper: Sleeper
## 坐垫飞起来过了几秒，大于 FLIP 就是没在飞。
var _flip := INF
var _weir: MeshInstance3D
var _shut := 0.0


func _init() -> void:
	name = "MirrorMortar"
	basin.shader = BASIN
	_solid.shader = SOLID
	_stone.shader = STONE
	_steam.shader = STEAM
	_reed.shader = REED
	_frond_paint.shader = LEAF
	_rng.seed = 11


func setup() -> void:
	if not Weather.noise_ready():
		Weather.keep_noise(Weather.make_noise())
	add_child(weather)
	weather.setup()
	weather.set_ground(_footprint())
	weather.add_wet(_stone)
	weather.add_wet(basin)
	for paint: ShaderMaterial in [_solid, _steam, _reed, _frond_paint]:
		paint.set_shader_parameter("cloud", Weather.cloud())
	add_child(pond)
	pond.bind(basin)
	var ahead := PartyFrame.ahead()
	basin.set_shader_parameter("ahead", Vector2(ahead.x, ahead.z))
	basin.set_shader_parameter("half_size", Vector3(Stage.HALF.x, Stage.HALF.y, Stage.CUT))
	basin.set_shader_parameter("lane", Vector4(Stage.GATE.x, Stage.LANE, 9.0, Stage.STEPS[0][0]))
	_lay_water()
	_lay_rim()
	_lay_steps()
	_hang_weir()
	_raise_pestle()
	_raise_steamer()
	_lead_water()
	_plant()
	_float_leaves()
	add_child(truth)
	add_child(crown)
	for shell: WardView in wards.values():
		add_child(shell, true)
		shell.dress(Weather.cloud())


## 开打前坐在箬叶上打盹的首领。直接从二阶段打的时候没有。
func seat_boss(def: Resource, battle: Node) -> void:
	_sleeper = Sleeper.new()
	add_child(_sleeper)
	_sleeper.setup(def, battle, Stage.SEAT, Stage.GATE)
	_sleeper.left_water.connect(func(at: Vector3) -> void:
		_heave(at, 0.75, 0.95)
		_flip = 0.0
		for i in CUSHION:
			_afloat[i][1] += _outward(i) * 2.6)


## 水被猛地顶开：一圈水帘、几圈大涟漪，漂着的叶子也被推开。
func _heave(at: Vector3, strength: float, wide: float) -> void:
	pond.splash(at, 0.62)
	pond.ring(at, 0.035, 0.44)
	pond.shake(at, 0.075 * strength)
	crown.burst(at, wide, 1.05 * strength, 0.95 * strength)


## 第 i 片坐垫从正中往哪边去。
func _outward(i: int) -> Vector3:
	var way := Vector3(FRONDS[i][0], 0, FRONDS[i][1]) - Stage.SEAT
	return way.normalized() if way.length() > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, i * 1.3)


## 苏醒演出里水和叶子的事，按 arena.gd 记的步数来。
func _perform(arena: Arena, foes: Array) -> void:
	var step := arena.clock
	if step < 0:
		return
	var marks := arena.marks()
	var near := Stage.SEAT - PartyFrame.ahead() * DRIP_AWAY
	if arena.play == Arena.Play.FULL:
		match step:
			int(DRIP.x):
				crown.drip(near, DRIP.z, (DRIP.y - DRIP.x) / 60.0)
			int(DRIP.y):
				crown.plop(near)
				pond.ring(near, 0.030, 0.62)
				pond.ring(near, 0.012, 0.26)
			122:
				# 打完哈欠身子往下一坐。
				pond.ring(Stage.SEAT, 0.022, 0.55)
		# 盯住的时候水面静下来，倒影也直勾勾的。
		truth.calm[-1] = Vector4(near.x, near.z, 6.0, smoothstep(140.0, 160.0, step) * smoothstep(196.0, 186.0, step))
	elif step == 5:
		pond.ring(Stage.SEAT, 0.026, 0.50)
	if step == marks.x - 24:
		pond.gather(Stage.SEAT, 0.055)
	elif step == marks.x - 13:
		pond.gather(Stage.SEAT, 0.035)
	elif step == arena.landing():
		_heave(foes[0].global_position if not foes.is_empty() else Stage.SEAT, 1.0, 1.35)


## 泡泡要静下来的几处，加上别人这一步向水面要的，凑在一起交给水面。位子不够时后来的让着先到的。
func _stilled() -> Array[Vector4]:
	var out: Array[Vector4] = truth.calm.duplicate()
	for want in pond.stillness:
		var free := out.find(Vector4.ZERO)
		if free < 0:
			break
		out[free] = want
	pond.stillness.clear()
	return out


## 一团晨雾，朝着镜头的一张软片。只给主镜头看。
func puff(slot: int) -> MeshInstance3D:
	var paint := ShaderMaterial.new()
	paint.shader = PUFF
	paint.set_shader_parameter("cloud", Weather.cloud())
	paint.set_shader_parameter("seed", slot * 0.37)
	var sheet := QuadMesh.new()
	sheet.size = Vector2(5.2, 5.2)
	var node := Models.part(sheet, paint)
	node.name = "Puff"
	node.layers = Mirror.REAL
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.hide()
	add_child(node, true)
	return node


## 水面、岸壁在镜面以下，只给主镜头看。
func put(sculpt: Shape, paint: Material, title: String, below := false, shadow := true) -> MeshInstance3D:
	var node := Models.part(sculpt.mesh(), paint)
	node.name = title
	if below:
		node.layers = Mirror.REAL
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _footprint() -> Array:
	var box := Rect2(-Stage.HALF.x, -Stage.HALF.y, Stage.HALF.x * 2.0, Stage.HALF.y + 27.0).grow(MASK_EDGE)
	var image := Image.create(int(box.size.x) * MASK, int(box.size.y) * MASK, false, Image.FORMAT_L8)
	for y in image.get_height():
		for x in image.get_width():
			var at := box.position + (Vector2(x, y) + Vector2(0.5, 0.5)) / MASK
			var off := Stage.shore(at)
			off = minf(off, maxf(absf(at.x - Stage.GATE.x) - Stage.LANE, maxf(9.0 - at.y, at.y - 26.0)))
			var land := 1.0 - smoothstep(0.2, 1.3, off)
			image.set_pixel(x, y, Color(land, land, land))
	return [image, box]


# --- 池子 ---------------------------------------------------------------

func _lay_water() -> void:
	var s := Shape.new()
	var outline := PackedVector2Array()
	for corner: Vector2 in Stage.FLOOR:
		outline.append(corner * (1.0 + 0.36 / 11.0))
	s.slab(outline, 0.0, Color.WHITE)
	var from: float = Stage.HALF.y * (1.0 + 0.36 / 11.0)
	s.slab(PackedVector2Array([Vector2(Stage.GATE.x - Stage.LANE - 0.3, from), Vector2(Stage.GATE.x + Stage.LANE + 0.3, from),
		Vector2(Stage.GATE.x + Stage.LANE + 0.3, Stage.STEPS[0][0] + 0.2), Vector2(Stage.GATE.x - Stage.LANE - 0.3, Stage.STEPS[0][0] + 0.2)]), 0.0, Color.WHITE)
	put(s, basin, "Basin", true, false)


## 矮石沿：大小不一的石头一块挨一块，半没在水里。镜头一侧压得很低，不挡人。
func _lay_rim() -> void:
	var top := Shape.new()
	var bank := Shape.new()
	var count := Stage.FLOOR.size()
	for i in count:
		var a: Vector2 = Stage.FLOOR[i]
		var b: Vector2 = Stage.FLOOR[(i + 1) % count]
		var gate := absf(a.y - Stage.HALF.y) < 0.01 and absf(b.y - Stage.HALF.y) < 0.01
		if gate:
			_row(top, a, Vector2(Stage.GATE.x + Stage.DOOR * 0.5 + 0.2, a.y))
			_row(top, Vector2(Stage.GATE.x - Stage.DOOR * 0.5 - 0.2, a.y), b)
		else:
			var from := a
			for notch: Array in NOTCHES:
				if notch[0] == i:
					var along := a.direction_to(b)
					_row(top, from, a + along * (notch[1] - notch[2] * 0.5))
					from = a + along * (notch[1] + notch[2] * 0.5)
					_spill(a + along * notch[1], along, notch[2])
			_row(top, from, b)
		_bank(bank, a, b, 0.55)
	for side: float in [-1.0, 1.0]:
		var x: float = Stage.GATE.x + side * (Stage.LANE + 0.0)
		var a := Vector2(x, Stage.HALF.y + 0.75)
		var b := Vector2(x, Stage.STEPS[0][0] + 0.1)
		if side > 0.0:
			_row(top, b, a)
			_bank(bank, Vector2(x, 27.0), a, 0.42)
		else:
			_row(top, a, b)
			_bank(bank, a, Vector2(x, 27.0), 0.42)
	put(top, _solid, "Rim")
	put(bank, _solid, "Bank", true, false)


## 从 a 到 b 一排石头，行进方向左手边是外侧。
func _row(s: Shape, a: Vector2, b: Vector2) -> void:
	var from := Vector3(a.x, 0, a.y)
	var along := from.direction_to(Vector3(b.x, 0, b.y))
	var out := Vector3.UP.cross(along)
	var length := a.distance_to(b)
	var facing := out.dot(PartyFrame.ahead())
	var low := lerpf(0.13, 0.30, smoothstep(-0.4, 0.6, facing))
	var turn := atan2(-along.z, along.x)
	var at := -0.1
	while at < length:
		var long := _rng.randf_range(0.75, 1.75)
		if length - at - long < 0.6:
			long = length - at + 0.1
		var deep := _rng.randf_range(0.52, 0.80)
		var tall := low * _rng.randf_range(0.75, 1.55)
		var middle := from + along * (at + long * 0.5) + out * (deep * 0.5 + _rng.randf_range(0.0, 0.10))
		var tone := _rng.randf()
		var color := Color("9aa39f").lerp(Color("848f8c"), tone)
		s.dressed(Transform3D(Basis(Vector3.UP, turn + _rng.randf_range(-0.05, 0.05)), middle), Vector3(long - 0.04, tall, deep), _rng.randf_range(0.10, 0.17), Color(color, Shape.STONE))
		at += long


func _bank(s: Shape, a: Vector2, b: Vector2, thick: float) -> void:
	var from := Vector3(a.x, 0, a.y)
	var to := Vector3(b.x, 0, b.y)
	var along := from.direction_to(to)
	var out := Vector3.UP.cross(along) * thick
	from += out - along * thick * 0.42
	to += out + along * thick * 0.42
	s.quad(to, from, from + Vector3.DOWN * DEPTH, to + Vector3.DOWN * DEPTH, Color(Color("7f8a86"), Shape.STONE))


# --- 大件 ---------------------------------------------------------------

func _group(title: String, at: Vector3, turn: float) -> Node3D:
	var root := Node3D.new()
	root.name = title
	root.transform = Transform3D(Basis(Vector3.UP, turn), at)
	add_child(root)
	return root


func _raise_pestle() -> void:
	# 木杠顺着画面横向往左伸，侧影最完整。
	var root := _group("Pestle", PESTLE, PartyFrame.YAW)
	var s := Shape.new()
	var base := Shape.new()
	Props.islet(base, Transform3D(Basis.IDENTITY, Vector3(-1.75, 0, 0)), Vector2(6.6, 2.9), 0.16, _rng)
	Props.pestle(s)
	var body := put(s, _solid, "PestleBody")
	body.reparent(root, false)
	body.position.y = 0.15
	put(base, _solid, "PestleBase").reparent(root, false)
	_sink(root, Vector3(-1.75, 0, 0), Vector2(6.5, 2.8))
	_glow(root, Vector3(-1.78, 2.35, 0.70), 0.9, 3.8)


func _raise_steamer() -> void:
	var root := _group("Steamer", STEAMER, deg_to_rad(38.0))
	var s := Shape.new()
	var base := Shape.new()
	Props.islet(base, Transform3D(Basis.IDENTITY, Vector3(0.3, 0, 0.3)), Vector2(5.4, 4.4), 0.16, _rng)
	Props.steamer(s)
	var body := put(s, _solid, "SteamerBody")
	body.reparent(root, false)
	body.position.y = 0.14
	put(base, _solid, "SteamerBase").reparent(root, false)
	_sink(root, Vector3(0.3, 0, 0.3), Vector2(5.3, 4.3))
	_glow(root, Vector3(0, 0.62, 1.95), 1.8, 4.6)
	for puff: Array in [[Vector3(0.1, 3.2, 0), 2.6], [Vector3(-0.8, 2.6, 0.5), 1.7], [Vector3(0.9, 2.9, 0.4), 1.9]]:
		var sheet := QuadMesh.new()
		sheet.size = Vector2(1.0, 1.35)
		var node := Models.part(sheet, _steam)
		node.name = "Steam"
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.transform = Transform3D(Basis.from_scale(Vector3.ONE * puff[1]), puff[0] + Vector3.UP * puff[1] * 0.55)
		root.add_child(node)


## 石礅伸进水里的部分。
func _sink(root: Node3D, at: Vector3, size: Vector2) -> void:
	var s := Shape.new()
	var corners: Array[Vector3] = []
	for c: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
		corners.append(at + Vector3(c.x * size.x, 0, c.y * size.y) * 0.5)
	for i in 4:
		var a := corners[i]
		var b := corners[(i + 1) % 4]
		s.quad(a, b, b + Vector3.DOWN * DEPTH, a + Vector3.DOWN * DEPTH, Color(Color("7f8a86"), Shape.STONE))
	put(s, _solid, "Footing", true, false).reparent(root, false)


func _glow(root: Node3D, at: Vector3, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = Color("ffb673")
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.omni_attenuation = 1.4
	lamp.light_volumetric_fog_energy = 1.4
	root.add_child(lamp)


# --- 流水 ---------------------------------------------------------------

func _runoff(title: String, wide: float, speed: float, amount: float) -> MeshInstance3D:
	var paint := ShaderMaterial.new()
	paint.shader = RUNOFF
	paint.set_shader_parameter("cloud", Weather.cloud())
	paint.set_shader_parameter("wide", wide)
	paint.set_shader_parameter("speed", speed)
	paint.set_shader_parameter("amount", amount)
	var node := MeshInstance3D.new()
	node.name = title
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## 石沿的缺口：池水漫过一块矮石，贴着岸壁落进外面的云水里。
func _spill(at: Vector2, along: Vector2, wide: float) -> void:
	var node := _runoff("Spill", wide, 0.42, 1.0)
	var side := Vector3(along.x, 0, along.y)
	var out := Vector3.UP.cross(side)
	var middle := Vector3(at.x, 0, at.y)
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var path := [[0.10, 0.012, 0.0], [0.52, 0.010, 0.18], [0.60, -0.05, 0.28], [0.64, -0.25, 0.60], [0.67, -Weather.DROP - 0.03, 1.0]]
	for step: Array in path:
		for k: float in [-0.5, 0.5]:
			points.append(middle + side * k * wide + out * step[0] + Vector3.UP * step[1])
			uvs.append(Vector2(k + 0.5, step[2]))
	for i in path.size() - 1:
		indices.append_array([i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	node.mesh = mesh
	node.layers = Mirror.REAL
	add_child(node, true)


func _lead_water() -> void:
	var inward := Vector3(1, 0, 0.35).normalized()
	var root := _group("Spout", SPOUT - inward * 0.42, atan2(-inward.z, inward.x))
	var s := Shape.new()
	Props.spout(s)
	put(s, _solid, "SpoutBody").reparent(root, false)
	var fall := _runoff("Fall", 0.16, 0.9, 1.0)
	var sheet := QuadMesh.new()
	sheet.size = Vector2(0.17, 0.60)
	fall.mesh = sheet
	root.add_child(fall)
	fall.position = Vector3(0.42, 0.30, 0)
	fall.rotation.y = PartyFrame.YAW - root.rotation.y


# --- 草和叶子 -----------------------------------------------------------

func _plant() -> void:
	# 艾草贴着石沿外侧长，近侧更矮。门口和缺口留空。
	var spots: Array[Array] = []
	var count := Stage.FLOOR.size()
	for i in count:
		var a: Vector2 = Stage.FLOOR[i]
		var b: Vector2 = Stage.FLOOR[(i + 1) % count]
		var along := a.direction_to(b)
		var out := Vector2(along.y, -along.x)
		var near := Vector3(out.x, 0, out.y).dot(PartyFrame.ahead()) < 0.3
		var t := _rng.randf_range(0.2, 1.4)
		while t < a.distance_to(b):
			for k in _rng.randi_range(2, 4):
				var at := a + along * (t + _rng.randf_range(-0.55, 0.55)) + out * _rng.randf_range(0.66, 0.92)
				var free := absf(at.x - Stage.GATE.x) > Stage.LANE + 0.8 or at.y < 9.0
				for notch: Array in NOTCHES:
					if notch[0] == i and absf(t - notch[1]) < notch[2]:
						free = false
				if free:
					spots.append([Vector3(at.x, -0.05, at.y), _rng.randf_range(0.42, 0.62) if near else _rng.randf_range(0.75, 1.25)])
			t += _rng.randf_range(1.9, 4.6)
	for at: Vector3 in [PESTLE + Vector3(1.6, 0, 0.5), PESTLE + Vector3(1.4, 0, 1.0), PESTLE + Vector3(0.4, 0, -1.9), STEAMER + Vector3(0.6, 0, 3.4), STEAMER + Vector3(3.6, 0, -0.6), STEAMER + Vector3(1.0, 0, 3.7)]:
		spots.append([at, 1.1])
	for kind in 2:
		var mine := spots.filter(func(spot: Array) -> bool: return spots.find(spot) % 2 == kind)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = Props.mugwort(5 + kind)
		many.instance_count = mine.size()
		for k in mine.size():
			many.set_instance_transform(k, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * mine[k][1]), mine[k][0]))
			many.set_instance_custom_data(k, Color(mine[k][0].x, 0, mine[k][0].z, 0))
		var node := MultiMeshInstance3D.new()
		node.name = "Mugwort"
		node.multimesh = many
		node.material_override = _reed
		add_child(node)


func _float_leaves() -> void:
	pond.bind(_frond_paint)
	_fronds.transform_format = MultiMesh.TRANSFORM_3D
	_fronds.use_custom_data = true
	_fronds.mesh = Props.frond(0.31, 0.014)
	_fronds.instance_count = FRONDS.size()
	for i in FRONDS.size():
		var item: Array = FRONDS[i]
		_afloat.append([Vector3(item[0], 0.012 + i * 0.002, item[1]), Vector3.ZERO, item[3], 0.0])
		_fronds.set_instance_custom_data(i, Color(item[4], 0, 0, 0))
	_drift(0.0)
	var big := MultiMeshInstance3D.new()
	big.name = "Fronds"
	big.multimesh = _fronds
	big.material_override = _frond_paint
	big.layers = Mirror.REAL
	big.custom_aabb = AABB(Vector3(-14, -0.2, -12), Vector3(28, 0.6, 24))
	add_child(big)
	# 碎叶：绕着正中慢慢漂，离石沿远一点的内圈才不会撞上去。
	var paint := ShaderMaterial.new()
	paint.shader = LEAF
	paint.set_shader_parameter("cloud", Weather.cloud())
	paint.set_shader_parameter("drift", 0.16)
	paint.set_shader_parameter("light", 1.0)
	pond.bind(paint)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = Props.frond(0.36, 0.05)
	many.instance_count = BITS
	for i in BITS:
		var r := sqrt(_rng.randf_range(0.02, 1.0)) * 9.3
		var a := _rng.randf() * TAU
		var long := _rng.randf_range(0.10, 0.24)
		many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * long), Vector3(cos(a) * r, 0.01, sin(a) * r)))
		many.set_instance_custom_data(i, Color(_rng.randf(), 0, 0, 0))
	var small := MultiMeshInstance3D.new()
	small.name = "Bits"
	small.multimesh = many
	small.material_override = paint
	small.layers = Mirror.REAL
	small.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	small.custom_aabb = AABB(Vector3(-14, -0.2, -12), Vector3(28, 0.6, 24))
	add_child(small)


## 大箬叶：平时在原处轻轻打转，冲击波过来就被推开一段，再慢慢漂回来。
func _drift(delta: float) -> void:
	_flip += delta
	var press := _sleeper.weight if _sleeper != null else 0.0
	for i in _afloat.size():
		var item := _afloat[i]
		var home := Vector3(FRONDS[i][0], item[0].y, FRONDS[i][1])
		var push := pond.shove(item[0])
		item[1] += (push * 1.7 + (home - item[0]) * 0.55 - item[1] * 1.5) * delta
		item[0] += item[1] * delta
		item[0].y = home.y
		item[3] += ((push.x - push.z) * 0.10 + (FRONDS[i][3] - item[2]) * 0.30 - item[3] * 0.9) * delta
		item[2] += item[3] * delta
		var turn := Basis(Vector3.UP, item[2])
		var at: Vector3 = item[0]
		var air := 0.0
		if i < CUSHION and _flip < FLIP + 0.02:
			# 被水花掀起来：每片差几步，翻一整圈再落回去。
			var t := clampf((_flip - 0.03 * i) / (FLIP - 0.15), 0.0, 1.0)
			air = 4.0 * t * (1.0 - t)
			at.y += FLIP_HIGH * (0.7 + 0.15 * i) * air
			turn = Basis(_outward(i).cross(Vector3.UP), -TAU * smoothstep(0.0, 1.0, t) * 0.999) * turn
		_fronds.set_instance_transform(i, Transform3D(turn.scaled_local(Vector3.ONE * FRONDS[i][2]), at))
		_fronds.set_instance_custom_data(i, Color(FRONDS[i][4], press if i < CUSHION else 0.0, minf(air * 6.0, 1.0), 0))


# --- 门外 ---------------------------------------------------------------

## 几级石阶从石台下到水里。
func _lay_steps() -> void:
	var s := Shape.new()
	var floor_top := Shape.new()
	var steps: Array = Stage.STEPS
	for i in steps.size():
		var from: float = steps[i][0]
		var to: float = steps[i + 1][0] + 0.1 if i + 1 < steps.size() else 27.0
		var tall: float = steps[i][1]
		var wide := Stage.LANE * 2.0
		if i + 1 < steps.size():
			var x := -wide * 0.5
			while x < wide * 0.5 - 0.01:
				var long := minf(_rng.randf_range(0.9, 1.6), wide * 0.5 - x)
				if wide * 0.5 - x - long < 0.5:
					long = wide * 0.5 - x
				s.dressed(Transform3D(Basis.IDENTITY, Vector3(Stage.GATE.x + x + long * 0.5, 0, (from + to) * 0.5)), Vector3(long - 0.02, tall, to - from), 0.05, Color(Color("98a19d").darkened(_rng.randf() * 0.12), Shape.STONE))
				x += long
		else:
			s.dressed(Transform3D(Basis.IDENTITY, Vector3(Stage.GATE.x, 0, from + 0.2)), Vector3(wide, tall, 0.4), 0.05, Color(Color("98a19d"), Shape.STONE))
			floor_top.slab(PackedVector2Array([Vector2(Stage.GATE.x - Stage.LANE, from + 0.36), Vector2(Stage.GATE.x + Stage.LANE, from + 0.36), Vector2(Stage.GATE.x + Stage.LANE, to), Vector2(Stage.GATE.x - Stage.LANE, to)]), tall - 0.004, Color(0.95, 0.97, 1.0, 0.65))
	# 石台两边的矮沿。
	for side: float in [-1.0, 1.0]:
		var z: float = steps[0][0] + 0.1
		while z < 27.0:
			var long := _rng.randf_range(1.1, 2.0)
			s.dressed(Transform3D(Basis.IDENTITY, Vector3(Stage.GATE.x + side * (Stage.LANE + 0.17), 0, z + long * 0.5)), Vector3(0.36, 0.34 + _rng.randf_range(0.08, 0.16), long - 0.03), 0.08, Color(Color("8f9995").darkened(_rng.randf() * 0.12), Shape.STONE))
			z += long
	put(s, _solid, "Steps")
	put(floor_top, _stone, "Landing", true, false)


## 门闸：平时沉在水里，锁门时升起来。石台尽头是同样的一道矮栏，以后接厨房的门。
func _hang_weir() -> void:
	var s := Shape.new()
	Props.palings(s, Stage.DOOR + 0.5, SHUT_TALL, _rng)
	_weir = put(s, _solid, "Weir")
	_weir.position = Stage.GATE
	_weir.hide()
	var rail := Shape.new()
	Props.palings(rail, Stage.LANE * 2.0, 0.46, _rng)
	put(rail, _solid, "Rail").position = Vector3(Stage.GATE.x, Stage.STEPS[-1][1], Stage.LANE_END - 0.1)


## 从水面往上长，不往水下沉：沉下去的部分会被镜子照到水面上来。
func _swing_weir(locked: bool, delta: float) -> void:
	var before := _shut
	_shut = move_toward(_shut, 1.0 if locked else 0.0, delta / SHUT_TIME)
	if locked and before == 0.0 or not locked and before == 1.0:
		for k in 5:
			pond.ring(Stage.GATE + Vector3((k - 2) * 0.75, 0, 0), 0.022, 0.30)
	_weir.visible = _shut > 0.0
	var up := 1.0 - (1.0 - _shut) * (1.0 - _shut)
	_weir.scale = Vector3(1.0, maxf(up * (1.0 + 0.10 * sin(PI * _shut)), 0.01), 1.0)


# --- 每步 ---------------------------------------------------------------

## views：敌人 → 它的画面。
func present(session: Session, views: Dictionary, camera: Camera3D, mix: float, delta: float) -> void:
	_drip -= delta
	if _drip <= 0.0:
		_drip = 0.34
		pond.ring(SPOUT + Vector3(0.05, 0, 0.02), 0.011, 0.19)
	pond.present(session.battle, delta)
	_swing_weir(session.rooms[0].locked(), delta)
	_drift(delta)
	truth.present(session.battle, views, delta)
	# 护盾也算规则里的一个身体，演出不看它。
	var foes := session.battle.foes.filter(func(foe: Node3D) -> bool: return not foe.def.practice)
	if not session.battle.held:
		_perform(session.rooms[0], foes)
	crown.present(delta)
	for e: Dictionary in session.battle.events:
		if e.kind == &"restarted":
			crown.rest()
			for shell: WardView in wards.values():
				shell.rest()
			_flip = INF
	basin.set_shader_parameter("calm", _stilled())
	if _sleeper != null:
		var seat := Stage.SEAT
		var near := Stage.GATE
		for fighter: Node3D in session.battle.living():
			if fighter.slot == 0 or fighter.global_position.distance_to(seat) < near.distance_to(seat):
				near = fighter.global_position
		_sleeper.present(session.rooms[0], foes, near, delta)
	for whose: StringName in wards:
		wards[whose].present(session.rooms[0].wards.get(whose), session.rooms[0].ward_fades(), delta)
	# 近景时风停一停，水上的雾让开，倒影里的神情才看得清。
	weather.still = 0.85 * camera.shot_mix * (1.0 - mix)
	weather.follow(camera, mix)
	mix = smoothstep(0.0, 1.0, mix)
	var view := camera.get_camera_transform()
	var back := view.basis.z
	var focus := view.origin - back * (view.origin.y / back.y)
	basin.set_shader_parameter("focus", Vector2(focus.x, focus.z))
	var line := Far.horizon(mix) * Weather.view_height(camera) / back.y
	basin.set_shader_parameter("bank_from", Vector2(line - lerpf(2.5, 5.0, mix), line + lerpf(5.0, 8.0, mix)))
