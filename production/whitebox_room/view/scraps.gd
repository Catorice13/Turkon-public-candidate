extends Node3D
## 早市第二批三只的招式特效。全部循环使用，战斗中不新建材质；只读战斗，不用红色，红色只留给出手前的预警。
##   _trail   地上或空中拖出来的一笔（茶痕、面粉印、墨线、糖丝和酱线）
##   _puff    一小团气（茶雾、面粉、热气、喘的粗气）
##   _ring    一笔绕出来的圈（撞栏、盾挡下、铁锅一震）
##   _crown   溅起来的一圈汁冠，和首领用同一个着色器
##   几份 Toss 抛出去就不用再管：芝麻、饼芯、饼渣、蛋壳、豆花块、浇头、露水
##   盾碎时飞出去的是模型上真正的八块饼
## 哪一步画什么都在 _happen 和 _follow 里，照 Undecided_plans/早市三只-攻击范围和特效.html。着色器在 enemies/morning_three/fx/。

const Battle = preload("res://combat/battle.gd")
const Foe = preload("res://combat/foe.gd")
const StrikeDef = preload("res://combat/data/strike_def.gd")
const Models = preload("models.gd")
const Ground = preload("ground.gd")
const Strokes = preload("strokes.gd")
const Pond = preload("pond.gd")
const Toss = preload("toss.gd")
const TRAIL = preload("../../enemies/morning_three/fx/trail.gdshader")
const PUFF = preload("../../enemies/morning_three/fx/puff.gdshader")
const RING = preload("../../enemies/morning_three/fx/ring.gdshader")
const FLOUR_BOW = preload("../../enemies/morning_three/fx/flour.gdshader")
const SPLASH = preload("splash.gdshader")
const HOME := "enemies/morning_three/"

const TRAILS := 420
const PUFFS := 90
const RINGS := 10
const CROWNS := 6
const BOWS := 4
const SETS := 2
const CROWN_SECONDS := 0.42
const SHARD_SECONDS := 1.15
const DT := 1.0 / 60.0

const TEA := Color("6d4329")
const MIST := Color("c3a98c")
const FLOUR := Color("f1eadb")
const STEAM := Color("eef0ea")
const IRON := Color("343a3d")
const SYRUP := Color("c08336")
const SOY := Color("54341f")
## 汁冠：深处、薄处、沫。
const JUICE := {
	&"dew": [Color("3f6468"), Color("9fbfc0"), Color("eef4f0")],
	&"sweet": [Color("9a5f24"), Color("d8a254"), Color("fbf1dc")],
	&"salty": [Color("35211a"), Color("7d5439"), Color("f3ece0")],
}

var sesame: Toss
var crumb: Toss
var crust: Toss
var shell: Toss
var curd: Toss
var garnish: Toss
var dew: Toss

var _now := 1.0
var _trails := MultiMesh.new()
var _trail_node := MultiMeshInstance3D.new()
var _trail_next := 0
var _puffs := MultiMesh.new()
var _puff_node := MultiMeshInstance3D.new()
var _puff_next := 0
var _rings: Array[MeshInstance3D] = []
var _crowns: Array[MeshInstance3D] = []
var _bows: Array[MeshInstance3D] = []
## 正在画的圈和汁冠：节点 → [过了几秒, 一共几秒]。
var _live := {}
## 冲着的锅盔 → 它面前那道面粉弧。
var _bowing := {}
## 碎饼：每套八块，[节点, 位置, 速度, 转轴, 转速, 过了几秒, 在盾上的位置, 转了多少, 盾朝哪]。
var _shards: Array[Array] = []
var _shard_set := 0
## 上一步在哪、从起笔走了多远：敌人、脚印或飞行物 → [位置, 多远]。
var _was := {}
## 两拨豆花快要在中间撞上：[还剩几步, 哪里, 往哪边]。
var _meets: Array[Array] = []
var _seed := 0


func _init() -> void:
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE
	_many(_trail_node, _trails, sheet, TRAILS, TRAIL, -1)
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	_many(_puff_node, _puffs, card, PUFFS, PUFF, 1)
	for i in RINGS:
		_rings.append(Ground.plane(RING))
		_rings[i].material_override.render_priority = -1
	for i in CROWNS:
		var node := Models.part(Strokes.curtain_mesh(), _paint(SPLASH))
		node.custom_aabb = AABB(Vector3(-2.5, 0, -2.5), Vector3(5, 1.5, 5))
		node.material_override.set_shader_parameter("open", Ground.all_open())
		_crowns.append(node)
	for i in BOWS:
		var node := Models.part(Strokes.curtain_mesh(), _paint(FLOUR_BOW))
		node.custom_aabb = AABB(Vector3(-2, 0, -2), Vector3(4, 1, 4))
		_bows.append(node)
	for node: MeshInstance3D in _rings + _crowns + _bows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.hide()
		add_child(node)
	sesame = _toss(_lump(0.5, Vector3(0.55, 0.42, 1.0), 0.0), 140, {"pale": Color("efe3c4"), "dark": Color("cdb488"), "spin": 13.0, "bounce": 0.35, "roughness": 0.6})
	crumb = _toss(_lump(0.5, Vector3(1.0, 0.8, 0.9), 0.30), 90, {"pale": Color("fbf6e8"), "dark": Color("dccfb4"), "spin": 7.0, "bounce": 0.20, "roughness": 0.9, "gravity": 7.5})
	crust = _toss(_lump(0.5, Vector3(1.1, 0.5, 0.8), 0.26), 110, {"pale": Color("d8ae72"), "dark": Color("8a5a35"), "spin": 11.0, "bounce": 0.35, "roughness": 0.8})
	curd = _toss(_lump(0.5, Vector3(1.25, 0.42, 0.95), 0.10), 90, {"pale": Color("faf8f0"), "dark": Color("d5ddd6"), "spin": 5.0, "bounce": 0.0, "roughness": 0.35, "gravity": 8.0})
	garnish = _toss(_lump(0.5, Vector3(1.0, 0.45, 0.7), 0.16), 70, {"pale": Color("dcb35a"), "dark": Color("5f7f48"), "spin": 9.0, "bounce": 0.15, "roughness": 0.6})
	dew = _toss(_lump(0.5, Vector3.ONE, 0.0), 110, {"pale": Color("dbe8e6"), "dark": Color("7fa3a6"), "stretch": 0.9, "roughness": 0.10})


func _ready() -> void:
	# 要读模型的几样：蛋壳和真正的碎饼。
	var bits := Models.read(HOME + "Bits.glb")
	var chip: Mesh = null
	if bits != null:
		chip = (bits.find_child("ShellChip_1", true, false) as MeshInstance3D).mesh
		bits.free()
	shell = _toss(chip if chip != null else _lump(0.5, Vector3(1, 0.25, 0.8), 0.2), 90, {"pale": Color("a8764e"), "dark": Color("5b3825"), "spin": 12.0, "bounce": 0.30, "roughness": 0.7})
	var foe := Models.read(HOME + "Guokui.glb")
	if foe == null:
		return
	for s in SETS:
		for k in 8:
			var from := foe.find_child("Shard_%d" % k, true, false) as MeshInstance3D
			var node := MeshInstance3D.new()
			node.mesh = from.mesh
			node.hide()
			add_child(node)
			_shards.append([node, Vector3.ZERO, Vector3.ZERO, Vector3.UP, 0.0, SHARD_SECONDS, from.position, 0.0, Basis.IDENTITY])
	foe.free()


func _many(node: MultiMeshInstance3D, many: MultiMesh, mesh: Mesh, count: int, shader: Shader, order: int) -> void:
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = count
	many.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800))
	node.multimesh = many
	node.material_override = _paint(shader)
	node.material_override.render_priority = order
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	add_child(node)
	_wipe(many)


static func _wipe(many: MultiMesh) -> void:
	for i in many.instance_count:
		many.set_instance_transform(i, Transform3D(Vector3.ZERO, Vector3(-100, 0.01, 0), Vector3.ZERO, Vector3(0, -50, 0)))
		many.set_instance_color(i, Color(0, 0, 0, 0))


static func _paint(shader: Shader) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = shader
	return paint


func _toss(mesh: Mesh, count: int, looks: Dictionary) -> Toss:
	var one := Toss.new(mesh, count, looks)
	add_child(one)
	return one


## 手捏的小块：球压扁，再按方向凹凸一点。
static func _lump(radius: float, size: Vector3, rough: float) -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	ball.radial_segments = 10
	ball.rings = 5
	var tool := MeshDataTool.new()
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ball.get_mesh_arrays())
	tool.create_from_surface(made, 0)
	for i in tool.get_vertex_count():
		var p := tool.get_vertex(i)
		var n := p.normalized()
		tool.set_vertex(i, p * size * (1.0 + rough * sin(n.x * 5.0 + 1.0) * sin(n.y * 4.0 + n.z * 6.0)))
		tool.set_vertex_normal(i, (n / size).normalized())
	made.clear_surfaces()
	tool.commit_to_surface(made)
	return made


## 飞行的豆花块，给 effects_view.gd 用。radius 是判定的半径。
static func curd_shot(sweet: bool, radius: float) -> Node3D:
	var held := Node3D.new()
	var bits := Models.read(HOME + "Bits.glb")
	if bits == null:
		held.add_child(Models.part(Models.ball(radius), Models.paint(Color("faf8f0"), 0.4)))
		return held
	var lump := bits.find_child("CurdSweetRoot" if sweet else "CurdSaltyRoot", true, false) as Node3D
	lump.get_parent().remove_child(lump)
	bits.free()
	lump.scale = Vector3.ONE * radius
	# 迎着镜头斜一点，看得见一层一层。
	lump.rotation = Vector3(0.25, 0.6, 0.18)
	held.add_child(lump)
	return held


func _all() -> Array[Toss]:
	return [sesame, crumb, crust, shell, curd, garnish, dew]


## 预热用：每样都露一次面。
func show_off(at: Vector3) -> void:
	_trail(&"warm", at, TEA, 0.4, 1.0, 0.1, 1.0)
	_trail(&"warm", at + Vector3.RIGHT, TEA, 0.4, 1.0, 0.1, 1.0)
	_was.erase(&"warm")
	_puff(at + Vector3.UP, 0.6, FLOUR, 1.0)
	_ring(at, 0.6, IRON, FLOUR, 1.0)
	_crown(at, 0.6, 0.4, &"sweet")
	for one in _all():
		one.ring(at + Vector3.UP * 0.3, 0.2, 4, 1.0, 1.5, 0.1, 1.0)
		one.present(0.01)
	_bows[0].global_position = at
	_bows[0].material_override.set_shader_parameter("strength", 0.8)
	_bows[0].show()
	if not _shards.is_empty():
		_break_plate(at, Vector3.BACK)
	_advance(0.05)


func rest() -> void:
	_wipe(_trails)
	_wipe(_puffs)
	for node: MeshInstance3D in _rings + _crowns + _bows:
		node.hide()
	for one in _all():
		one.rest()
	for shard in _shards:
		shard[0].hide()
		shard[5] = SHARD_SECONDS
	_live.clear()
	_bowing.clear()
	_was.clear()
	_meets.clear()


func present(battle: Battle, delta: float, low: Callable) -> void:
	for e: Dictionary in battle.events:
		_happen(e, low)
	_follow(battle, low)
	for i in range(_meets.size() - 1, -1, -1):
		_meets[i][0] -= 1
		if _meets[i][0] <= 0:
			_clash(_meets[i][1], _meets[i][2])
			_meets.remove_at(i)
	_advance(delta)


func _advance(delta: float) -> void:
	_now += delta
	_trail_node.material_override.set_shader_parameter("now", _now)
	_puff_node.material_override.set_shader_parameter("now", _now)
	for one in _all():
		one.present(delta)
	for node: MeshInstance3D in _live.keys():
		var mark: Array = _live[node]
		mark[0] += delta
		if mark[0] >= mark[1]:
			node.hide()
			_live.erase(node)
		else:
			node.material_override.set_shader_parameter("age", mark[0] / mark[1])
	for shard in _shards:
		if shard[5] >= SHARD_SECONDS:
			continue
		shard[5] += delta
		shard[2] += Vector3.DOWN * 9.0 * delta
		shard[1] += shard[2] * delta
		shard[7] += shard[4] * delta
		if shard[1].y < 0.10 and shard[2].y < 0.0:
			# 落地蹦一下，转得慢了，再滑一小段。
			shard[1].y = 0.10
			shard[2] = Vector3(shard[2].x * 0.45, -shard[2].y * 0.28, shard[2].z * 0.45)
			shard[4] *= 0.35
		var left := 1.0 - smoothstep(0.78, 1.0, shard[5] / SHARD_SECONDS)
		shard[0].visible = shard[5] < SHARD_SECONDS
		shard[0].global_transform = Transform3D(Basis(shard[3], shard[7]) * shard[8].scaled(Vector3.ONE * maxf(left, 0.01)), shard[1])


# --- 一下子的事 ---------------------------------------------------------

func _happen(e: Dictionary, low: Callable) -> void:
	match e.kind:
		&"bounce":
			# 撞栏震落一圈露水和碎蛋壳。
			var at: Vector3 = low.call(e.at)
			_ring(at, 1.25, Color("52777b"), Color("dfeae6"), 0.42, 0.20, 0.0, e.way)
			_crown(at + e.way * 0.25, 0.62, 0.42, &"dew", e.way * 0.7)
			_spray(dew, at + Vector3.UP * 0.45, 16, 2.6, 2.4, 0.075, 0.7, at.y, e.way)
			_spray(shell, at + Vector3.UP * 0.5, 9, 2.2, 2.2, 0.085, 0.8, at.y, e.way)
			_puff(at + Vector3.UP * 0.35 + e.way * 0.3, 0.62, Color(MIST, 0.5), 0.40, e.way * 1.2)
			Pond.splash(e.at, 0.5)
		&"roll_stop":
			# 急刹：一小团茶雾，往前冲着散开。
			var at: Vector3 = low.call(e.at)
			_ring(at, 0.85, TEA, MIST, 0.5, 0.14)
			for i in 6:
				var way: Vector3 = e.foe.heading.rotated(Vector3.UP, (i - 2.5) * 0.42)
				_puff(at + Vector3.UP * 0.16 + way * 0.30, 0.55 + 0.22 * _odd(i), Color(MIST, 0.62), 0.75 + 0.25 * _odd(i + 9), way * 1.5, 0.28)
			_spray(shell, at + Vector3.UP * 0.2, 5, 1.0, 1.4, 0.065, 0.7, at.y)
		&"hit":
			if e.dealt and e.target is Foe:
				_struck(e, low)
		&"plate_broken":
			_break_plate(e.at, e.foe.facing)
			var at: Vector3 = low.call(e.at)
			_ring(at, 1.9, Color("7d5836"), FLOUR, 0.48, 0.16, 1.0)
			_spray(sesame, e.at + Vector3.UP * 0.75, 30, 3.0, 2.8, 0.062, 0.9, at.y, e.foe.facing)
			_spray(crust, e.at + Vector3.UP * 0.7, 26, 2.6, 2.6, 0.11, 0.9, at.y, e.foe.facing)
			for i in 7:
				var way: Vector3 = e.foe.facing.rotated(Vector3.UP, (i - 3) * 0.55)
				_puff(e.at + Vector3.UP * (0.45 + 0.4 * _odd(i)) + way * 0.2, 0.85, Color(FLOUR, 0.72), 0.6, way * 2.2, 0.15)
		&"charge":
			var at: Vector3 = low.call(e.at)
			for side: float in [-1.0, 1.0]:
				_puff(at - e.foe.facing * 0.5 + e.foe.facing.cross(Vector3.UP) * side * 0.35 + Vector3.UP * 0.2, 0.75, Color(FLOUR, 0.7), 0.6, -e.foe.facing * 1.8, 0.2)
		&"charge_stop":
			var at: Vector3 = low.call(e.at)
			for i in 5:
				_puff(at + Vector3.UP * 0.25, 0.75, Color(FLOUR, 0.66), 0.65, e.foe.facing.rotated(Vector3.UP, (i - 2) * 0.75) * 1.7, 0.22)
			if e.crashed:
				# 饼渣往前喷，碰了墙又弹回来。
				_ring(at, 1.35, Color("7d5836"), FLOUR, 0.42, 0.18, 0.0, -e.foe.facing)
				_spray(crust, e.at + Vector3.UP * 0.6, 20, 2.3, 2.6, 0.095, 0.85, at.y, -e.foe.facing)
				_spray(sesame, e.at + Vector3.UP * 0.8, 20, 2.5, 2.8, 0.058, 0.85, at.y, -e.foe.facing)
		&"slam":
			if e.foe.def.look == &"guokui":
				# 圆里的墨和水冠由 strokes.gd 按伤人的范围画，这里补饼渣、芝麻和石缝里跳起来的水。
				var at: Vector3 = low.call(e.at)
				crust.ring(at + Vector3.UP * 0.12, 0.55, 22, 2.5, 3.0, 0.10, 0.9, at.y)
				sesame.ring(at + Vector3.UP * 0.16, 0.5, 26, 2.9, 3.3, 0.060, 0.9, at.y)
				dew.ring(at + Vector3.UP * 0.06, e.strike.reach * 0.6, 26, 0.9, 3.0, 0.075, 0.8, at.y)
				for i in 6:
					var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0 + 0.3)
					_puff(at + way * 0.65 + Vector3.UP * 0.12, 0.70, Color(FLOUR, 0.55), 0.55, way * 2.2, 0.1)
		&"plate_up":
			# 拔盾扯出几缕热气。
			var at: Vector3 = low.call(e.at + e.foe.facing * 1.35)
			for i in 5:
				_puff(at + Vector3(_odd(i) - 0.5, 0.1, _odd(i + 5) - 0.5), 0.42, Color(STEAM, 0.55), 1.0, Vector3.ZERO, 0.95)
			_spray(crust, at + Vector3.UP * 0.1, 7, 1.0, 1.8, 0.07, 0.6, at.y)
		&"pot_clang":
			_ring(low.call(e.at), 1.15, IRON, Color("aab2ae"), 0.46, 0.11, 1.0)
		&"winded":
			_spray(dew, e.at + Vector3.UP * 1.3, 7, 1.1, 1.8, 0.060, 0.7, low.call(e.at).y)
		&"splash":
			_pour(e, low)
		&"shocked":
			# 浇头一下竖起来，抖落几粒。
			var at: Vector3 = low.call(e.foe.global_position)
			_spray(garnish, at + Vector3.UP * 1.2, 10, 0.9, 2.4, 0.07, 0.8, at.y)
		&"shot_end":
			if e.shot.def.look == &"curd_sweet" or e.shot.def.look == &"curd_salty":
				# 落地就散，不留痕迹。
				var at: Vector3 = low.call(e.at)
				var big: float = e.shot.def.radius
				_spray(curd, e.at + Vector3.UP * 0.6, 7, 1.5, 1.6, big * 0.55, 0.6, at.y)
				_crown(at, big * 2.0, 0.24, &"sweet" if e.shot.def.look == &"curd_sweet" else &"salty")
		&"foe_down":
			_fall(e, low)


## 打在盾上溅芝麻和一圈面粉；打到身子上，各掉各的渣。
func _struck(e: Dictionary, low: Callable) -> void:
	var out := _out(e)
	var ground: float = low.call(e.at).y
	match e.target.def.look:
		&"egg":
			_spray(shell, e.at + out * 0.35 + Vector3.UP * 0.7, 6, 1.9, 1.9, 0.065, 0.6, ground, out)
		&"guokui":
			if e.has("plate"):
				var at: Vector3 = e.at + out * 0.95 + Vector3.UP * 0.75
				_spray(sesame, at, 10, 1.9, 1.9, 0.058, 0.65, ground, out)
				_spray(crust, at, 4, 1.5, 1.6, 0.07, 0.6, ground, out)
				_puff(at, 0.75, Color(FLOUR, 0.66), 0.34, out * 0.8)
			else:
				var hot: bool = e.by == &""
				_spray(crumb, e.at + out * 0.55 + Vector3.UP * 0.8, 12 if hot else 4, 2.1, 2.0, 0.10, 0.75, ground, out)
		&"sweet_douhua", &"salty_douhua":
			var sweet: bool = e.target.def.look == &"sweet_douhua"
			var at: Vector3 = e.at + out * 0.4 + Vector3.UP * (0.7 if sweet else 0.9)
			_spray(curd, at, 7, 1.6, 1.8, 0.11, 0.6, ground, out)
			_spray(garnish, at + Vector3.UP * 0.3, 3, 1.1, 1.9, 0.055, 0.6, ground, out)


## 从挨打的身子指向打过来的那边。
static func _out(e: Dictionary) -> Vector3:
	var who: Variant = e.get("owner")
	var way: Vector3 = e.contact - e.at if e.has("contact") else (who.global_position - e.at if is_instance_valid(who) else Vector3.ZERO)
	way.y = 0.0
	return way.normalized()


## 盾裂成八大块，带着焦边往前崩开。
func _break_plate(at: Vector3, facing: Vector3) -> void:
	if _shards.is_empty():
		return
	var turn := Basis(-facing.cross(Vector3.UP), Vector3.UP, facing)
	for k in 8:
		_seed += 1
		var shard: Array = _shards[_shard_set * 8 + k]
		# 原来在盾上的位置，绕着盾心往外飞。
		var spot: Vector3 = turn * shard[6]
		shard[1] = at + Vector3.UP * 0.6 + spot
		shard[2] = spot * 3.6 + facing * (2.0 + 1.6 * _odd(1)) + Vector3.UP * (1.9 + 1.5 * _odd(2))
		shard[3] = (turn.x * (0.5 + _odd(3)) + turn.y * (_odd(4) - 0.5) * 1.4).normalized()
		shard[4] = (5.0 + 5.0 * _odd(5)) * (1.0 if _odd(6) > 0.3 else -1.0)
		shard[5] = 0.0
		shard[7] = 0.0
		shard[8] = turn
	_shard_set = (_shard_set + 1) % SETS


## 对泼那一大把：勺口一圈汁冠，几粒浇头。领头的顺便算好两拨在哪里撞上。
func _pour(e: Dictionary, low: Callable) -> void:
	var foe: Node3D = e.foe
	var sweet: bool = foe.def.look == &"sweet_douhua"
	var at: Vector3 = low.call(foe.global_position + e.way * 0.7)
	_crown(at, 0.85, 0.50, &"sweet" if sweet else &"salty", e.way * 0.9)
	_spray(garnish, at + Vector3.UP * 0.9, 9, 3.2, 1.6, 0.065, 0.8, at.y, e.way)
	if foe.pair != null and foe == foe.pair.lead:
		var mid: Vector3 = foe.global_position.lerp(foe.pair.mate.global_position, 0.5)
		var speed: float = foe.run.def.strikes[0].shot.speed
		_meets.append([roundi(maxf(foe.global_position.distance_to(mid) - foe.run.def.strikes[0].reach, 0.1) / speed * 60.0), low.call(mid), e.way])


## 两拨在中间撞出双色浪花：甜的往一边卷，咸的往另一边。
func _clash(at: Vector3, way: Vector3) -> void:
	_crown(at - way * 0.18, 1.15, 0.85, &"sweet", way * 0.55)
	_crown(at + way * 0.18, 1.15, 0.85, &"salty", -way * 0.55)
	_spray(curd, at + Vector3.UP * 0.6, 18, 2.2, 3.2, 0.13, 0.9, at.y)
	_spray(garnish, at + Vector3.UP * 0.7, 14, 2.4, 3.4, 0.065, 0.9, at.y)
	_ring(at, 1.5, SOY, Color("ecd3a2"), 0.5, 0.12, 1.0)


func _fall(e: Dictionary, low: Callable) -> void:
	var at: Vector3 = low.call(e.at)
	match e.foe.def.look:
		&"egg":
			shell.ring(at + Vector3.UP * 0.6, 0.35, 34, 2.1, 2.5, 0.080, 0.9, at.y)
			crumb.ring(at + Vector3.UP * 0.5, 0.2, 14, 1.3, 2.0, 0.13, 0.9, at.y)
			for i in 5:
				_puff(at + Vector3.UP * 0.35, 0.8, Color(MIST, 0.6), 0.8, Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5.0) * 1.2, 0.35)
		&"guokui":
			crust.ring(at + Vector3.UP * 0.7, 0.45, 30, 2.1, 2.6, 0.15, 0.95, at.y)
			crumb.ring(at + Vector3.UP * 0.7, 0.3, 26, 1.7, 2.3, 0.15, 0.95, at.y)
			_ring(at, 1.5, IRON, Color("aab2ae"), 0.6, 0.11, 1.0)
			for i in 6:
				_puff(at + Vector3.UP * 0.5, 1.0, Color(FLOUR, 0.66), 0.85, Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0) * 1.5, 0.4)
		&"sweet_douhua", &"salty_douhua":
			# 摊成一朵花再散掉。
			var juice: StringName = &"sweet" if e.foe.def.look == &"sweet_douhua" else &"salty"
			for i in 8:
				var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0)
				curd.throw(at + Vector3.UP * 0.35 + way * 0.25, way * 1.7 + Vector3.UP * 1.3, 0.42, 0.95, 0.15 * (i % 2), at.y + 0.04)
			_crown(at, 1.10, 0.52, juice)
			_ring(at, 1.2, SYRUP if juice == &"sweet" else SOY, Color("faf6ea"), 0.6, 0.16)
			garnish.ring(at + Vector3.UP * 0.7, 0.2, 14, 1.5, 2.6, 0.07, 0.9, at.y)


# --- 一路跟着的 ---------------------------------------------------------

func _follow(battle: Battle, low: Callable) -> void:
	var before := _was
	_was = {}
	var pushing := {}
	for foe: Foe in battle.foes:
		var at := foe.global_position
		var still := foe.hold > 0 or (foe.frozen > 0 and not foe.def.look == &"guokui")
		match foe.def.look:
			&"egg":
				if foe.tumbling():
					# 身后一道茶色水痕，很快干掉。
					_keep(before, [foe])
					_trail(foe, low.call(at), Color(TEA, 0.85), 0.80, 0.62, 0.12, 1.0)
					if battle.ticks % 2 == 0:
						_spray(dew, low.call(at) + Vector3.UP * 0.1, 1, 1.3, 1.6, 0.05, 0.4, low.call(at).y)
				elif foe.run != null and foe.run.clock > 12 and foe.run.clock < foe.run.def.first_open() and foe.run.clock % 4 == 0 and not still:
					# 原地打滑，往后甩水和茶雾。
					var back: Vector3 = low.call(at - foe.facing * 0.5)
					_puff(back + Vector3.UP * 0.12, 0.42, Color(MIST, 0.5), 0.45, -foe.facing * 1.6, 0.2)
					_spray(dew, back, 2, 1.8, 1.2, 0.05, 0.4, back.y, -foe.facing)
			&"guokui":
				if foe.charging():
					_rails(before, foe, low, 0.30, Color(FLOUR, 0.82), 0.20, 1.0, 0.85, 0.0)
					if foe.has_plate():
						pushing[foe] = true
					if battle.ticks % 7 == 0:
						_puff(low.call(at - foe.facing * 0.45) + Vector3.UP * 0.12, 0.50, Color(FLOUR, 0.45), 0.5, -foe.facing * 0.8, 0.25)
					if foe.frozen > 0 and battle.ticks % 4 == 0:
						# 冰雕冲锋一路掉冰屑。
						_spray(dew, at + Vector3.UP * 0.9 - foe.facing * 0.3, 3, 1.0, 1.0, 0.085, 0.7, low.call(at).y)
				elif foe.run != null and not still:
					var clock: int = foe.run.clock
					var s: StrikeDef = foe.run.def.strikes[0]
					if foe.run.def.id == &"butt" and clock >= s.open_tick - 2 and clock <= s.close_tick:
						# 两道短墨线。
						_rails(before, foe, low, 0.36, Color(IRON, 0.72), 0.13, 0.38, 0.45, 0.6)
					elif foe.run.def.id == &"charge" and clock < s.open_tick and clock % 11 == 6:
						_puff(low.call(at - foe.facing * 0.35) + Vector3.UP * 0.1, 0.44, Color(FLOUR, 0.6), 0.45, -foe.facing * 1.8, 0.2)
				elif foe.winded > 0 and foe.winded % 24 == 12 and not still:
					# 大口喘出来的白气。
					_puff(at + Vector3.UP * 0.75 + foe.facing * 0.65, 0.42, Color(STEAM, 0.6), 0.6, foe.facing * 1.3, 0.25)
	for shot in battle.shots:
		var sweet: bool = shot.def.look == &"curd_sweet"
		if not sweet and shot.def.look != &"curd_salty":
			continue
		# 甜的拖琥珀糖丝，咸的拖酱色水线，偶尔掉一粒浇头。
		var up := Vector3.UP * shot.height()
		_keep(before, [shot.id])
		_trail(shot.id, low.call(shot.at) + up, Color(SYRUP if sweet else SOY, 0.85), shot.def.radius * (0.50 if sweet else 0.62), 0.20 if sweet else 0.16, 0.0, 0.5, 1.0)
		if (battle.ticks + shot.id) % 9 == 0:
			garnish.throw(shot.at + up, shot.flight * 0.25 + Vector3.UP * 0.6, 0.06, 0.6, 0.1 if sweet else 0.9, low.call(shot.at).y)
	_push(pushing, low)


## 这一步还接着画的，把上一步的位置带过来。
func _keep(before: Dictionary, keys: Array) -> void:
	for key: Variant in keys:
		if before.has(key):
			_was[key] = before[key]


## 两条平行的长痕。
func _rails(before: Dictionary, foe: Foe, low: Callable, apart: float, color: Color, width: float, life: float, dry: float, pool: float) -> void:
	for side in 2:
		var key := "%d:%d" % [foe.get_instance_id(), side]
		_keep(before, [key])
		_trail(key, low.call(foe.global_position + foe.facing.cross(Vector3.UP) * apart * (side * 2 - 1)), color, width, life, dry, pool)


## 冲着的锅盔面前那道面粉弧：冲起来慢慢翻高，停下几步就没。
func _push(pushing: Dictionary, low: Callable) -> void:
	for foe: Foe in pushing:
		if not _bowing.has(foe):
			for bow in _bows:
				if not _bowing.values().any(func(pair: Array) -> bool: return pair[0] == bow):
					_bowing[foe] = [bow, 0.0]
					break
	for foe: Variant in _bowing.keys():
		var pair: Array = _bowing[foe]
		var on := is_instance_valid(foe) and pushing.has(foe)
		pair[1] = move_toward(pair[1], 1.0 if on else 0.0, 0.07 if on else 0.14)
		pair[0].visible = pair[1] > 0.0
		if on:
			pair[0].global_transform = Transform3D(Basis.looking_at(foe.facing), low.call(foe.global_position) + Vector3.UP * 0.01)
		pair[0].material_override.set_shader_parameter("strength", pair[1])
		pair[0].material_override.set_shader_parameter("time", _now)
		if pair[1] <= 0.0:
			_bowing.erase(foe)


# --- 画 -----------------------------------------------------------------

## 从上一次的位置接着往前画一小段。dry 是几成飞白，pool 是边上积多深，air 是 1 就是空中的丝。
func _trail(key: Variant, at: Vector3, color: Color, width: float, life: float, dry: float, pool: float, air := 0.0) -> void:
	if not air > 0.0:
		at += Vector3.UP * 0.02
	if not _was.has(key):
		_was[key] = [at, 0.0]
		return
	var from: Vector3 = _was[key][0]
	var along := at - from
	var long := along.length()
	if long < 0.004:
		return
	var side := along.cross(Vector3.UP).normalized() * width
	_trails.set_instance_transform(_trail_next, Transform3D(along, Vector3(_now, life, _was[key][1]), side, (at + from) * 0.5))
	_trails.set_instance_color(_trail_next, _linear(color))
	_trails.set_instance_custom_data(_trail_next, Color(dry, pool, fposmod(hash(key) * 0.0137, 1.0), air))
	_trail_next = (_trail_next + 1) % TRAILS
	_was[key] = [at, _was[key][1] + long]


func _puff(at: Vector3, size: float, color: Color, life: float, way := Vector3.ZERO, up := 0.12) -> void:
	_seed += 1
	_puffs.set_instance_transform(_puff_next, Transform3D(Vector3(size, _odd(1) * TAU, _odd(2)), Vector3(_now, life, up), Vector3.ZERO, at))
	_puffs.set_instance_color(_puff_next, _linear(color))
	_puffs.set_instance_custom_data(_puff_next, Color(way.x, way.y, way.z, 0.0))
	_puff_next = (_puff_next + 1) % PUFFS


func _ring(at: Vector3, radius: float, ink: Color, pale: Color, life: float, wide := 0.16, twice := 0.0, way := Vector3.ZERO) -> void:
	var node := _spare(_rings)
	node.global_transform = Transform3D(Basis.from_scale(Vector3(radius, 1, radius) * 2.0), at + Vector3.UP * 0.028)
	for pair: Array in [["ink", ink], ["pale", pale], ["wide", wide], ["twice", twice], ["way", Vector2(way.x, way.z)], ["seed", _odd(3) * 6.0], ["age", 0.0]]:
		node.material_override.set_shader_parameter(pair[0], pair[1])
	_live[node] = [0.0, life]


func _crown(at: Vector3, radius: float, tall: float, juice: StringName, lean := Vector3.ZERO) -> void:
	var node := _spare(_crowns)
	node.global_transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.01)
	var look: Array = JUICE[juice]
	for pair: Array in [["deep", look[0]], ["clear", look[1]], ["foam", look[2]], ["ink", look[0].darkened(0.45)], ["juicy", 0.0 if juice == &"dew" else 0.25], ["radius", radius], ["tall", tall], ["lean", Vector2(lean.x, lean.z)], ["seed", _odd(5) * 6.0], ["age", 0.0]]:
		node.material_override.set_shader_parameter(pair[0], pair[1])
	_live[node] = [0.0, CROWN_SECONDS]


## 拿一个没在用的；都在用就拿快画完的。
func _spare(pool: Array[MeshInstance3D]) -> MeshInstance3D:
	_seed += 1
	var best := pool[0]
	var most := -1.0
	for node in pool:
		var gone: float = 2.0 if not _live.has(node) else _live[node][0] / _live[node][1]
		if gone > most:
			most = gone
			best = node
	best.show()
	return best


## 抛一把。toward 有值就往那半边飞，没有就飞一圈。
func _spray(what: Toss, at: Vector3, count: int, speed: float, up: float, size: float, life: float, ground: float, toward := Vector3.ZERO) -> void:
	for i in count:
		_seed += 1
		var way := Vector3.RIGHT.rotated(Vector3.UP, _odd(1) * TAU) if toward == Vector3.ZERO else toward.rotated(Vector3.UP, (_odd(1) - 0.5) * 2.4)
		what.throw(at, way * speed * (0.4 + 0.8 * _odd(2)) + Vector3.UP * up * (0.4 + 0.8 * _odd(3)), size * (0.6 + 0.8 * _odd(4)), life * (0.7 + 0.5 * _odd(6)), _odd(7), ground)


static func _linear(color: Color) -> Color:
	return Color(color.srgb_to_linear(), color.a)


func _odd(i: int) -> float:
	return fposmod(sin((_seed * 7 + i * 13) * 12.9898) * 43758.5453, 1.0)
