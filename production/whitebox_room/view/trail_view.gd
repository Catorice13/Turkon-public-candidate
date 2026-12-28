extends MeshInstance3D
## 挥砍留下的痕迹和甩出的水滴。弧线取自武器真实轨迹。
## 平时是一层薄水幕。武器装了酱以后带一点酱色；被酱换掉的那一段整笔都是酱。

const WeaponView = preload("res://players/look/weapon_view.gd")
const WeaponPath = preload("res://combat/weapon_path.gd")
const StrikeDef = preload("res://combat/data/strike_def.gd")
const AttackRun = preload("res://combat/attack_run.gd")
const SeasoningDef = preload("res://combat/data/seasoning_def.gd")
const SauceShots = preload("sauce_shots.gd")
const BRUSH = preload("brush.gdshader")
const STROKE = preload("stroke.gdshader")
const WATER := Color(0.86, 0.98, 0.97)
const WET := Color(0.86, 0.95, 1.0, 0.72)
const LIFE := 0.20
const SAUCE_LIFE := 0.34
const FILL := 9
const BATCH := 24 # 60 Hz * 0.34 s fits in one upload.
const STRIDE := 6
## 没被换掉的段染上多少酱色；收尾段带着所有酱，更浓一些。
const HINT := 0.30
const PEAK_HINT := 0.62


## 挥出去的一格：根、尖、画下的时刻、属于哪次打击、沿笔画走了多远。
class Sample:
	extends RefCounted
	var root := Vector3.ZERO
	var tip := Vector3.ZERO
	var born := 0.0
	var stroke := 0
	var along := 0.0
	var tint := WATER
	## 酱的浓度，0 是水。
	var paint := 0.0
	var life := LIFE
	## 锋口外面溅起来多高，越重的招越高。
	var crest := 0.0
	## 竖着抡时绕着转的中心，平着扫时没有。
	var pivot := Vector3.INF


## 箭头突刺留在空中的箭头。
class Arrow:
	extends RefCounted
	var from := Vector3.ZERO
	var way := Vector3.FORWARD
	var reach := 0.0
	var born := 0.0
	var strike: StrikeDef
	var sauce: SeasoningDef


var weapon: WeaponView
var _mesh := ImmediateMesh.new()
static var _strip_mesh: ArrayMesh
var _batches: Array[MultiMeshInstance3D] = []
var _spans := PackedVector4Array()
var _samples: Array[Sample] = []
var _arrow: Arrow
var _age := 0.0
var _drops := GPUParticles3D.new()
var _flow := ParticleProcessMaterial.new()
var _drop_paint := StandardMaterial3D.new()
var _last_tip := Vector3.ZERO
var _run_id := 0
var _tint := WATER
var _paint := 0.0


func setup(view: WeaponView) -> void:
	weapon = view
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = ShaderMaterial.new()
	material_override.shader = BRUSH
	if _strip_mesh == null:
		_strip_mesh = _make_strip()
	_spans.resize(BATCH * STRIDE)
	_add_batch()
	_flow.direction = Vector3.UP
	_flow.spread = 28.0
	_flow.initial_velocity_min = 1.6
	_flow.initial_velocity_max = 4.2
	_flow.gravity = Vector3(0, -7.5, 0)
	_flow.scale_min = 0.45
	_flow.scale_max = 1.3
	_flow.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_flow.emission_sphere_radius = 0.16
	_drops.process_material = _flow
	var drop := SphereMesh.new()
	drop.radius = 0.016
	drop.height = 0.046
	drop.radial_segments = 6
	drop.rings = 4
	_drop_paint.albedo_color = WET
	_drop_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_drop_paint.roughness = 0.05
	_drop_paint.emission_enabled = true
	_drop_paint.emission = Color(0.5, 0.62, 0.68)
	drop.material = _drop_paint
	_drops.draw_pass_1 = drop
	_drops.amount = 70
	_drops.lifetime = 0.5
	_drops.local_coords = false
	_drops.emitting = false
	_drops.visibility_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 5, 8))
	add_child(_drops)


## 预热用：画一小片水幕，甩几滴水。
func show_off() -> void:
	_drops.global_position = weapon.tip
	_drops.emitting = true
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector3 in [Vector3.ZERO, Vector3.RIGHT * 0.3, Vector3.UP * 0.3]:
		_point(weapon.tip + corner, Color(WATER, 0.9), Vector2(corner.x, 0.8), Vector2(0.5, 0.0))
	_mesh.surface_end()
	var a := Sample.new()
	a.root = weapon.tip
	a.tip = a.root + Vector3.RIGHT * 0.3
	var b := Sample.new()
	b.root = a.root + Vector3.UP * 0.3
	b.tip = a.tip + Vector3.UP * 0.3
	b.along = 0.3
	_pack(0, a, b, weapon.fighter.global_position)
	_upload(0, 1, weapon.fighter.global_position, weapon.fighter.global_position.distance_to(a.root) + 1.0)


func present(delta: float) -> void:
	_age += delta
	var motion := weapon.tip - _last_tip
	_last_tip = weapon.tip
	var run := weapon.fighter.run
	if run != null and run.id != _run_id:
		_run_id = run.id
		_dip(run)
	if weapon.striking:
		_record(run, motion)
	_drops.emitting = weapon.striking
	for i in range(_samples.size() - 1, -1, -1):
		if _age - _samples[i].born >= _samples[i].life:
			_samples.remove_at(i)
	if _arrow != null and _age - _arrow.born >= SAUCE_LIFE:
		_arrow = null
	_present_strips()
	if _mesh.get_surface_count() > 0:
		_mesh.clear_surfaces()
	if _arrow != null:
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		_draw_arrow()
		_mesh.surface_end()


## 新的一次出手：决定这一笔蘸的是什么颜色。
func _dip(run: AttackRun) -> void:
	_tint = WATER
	_paint = 0.0
	# 水滴用的是普通材质，要用没换算过的本色。
	var drop := WATER
	if run.sauce != null:
		drop = run.sauce.color
		_tint = SauceShots.ink(drop)
		_paint = 1.0
	else:
		var mixed := Vector3.ZERO
		var count := 0
		for sauce in weapon.fighter.weapon.sauces:
			if sauce != null:
				mixed += Vector3(sauce.color.r, sauce.color.g, sauce.color.b)
				count += 1
		if count > 0:
			mixed /= count
			var peak := run.deed != null and run.deed.peak
			var share := PEAK_HINT if peak else HINT
			drop = WATER.lerp(Color(mixed.x, mixed.y, mixed.z), share)
			_tint = WATER.lerp(SauceShots.ink(Color(mixed.x, mixed.y, mixed.z)), share)
			_paint = 0.5 if peak else 0.0
	_drop_paint.albedo_color = WET if drop == WATER else Color(drop, 0.95)
	_drop_paint.emission = Color(0.5, 0.62, 0.68) if drop == WATER else drop * 0.35
	_flow.scale_max = lerpf(1.3, 3.2, _paint)
	_flow.initial_velocity_max = lerpf(4.2, 5.4, _paint)


func _record(run: AttackRun, motion: Vector3) -> void:
	_drops.global_position = weapon.tip
	if motion.length() > 0.02:
		_flow.direction = (motion.normalized() + Vector3.UP * 0.5).normalized()
	var index := weapon.current_strike()
	var strike := run.def.strikes[index]
	if strike.shape == StrikeDef.Shape.LINE and strike.head_length > 0.0:
		_arrow = Arrow.new()
		_arrow.strike = strike
		_arrow.sauce = run.sauce
		_arrow.way = weapon.fighter.facing
		_arrow.from = Vector3(weapon.fighter.global_position.x, weapon.tip.y - 0.08, weapon.fighter.global_position.z) + _arrow.way * strike.forward_offset
		_arrow.reach = WeaponPath.extent(strike, WeaponPath.phase(strike, run.clock))
		_arrow.born = _age
		return
	var sample := Sample.new()
	sample.stroke = run.id * 16 + index
	sample.tip = weapon.tip
	sample.root = weapon.hub.lerp(weapon.tip, 0.42)
	if _paint > 0.0:
		# 整笔酱往扫过的里侧铺，锋口仍停在武器尖上。
		var middle := weapon.fighter.global_position
		sample.root = weapon.hub.lerp(Vector3(middle.x, weapon.hub.y, middle.z), 0.45 * _paint)
	sample.born = _age
	if weapon.upright:
		sample.pivot = weapon.pivot
	sample.tint = _tint
	sample.paint = _paint
	sample.life = lerpf(LIFE, SAUCE_LIFE, _paint)
	sample.crest = clampf(strike.damage / 20.0, 0.2, 1.0) * 0.62 if _paint >= 1.0 else 0.0
	var last: Sample = _samples.back() if not _samples.is_empty() else null
	if last != null and last.stroke == sample.stroke:
		sample.along = last.along + last.tip.distance_to(sample.tip)
	_samples.append(sample)


## 顶点只存弧上进度和行号。前三行是水幕，另两对是向上翻和向下挂的酱。
static func _make_strip() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for n in FILL + 1:
		for row in 7:
			vertices.append(Vector3(float(n) / FILL, row, 0))
		if n < FILL:
			for i: int in [0,1,8, 0,8,7, 1,2,9, 1,9,8, 3,4,11, 3,11,10, 5,13,6, 5,12,13]:
				indices.append(n * 7 + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var strip := ArrayMesh.new()
	strip.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return strip


func _add_batch() -> void:
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.mesh = _strip_mesh
	batch.multimesh.instance_count = BATCH
	for i in BATCH:
		batch.multimesh.set_instance_transform(i, Transform3D.IDENTITY)
	batch.material_override = ShaderMaterial.new()
	batch.material_override.shader = STROKE
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.hide()
	add_child(batch)
	_batches.append(batch)


## 相邻两格组成一片。两段攻击之间不连。高于 60 Hz 的采样也不截掉旧笔画。
func _present_strips() -> void:
	var middle := weapon.fighter.global_position
	var used := 0
	var count := 0
	var radius_sq := 0.0
	for i in _samples.size():
		var b := _samples[i]
		radius_sq = maxf(radius_sq, maxf(middle.distance_squared_to(b.root), middle.distance_squared_to(b.tip)))
		if i == 0 or _samples[i - 1].stroke != b.stroke:
			continue
		_pack(count, _samples[i - 1], b, middle)
		count += 1
		if count == BATCH:
			_upload(used, count, middle, sqrt(radius_sq) + 1.0)
			used += 1
			count = 0
	if count > 0:
		_upload(used, count, middle, sqrt(radius_sq) + 1.0)
		used += 1
	for i in range(used, _batches.size()):
		_batches[i].hide()


func _pack(index: int, a: Sample, b: Sample, middle: Vector3) -> void:
	var i := index * STRIDE
	var flat := Vector3(1, 0, 1)
	var root_turn := ((a.root - middle) * flat).signed_angle_to((b.root - middle) * flat, Vector3.UP)
	var tip_turn := ((a.tip - middle) * flat).signed_angle_to((b.tip - middle) * flat, Vector3.UP)
	_spans[i] = Vector4(a.root.x, a.root.y, a.root.z, root_turn)
	_spans[i + 1] = Vector4(b.root.x, b.root.y, b.root.z, a.along)
	_spans[i + 2] = Vector4(a.tip.x, a.tip.y, a.tip.z, tip_turn)
	_spans[i + 3] = Vector4(b.tip.x, b.tip.y, b.tip.z, b.along)
	_spans[i + 4] = Vector4(b.tint.r, b.tint.g, b.tint.b, b.paint)
	_spans[i + 5] = Vector4((_age - a.born) / b.life, (_age - b.born) / b.life, b.crest, 0)
	if a.pivot.is_finite() and b.pivot.is_finite():
		# 竖抡用不上两个平扫转角，借来放中心；最后一格是中心的高度，0 表示平扫。
		var center := a.pivot.lerp(b.pivot, 0.5)
		_spans[i].w = center.x
		_spans[i + 2].w = center.z
		_spans[i + 5].w = center.y


func _upload(index: int, count: int, middle: Vector3, radius: float) -> void:
	if index == _batches.size():
		_add_batch()
	var batch := _batches[index]
	batch.multimesh.visible_instance_count = count
	batch.custom_aabb = AABB(middle - Vector3.ONE * radius, Vector3.ONE * (radius * 2.0))
	batch.material_override.set_shader_parameter("pivot", middle)
	batch.material_override.set_shader_parameter("spans", _spans)
	batch.show()


## 锐角箭头：中间一道脊，两面一明一暗，外面一圈深色的边，后面拖一截箭杆。形状和判定用同一组尺寸。
func _draw_arrow() -> void:
	var a := _arrow
	var s := a.strike
	var old := clampf((_age - a.born) / SAUCE_LIFE, 0.0, 1.0)
	var side := a.way.cross(Vector3.UP)
	var tint := SauceShots.ink(a.sauce.color) if a.sauce != null else WATER
	var tip := a.from + a.way * a.reach
	# 刚刺出去时还没有整个箭头那么长，先按比例缩小，两翼不会伸到人背后。
	var grown := clampf((a.reach - 0.5) / s.head_length, 0.15, 1.0)
	var barb := a.from + a.way * (a.reach - s.head_length * grown)
	var neck := a.from + a.way * (a.reach - s.head_length * 0.74 * grown)
	var start := a.from + a.way * minf(0.7, a.reach * 0.3)
	var wide := side * s.head_width * 0.5 * grown
	var thin := side * s.width * 0.42
	var ridge := Vector3.UP * 0.24
	# 箭头先保持实心，后半段才散开。
	var wet := Vector2(1.0, old * old * 0.85)
	var dry := Vector2(1.0, 0.35 + old * 0.65)
	var dark := tint.darkened(0.78)
	var light := tint.lightened(0.10)
	var shade := tint.darkened(0.42)
	# 深色的底比面大一圈，露出来的就是描边。
	var rim := Vector3.DOWN * 0.05
	var faces := [
		[tip + a.way * 0.16 + rim, barb - wide * 1.2 - a.way * 0.12 + rim, neck - a.way * 0.08 + rim, dark, wet],
		[tip + a.way * 0.16 + rim, neck - a.way * 0.08 + rim, barb + wide * 1.2 - a.way * 0.12 + rim, dark, wet],
		[neck - thin * 1.4 + rim, neck + thin * 1.4 + rim, start + rim, dark, dry],
		[neck + ridge * 0.5 - thin, neck + ridge * 0.5 + thin, start + ridge * 0.3, tint, dry],
		[tip, barb - wide, neck + ridge, light, wet],
		[tip, neck + ridge, barb + wide, shade, wet],
	]
	for face: Array in faces:
		for k in 3:
			# 箭头是一整块，不走笔毛起笔的收尖。
			_point(face[k], Color(face[3], 1.0), Vector2(1.0 + a.from.distance_to(face[k]), 0.95), face[4])


func _point(at: Vector3, color: Color, uv: Vector2, state: Vector2) -> void:
	_mesh.surface_set_color(color)
	_mesh.surface_set_uv(uv)
	_mesh.surface_set_uv2(state)
	_mesh.surface_add_vertex(at)
