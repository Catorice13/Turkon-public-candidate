extends Node3D
## 撒出去的芝麻：青团碗和小青团共用，小青团的小一号。每枚规则弹画一小撮：一粒大的黑芝麻就在判定的位置上，
## 旁边跟着白的和小粒的，一路翻滚，从碗沿的高度拱出去落到地上，后面拖一道淡影。
## 飞完没打中人的，在地上弹一下没了；脚下是镜面水时直接沉下去，溅起两三滴水、荡开一小圈。碗歪过来时，还看得见芝麻从沿口往外倒。

const Models = preload("models.gd")
const Toss = preload("toss.gd")
const Pond = preload("pond.gd")

const MOST := 640
const DARK := Color("2f2823")
const PALE := Color("efe3c6")
## 每一撮：[往旁边、往前、往上偏多少（按判定半径算）, 多大, 是不是白的]。第一粒就是判定。
const PINCH := [[Vector3.ZERO, 1.0, false], [Vector3(1.0, -0.9, 0.5), 0.82, true], [Vector3(-1.1, -0.3, -0.3), 0.55, true], [Vector3(0.4, 1.3, 0.2), 0.5, false]]
## 拖影多长，单位米。
const TAIL := 0.55
## 撒出去的前几步开始往外倒，撒完再漏几步。
const POUR := Vector2i(7, 3)

var chips := Toss.new(grain(), 260, {"pale": PALE, "dark": DARK, "gravity": 12.0, "bounce": 0.38, "spin": 17.0, "roughness": 0.4})

## 弹丸编号 → 那一撮里最大的一粒画在哪。
var spots := {}
## 芝麻落水溅起的水珠，有镜面水的房间才建。
var spray: Toss

var _grains := MultiMesh.new()
var _tails := MultiMesh.new()
## 弹丸编号 → 从多高撒出来的。
var _from := {}
var _seen := 0

static var _seed: ArrayMesh


func _init() -> void:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.36
	_lay(_grains, grain(), paint, MOST)
	var smear := StandardMaterial3D.new()
	smear.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smear.cull_mode = BaseMaterial3D.CULL_DISABLED
	smear.vertex_color_use_as_albedo = true
	smear.vertex_color_is_srgb = true
	_lay(_tails, _streak(), smear, MOST / 2)
	add_child(chips)


func _lay(many: MultiMesh, mesh: Mesh, paint: Material, count: int) -> void:
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = mesh
	many.instance_count = count
	many.visible_instance_count = 0
	many.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800))
	var node := MultiMeshInstance3D.new()
	node.top_level = true
	node.multimesh = many
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## 一粒芝麻：扁的水滴形，一头尖，长 2、宽 1.1、厚 0.7，沿 Z。
static func grain() -> ArrayMesh:
	if _seed != null:
		return _seed
	const AROUND := 8
	const ROWS := [[-1.0, 0.0], [-0.72, 0.62], [-0.2, 1.0], [0.35, 0.72], [0.8, 0.26], [1.0, 0.0]]
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var index := PackedInt32Array()
	for row: Array in ROWS:
		for k in AROUND:
			var turn := TAU * k / AROUND
			points.append(Vector3(cos(turn) * 0.55 * row[1], sin(turn) * 0.35 * row[1], row[0]))
			normals.append(Vector3(cos(turn) / 0.55, sin(turn) / 0.35, row[0] * 1.2).normalized())
	for i in ROWS.size() - 1:
		for k in AROUND:
			var a := i * AROUND + k
			var b := i * AROUND + (k + 1) % AROUND
			index.append_array([a, a + AROUND, b, b, a + AROUND, b + AROUND])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	_seed = ArrayMesh.new()
	_seed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _seed


## 拖影：头宽尾尖的两片，头在原点，往 +Z 拖 1 米，越往后越淡。
static func _streak() -> ArrayMesh:
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	for side: Vector3 in [Vector3.RIGHT, Vector3.UP]:
		points.append_array([side, -side, Vector3.BACK])
		colors.append_array([Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.0)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


func show_off(at: Vector3) -> void:
	_put(_grains, 0, Transform3D(Basis.from_scale(Vector3.ONE * 0.15), at + Vector3.UP * 0.6), DARK)
	_grains.visible_instance_count = 1
	_put(_tails, 0, Transform3D(Basis.from_scale(Vector3(0.05, 0.05, 0.5)), at + Vector3.UP * 0.6), DARK)
	_tails.visible_instance_count = 1
	chips.throw(at + Vector3.UP, Vector3.UP, 0.1, 9.0)
	chips.present(1.0 / 60.0)
	if Pond.here():
		_wet()
		spray.throw(at + Vector3.UP * 0.5, Vector3.UP, 0.04, 9.0)
		spray.present(1.0 / 60.0)


## 水珠，和落在水里就不再弹的芝麻。
func _wet() -> void:
	if spray != null:
		return
	spray = Toss.new(grain(), 200, {"pale": Color("eefafa"), "dark": Color("9dc3c9"), "gravity": 9.0, "stretch": 0.7, "roughness": 0.05, "glow": 0.12})
	add_child(spray)
	chips.material_override.set_shader_parameter("bounce", 0.0)


func rest() -> void:
	_from.clear()
	spots.clear()
	_grains.visible_instance_count = 0
	_tails.visible_instance_count = 0
	chips.rest()
	if spray != null:
		spray.rest()


## 沿口离地多高。
static func rim(foe: Node3D) -> float:
	return 0.2 + 0.55 * foe.def.radius


## 这一枚离地多高：从沿口拱出去，寿命走完时正好落地。ago 是几步以前。
func height(shot: RefCounted, ago := 0) -> float:
	var t: float = 1.0 - float(shot.life + ago) / shot.def.life_ticks
	var far: float = shot.def.speed * shot.def.life_ticks / 60.0
	return lerpf(_from.get(shot.id, 0.6), shot.def.radius * 0.6, t) + 4.0 * t * (1.0 - t) * clampf(far * 0.07, 0.15, 0.6)


func present(battle: Node, delta: float, low: Callable) -> void:
	var shown := 0
	var tails := 0
	var alive := {}
	for shot in battle.shots:
		if shot.def.look != &"sesame" or shown + PINCH.size() > MOST:
			continue
		alive[shot.id] = true
		if not _from.has(shot.id):
			_from[shot.id] = rim(shot.owner) if is_instance_valid(shot.owner) and "radius" in shot.owner.def else 0.6
		var age: int = shot.def.life_ticks - shot.life
		var floor_at: Vector3 = low.call(shot.at)
		var way: Vector3 = shot.flight.normalized()
		var side := way.cross(Vector3.UP)
		var up := height(shot)
		for i in PINCH.size():
			var bit: Array = PINCH[i]
			var off: Vector3 = bit[0] * shot.def.radius * minf(0.6 + age * 0.05, 1.6)
			var at := Vector3(shot.at.x, floor_at.y + maxf(up + off.z, 0.03), shot.at.z) + side * off.x + way * off.y
			var turn := Basis(Vector3(0.7, 0.35, 0.62).normalized().rotated(Vector3.UP, shot.id * 1.7 + i), age * (0.30 + 0.05 * i) + i * 2.0)
			_put(_grains, shown, Transform3D(turn.scaled(Vector3.ONE * shot.def.radius * 1.5 * bit[1]), at), PALE if bit[2] else DARK)
			shown += 1
			if i == 0:
				spots[shot.id] = at
			if i < 2:
				var long: float = TAIL * minf(age / 5.0, 1.0) * bit[1]
				var thick: float = shot.def.radius * 0.5 * bit[1]
				# 顺着走过的弧线往后拖，往下落时影子在上面。
				var rise := (up - height(shot, 1)) * 60.0
				var back: Vector3 = -(way * shot.flight.length() + Vector3.UP * rise).normalized()
				_put(_tails, tails, Transform3D(Basis(back.cross(Vector3.UP).normalized() * thick, Vector3.UP * thick, back * maxf(long, 0.01)), at), PALE if bit[2] else DARK)
				tails += 1
	for id: int in _from.keys():
		if not alive.has(id):
			_from.erase(id)
			spots.erase(id)
	_grains.visible_instance_count = shown
	_tails.visible_instance_count = tails
	for foe in battle.foes:
		_spill(foe, low)
	chips.present(delta)
	if spray != null:
		spray.present(delta)


## 歪过来的时候，芝麻从沿口往前倒。
func _spill(foe: Node3D, low: Callable) -> void:
	if foe.run == null or not foe.has_method("pouring"):
		return
	for strike in foe.run.def.strikes:
		var step: int = foe.run.clock - strike.open_tick
		if strike.fan == null or step < -POUR.x or step > POUR.y:
			continue
		var wide: float = foe.def.radius
		for i in 3 if wide > 0.5 else 1:
			_seen += 1
			var aside := (chips.odd(_seen) - 0.5) * wide * 1.3
			var at: Vector3 = foe.global_position + foe.facing * wide * 0.92 + foe.facing.cross(Vector3.UP) * aside
			var ground: Vector3 = low.call(at)
			var speed: Vector3 = foe.facing * (0.8 + 1.6 * chips.odd(_seen + 3)) + Vector3.UP * 0.7 * chips.odd(_seen + 6)
			if Pond.here():
				_wet()
				var fall := (speed.y + sqrt(speed.y * speed.y + 24.0 * rim(foe))) / 12.0
				Pond.splash(at + Vector3(speed.x, 0, speed.z) * fall, 0.07, fall)
			chips.throw(Vector3(at.x, ground.y + rim(foe), at.z), speed, strike.shot.radius * (0.8 + 0.4 * chips.odd(_seen + 8)), 0.7, 1.0 if _seen % 3 else 0.0, ground.y)


## 飞完了落在地上，弹一下没了；撞上墙的往回弹。
func land(shot: RefCounted, low: Callable) -> void:
	var floor_at: Vector3 = low.call(shot.at)
	if Pond.here() and shot.life <= 0:
		_plop(shot, floor_at)
		return
	var on: Vector3 = shot.flight * (0.24 if shot.life <= 0 else -0.16)
	for i in 3:
		_seen += 1
		var bit: Array = PINCH[i]
		var aside := (chips.odd(_seen) - 0.5) * 0.9
		chips.throw(Vector3(shot.at.x, floor_at.y + maxf(height(shot), 0.06), shot.at.z), on * (0.7 + 0.5 * chips.odd(_seen + 4)) + shot.flight.normalized().cross(Vector3.UP) * aside + Vector3.UP * (0.8 + 0.8 * chips.odd(_seen + 2)), shot.def.radius * 1.3 * bit[1], 0.55, 0.0 if bit[2] else 1.0, floor_at.y)


func _plop(shot: RefCounted, floor_at: Vector3) -> void:
	_wet()
	Pond.splash(shot.at, shot.def.radius * 1.3)
	for i in 3:
		_seen += 1
		var way := Vector3.RIGHT.rotated(Vector3.UP, _seen * 2.4)
		spray.throw(Vector3(shot.at.x, floor_at.y + 0.02, shot.at.z) + way * 0.04, way * 0.45 * spray.odd(_seen) + shot.flight * 0.05 + Vector3.UP * (1.1 + 0.9 * spray.odd(_seen + 2)), 0.028 * (0.7 + 0.6 * spray.odd(_seen + 4)), 0.5, spray.odd(_seen + 6), floor_at.y)


func _put(many: MultiMesh, i: int, at: Transform3D, color: Color) -> void:
	many.set_instance_transform(i, at)
	many.set_instance_color(i, color)
