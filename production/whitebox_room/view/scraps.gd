extends Node3D
## 早市第二批三只的占位特效：地上很快干掉的长痕、往外扩的圈、抛出去的碎屑。循环使用，只读战斗，不用红色。
## 哪一步画什么都在 _happen 和 _follow 里；颜色照设计动图的说明。

const Battle = preload("res://combat/battle.gd")
const Foe = preload("res://combat/foe.gd")
const Models = preload("models.gd")
const StrikeDef = preload("res://combat/data/strike_def.gd")
const STREAKS := 320
const RINGS := 16
const CHIPS := 220
const TEA := Color("7a4826")
const DEW: Array[Color] = [Color("9cc3c8"), Color("dfeef0"), Color("6f4328")]
const MIST: Array[Color] = [Color("c9ab8c"), Color("e6d6c4")]
const FLOUR := Color("f8f3e6")
const SESAME: Array[Color] = [Color("f6ecd2"), Color("e8dcc0"), Color("c4924a")]
const CRUMB: Array[Color] = [Color("fffdf6"), Color("f3e7cd")]
const CRUST: Array[Color] = [Color("c4924a"), Color("a87636"), Color("dcb06a")]
const ICE: Array[Color] = [Color("a9d6e6"), Color("dff3fa")]
const SYRUP := Color("c8782c")
const SOY := Color("4a3a30")
const CURD := Color("fdfaf2")

## 一份小东西：几个实例、各自的年纪。
class Bunch:
	var mesh := MultiMesh.new()
	var next := 0
	var at := PackedVector3Array()
	var go := PackedVector3Array()
	var size := PackedVector3Array()
	var turn := PackedFloat32Array()
	var tint := PackedColorArray()
	var age := PackedFloat32Array()
	var life := PackedFloat32Array()

	func _init(shape: Mesh, count: int) -> void:
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_colors = true
		mesh.mesh = shape
		mesh.instance_count = count
		mesh.visible_instance_count = 0
		mesh.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800))
		for list: Variant in [at, go, size, turn, tint, age, life]:
			list.resize(count)

	func put(where: Vector3, way: Vector3, big: Vector3, angle: float, color: Color, seconds: float) -> void:
		at[next] = where
		go[next] = way
		size[next] = big
		turn[next] = angle
		tint[next] = color
		age[next] = 0.0
		life[next] = seconds
		next = (next + 1) % life.size()

var streaks: Bunch
var rings: Bunch
var chips: Bunch

## 上一步在哪：敌人或飞行物编号 → 位置。
var _was := {}
## 两拨豆花快要在中间撞上：[还剩几步, 哪里]。
var _meets: Array[Array] = []
var _seed := 0


func _init() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	streaks = _add(plane, STREAKS, -1)
	var hoop := ArrayMesh.new()
	var points := PackedVector3Array()
	for i in 48:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 48.0)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 48.0)
		points.append_array([a * 0.88, a, b, a * 0.88, b, b * 0.88])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	hoop.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	rings = _add(hoop, RINGS, 0)
	var chip := BoxMesh.new()
	chip.size = Vector3(1.0, 0.55, 0.8)
	chips = _add(chip, CHIPS, 0)


func _add(shape: Mesh, count: int, order: int) -> Bunch:
	var bunch := Bunch.new(shape, count)
	var node := MultiMeshInstance3D.new()
	node.multimesh = bunch.mesh
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.render_priority = order
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return bunch


func show_off(at: Vector3) -> void:
	_streak(at, at + Vector3.RIGHT, 0.3, TEA, 1.0)
	_ring(at, 0.6, FLOUR, 1.0)
	_toss(at, 4, 1.0, CRUST, 1.0)
	_show(0.0)


func rest() -> void:
	for bunch: Bunch in [streaks, rings, chips]:
		bunch.life.fill(0.0)
		bunch.mesh.visible_instance_count = 0
	_was.clear()
	_meets.clear()


func present(battle: Battle, delta: float, low: Callable) -> void:
	for e: Dictionary in battle.events:
		_happen(e, low)
	_follow(battle, low)
	for i in range(_meets.size() - 1, -1, -1):
		_meets[i][0] -= 1
		if _meets[i][0] <= 0:
			_toss(_meets[i][1] + Vector3.UP * 0.7, 20, 2.6, [CURD, SYRUP, SOY] as Array[Color], 0.6)
			_meets.remove_at(i)
	_show(delta)


# --- 一下子的事 ---------------------------------------------------------

func _happen(e: Dictionary, low: Callable) -> void:
	match e.kind:
		&"bounce":
			_ring(low.call(e.at), 1.5, Color("6ea0a8"), 0.4)
			_toss(low.call(e.at) + Vector3.UP * 0.4, 14, 2.4, DEW, 0.55, e.way)
		&"roll_stop":
			_toss(low.call(e.at) + Vector3.UP * 0.2, 10, 1.0, MIST, 0.7)
			_ring(low.call(e.at), 0.9, MIST[0], 0.5)
		&"hit":
			if not e.dealt or not e.target is Foe:
				return
			if e.has("plate"):
				var way: Vector3 = _out(e)
				_toss(e.at + way * 0.95 + Vector3.UP * 0.8, 8, 1.7, SESAME, 0.4, way)
			elif e.target.def.look == &"guokui" and e.by == &"":
				_toss(e.at + _out(e) * 0.6 + Vector3.UP * 0.8, 12, 2.0, CRUMB, 0.5, _out(e))
		&"plate_broken":
			var foe: Node3D = e.foe
			for i in 7:
				var way: Vector3 = foe.facing.rotated(Vector3.UP, -1.2 + 0.4 * i)
				_seed += 1
				chips.put(e.at + Vector3.UP * (0.5 + 0.5 * _odd(1)), way * (3.0 + 1.6 * _odd(2)) + Vector3.UP * (1.6 + 1.5 * _odd(3)), Vector3(0.46, 0.16, 0.40), _odd(4) * TAU, CRUST[i % 3], 1.1)
			_toss(e.at + Vector3.UP * 0.8, 22, 3.0, SESAME, 0.7, foe.facing)
			_ring(low.call(e.at), 1.9, FLOUR, 0.4)
		&"charge_stop":
			if e.crashed:
				_toss(e.at + Vector3.UP * 0.5, 18, 2.6, [SESAME[0], CRUST[0], FLOUR] as Array[Color], 0.6, -e.foe.facing)
				_ring(low.call(e.at), 1.4, FLOUR, 0.35)
		&"slam":
			if e.foe.def.look == &"guokui":
				_toss(low.call(e.at) + Vector3.UP * 0.1, 30, 3.4, [DEW[0], DEW[1], CRUST[0], SESAME[0]] as Array[Color], 0.65)
				_ring(low.call(e.at), e.strike.reach, Color("a0c8ce"), 0.45)
		&"plate_up":
			_toss(low.call(e.at + e.foe.facing * 1.5) + Vector3.UP * 0.1, 8, 0.7, [FLOUR] as Array[Color], 0.7)
		&"pot_clang":
			_ring(low.call(e.at), 1.25, Color("46505a"), 0.45)
		&"splash":
			var foe: Node3D = e.foe
			if foe.pair != null and foe == foe.pair.lead:
				var mid: Vector3 = foe.global_position.lerp(foe.pair.mate.global_position, 0.5)
				_meets.append([roundi(foe.global_position.distance_to(mid) / foe.run.def.strikes[0].shot.speed * 60.0), low.call(mid)])
		&"foe_down":
			if e.foe.def.look in [&"sweet_douhua", &"salty_douhua"]:
				# 摊成一朵花再散掉。
				for i in 7:
					chips.put(e.at + Vector3.UP * 0.25, Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 7.0) * 1.8 + Vector3.UP * 0.9, Vector3(0.40, 0.14, 0.34), TAU * i / 7.0, CURD, 0.8)
				_toss(e.at + Vector3.UP * 0.5, 12, 1.8, [SYRUP if e.foe.def.look == &"sweet_douhua" else SOY, CURD] as Array[Color], 0.6)


## 从挨打的身子指向打过来的那边。
static func _out(e: Dictionary) -> Vector3:
	var who: Variant = e.get("owner")
	var way: Vector3 = e.contact - e.at if e.has("contact") else (who.global_position - e.at if is_instance_valid(who) else Vector3.ZERO)
	way.y = 0.0
	return way.normalized()


# --- 一路跟着的 ---------------------------------------------------------

func _follow(battle: Battle, low: Callable) -> void:
	var now := {}
	for foe: Foe in battle.foes:
		var at := foe.global_position
		match foe.def.look:
			&"egg":
				if foe.tumbling():
					now[foe] = at
					if _was.has(foe):
						_streak(low.call(_was[foe]), low.call(at), 0.62, Color(TEA, 0.8), 0.6)
			&"guokui":
				if foe.charging():
					now[foe] = at
					if _was.has(foe):
						_rails(low, _was[foe], at, 0.34, Color(FLOUR, 0.9), 0.11, 0.9)
					if battle.ticks % 4 == 0 and foe.has_plate():
						# 盾前推着一道面粉弧。
						for i in 5:
							var way: Vector3 = foe.facing.rotated(Vector3.UP, (i - 2) * 0.42)
							_streak(low.call(at + way * 1.15), low.call(at + way.rotated(Vector3.UP, 0.34) * 1.15), 0.16, Color(FLOUR, 0.7), 0.16)
					if foe.frozen > 0 and battle.ticks % 5 == 0:
						_toss(at + Vector3.UP * 0.8 - foe.facing * 0.5, 2, 0.8, ICE, 0.6)
				elif foe.run != null and foe.run.def.id == &"butt":
					var s: StrikeDef = foe.run.def.strikes[0]
					if foe.run.clock >= s.open_tick - 1 and foe.run.clock <= s.close_tick and foe.frozen == 0:
						now[foe] = at
						if _was.has(foe):
							_rails(low, _was[foe], at, 0.38, Color("2d3a3e", 0.6), 0.09, 0.35)
	for shot in battle.shots:
		if shot.def.look == &"curd_sweet" or shot.def.look == &"curd_salty":
			now[shot.id] = shot.at
			if _was.has(shot.id):
				var up := Vector3.UP * shot.height()
				_streak(_was[shot.id] + up, shot.at + up, 0.13, Color(SYRUP if shot.def.look == &"curd_sweet" else SOY, 0.55), 0.12)
	_was = now


## 两条平行的长痕。
func _rails(low: Callable, from: Vector3, to: Vector3, apart: float, color: Color, width: float, life: float) -> void:
	if from.distance_to(to) < 0.001:
		return
	var side := from.direction_to(to).cross(Vector3.UP) * apart
	for way: Vector3 in [side, -side]:
		_streak(low.call(from + way), low.call(to + way), width, color, life)


# --- 画 -----------------------------------------------------------------

func _streak(from: Vector3, to: Vector3, width: float, color: Color, life: float) -> void:
	var long := from.distance_to(to)
	if long < 0.001:
		return
	streaks.put((from + to) * 0.5 + Vector3.UP * 0.02, Vector3.ZERO, Vector3(width, 1, long + 0.01), atan2(to.x - from.x, to.z - from.z), color, life)


func _ring(at: Vector3, radius: float, color: Color, life: float) -> void:
	rings.put(at + Vector3.UP * 0.045, Vector3.ZERO, Vector3.ONE * radius, 0.0, Color(color, 0.85), life)


## 抛一把碎屑。toward 有值就往那半边飞，没有就飞一圈。
func _toss(at: Vector3, count: int, speed: float, colors: Array[Color], life: float, toward := Vector3.ZERO) -> void:
	for i in count:
		_seed += 1
		var way := Vector3.RIGHT.rotated(Vector3.UP, _odd(1) * TAU) if toward == Vector3.ZERO else toward.rotated(Vector3.UP, (_odd(1) - 0.5) * 2.4)
		chips.put(at, way * speed * (0.4 + 0.8 * _odd(2)) + Vector3.UP * (0.8 + 1.9 * _odd(3)), Vector3.ONE * (0.05 + 0.06 * _odd(4)), _odd(5) * TAU, colors[i % colors.size()], life * (0.7 + 0.5 * _odd(6)))


func _odd(i: int) -> float:
	return fposmod(sin((_seed * 7 + i * 13) * 12.9898) * 43758.5453, 1.0)


func _show(delta: float) -> void:
	var shown := 0
	for i in streaks.life.size():
		if streaks.age[i] >= streaks.life[i]:
			continue
		streaks.age[i] += delta
		var fade := clampf(1.0 - streaks.age[i] / streaks.life[i], 0.0, 1.0)
		var size := streaks.size[i]
		streaks.mesh.set_instance_transform(shown, Transform3D(Basis(Vector3.UP, streaks.turn[i]) * Basis.from_scale(Vector3(size.x * (0.45 + 0.55 * fade), 1, size.z)), streaks.at[i]))
		streaks.mesh.set_instance_color(shown, Color(streaks.tint[i], streaks.tint[i].a * fade))
		shown += 1
	streaks.mesh.visible_instance_count = shown
	shown = 0
	for i in rings.life.size():
		if rings.age[i] >= rings.life[i]:
			continue
		rings.age[i] += delta
		var t := clampf(rings.age[i] / rings.life[i], 0.0, 1.0)
		rings.mesh.set_instance_transform(shown, Transform3D(Basis.from_scale(Vector3.ONE * rings.size[i].x * lerpf(0.35, 1.0, 1.0 - (1.0 - t) * (1.0 - t))), rings.at[i]))
		rings.mesh.set_instance_color(shown, Color(rings.tint[i], rings.tint[i].a * (1.0 - t)))
		shown += 1
	rings.mesh.visible_instance_count = shown
	shown = 0
	for i in chips.life.size():
		if chips.age[i] >= chips.life[i]:
			continue
		chips.age[i] += delta
		chips.go[i] += Vector3.DOWN * 8.0 * delta
		chips.at[i] += chips.go[i] * delta
		if chips.at[i].y < 0.04 and chips.go[i].y < 0.0:
			chips.at[i].y = 0.04
			chips.go[i] = Vector3(chips.go[i].x * 0.4, -chips.go[i].y * 0.25, chips.go[i].z * 0.4)
		var left := clampf((1.0 - chips.age[i] / chips.life[i]) * 2.5, 0.0, 1.0)
		chips.mesh.set_instance_transform(shown, Transform3D(Basis.from_euler(Vector3(chips.age[i] * 7.0, chips.turn[i], chips.age[i] * 5.0)) * Basis.from_scale(chips.size[i] * maxf(left, 0.01)), chips.at[i]))
		chips.mesh.set_instance_color(shown, chips.tint[i])
		shown += 1
	chips.mesh.visible_instance_count = shown
