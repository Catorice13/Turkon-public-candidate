extends MultiMeshInstance3D
## 分段招式的痕迹：撑地和落地的尘与风、瞄准处的斩痕、沿路的细痕和最后一起炸开。
## 只看招式数据和战斗事件，不认是哪一招、哪个角色。和命中火花一样循环使用同一批面片，出手时不新建东西。

const StrikeDef = preload("res://combat/data/strike_def.gd")
const AttackRun = preload("res://combat/attack_run.gd")
const PAINT = preload("move_mark.gdshader")
enum Kind { SLASH, GUST, DUST, GATHER, TRACE }
const MAX := 128
const EDGE := Color(0.95, 1.0, 0.98)
const WIND := Color(0.84, 0.93, 0.92)
const EARTH := Color(0.86, 0.82, 0.75)

class Mark:
	extends RefCounted
	var kind := Kind.SLASH
	var at := Vector3.ZERO
	## 面片的长边朝哪；斩痕和细痕另一边总是对着镜头。
	var along := Vector3.RIGHT
	var size := Vector2.ONE
	var tint := EDGE
	var life := 0.3
	## 还要等多久才出现。
	var wait := 0.0
	var age := 0.0
	var seed := 0.0
	var drift := Vector3.ZERO

var _marks: Array[Mark] = []
var _seed := 0
## 出手编号 → 已经画过细痕的路有几条。
var _traced := {}


func _init() -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE
	multimesh.mesh = sheet
	multimesh.instance_count = MAX
	multimesh.visible_instance_count = 0
	multimesh.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800))
	material_override = ShaderMaterial.new()
	material_override.shader = PAINT
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 预热用：每种各画一个。
func show_off(at: Vector3) -> void:
	for kind: Kind in Kind.values():
		_add(kind, at + Vector3.RIGHT * 0.2 * kind, Vector3.RIGHT, Vector2(0.5, 0.3), EDGE, 0.5).age = 0.2
	present([], 0.0)


func rest() -> void:
	_marks.clear()
	_traced.clear()
	multimesh.visible_instance_count = 0


func present(events: Array, delta: float) -> void:
	for e: Dictionary in events:
		match e.kind:
			&"commit":
				_committed(e.run)
			&"segment":
				_stepped(e.run, e.index)
			&"strike_away":
				_struck(e.run, e.strike)
	_show(delta)


func _committed(run: AttackRun) -> void:
	if run.def.segments.is_empty():
		return
	if run.segment().weapon == "plant":
		var tip: Vector3 = run.owner.global_position + run.owner.facing * 0.92
		_add(Kind.GUST, tip, Vector3.RIGHT, Vector2(1.5, 1.5), WIND, 0.32)
		_kick_dust(tip, 4, 0.30, 1.1)
	if run.aimed.is_finite():
		# 风往那里一收，然后停住。
		for i in 2:
			_add(Kind.GATHER, run.aimed + Vector3.UP * (0.03 + 0.01 * i), Vector3.RIGHT, Vector2.ONE * (3.4 - 1.1 * i), WIND, 0.24, 0.05 * i)


func _stepped(run: AttackRun, index: int) -> void:
	var list := run.def.segments
	# 敌人整个身子砸下来，由 strokes.gd 按伤人的范围画，这两圈风比它的范围大，不画。
	if index > 0 and list[index - 1].lift > 0.0 and list[index].lift <= 0.0 and run.owner.team == &"crew":
		var at: Vector3 = run.owner.global_position
		_add(Kind.GUST, at, Vector3.RIGHT, Vector2(3.8, 3.8), WIND, 0.50)
		_add(Kind.GUST, at + run.owner.facing * 1.3, Vector3.RIGHT, Vector2(2.6, 2.6), EARTH, 0.40, 0.03)
		_kick_dust(at, 9, 0.46, 2.6)
		# 劈在地上的那一道，长短跟着这一下的范围。
		var next := run.def.strikes.filter(func(s: StrikeDef) -> bool: return s.open_tick >= run.clock)
		if not next.is_empty():
			var reach: float = next[0].reach
			_add(Kind.SLASH, at + run.owner.facing * reach * 0.58 + Vector3.UP * 0.12, run.owner.facing, Vector2(reach * 1.05, 0.44), EDGE, 0.46)
			_kick_dust(at + run.owner.facing * reach * 0.8, 5, 0.34, 1.6)
	if run.path.is_empty():
		return
	# 刚走完的路留下一道细痕，一直挂到最后一下。
	var over := run.path.size() - (1 if list[index].travel > 0.0 else 0)
	if run.def.strikes[-1].place != StrikeDef.Place.PATH:
		return
	for i in range(_traced.get(run.id, 0), over):
		_along_leg(Kind.TRACE, run.path[i], 0.20 * run.def.size, maxf(run.def.strikes[-1].open_tick - run.clock, 1) / 60.0 / run.rate)
	_traced[run.id] = over
	_kick_dust(run.path[-1][0], 2, 0.26, 0.9)


func _struck(run: AttackRun, index: int) -> void:
	var s := run.def.strikes[index]
	var heavy := s.damage >= 12.0
	var camera := get_viewport().get_camera_3d()
	var right := camera.global_basis.x if camera != null else Vector3.RIGHT
	var up := camera.global_basis.y if camera != null else Vector3.UP
	if s.place == StrikeDef.Place.PATH:
		for i in run.path.size():
			var leg := run.path[i]
			var middle := (leg[0] + leg[1]) * 0.5 + Vector3.UP * 0.75
			_along_leg(Kind.SLASH, leg, 0.50 * run.def.size, 0.36)
			# 顺着路的一道是主，再斜着崩出两道短的。
			for k in 2:
				var angle := i * 1.9 + k * 1.3 + 0.6
				_add(Kind.SLASH, middle, right * cos(angle) + up * sin(angle), Vector2(1.9 - 0.4 * k, 0.24) * run.def.size, EDGE, 0.30, 0.02 + 0.02 * k)
			_add(Kind.GUST, leg[1], Vector3.RIGHT, Vector2(1.9, 1.9) * run.def.size, WIND, 0.38)
		_traced.erase(run.id)
		return
	var middle := run.aimed + Vector3.UP * 0.65
	if heavy:
		_add(Kind.SLASH, middle, right * 0.94 + up * 0.34, Vector2(s.reach * 3.0, 0.62), EDGE, 0.44)
		_add(Kind.SLASH, middle, right * -0.80 + up * 0.60, Vector2(s.reach * 2.3, 0.46), EDGE, 0.40, 0.03)
		_add(Kind.GUST, run.aimed, Vector3.RIGHT, Vector2.ONE * s.reach * 2.4, WIND, 0.44)
		return
	# 每一道换个方向，位置略微错开，看得出是连着几下。
	var angle := index * 2.4 + 0.5
	var off := (right * cos(angle * 1.7) + up * sin(angle * 1.7) * 0.6) * s.reach * 0.22
	_add(Kind.SLASH, middle + off, right * cos(angle) + up * sin(angle) * 0.8, Vector2(s.reach * 2.1, 0.34), EDGE, 0.34)


func _along_leg(kind: Kind, leg: PackedVector3Array, wide: float, life: float) -> void:
	var away := leg[1] - leg[0]
	if away.length() < 0.2:
		return
	_add(kind, (leg[0] + leg[1]) * 0.5 + Vector3.UP * 0.75, away, Vector2(away.length() + 0.9, wide), EDGE, life)


func _kick_dust(at: Vector3, count: int, size: float, speed: float) -> void:
	for i in count:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + _chance() * 0.6) / count)
		var puff := _add(Kind.DUST, at + way * 0.25 + Vector3.UP * 0.10, Vector3.RIGHT, Vector2.ONE * size * (0.8 + 0.6 * _chance()), EARTH, 0.42 + 0.16 * _chance())
		puff.drift = way * speed * (0.7 + 0.5 * _chance()) + Vector3.UP * 0.5


func _add(kind: Kind, at: Vector3, along: Vector3, size: Vector2, tint: Color, life: float, wait := 0.0) -> Mark:
	var mark := Mark.new()
	mark.kind = kind
	mark.at = at
	mark.along = along.normalized()
	mark.size = size
	mark.tint = tint
	mark.life = life
	mark.wait = wait
	mark.seed = _chance()
	_marks.append(mark)
	if _marks.size() > MAX:
		_marks.pop_front()
	return mark


## 画面自己的随机数，不动规则的。
func _chance() -> float:
	_seed += 1
	return fposmod(_seed * 0.6180339, 1.0)


func _show(delta: float) -> void:
	if _marks.is_empty():
		multimesh.visible_instance_count = 0
		return
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_basis if camera != null else Basis.IDENTITY
	var shown := 0
	var kept: Array[Mark] = []
	for mark in _marks:
		if mark.wait > 0.0:
			mark.wait -= delta
			kept.append(mark)
			continue
		mark.age += delta / mark.life
		if mark.age >= 1.0:
			continue
		kept.append(mark)
		mark.at += mark.drift * delta
		mark.drift *= exp(-5.0 * delta)
		var turn: Basis
		var near := Vector3.ZERO
		match mark.kind:
			Kind.GUST, Kind.GATHER:
				# 平铺在地上，叠在一起时错开一点高度。
				turn = Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
			Kind.DUST:
				turn = eye
			Kind.SLASH:
				# 往镜头这边挪一点，不被敌人自己挡住。
				near = eye.z * 1.2
				turn = Basis(mark.along, eye.z.cross(mark.along).normalized(), mark.along.cross(eye.z.cross(mark.along)).normalized())
			_:
				turn = Basis(mark.along, eye.z.cross(mark.along).normalized(), mark.along.cross(eye.z.cross(mark.along)).normalized())
		var lift := Vector3.UP * (0.02 + 0.0006 * shown) if mark.kind in [Kind.GUST, Kind.GATHER] else Vector3.ZERO
		multimesh.set_instance_transform(shown, Transform3D(turn.scaled_local(Vector3(mark.size.x, mark.size.y, 1.0)), mark.at + lift + near))
		multimesh.set_instance_color(shown, mark.tint)
		multimesh.set_instance_custom_data(shown, Color(mark.kind, mark.age, mark.seed, mark.size.x / mark.size.y))
		shown += 1
	_marks = kept
	multimesh.visible_instance_count = shown
