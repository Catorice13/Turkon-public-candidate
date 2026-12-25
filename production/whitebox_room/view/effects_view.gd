extends Node3D
## 飞行物、命中火花、爆开、伤害数字与带人进房的光带。
## 全部循环使用：开局备好，命中时只改位置和内容，不新建模型和材质。

const Battle = preload("res://combat/battle.gd")
const Fighter = preload("res://combat/fighter.gd")
const Models = preload("models.gd")
const NumbersView = preload("numbers_view.gd")
## 道具造成的一切统一用青色，武器用暖白。
const TRIGGER := Color("23b5a6")
const WEAPON := Color("fff6e0")
const MAX_SPARKS := 256
const MAX_RIBBONS := 4

var battle: Battle
var numbers := NumbersView.new()
var _shots := {}
## 弹丸定义 → 样板、空闲的节点。
var _templates := {}
var _idle := {}

var _sparks := MultiMesh.new()
var _next := 0
var _at := PackedVector3Array()
var _tint := PackedColorArray()
var _size := PackedFloat32Array()
var _age := PackedFloat32Array()
var _life := PackedFloat32Array()
## 这一步已经亮过火花的位置，同一处不重复叠。
var _lit := {}

var _ribbons: Array[MeshInstance3D] = []
var _ribbon_age: Array[float] = []


func _init() -> void:
	_at.resize(MAX_SPARKS)
	_tint.resize(MAX_SPARKS)
	_size.resize(MAX_SPARKS)
	_age.resize(MAX_SPARKS)
	_life.resize(MAX_SPARKS)
	_sparks.transform_format = MultiMesh.TRANSFORM_3D
	_sparks.use_colors = true
	_sparks.mesh = _petals()
	_sparks.instance_count = MAX_SPARKS
	_sparks.visible_instance_count = 0
	# 实例到处移动，不为裁剪反复重算范围。
	_sparks.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800))
	var node := MultiMeshInstance3D.new()
	node.multimesh = _sparks
	node.material_override = _glow(Color.WHITE)
	node.material_override.vertex_color_use_as_albedo = true
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	for i in MAX_RIBBONS:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.5, 0.9, 1.0)
		var ribbon := Models.part(mesh, _glow(Color("dff6ff")))
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ribbon.visible = false
		add_child(ribbon)
		_ribbons.append(ribbon)
		_ribbon_age.append(0.0)
	add_child(numbers)


func setup(target: Battle) -> void:
	battle = target


# --- 飞行物 -------------------------------------------------------------

func _make(look: StringName, radius: float) -> Node3D:
	match look:
		&"kernel":
			var grain := Models.part(Models.ball(radius * 0.8), Models.paint(Color("7a3f92"), 0.25, 0.35))
			grain.scale = Vector3(0.8, 0.8, 1.7)
			return grain
		&"gold_kernel":
			var seed_mesh := Models.part(Models.ball(radius), Models.paint(Color("f2b22e"), 0.3, 0.5))
			seed_mesh.scale = Vector3(0.9, 0.9, 1.3)
			return seed_mesh
		&"filling_ball":
			var root := Node3D.new()
			root.add_child(Models.part(Models.ball(radius), Models.paint(Color("a8482f"), 0.45, 0.25)))
			for i in 5:
				root.add_child(Models.part(Models.ball(radius * 0.24), Models.paint(Color("7fae52"), 0.5), Vector3.UP.rotated(Vector3.RIGHT, i * 1.26) * radius * 0.86))
			return root
		&"test_pellet":
			return Models.part(Models.ball(radius), Models.paint(TRIGGER, 0.35, 0.9))
	return Models.popcorn(radius)


func _take(def: Resource) -> Node3D:
	var idle: Array = _idle.get_or_add(def, [])
	if not idle.is_empty():
		var again: Node3D = idle.pop_back()
		again.visible = true
		return again
	if not _templates.has(def):
		# 加一层空节点，朝向和样板自带的缩放互不影响。
		var holder := Node3D.new()
		holder.add_child(_make(def.look, def.radius))
		_templates[def] = holder
	# 复制出来的节点共用样板的模型和材质。
	var node: Node3D = _templates[def].duplicate()
	add_child(node)
	return node


## 预先备好几枚，返回给调用方摆放；用完交给 put_back。
func stock(def: Resource, count: int) -> Array[Node3D]:
	var nodes: Array[Node3D] = []
	for i in count:
		nodes.append(_take(def))
	return nodes


func put_back(def: Resource, nodes: Array[Node3D]) -> void:
	for node in nodes:
		node.visible = false
		_idle[def].append(node)


## 预热用：火花、光带和各种数字各亮一次。
func show_off(at: Vector3) -> void:
	_burst(at + Vector3.UP, 0.6, WEAPON, 1.0)
	_show_sparks(0.0)
	_ribbon(at, at + Vector3.RIGHT)
	numbers.show_off(at)


## 收起所有还亮着的特效。
func rest() -> void:
	_life.fill(0.0)
	_sparks.visible_instance_count = 0
	for ribbon in _ribbons:
		ribbon.visible = false
	numbers.rest()


func _exit_tree() -> void:
	for node: Node3D in _templates.values():
		node.free()
	_templates.clear()


func _show_shots() -> void:
	var seen := {}
	for shot in battle.shots:
		seen[shot.id] = true
		if not _shots.has(shot.id):
			_shots[shot.id] = [_take(shot.def), shot.def]
		var spin := -shot.life * (0.22 if shot.def.big or shot.def.look != &"kernel" else 0.0)
		_shots[shot.id][0].global_transform = Transform3D(Basis.looking_at(shot.flight.normalized()) * Basis(Vector3.RIGHT, spin), shot.at + Vector3.UP * 0.72)
	for id: int in _shots.keys():
		if not seen.has(id):
			_shots[id][0].visible = false
			_idle[_shots[id][1]].append(_shots[id][0])
			_shots.erase(id)


# --- 事件 ---------------------------------------------------------------

func present(delta: float) -> void:
	_show_shots()
	_lit.clear()
	for e in battle.events:
		match e.kind:
			&"hit":
				if e.dealt:
					_burst(e.at + Vector3.UP * 0.7, 0.42 if e.amount < 15.0 else 0.75, WEAPON if e.by == &"" else TRIGGER, 0.16)
					numbers.damage(e)
			&"cut":
				_burst(e.at + Vector3.UP * 0.72, 0.38, Color("ffe08a"), 0.18)
			&"reflect":
				_burst(e.at + Vector3.UP * 0.72, 1.15, Color("bff5ee"), 0.26)
			&"shot_end":
				_burst(e.at + Vector3.UP * 0.72, maxf(e.shot.def.blast_radius, 0.22), Color("fff3d6"), 0.24 if e.shot.def.blast_radius > 0.0 else 0.12)
			&"blast":
				_burst(e.at + Vector3.UP * 0.45, e.radius, TRIGGER, 0.26)
			&"foe_down":
				_burst(e.at + Vector3.UP * 0.5, 1.1, Color("f7efe2"), 0.34)
			&"perfect_dodge":
				_burst(e.at + Vector3.UP * 0.8, 1.3, Color("bfe4ff"), 0.3)
				numbers.word(e.fighter.global_position, "完美闪避", NumbersView.Look.WORD)
			&"gold":
				numbers.word(e.at, "+%d 金" % e.amount, NumbersView.Look.GOLD)
			&"healed":
				numbers.word(e.fighter.global_position, "+%d" % roundi(e.amount), NumbersView.Look.HEAL)
			&"pulled":
				_ribbon(e.from, e.to)
			&"revive":
				_burst(e.fighter.global_position + Vector3.UP * 0.8, 1.4, Color("d9ffe9"), 0.4)
	_show_sparks(delta)
	_show_ribbons(delta)
	numbers.present(delta)


func _glow(color: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.albedo_color = color
	return paint


# --- 火花 ---------------------------------------------------------------

## 八瓣水花环，朝向镜头。
func _petals() -> ArrayMesh:
	var points := PackedVector3Array()
	for i in 8:
		var turn := TAU * i / 8.0 + 0.2
		var out := Vector3(cos(turn), sin(turn), 0)
		var side := Vector3(-out.y, out.x, 0) * 0.13
		points.append_array([out * 0.42 - side, out * 0.42 + side, out * (1.0 if i % 2 == 0 else 0.76)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## 备用的用完就盖掉最早的一朵。同一步同一处只留最大的。
func _burst(at: Vector3, size: float, color: Color, life: float) -> void:
	var spot := Vector3i(at * 8.0)
	if _lit.has(spot):
		var old: int = _lit[spot]
		if _size[old] >= size:
			return
		_put(old, at, size, color, life)
		return
	_lit[spot] = _next
	_put(_next, at, size, color, life)
	_next = (_next + 1) % MAX_SPARKS


func _put(i: int, at: Vector3, size: float, color: Color, life: float) -> void:
	_at[i] = at
	_size[i] = size
	_tint[i] = color
	_age[i] = 0.0
	_life[i] = life


func _show_sparks(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var facing := camera.global_basis if camera != null else Basis.IDENTITY
	var shown := 0
	for i in MAX_SPARKS:
		if _age[i] >= _life[i]:
			continue
		_age[i] += delta
		var t := clampf(_age[i] / _life[i], 0.0, 1.0)
		var grown := lerpf(0.25, 1.0, 1.0 - pow(1.0 - t, 3.0)) * _size[i]
		_sparks.set_instance_transform(shown, Transform3D(facing.scaled(Vector3.ONE * grown), _at[i]))
		_sparks.set_instance_color(shown, Color(_tint[i], (1.0 - t) * 0.55))
		shown += 1
	_sparks.visible_instance_count = shown


# --- 光带 ---------------------------------------------------------------

func _ribbon(from: Vector3, to: Vector3) -> void:
	if from.distance_to(to) < 0.2:
		return
	var i := _ribbon_age.find(_ribbon_age.max())
	_ribbon_age[i] = 0.0
	_ribbons[i].visible = true
	_ribbons[i].global_transform = Transform3D(Basis.looking_at(from.direction_to(to)).scaled_local(Vector3(1, 1, from.distance_to(to))), (from + to) * 0.5 + Vector3.UP * 0.7)


func _show_ribbons(delta: float) -> void:
	for i in MAX_RIBBONS:
		_ribbon_age[i] += delta
		var t := clampf(_ribbon_age[i] / 0.45, 0.0, 1.0)
		_ribbons[i].visible = _ribbons[i].visible and t < 1.0
		_ribbons[i].material_override.albedo_color.a = (1.0 - t) * 0.55
