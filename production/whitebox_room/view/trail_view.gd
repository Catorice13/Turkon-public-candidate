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
const WATER := Color(0.86, 0.98, 0.97)
const WET := Color(0.86, 0.95, 1.0, 0.72)
const LIFE := 0.20
const SAUCE_LIFE := 0.34
const FILL := 9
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
	_samples = _samples.filter(func(s: Sample) -> bool: return _age - s.born < s.life)
	if _arrow != null and _age - _arrow.born >= SAUCE_LIFE:
		_arrow = null
	_mesh.clear_surfaces()
	var strips := _strips()
	if strips.is_empty() and _arrow == null:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if _arrow != null:
		_draw_arrow()
	for pair: Array in strips:
		_draw_strip(pair[0], pair[1])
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


## 相邻两格组成一片。两段攻击之间不连。
func _strips() -> Array[Array]:
	var out: Array[Array] = []
	for i in range(1, _samples.size()):
		if _samples[i - 1].stroke == _samples[i].stroke:
			out.append([_samples[i - 1], _samples[i]])
	return out


func _draw_strip(a: Sample, b: Sample) -> void:
	# 绕身体转过去补出中间的弧，边缘才不会有折角。
	var middle := weapon.fighter.global_position
	for n in FILL:
		var u := float(n) / FILL
		var v := float(n + 1) / FILL
		var fresh_a := _fade(a, b, u)
		var fresh_b := _fade(a, b, v)
		var root_a := _around(middle, a.root, b.root, u)
		var root_b := _around(middle, a.root, b.root, v)
		var tip_a := _around(middle, a.tip, b.tip, u)
		var tip_b := _around(middle, a.tip, b.tip, v)
		if a.pivot.is_finite() and b.pivot.is_finite():
			root_a = _over(a, b, a.root, b.root, u)
			root_b = _over(a, b, a.root, b.root, v)
			tip_a = _over(a, b, a.tip, b.tip, u)
			tip_b = _over(a, b, a.tip, b.tip, v)
		var rim_a := root_a.lerp(tip_a, 0.84)
		var rim_b := root_b.lerp(tip_b, 0.84)
		var x := lerpf(a.along, b.along, u)
		var y := lerpf(a.along, b.along, v)
		var old_a := Vector2(b.paint, 1.0 - fresh_a)
		var old_b := Vector2(b.paint, 1.0 - fresh_b)
		var dim_a := pow(fresh_a, 1.4)
		var dim_b := pow(fresh_b, 1.4)
		var corners := [[root_a, 0.0, x, 0.0, old_a], [rim_a, dim_a * 0.32, x, 0.84, old_a], [rim_b, dim_b * 0.32, y, 0.84, old_b], [root_b, 0.0, y, 0.0, old_b], [tip_a, dim_a, x, 1.0, old_a], [tip_b, dim_b, y, 1.0, old_b]]
		for k: int in [0, 1, 2, 0, 2, 3, 1, 4, 5, 1, 5, 2]:
			var c: Array = corners[k]
			_point(c[0], Color(b.tint, 0.9 * c[1]), Vector2(c[2], c[3]), c[4])
		if b.crest <= 0.0:
			continue
		# 镜头是斜着看下来的，平铺的一笔会显得很薄。沿锋口立起一圈往外翻的酱，下面再挂一截。
		var out_a := (tip_a - middle).slide(Vector3.UP).normalized()
		var out_b := (tip_b - middle).slide(Vector3.UP).normalized()
		var top_a := tip_a + out_a * 0.55 * b.crest + Vector3.UP * b.crest * _splash(x)
		var top_b := tip_b + out_b * 0.55 * b.crest + Vector3.UP * b.crest * _splash(y)
		var low_a := tip_a - out_a * 0.10 + Vector3.DOWN * 0.42 * b.crest * _splash(x + 1.7)
		var low_b := tip_b - out_b * 0.10 + Vector3.DOWN * 0.42 * b.crest * _splash(y + 1.7)
		var shade := Color(b.tint.darkened(0.30), 1.0)
		for corner: Array in [[tip_a, x, 1.0, old_a, b.tint], [top_a, x, 0.12, old_a, b.tint], [top_b, y, 0.12, old_b, b.tint], [tip_a, x, 1.0, old_a, b.tint], [top_b, y, 0.12, old_b, b.tint], [tip_b, y, 1.0, old_b, b.tint],
				[tip_a, x, 1.0, old_a, shade], [low_b, y, 0.10, old_b, shade], [low_a, x, 0.10, old_a, shade], [tip_a, x, 1.0, old_a, shade], [tip_b, y, 1.0, old_b, shade], [low_b, y, 0.10, old_b, shade]]:
			_point(corner[0], corner[4], Vector2(corner[1], corner[2]), corner[3])


## 沿着笔画走，溅起的高低起伏。
static func _splash(x: float) -> float:
	return 0.56 + 0.26 * sin(x * 2.9) + 0.18 * sin(x * 5.3 + 1.0)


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


## 1 是刚画下，0 是该消失了。
func _fade(a: Sample, b: Sample, t: float) -> float:
	return clampf(1.0 - (_age - lerpf(a.born, b.born, t)) / b.life, 0.0, 1.0)


## 竖着抡：绕身体中心在空间里转过去。
static func _over(a: Sample, b: Sample, from: Vector3, to: Vector3, t: float) -> Vector3:
	var one := from - a.pivot
	var two := to - b.pivot
	if one.length() < 0.05 or two.length() < 0.05 or one.normalized().dot(two.normalized()) < -0.95:
		return from.lerp(to, t)
	return a.pivot.lerp(b.pivot, t) + one.normalized().slerp(two.normalized(), t) * lerpf(one.length(), two.length(), t)


static func _around(middle: Vector3, a: Vector3, b: Vector3, t: float) -> Vector3:
	var from := (a - middle) * Vector3(1, 0, 1)
	var to := (b - middle) * Vector3(1, 0, 1)
	if from.length() < 0.05 or to.length() < 0.05:
		return a.lerp(b, t)
	var flat := from.normalized().rotated(Vector3.UP, from.signed_angle_to(to, Vector3.UP) * t) * lerpf(from.length(), to.length(), t)
	return Vector3(middle.x + flat.x, lerpf(a.y, b.y, t), middle.z + flat.z)
