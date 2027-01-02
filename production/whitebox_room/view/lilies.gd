extends Node3D
## 水上开的并蒂花，全场一份。哪里是水、水面多高、什么颜色由登记的水体说（见 pond.gd），这里只管怎么长、怎么开、怎么化掉。
## 一次备好最多 STEMS 枝，合成三批画；不够时顶掉最早的。位置用自己的随机数，不碰规则的。
## 花不高过膝盖；玩家、敌人脚边和正要出招的地方，花自己缩小变淡。

const Battle = preload("res://combat/battle.gd")
const Foe = preload("res://combat/foe.gd")
const Pond = preload("pond.gd")
const Petals = preload("twin/petals.gd")
const LILY = preload("twin/lily.gdshader")
const STEM = preload("twin/stem.gdshader")
const MOTES = preload("twin/motes.gdshader")

const STEMS := 120
const LIFE := 3.6
## 最晚的一朵多久以后连光点也没了。
const LAST := LIFE + 1.1 + 0.9
## 离水边至少多远才长，和离人多远。
const SHORE := 0.35
const APART := 0.85
const YIELDS := 24
## 不管浪走多远，只在这么近的水面上开，再远画面也看不见。
const FIELD := 12.5

class Bed:
	var at := Vector3.ZERO
	var dyes: Array[Color] = []
	## 每枝：[第几个位子, 离正中多远]。
	var stems: Array[Vector2] = []
	## 两朵各开到第几枝了。stems 由近到远排。
	var done := [0, 0]

## 开一朵就叫一声 (声音名, 哪里)，由 room.gd 接到声音上。
var heard := Callable()
var _heads := MultiMesh.new()
var _stems := MultiMesh.new()
var _motes := MultiMesh.new()
var _paints: Array[ShaderMaterial] = []
var _nodes: Array[MultiMeshInstance3D] = []
var _rng := RandomNumberGenerator.new()
var _now := 1.0
var _until := 0.0
var _next := 0
var _beds := {}
var _count := 0
## 每枝：位置、朝向、大小、每枝不同的一个数、属于哪片水。
var _at := PackedVector3Array()
var _shape: Array[Vector3] = []
var _body: Array = []
var _yields := PackedVector4Array()
## 敌人 → 现在让开几成。
var _wary := {}


func _init() -> void:
	name = "Lilies"
	_at.resize(STEMS)
	_shape.resize(STEMS)
	_body.resize(STEMS)
	_yields.resize(YIELDS)
	_lay(_stems, _branch(), STEM, STEMS, 1)
	_lay(_heads, Petals.lily(), LILY, STEMS * 2, 2)
	_lay(_motes, _sparks(), MOTES, STEMS * 2, 3)


func _enter_tree() -> void:
	Pond.garden = self


func _exit_tree() -> void:
	if Pond.garden == self:
		Pond.garden = null


func _lay(many: MultiMesh, mesh: Mesh, shader: Shader, count: int, order: int) -> void:
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = count
	# 位置由着色器算，不为裁剪反复重算范围。
	many.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800))
	_wipe(many)
	var paint := ShaderMaterial.new()
	paint.shader = shader
	paint.render_priority = order
	paint.set_shader_parameter("life", LIFE)
	_paints.append(paint)
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	_nodes.append(node)


static func _wipe(many: MultiMesh) -> void:
	for i in many.instance_count:
		many.set_instance_transform(i, Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO))


## 一枝：贴水的一片，加两根梗。UV2 的 y 分清是哪种，x 是往哪边。
static func _branch() -> ArrayMesh:
	var uvs := PackedVector2Array([Vector2(0, -1), Vector2(1, -1), Vector2(1, 1), Vector2(0, 1)])
	var ids := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	var index := PackedInt32Array([0, 1, 2, 0, 2, 3])
	for side: float in [1.0, -1.0]:
		for i in 6:
			for v: float in [-1.0, 1.0]:
				uvs.append(Vector2(i / 5.0, v))
				ids.append(Vector2(side, 1.0))
			if i < 5:
				var at := uvs.size() - 2
				index.append_array([at, at + 1, at + 2, at + 1, at + 3, at + 2])
	return _flat(uvs, ids, index)


## 每朵七粒光点，每粒一个小方片。
static func _sparks() -> ArrayMesh:
	var uvs := PackedVector2Array()
	var ids := PackedVector2Array()
	var index := PackedInt32Array()
	for k in 7:
		var at := uvs.size()
		uvs.append_array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)])
		for i in 4:
			ids.append(Vector2(k, 0))
		index.append_array([at, at + 1, at + 2, at, at + 2, at + 3])
	return _flat(uvs, ids, index)


static func _flat(uvs: PackedVector2Array, ids: PackedVector2Array, index: PackedInt32Array) -> ArrayMesh:
	var points := PackedVector3Array()
	for uv in uvs:
		points.append(Vector3(uv.x, 0, uv.y))
	var ups := PackedVector3Array()
	ups.resize(points.size())
	ups.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = ups
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = ids
	arrays[Mesh.ARRAY_INDEX] = index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


# --- 种 -----------------------------------------------------------------

## 成丛地挑位置：每丛一枝大的，旁边挨着两三枝小的。share 是这一片最多占多少位子。
func sow(spot: Vector3, reach: float, dyes: Array[Color], seed_value: int, share := 1.0) -> int:
	_rng.seed = hash([seed_value, 4117])
	var wide := minf(reach, FIELD)
	var most := maxi(roundi(STEMS * 0.8 * share), 8)
	var found: Array[Array] = []
	var clumps: Array[Vector3] = []
	for i in 260:
		if found.size() >= most:
			break
		# 从里往外一圈圈撒，近处远处疏密差不多。
		var far := lerpf(1.7, wide, sqrt(_rng.randf()))
		var middle := spot + Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * far
		if clumps.any(func(other: Vector3) -> bool: return other.distance_to(middle) < 1.75):
			continue
		var body: Pond.Body = Pond.at(middle)
		if body == null or body.depth_at(middle) < minf(SHORE, 0.02 if not body.deep else SHORE):
			continue
		clumps.append(middle)
		var turn := _rng.randf() * TAU
		for k in _rng.randi_range(2, 4):
			var at := middle
			if k > 0:
				at += Vector3.RIGHT.rotated(Vector3.UP, turn + k * 2.2 + _rng.randf() * 0.5) * _rng.randf_range(0.50, 0.85)
				if Pond.at(at) != body:
					continue
			var size := (_rng.randf_range(0.38, 0.47) if k == 0 else _rng.randf_range(0.19, 0.30)) * (1.0 if body.deep else 0.82)
			found.append([Vector3(at.x, body.level, at.z), size, body])
	if found.is_empty():
		return 0
	var bed := Bed.new()
	bed.at = spot
	bed.dyes = dyes
	for row in found:
		bed.stems.append(Vector2(_plant(row[0], row[1], row[2]), Vector2(row[0].x - spot.x, row[0].z - spot.z).length()))
	bed.stems.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	_count += 1
	_beds[_count] = bed
	return _count


func _plant(at: Vector3, size: float, body: RefCounted) -> int:
	var i := _next
	_next = (_next + 1) % STEMS
	_forget(i)
	_at[i] = at
	_shape[i] = Vector3(_rng.randf() * TAU, size, _rng.randf())
	_body[i] = body
	return i


## 这个位子让给别的枝：还在等着开的那片里把它划掉。
func _forget(i: int) -> void:
	for bed: Bed in _beds.values():
		for k in bed.stems.size():
			if int(bed.stems[k].x) == i:
				bed.stems[k].x = -1.0
	_clear(i)


func _clear(i: int) -> void:
	var none := Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
	_stems.set_instance_transform(i, none)
	for side in 2:
		_heads.set_instance_transform(i * 2 + side, none)
		_motes.set_instance_transform(i * 2 + side, none)
	_body[i] = null


func sweep(number: int, side: int, radius: float) -> void:
	var bed: Bed = _beds.get(number)
	if bed == null:
		return
	while bed.done[side] < bed.stems.size() and bed.stems[bed.done[side]].y <= radius:
		var i := int(bed.stems[bed.done[side]].x)
		bed.done[side] += 1
		if i >= 0:
			_open(i, side, bed.dyes[side], bed.done[1 - side] < bed.done[side])
	if bed.done[0] >= bed.stems.size() and bed.done[1] >= bed.stems.size():
		_beds.erase(number)


func bloom(spot: Vector3, dyes: Array[Color], size := 1.0) -> bool:
	var body: Pond.Body = Pond.at(spot)
	if body == null:
		return false
	var i := _plant(Vector3(spot.x, body.level, spot.z), 0.42 * size, body)
	for side in 2:
		_open(i, side, dyes[side], side == 0)
	return true


## first：这一枝上先开的那朵，梗跟着它长出来。
func _open(i: int, side: int, dye: Color, first: bool) -> void:
	var shape := _shape[i]
	var yaw := shape.x + PI * side
	# 朝向、大小和时刻借变换的前两列带过去，着色器再拆开。自定义数据只有半精度，存不住时刻。
	var packed := Transform3D(Vector3(yaw, shape.y * (1.0 if side == 0 else 0.9), fposmod(shape.z + 0.37 * side, 1.0)), Vector3(_now, 0, 0), Vector3.ZERO, _at[i])
	# 同一枝两朵的梗要一样高，数里决定高矮的那部分得相同。
	packed.basis.x.z = shape.z
	var ink := dye.srgb_to_linear()
	for many: MultiMesh in [_heads, _motes]:
		many.set_instance_transform(i * 2 + side, packed)
		many.set_instance_custom_data(i * 2 + side, ink)
	if first:
		_stems.set_instance_transform(i, Transform3D(Vector3(shape.x, shape.y, shape.z), Vector3(_now, 0, 0), Vector3.ZERO, _at[i]))
		_stems.set_instance_custom_data(i, _body[i].tint.srgb_to_linear())
	_until = maxf(_until, _now + LAST)
	if first and heard.is_valid():
		heard.call(&"lily_open", _at[i])
	if side == 0 or shape.y > 0.35:
		Pond.splash(_at[i], shape.y * 0.55)


## 那片水没了，长在上面的花一起收走。
func uproot(body: RefCounted) -> void:
	for i in STEMS:
		if _body[i] == body:
			_forget(i)


# --- 每步 ---------------------------------------------------------------

func present(battle: Battle, delta: float) -> void:
	for e: Dictionary in battle.events:
		if e.kind == &"restarted":
			rest()
	var on := _until > _now
	for node in _nodes:
		node.visible = on
	if not on:
		_wary.clear()
		return
	_now += delta
	_give_way(battle, delta)
	for paint in _paints:
		paint.set_shader_parameter("now", _now)
		paint.set_shader_parameter("clear_of", _yields)


## 谁的脚边、哪一招的范围要让出来。
func _give_way(battle: Battle, delta: float) -> void:
	_yields.fill(Vector4.ZERO)
	var used := 0
	for fighter in battle.fighters:
		_yields[used] = Vector4(fighter.global_position.x, fighter.global_position.z, 0.75, 0.9)
		used += 1
	var wary := {}
	for foe in battle.foes:
		if used >= YIELDS:
			break
		var run := foe.run
		var far := foe.def.radius + 0.55
		var striking := foe.alive() and foe.state == Foe.State.ATTACK and run != null and not run.def.strikes.is_empty()
		var was: Vector2 = _wary.get(foe, Vector2(0, far))
		if striking:
			for strike: Resource in run.def.strikes:
				far = maxf(far, minf(strike.reach + foe.def.radius + 0.3, 5.5))
			was.y = far
		was.x = move_toward(was.x, 1.0 if striking else 0.0, delta * (7.0 if striking else 2.2))
		wary[foe] = was
		var at := foe.global_position
		_yields[used] = Vector4(at.x, at.z, lerpf(foe.def.radius + 0.55, was.y, was.x), lerpf(0.55, 1.0, was.x))
		used += 1
	_wary = wary


## 预热用：四枝都开着。
func show_off(at: Vector3) -> void:
	_rng.seed = 5
	var body := Pond.Body.new(self)
	for k in 2:
		var i := _plant(at + Vector3(0.5 * k, 0.02, 0.2), 0.3, body)
		for side in 2:
			_open(i, side, Color("ff9fc0") if side == 0 else Color("8fc4ff"), side == 0)
	# 一枝正开，一枝正化掉，三种材质都真的画到。
	for paint in _paints:
		paint.set_shader_parameter("now", _now + 3.4)
		paint.set_shader_parameter("clear_of", _yields)
	for node in _nodes:
		node.show()


func rest() -> void:
	_beds.clear()
	_wary.clear()
	_until = 0.0
	for i in STEMS:
		_body[i] = null
	for many: MultiMesh in [_heads, _stems, _motes]:
		_wipe(many)
	for node in _nodes:
		node.hide()
