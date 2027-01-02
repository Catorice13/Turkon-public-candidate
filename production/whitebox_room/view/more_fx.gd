extends Node3D
## 潜水肉夹馍、旋风春卷、烫嘴糖三角溅出来、飞出来、拖在身后的东西。只看规则里发生了什么，不改规则。
## 气、笔画和圈借 scraps.gd 的，不另开一套；水柱、水冠、涟漪、面粉扫痕和各种碎块是自己的。
## 最大的一场是潜跃：出水时中间一根水柱、外面一圈水冠、三道涟漪、一天的水珠，落地再来一次。

const Battle = preload("res://combat/battle.gd")
const Foe = preload("res://combat/foe.gd")
const Models = preload("models.gd")
const Ground = preload("ground.gd")
const Strokes = preload("strokes.gd")
const Pond = preload("pond.gd")
const Toss = preload("toss.gd")
const Scraps = preload("scraps.gd")
const SPLASH = preload("splash.gdshader")
const RIPPLE = preload("ripple.gdshader")
const GEYSER = preload("../../enemies/morning_three_more/fx/geyser.gdshader")
const WASH = preload("../../enemies/morning_three_more/fx/wash.gdshader")

const CROWNS := 6
const COLUMNS := 3
const WAVES := 12
const WASHES := 3
const LOOKS: Array[StringName] = [&"roujiamo", &"chunjuan", &"tangsanjiao"]

const WATER_INK := Color("3c5f66")
const WATER_PALE := Color("e3efee")
const MIST := Color("d5e2e1")
const FLOUR := Color("f3ecdb")
const STEAM := Color("f1f0ea")
const CANE := Color("5b2a19")
const CANE_PALE := Color("b9764a")

var scraps: Scraps
var water: Toss
var crumb: Toss
var meat: Toss
var veg: Toss
var cane: Toss

var _crowns: Array[MeshInstance3D] = []
var _columns: Array[MeshInstance3D] = []
var _waves: Array[MeshInstance3D] = []
var _washes: Array[MeshInstance3D] = []
## 正在画的：节点 → [过了几秒（负的是还没开始）, 一共几秒, 涟漪荡多远]。
var _live := {}
## 正在转的春卷 → [面粉扫痕, 还剩几成]。
var _sweeping := {}
## 糖丝画到哪了。
var _threads := {}
var _seed := 0


func _init(shared: Scraps) -> void:
	scraps = shared
	for i in CROWNS:
		_crowns.append(_sheet(Strokes.curtain_mesh(), SPLASH))
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 72
	tube.rings = 22
	tube.cap_top = false
	tube.cap_bottom = false
	for i in COLUMNS:
		_columns.append(_sheet(tube, GEYSER))
	for i in WAVES:
		_waves.append(Ground.plane(RIPPLE))
		_waves[i].material_override.render_priority = 0
		_waves[i].material_override.set_shader_parameter("lines", 2.0)
		_waves[i].material_override.set_shader_parameter("apart", 0.26)
	for i in WASHES:
		_washes.append(Ground.plane(WASH))
		_washes[i].material_override.render_priority = -1
	for node: MeshInstance3D in _crowns + _columns + _waves + _washes:
		if node.material_override.shader != GEYSER:
			node.material_override.set_shader_parameter("open", Ground.all_open())
		node.hide()
		add_child(node)
	var lump := Scraps._lump(0.5, Vector3(1.0, 0.8, 0.9), 0.28)
	water = _toss(Scraps._lump(0.5, Vector3.ONE, 0.0), 220, {"pale": Color("e4efee"), "dark": Color("7fa3a6"), "stretch": 1.0, "roughness": 0.08, "gravity": 10.5})
	crumb = _toss(lump, 110, {"pale": Color("f3dfb4"), "dark": Color("b27b40"), "spin": 9.0, "bounce": 0.28, "roughness": 0.85, "gravity": 8.5})
	meat = _toss(lump, 50, {"pale": Color("b87455"), "dark": Color("7c3a29"), "spin": 7.0, "bounce": 0.14, "roughness": 0.5})
	veg = _toss(Scraps._lump(0.5, Vector3(0.42, 0.42, 1.5), 0.06), 70, {"pale": Color("dd9144"), "dark": Color("7e9a50"), "spin": 12.0, "bounce": 0.22, "roughness": 0.6})
	cane = _toss(Scraps._lump(0.5, Vector3.ONE, 0.05), 110, {"pale": CANE_PALE, "dark": CANE, "stretch": 0.8, "roughness": 0.22, "gravity": 9.0})


static func _sheet(mesh: Mesh, shader: Shader) -> MeshInstance3D:
	var paint := ShaderMaterial.new()
	paint.shader = shader
	var node := Models.part(mesh, paint)
	node.custom_aabb = AABB(Vector3(-3, 0, -3), Vector3(6, 4, 6))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _toss(mesh: Mesh, count: int, looks: Dictionary) -> Toss:
	var one := Toss.new(mesh, count, looks)
	add_child(one)
	return one


func _all() -> Array[Toss]:
	return [water, crumb, meat, veg, cane]


func show_off(at: Vector3) -> void:
	_crown(at, 0.8, 0.6)
	_column(at, 0.4, 1.2, 0.6)
	_wave(at, 1.0, 0.0)
	_washes[0].global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 2.0), at + Vector3.UP * 0.03)
	_washes[0].show()
	for one in _all():
		one.ring(at + Vector3.UP * 0.4, 0.2, 3, 0.6, 1.2, 0.08, 1.0)
		one.present(0.01)
	_advance(0.05)


func rest() -> void:
	for node: MeshInstance3D in _crowns + _columns + _waves + _washes:
		node.hide()
	for one in _all():
		one.rest()
	_live.clear()
	_sweeping.clear()
	_threads.clear()


func present(battle: Battle, delta: float, low: Callable) -> void:
	for e: Dictionary in battle.events:
		_happen(e, low)
	_follow(battle, low)
	_sweep(battle, delta, low)
	_advance(delta)


func _advance(delta: float) -> void:
	for one in _all():
		one.present(delta)
	for node: MeshInstance3D in _live.keys():
		var mark: Array = _live[node]
		mark[0] += delta
		if mark[0] >= mark[1]:
			node.hide()
			_live.erase(node)
			continue
		node.visible = mark[0] >= 0.0
		if not node.visible:
			continue
		var age: float = mark[0] / mark[1]
		if mark.size() < 3:
			node.material_override.set_shader_parameter("age", age)
			continue
		var far: float = mark[2] * lerpf(0.22, 1.0, 1.0 - pow(1.0 - age, 2.2))
		node.transform.basis = Basis.from_scale(Vector3(far * 2.0 + 0.3, 1, far * 2.0 + 0.3))
		node.material_override.set_shader_parameter("half_size", far + 0.15)
		node.material_override.set_shader_parameter("radius", far)
		node.material_override.set_shader_parameter("strength", 2.1 * (1.0 - age * age))


# --- 一下子的事 ---------------------------------------------------------

func _happen(e: Dictionary, low: Callable) -> void:
	match e.kind:
		&"dive":
			_splash(low.call(e.at), 0.62)
		&"breach":
			_burst_out(low.call(e.at), e.foe.run.def.strikes[0].reach)
		&"snap":
			# 合嘴的一刻，嘴边甩开一圈水珠，周围只有一小团白气，把这一停让出来。
			var high: Vector3 = low.call(e.at) + Vector3.UP * (e.foe.def.leap_height + 0.95)
			water.ring(high, 0.30, 20, 2.3, 1.5, 0.085, 1.0, high.y - e.foe.def.leap_height - 0.95)
			scraps._puff(high, 0.95, Color(WATER_PALE, 0.75), 0.30, Vector3.ZERO, 0.1)
		&"beach":
			_splash(low.call(e.at), 1.0)
		&"whirl":
			var at: Vector3 = low.call(e.at)
			scraps._ring(at, 1.15, Color("9b8260"), FLOUR, 0.40, 0.14, 0.0)
			for i in 4:
				var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 4.0 + 0.4)
				scraps._puff(at + way * 0.45 + Vector3.UP * 0.15, 0.62, Color(FLOUR, 0.55), 0.50, way * 1.5, 0.2)
			scraps._spray(crumb, at + Vector3.UP * 0.55, 10, 2.2, 2.0, 0.085, 0.8, at.y)
		&"whirl_end":
			var tip: Vector3 = low.call(e.at + e.way * 1.5)
			for i in 3:
				scraps._puff(tip + e.way * (i - 1) * 0.6 + Vector3.UP * 0.1, 0.60, Color(FLOUR, 0.55), 0.55, e.way.rotated(Vector3.UP, 1.5 * (i - 1)) * 0.7, 0.2)
			scraps._spray(veg, low.call(e.at) + Vector3.UP * 1.1, 5, 1.4, 1.8, 0.10, 0.9, tip.y, e.way)
		&"fire":
			if e.owner is Foe and e.owner.def.look == &"tangsanjiao":
				_spit(e.owner, low)
		&"sugar_meet":
			var at: Vector3 = low.call(e.at)
			scraps._crown(at, 0.85 if e.both else 0.55, 0.58 if e.both else 0.34, &"sweet")
			scraps._ring(at, 0.95 if e.both else 0.6, CANE, CANE_PALE, 0.45, 0.16)
			cane.ring(at + Vector3.UP * 0.45, 0.10, 16 if e.both else 8, 1.7, 2.6, 0.085, 0.8, at.y)
			scraps._puff(at + Vector3.UP * 0.55, 0.85, Color(STEAM, 0.7), 0.55, Vector3.ZERO, 0.7)
		&"shot_end":
			if e.shot.def.look == &"sugar_glob" and e.shot.passed == 0 and not e.hit:
				var at: Vector3 = low.call(e.at)
				cane.ring(at + Vector3.UP * 0.6, 0.08, 7, 1.3, 1.8, 0.075, 0.7, at.y)
			elif e.shot.def.look == &"sugar_glob":
				var at: Vector3 = low.call(e.at)
				cane.ring(at + Vector3.UP * 0.7, 0.10, 12, 1.9, 2.0, 0.085, 0.8, at.y)
				scraps._puff(at + Vector3.UP * 0.75, 0.60, Color(STEAM, 0.7), 0.5, Vector3.ZERO, 0.8)
		&"hit":
			if e.dealt and e.target is Foe and e.target.def.look in LOOKS:
				_chip(e, low)
		&"foe_down":
			if e.foe.def.look in LOOKS:
				_fall(e.foe.def.look, low.call(e.at))


## 冲出水面。中间的水柱跟着它往上拔，外面的水冠正好冲到伤人的范围。
func _burst_out(at: Vector3, reach: float) -> void:
	_column(at, 0.70, 2.75, 0.72)
	_column(at, 0.46, 1.75, 0.95, 0.06)
	_crown(at, reach * 1.06, 0.95)
	_crown(at, reach * 0.66, 1.30, 0.05)
	for i in 3:
		_wave(at, 2.0 + 0.55 * i, 0.03 + 0.15 * i)
	scraps._ring(at, reach * 1.35, WATER_INK, WATER_PALE, 0.60, 0.13, 1.0)
	water.ring(at + Vector3.UP * 0.25, 0.35, 40, 1.7, 7.2, 0.078, 1.7, at.y)
	water.ring(at + Vector3.UP * 0.15, 0.70, 34, 3.2, 3.6, 0.066, 1.1, at.y)
	for i in 6:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0)
		scraps._puff(at + way * 0.7 + Vector3.UP * 0.35, 1.05, Color(MIST, 0.55), 0.75, way * 1.4, 0.55)
	Pond.splash(at, reach)
	Pond.splash(at, reach * 1.4, 0.25)


## 扎进水里、摔回来。big 是 1 的时候是整个背拍在水上。
func _splash(at: Vector3, big: float) -> void:
	_column(at, 0.34 * big + 0.10, 1.25 * big, 0.55)
	_crown(at, 1.30 * big, 0.78 * big)
	_crown(at, 0.85 * big, 1.05 * big, 0.06)
	for i in 3:
		_wave(at, (1.7 + 0.5 * i) * lerpf(0.6, 1.0, big), 0.02 + 0.14 * i)
	scraps._ring(at, 1.55 * big, WATER_INK, WATER_PALE, 0.55, 0.13, 1.0)
	water.ring(at + Vector3.UP * 0.15, 0.50 * big, roundi(40 * big), 2.6 * big, 3.9 * lerpf(0.75, 1.0, big), 0.09, 1.2, at.y)
	for i in 4:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 4.0 + 0.5)
		scraps._puff(at + way * 0.6 * big + Vector3.UP * 0.2, 0.85 * big, Color(MIST, 0.50), 0.6, way * 1.3, 0.35)
	Pond.splash(at, 1.2 * big)


## 两个角各喷一口：糖汁、热气，地上一小圈。
func _spit(foe: Foe, low: Callable) -> void:
	for side: float in [-1.0, 1.0]:
		var at: Vector3 = low.call(foe.corner_at(side))
		var way: Vector3 = (foe.along(side, foe.bulges.x if side < 0.0 else foe.bulges.y, 0.12) - foe.corner_at(side)).normalized()
		scraps._puff(at + Vector3.UP * 0.55 + way * 0.25, 0.62, Color(STEAM, 0.75), 0.42, way * 2.2, 0.35)
		scraps._spray(cane, at + Vector3.UP * 0.55, 6, 2.2, 1.6, 0.070, 0.6, at.y, way)


## 挨打掉渣：馍渣和肉汁、酥皮和菜丝、糖汁。
func _chip(e: Dictionary, low: Callable) -> void:
	var foe: Foe = e.target
	var at: Vector3 = low.call(foe.global_position)
	var way := Scraps._out(e)
	var many := 7 if e.amount < 15.0 else 13
	var high := 0.6
	match foe.def.look:
		&"roujiamo":
			if foe.airborne():
				high += 1.5
			scraps._spray(crumb, at + Vector3.UP * high, many, 2.3, 2.2, 0.095, 0.8, at.y, way)
			scraps._spray(meat, at + Vector3.UP * high, many / 3, 2.0, 2.0, 0.10, 0.8, at.y, way)
			scraps._spray(water, at + Vector3.UP * high, 4, 2.0, 1.8, 0.06, 0.6, at.y, way)
		&"chunjuan":
			scraps._spray(crumb, at + Vector3.UP * 0.7, many, 2.4, 2.0, 0.085, 0.8, at.y, way)
			scraps._spray(veg, at + Vector3.UP * 1.1, many / 3, 1.7, 2.3, 0.10, 0.9, at.y, way)
		&"tangsanjiao":
			scraps._spray(crumb, at + Vector3.UP * 0.6, many / 2, 2.0, 2.0, 0.085, 0.8, at.y, way)
			scraps._spray(cane, at + Vector3.UP * 0.6, many / 2, 2.2, 2.0, 0.080, 0.7, at.y, way)


## 倒下，各有各的散法。
func _fall(look: StringName, at: Vector3) -> void:
	match look:
		&"roujiamo":
			crumb.ring(at + Vector3.UP * 0.6, 0.35, 34, 2.2, 2.9, 0.15, 1.0, at.y)
			meat.ring(at + Vector3.UP * 0.6, 0.25, 20, 1.8, 3.1, 0.15, 1.0, at.y)
			_crown(at, 1.05, 0.60)
			_wave(at, 1.8, 0.0)
			_wave(at, 2.3, 0.14)
			water.ring(at + Vector3.UP * 0.2, 0.4, 24, 1.9, 2.8, 0.08, 0.9, at.y)
		&"chunjuan":
			crumb.ring(at + Vector3.UP * 0.7, 0.3, 32, 2.2, 2.6, 0.11, 1.0, at.y)
			veg.ring(at + Vector3.UP * 1.0, 0.2, 26, 1.6, 3.0, 0.13, 1.1, at.y)
			scraps._ring(at, 1.35, Color("9b8260"), FLOUR, 0.55, 0.13, 1.0)
			for i in 6:
				var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0)
				scraps._puff(at + Vector3.UP * 0.4, 0.9, Color(FLOUR, 0.6), 0.8, way * 1.4, 0.4)
		&"tangsanjiao":
			# 瘪下去，热气一下冒光，糖汁摊开一圈。
			scraps._crown(at, 1.05, 0.55, &"sweet")
			scraps._ring(at, 1.2, CANE, CANE_PALE, 0.65, 0.18)
			cane.ring(at + Vector3.UP * 0.5, 0.3, 30, 1.8, 2.6, 0.11, 0.95, at.y)
			crumb.ring(at + Vector3.UP * 0.5, 0.3, 18, 1.7, 2.4, 0.13, 1.0, at.y)
			for i in 5:
				var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5.0)
				scraps._puff(at + Vector3.UP * 0.5, 0.95, Color(STEAM, 0.7), 0.95, way * 0.9, 1.0)


# --- 一路跟着的 ---------------------------------------------------------

func _follow(battle: Battle, low: Callable) -> void:
	for foe: Foe in battle.foes:
		if foe.hold > 0 or foe.frozen > 0:
			continue
		var at: Vector3 = low.call(foe.global_position)
		match foe.def.look:
			&"roujiamo":
				_trickle(foe, at)
			&"tangsanjiao":
				if foe.charging() and foe.run.clock > 9 and foe.run.clock % 5 == 0:
					# 角上的热气越冒越粗。
					var full: float = float(foe.run.clock) / foe.run.def.first_open()
					for side: float in [-1.0, 1.0]:
						var spout: Vector3 = low.call(foe.corner_at(side))
						scraps._puff(spout + Vector3.UP * 0.62, lerpf(0.26, 0.55, full), Color(STEAM, 0.55), 0.45, (spout - at).normalized() * 0.6, 0.9)
				elif foe.deflated() > 0.55 and foe.run.clock % 9 == 0:
					scraps._puff(at + Vector3.UP * 0.75, 0.34, Color(STEAM, 0.45), 0.6, Vector3.ZERO, 0.8)
	var before := _threads
	_threads = {}
	for shot in battle.shots:
		if shot.def.look != &"sugar_glob":
			continue
		if before.has(shot.id):
			scraps._was[shot.id] = before[shot.id]
		var at: Vector3 = low.call(shot.at)
		scraps._trail(shot.id, at + Vector3.UP * shot.height(), Color(CANE_PALE, 0.9), shot.def.radius * 0.62, 0.24, 0.0, 0.5, 1.0)
		_threads[shot.id] = scraps._was[shot.id]
		if (battle.ticks + shot.id) % 7 == 0:
			scraps._puff(at + Vector3.UP * (shot.height() + 0.1), 0.48, Color(STEAM, 0.26), 0.42, Vector3.ZERO, 0.6)
			cane.throw(at + Vector3.UP * shot.height(), shot.flight * 0.15, 0.06, 0.6, 0.8, at.y)


## 肉夹馍身上的水：往上蹿时从尾巴上成串往下掉，往下摔时甩在后面，扑腾时每弹一下溅一小圈。
func _trickle(foe: Foe, at: Vector3) -> void:
	var a: int = foe.air_clock()
	if foe.under or a < 0:
		return
	if foe.airborne():
		if a <= foe.def.snap_tick:
			var high: float = foe.def.leap_height * smoothstep(-4.0, foe.def.snap_tick, a)
			for i in 3:
				_seed += 1
				var way := Vector3.RIGHT.rotated(Vector3.UP, _seed * 2.39996)
				water.throw(at + Vector3.UP * (high - 0.1) + way * 0.30, way * 0.9 + Vector3.UP * 1.1, 0.050 + 0.030 * (i % 2), 1.1, 0.3 * i, at.y)
		elif a > foe.def.snap_tick + foe.def.hang_ticks and a % 3 == 0:
			_seed += 1
			water.throw(at + Vector3.UP * 2.0, Vector3.RIGHT.rotated(Vector3.UP, _seed * 2.4) * 0.8 + Vector3.UP * 1.6, 0.07, 0.9, 0.3, at.y)
		return
	var b: int = a - foe.def.land_tick
	if b in [15, 29, 45, 56, 84]:
		_crown(at, 0.72, 0.34)
		_wave(at, 1.15, 0.0)
		water.ring(at + Vector3.UP * 0.1, 0.45, 9, 1.5, 2.2, 0.065, 0.7, at.y)
		Pond.splash(at, 0.5)
	elif b < 60 and b % 5 == 2:
		# 尾巴拍地甩出来的几滴。
		scraps._spray(water, at + Vector3.UP * 0.35, 2, 1.8, 2.2, 0.06, 0.6, at.y)


## 面皮后面拖着的一道面粉扫痕。转到哪画到哪，停下就散。
func _sweep(battle: Battle, delta: float, low: Callable) -> void:
	for foe: Foe in battle.foes:
		if foe.def.look != &"chunjuan" or not foe.whirling():
			continue
		if not _sweeping.has(foe):
			for node in _washes:
				if not _sweeping.values().any(func(pair: Array) -> bool: return pair[0] == node):
					_sweeping[foe] = [node, 0.0]
					node.material_override.set_shader_parameter("open", Ground.open_ways(battle, foe.global_position, foe.def.peel_full + 0.2))
					node.material_override.set_shader_parameter("seed", float(foe.get_instance_id() % 97))
					break
		if foe.hold > 0:
			continue
		var at: Vector3 = low.call(foe.global_position)
		var tip: Vector3 = low.call(foe.global_position + foe.peel_way() * foe.peel)
		if battle.ticks % 3 == 0:
			_seed += 1
			var along: Vector3 = Vector3.UP.cross(foe.peel_way()) * foe.spin
			crumb.throw(tip + Vector3.UP * 0.4, along * 1.8 + foe.peel_way() * 1.6 + Vector3.UP * (0.8 + 0.8 * fposmod(_seed * 0.37, 1.0)), 0.07, 0.7, fposmod(_seed * 0.61, 1.0), at.y)
			if battle.ticks % 9 == 0:
				scraps._puff(tip + Vector3.UP * 0.3, 0.5, Color(FLOUR, 0.45), 0.45, along * 1.2, 0.2)
				veg.throw(at + Vector3.UP * 1.15, foe.peel_way() * 2.2 + Vector3.UP * 2.0, 0.09, 1.0, fposmod(_seed * 0.53, 1.0), at.y)
	for foe: Variant in _sweeping.keys():
		var pair: Array = _sweeping[foe]
		var on: bool = is_instance_valid(foe) and foe.alive() and foe.whirling()
		pair[1] = move_toward(pair[1], 1.0 if on else 0.0, delta * (7.0 if on else 4.0))
		var node: MeshInstance3D = pair[0]
		node.visible = pair[1] > 0.0
		var paint: ShaderMaterial = node.material_override
		if on:
			var far: float = foe.def.peel_full + 0.25
			node.global_transform = Transform3D(Basis.from_scale(Vector3(far * 2.0, 1, far * 2.0)), low.call(foe.global_position) + Vector3.UP * 0.030)
			var way: Vector3 = foe.peel_way()
			for param: Array in [["half_size", far], ["now", atan2(way.z, way.x)], ["spin", foe.spin], ["swept", foe.turned], ["reach", foe.peel], ["first", foe.def.peel_first]]:
				paint.set_shader_parameter(param[0], param[1])
		paint.set_shader_parameter("strength", pair[1])
		if pair[1] <= 0.0:
			_sweeping.erase(foe)


# --- 画 -----------------------------------------------------------------

func _odd(i: int) -> float:
	return fposmod(sin((_seed * 7 + i * 13) * 12.9898) * 43758.5453, 1.0)


func _spare(pool: Array[MeshInstance3D]) -> MeshInstance3D:
	_seed += 1
	var best := pool[0]
	var most := -10.0
	for node in pool:
		var gone: float = 2.0 if not _live.has(node) else _live[node][0] / _live[node][1]
		if gone > most:
			most = gone
			best = node
	return best


func _crown(at: Vector3, radius: float, tall: float, wait := 0.0) -> void:
	var node := _spare(_crowns)
	node.global_transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.01)
	for pair: Array in [["radius", radius], ["tall", tall], ["seed", _odd(5) * 6.0], ["age", 0.0]]:
		node.material_override.set_shader_parameter(pair[0], pair[1])
	_live[node] = [-wait, 0.46 + 0.22 * tall]


func _column(at: Vector3, radius: float, tall: float, life: float, wait := 0.0) -> void:
	var node := _spare(_columns)
	node.global_transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.01)
	for pair: Array in [["radius", radius], ["tall", tall], ["seed", _odd(4) * 6.0], ["age", 0.0]]:
		node.material_override.set_shader_parameter(pair[0], pair[1])
	_live[node] = [-wait, life]


func _wave(at: Vector3, far: float, wait: float) -> void:
	# 脚下就是水面的首领房，涟漪由水面自己荡。
	if Pond.here():
		return
	var node := _spare(_waves)
	node.global_position = at + Vector3.UP * 0.026
	_live[node] = [-wait, 1.05, far]
