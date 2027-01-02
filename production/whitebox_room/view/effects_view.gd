extends Node3D
## 飞行物、命中火花、爆开、伤害数字与带人进房的光带。
## 全部循环使用：开局备好，命中时只改位置和内容，不新建模型和材质。

const Battle = preload("res://combat/battle.gd")
const Fighter = preload("res://combat/fighter.gd")
const Morsel = preload("res://combat/foes/morsel.gd")
const Models = preload("models.gd")
const Ice = preload("foes/ice.gd")
const Lasagna = preload("foes/lasagna.gd")
const Chocolate = preload("foes/chocolate.gd")
const SushiLook = preload("../../enemies/sushi_four/look.gd")
const Tea = preload("../../enemies/mall_four/tea/tea.gd")
const WARNING = preload("warning.gdshader")
const SLIDE = preload("slide.gdshader")
const PATCH_BATCH := 128 # 与 slide.gdshader 的 spots 容量一致。
const MELT = preload("foes/ice_melt.gdshader")
const MELT_SECONDS := 0.78
const NumbersView = preload("numbers_view.gd")
const MoveMarks = preload("move_marks.gd")
const SauceShots = preload("sauce_shots.gd")
const GooView = preload("goo_view.gd")
const Surf = preload("surf.gd")
const Sesame = preload("sesame.gd")
const Strokes = preload("strokes.gd")
const Scraps = preload("scraps.gd")
const MoreFx = preload("more_fx.gd")
const ItemFx = preload("item_fx.gd")
const TalentFx = preload("talent_fx.gd")
const Lilies = preload("lilies.gd")
const Tide = preload("twin/tide.gd")
const Rebirth = preload("twin/rebirth.gd")
const StatusLayer = preload("status/layer.gd")
const LINK_SECONDS := 0.13
const Sauces = preload("res://combat/content/sauces/all.gd")
const ShotDef = preload("res://combat/data/shot_def.gd")
const StrikeDef = preload("res://combat/data/strike_def.gd")
const WeaponPath = preload("res://combat/weapon_path.gd")
const Find = preload("res://crossing/warm_up.gd")
const SPLAT = preload("splat.gdshader")
## 道具造成的一切统一用青色，武器用暖白。
const TRIGGER := Color("23b5a6")
const WEAPON := Color("fff6e0")
## 花生酱结晶的屏障。
const SHIELD := Color("ffd98a")
## 暴击的火花：更大一朵，琥珀金。
const CRIT := Color("ffc24a")
const MAX_SPARKS := 256
const MAX_RIBBONS := 4
const MAX_SPLATS := 96
## 一边飞一边翻滚的飞行物。别的都朝着前方。
const TUMBLE := [&"gold_kernel", &"filling_ball", &"test_pellet", &"popcorn", &"tomato_pop", &"nori_star"]

var battle: Battle
var numbers := NumbersView.new()
## 有台桌的房间告诉飞行物在那里要抬高多少，画面用。没有就是空的。
var lift := Callable()
## 分段招式的尘、风和斩痕。
var moves := MoveMarks.new()
## 粘脚的地毯。
var carpets := GooView.new()
## 冲击波的水浪和水珠，撒出去的芝麻。
var surf := Surf.new()
var sesame := Sesame.new()
## 首领出手那一下的笔触和水花，接在收掉的红色预警后面。
var strokes := Strokes.new()
## 茶叶蛋、锅盔、豆花的占位特效。
var scraps := Scraps.new()
var more := MoreFx.new(scraps)
## 早市六件：春卷、护罩、茶叶蛋、双生花。
var items := ItemFx.new(scraps)
var talents := TalentFx.new(scraps)
## 水上开的花、双生轮转的两道浪、复活那一段演出。
var lilies := Lilies.new()
var tide := Tide.new()
var rebirth := Rebirth.new()
## 冻伤、燃烧这些状态长在身边的东西。跟着画面里的身体走，由房间在所有画面摆好以后推进，不在 present 里。
var ailments := StatusLayer.new()
var _shots := {}
var _pasta: Array[Mesh] = []
## 弹丸定义 → 样板、空闲的节点。
var _templates := {}
var _idle := {}
var _marks: Array[MeshInstance3D] = []
var _marked := 0
## 落点和已播放秒数。奶油只画在冰面上，不添加新的滑行判定。
var _melts: Array[Vector4] = []

var _sparks := MultiMesh.new()
var _next := 0
var _at := PackedVector3Array()
var _tint := PackedColorArray()
var _size := PackedFloat32Array()
var _age := PackedFloat32Array()
var _life := PackedFloat32Array()
## 这一步已经亮过火花的位置，同一处不重复叠。
var _lit := {}

## 规则名、飞行物 → 它是哪种酱。
var _sauce_of := {}
## 裹在别的飞行物外面的酱：酱 → 空闲的节点；飞行物编号 → [节点, 酱]。
var _spare_coats := {}
var _coats := {}

var _splats := MultiMesh.new()
var _splat_next := 0
var _splat_at: Array[Transform3D] = []
var _splat_tint := PackedColorArray()
var _splat_left := PackedFloat32Array()

## 一下打中两个身体时，两处火花中间闪的那道光。
var _flash_line: MeshInstance3D
var _flash_age := 1.0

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
	_lay_splats()
	for sauce in Sauces.ALL:
		for cell in sauce.cells:
			for rule in cell.rules:
				_sauce_of[rule.id] = sauce
		for def in Find.find(sauce, ShotDef):
			_sauce_of[def] = sauce
	for i in MAX_RIBBONS:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.5, 0.9, 1.0)
		var ribbon := Models.part(mesh, _glow(Color("dff6ff")))
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ribbon.visible = false
		add_child(ribbon)
		_ribbons.append(ribbon)
		_ribbon_age.append(0.0)
	_flash_line = Models.part(_spindle(), _glow(Color("fff3cf")))
	_flash_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash_line.visible = false
	add_child(_flash_line)
	add_child(numbers)
	add_child(moves)
	add_child(carpets)
	add_child(surf)
	add_child(sesame)
	strokes.drops = surf.drops
	add_child(strokes)
	add_child(scraps)
	add_child(more)
	add_child(items)
	add_child(talents)
	add_child(lilies)
	add_child(tide)
	rebirth.tide = tide
	add_child(rebirth)
	add_child(ailments)


func setup(target: Battle) -> void:
	battle = target
	ailments.setup(target)


# --- 飞行物 -------------------------------------------------------------

func _make(look: StringName, radius: float) -> Node3D:
	match look:
		&"snowball", &"frost":
			var ball := Ice.part("IceCreamBall.glb")
			if ball == null:
				ball = Models.part(Models.ball(radius), Models.paint(Color("ffb7bd")))
			ball.scale = Vector3.ONE * Ice.BALL_SCALE
			if look == &"frost":
				var glaze := Models.paint(Color("92e8ffac"), 0.16, 0.35)
				glaze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				for mesh: MeshInstance3D in ball.find_children("*", "MeshInstance3D", true, false):
					mesh.material_overlay = glaze
			return ball
		&"phantom", &"ally_phantom":
			return Chocolate.ghosts(look == &"ally_phantom")
		&"pearl":
			var pearl := Tea.projectile(radius)
			if pearl == null:
				return Models.part(Models.ball(radius), Models.paint(Color("281a15"), 0.12))
			return pearl
		&"pasta", &"bean_skin":
			if look == &"pasta" and Lasagna.available():
				if _pasta.is_empty():
					var stack := Models.read(Lasagna.FILE)
					for i in 5:
						_pasta.append(stack.find_child("Sheet%d" % (i+1), true, false).mesh)
					stack.free()
				return Models.part(_pasta[0], null)
			var sheet := BoxMesh.new()
			sheet.size = Vector3(1.2, 0.06, 0.88) if look == &"pasta" else Vector3(0.8, 0.045, 0.24)
			return Models.part(sheet, Models.paint(Color("feb44a" if look == &"pasta" else "eedf9f"), 0.3))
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
		&"sesame":
			# 一撮一撮统一由 sesame.gd 画，这里只留一个空位置。
			return Node3D.new()
		&"nori_star":
			# 海苔手里剑，斜着转。
			var star := SushiLook.piece(&"NoriStar")
			star.rotation = Vector3(0, 0, PI * 0.5 - 0.5)
			var tilted := Node3D.new()
			tilted.add_child(star)
			return tilted
		&"roe_spray":
			# 传送带上撒出来的鱼籽。
			var grain := SushiLook.piece(&"SmallRoe")
			grain.scale = Vector3.ONE * radius * 1.15 / 0.17
			var held := Node3D.new()
			held.add_child(grain)
			return held
		&"curd_sweet", &"curd_salty":
			# 几片错开叠着的嫩豆花，斜着淌一道自己那一色的汁。
			return Scraps.curd_shot(look == &"curd_sweet", radius)
		&"sugar_glob":
			var glob := Models.read("enemies/morning_three_more/SugarBits.glb")
			glob.scale = Vector3.ONE * radius * 0.86
			return glob
		&"test_pellet":
			return Models.part(Models.ball(radius), Models.paint(TRIGGER, 0.35, 0.9))
	return Models.popcorn(radius)


func _take(def: Resource) -> Node3D:
	var idle: Array = _idle.get_or_add(def, [])
	if not idle.is_empty():
		var again: Node3D = idle.pop_back()
		again.visible = true
		return again
	# 复制出来的节点共用样板的模型和材质。
	var node: Node3D = _template(def).duplicate()
	add_child(node)
	return node


func _template(def: Resource) -> Node3D:
	if not _templates.has(def):
		if def.plain != null:
			# 天赋“长”放大的弹：拿原来那一颗的样板，整个放大。
			_templates[def] = _template(def.plain).duplicate()
			_templates[def].get_child(0).scale *= def.size
			return _templates[def]
		# 加一层空节点，朝向和样板自带的缩放互不影响。
		var holder := Node3D.new()
		var special := SauceShots.make(def)
		if def.look == &"pearl" and def.id != &"pearl":
			var lacquer := ShaderMaterial.new()
			lacquer.shader = preload("true_pearl.gdshader")
			special = Models.part(Models.ball(def.radius), lacquer)
		if special == null and _sauce_of.has(def):
			# 新加的格子还没做专门的外观，先用一滴那种酱。
			special = SauceShots.drop(def.radius, _sauce_of[def], 0.0)
		holder.add_child(special if special != null else _make(def.look, def.radius))
		_templates[def] = holder
	return _templates[def]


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
	_splat(at, 0.8, Sauces.ALL[0].color)
	_show_splats(0.0)
	_ribbon(at, at + Vector3.RIGHT)
	_link(at + Vector3.UP, at + Vector3(0.6, 1.0, 0))
	numbers.show_off(at)
	moves.show_off(at)
	carpets.show_off(at)
	surf.show_off(at)
	sesame.show_off(at)
	strokes.show_off(at)
	scraps.show_off(at)
	more.show_off(at)
	items.show_off(at)
	talents.show_off(at)
	lilies.show_off(at)
	tide.show_off(at)
	rebirth.show_off(at)
	ailments.show_off(at)


## 收起所有还亮着的特效。
func rest() -> void:
	_melts.clear()
	for mark in _marks:
		mark.hide()
	_life.fill(0.0)
	_sparks.visible_instance_count = 0
	_splat_left.fill(0.0)
	_splats.visible_instance_count = 0
	for ribbon in _ribbons:
		ribbon.visible = false
	_flash_line.visible = false
	numbers.rest()
	moves.rest()
	carpets.rest()
	surf.rest()
	sesame.rest()
	strokes.rest()
	scraps.rest()
	more.rest()
	items.rest()
	talents.rest()
	lilies.rest()
	rebirth.rest()
	tide.rest()
	ailments.rest()


func _exit_tree() -> void:
	for node: Node3D in _templates.values():
		node.free()
	_templates.clear()


func _mark(at: Vector3, basis: Basis, shader: Shader) -> ShaderMaterial:
	if _marked == _marks.size():
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE
		var mesh := Models.part(plane, ShaderMaterial.new())
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mesh)
		_marks.append(mesh)
	var mark := _marks[_marked]
	_marked += 1
	mark.visible = true
	mark.global_transform = Transform3D(basis, _on_floor(at) + Vector3.UP * (0.022 if shader == SLIDE else 0.034))
	var material := mark.material_override as ShaderMaterial
	if material.shader != shader:
		material.shader = shader
		material.render_priority = 2 if shader == WARNING else (1 if shader == MELT else 0)
	return material


## 同类湿迹一次求并集，只在最外缘画亮边，交叠处不重复混色。
func _wet_floor(ice: bool) -> void:
	var spots := PackedVector4Array()
	var bounds := Rect2()
	for patch in battle.patches:
		if (patch.speed > 1.0) != ice:
			continue
		var at := Vector2(patch.at.x, patch.at.z)
		var box := Rect2(at, Vector2.ZERO).grow(patch.radius)
		bounds = box if spots.is_empty() else bounds.merge(box)
		var fade := clampf((patch.expires - battle.ticks + 1) / 22.0, 0.12, 1.0)
		spots.append(Vector4(at.x, at.y, patch.radius, fade))
		if spots.size() == PATCH_BATCH:
			_pool(bounds, spots, ice)
			# 材质仍引用上一批，不能原地清空或覆写它。
			spots = PackedVector4Array()
	if not spots.is_empty():
		_pool(bounds, spots, ice)


func _pool(bounds: Rect2, spots: PackedVector4Array, ice: bool) -> void:
	var at := bounds.get_center()
	var wet := _mark(Vector3(at.x, 0, at.y), Basis.from_scale(Vector3(bounds.size.x, 1, bounds.size.y)), SLIDE)
	wet.set_shader_parameter("ice", ice)
	wet.set_shader_parameter("count", spots.size())
	spots.resize(PATCH_BATCH)
	wet.set_shader_parameter("spots", spots)


func _show_shots() -> void:
	_marked = 0
	if not battle.patches.is_empty():
		_wet_floor(false)
		_wet_floor(true)
	var seen := {}
	for shot in battle.shots:
		seen[shot.id] = true
		if not _shots.has(shot.id):
			_shots[shot.id] = [_take(shot.def), shot.def]
			if shot.def.look == &"pasta" and not _pasta.is_empty():
				# 出手时已扣一张。反弹换主人后仍保留原来的饼。
				var layer := clampi(shot.owner.sheets, 0, 4) if "sheets" in shot.owner else 0
				_shots[shot.id].append(layer)
				_shots[shot.id][0].get_child(0).mesh = _pasta[layer]
		if shot.def.look == &"pasta" and not _pasta.is_empty():
			var node: Node3D = _shots[shot.id][0]
			node.global_transform = Lasagna.flight(shot, _shots[shot.id][2])
			node.get_child(0).set_blend_shape_value(0, Lasagna.curl(shot.def.life_ticks - shot.life))
			continue
		var spin := -shot.life * (0.22 if shot.def.big or shot.def.look in TUMBLE else 0.0)
		var aim := Basis.looking_at(shot.flight.normalized()) if not shot.flight.is_zero_approx() else Basis.IDENTITY
		var height: float = shot.height() + (lift.call(shot.at) if lift.is_valid() else 0.0)
		if shot.def.id == &"pearl" and shot.team == &"foes":
			# 离开吸管才放大；玩家真珠只有相同的 look，不改变判定或预警宽度。
			var grow := smoothstep(0.0, 3.0, shot.def.life_ticks - shot.life)
			aim = aim.scaled(Vector3.ONE * lerpf(1.0, Tea.FLIGHT_SCALE, grow))
		if shot.def.arc_height > 0 and shot.team == &"foes":
			# 落点圈在扔出去之前就播完了，飞着的时候地上不再画。
			spin = -shot.life * 0.12
		elif shot.def.charge_ticks > 0 or shot.def.look == &"ally_phantom":
			height = 0.12
			var ghosts: Node3D = _shots[shot.id][0].get_child(0)
			for i in ghosts.get_child_count():
				var copy: Node3D = ghosts.get_child(i)
				copy.visible = i == 0 or shot.life < shot.def.life_ticks - i
				copy.rotation.x = 0.0 if shot.warning > 0 else deg_to_rad(22)
			if shot.warning > 0:
				var way := shot.flight.normalized()
				var length := maxf(0.01, battle.reach_to_wall(shot.at, way, shot.flight.length() * shot.life / 60.0))
				var mark := _mark(shot.at + way * length * 0.5, aim.scaled_local(Vector3(shot.def.radius * 2, 1, length)), WARNING)
				mark.set_shader_parameter("lane", true)
				mark.set_shader_parameter("progress", 1.0 - float(shot.warning) / shot.def.charge_ticks)
		_shots[shot.id][0].global_transform = Transform3D(aim * Basis(Vector3.RIGHT, spin), shot.at + Vector3.UP * height)
		_shots[shot.id][0].visible = not items.wraps(shot)
	for id: int in _shots.keys():
		if not seen.has(id):
			_shots[id][0].visible = false
			_idle[_shots[id][1]].append(_shots[id][0])
			_shots.erase(id)
	_show_coats()


## 被裹了酱的飞行物，外面套一团更大的酱，跟着它飞。
func _show_coats() -> void:
	var seen := {}
	for shot in battle.shots:
		if shot.coat == null:
			continue
		seen[shot.id] = true
		if not _coats.has(shot.id):
			var sauce: Resource = _sauce_of.get(shot.coat.holder.rule.id, Sauces.ALL[0])
			var idle: Array = _spare_coats.get_or_add(sauce, [])
			var node: Node3D = idle.pop_back() if not idle.is_empty() else null
			if node == null:
				node = Models.part(Models.ball(1.0), SauceShots.body(sauce, 7.0))
				add_child(node)
			node.visible = true
			_coats[shot.id] = [node, sauce]
		_coats[shot.id][0].transform = _shots[shot.id][0].transform.scaled_local(Vector3(1.5, 1.4, 2.1) * shot.def.radius)
	for id: int in _coats.keys():
		if not seen.has(id):
			_coats[id][0].visible = false
			_spare_coats[_coats[id][1]].append(_coats[id][0])
			_coats.erase(id)


# --- 事件 ---------------------------------------------------------------

func present(delta: float) -> void:
	if battle.held:
		# 等着站起来的那一段，整场战斗定住：别的画面都停在这一步，只走复活演出。
		_show_sparks(delta)
		numbers.present(delta)
		tide.bits.present(delta)
		rebirth.present(battle, delta, _on_floor)
		lilies.present(battle, delta)
		return
	_show_shots()
	_lit.clear()
	for e in battle.events:
		match e.kind:
			&"hit":
				if e.dealt and e.has("shield"):
					# 被屏障挡下：身子不闪，也不飘数字。火花迸在武器碰到水晶片的地方；碎掉的那一片由它身边那一圈自己画。
					var broke: bool = e.get("chipped", false)
					_burst(_face_of(e), (0.95 if e.shield == 0 else 0.70) if broke else 0.36, SHIELD, 0.16 if broke else 0.12)
				elif e.dealt and e.has("plate"):
					# 打在饼盾上：身子不闪，数字换成饼的颜色。
					_burst(_face_of(e) + Vector3.UP * 0.1, 0.5, SHIELD, 0.14)
					numbers.damage(e)
				elif e.dealt:
					if not (e.target is Fighter and e.lost <= 0.0):
						# 被护盾整个挡下的，身上不冒火花，罩子自己会亮。
						var crit: bool = e.get("crit", false)
						_burst(e.at + Vector3.UP * chest(e.target), (0.42 if e.amount < 15.0 else 0.75) * (1.7 if crit else 1.0), CRIT if crit else _hit_tint(e), 0.22 if crit else 0.16)
					numbers.damage(e)
			&"status_bite":
				numbers.bite(e)
			&"both_hit":
				_link(e.first.global_position + Vector3.UP * chest(e.first), e.second.global_position + Vector3.UP * chest(e.second))
			&"cut":
				_burst(e.at + Vector3.UP * 0.72, 0.38, Color("ffe08a"), 0.18)
			&"reflect":
				_burst(e.at + Vector3.UP * 0.72, 1.15, Color("bff5ee"), 0.26)
			&"shot_end":
				if e.shot.def.look == &"sesame":
					if e.hit:
						_burst(e.at + Vector3.UP * 0.72, 0.24, Color("fff3d6"), 0.12)
					else:
						sesame.land(e.shot, _on_floor)
					continue
				if e.shot.def.look == &"sugar_glob":
					# 摊开的糖和汽由 more_fx.gd 画。
					continue
				if e.faint and e.shot.def.look != &"snowball":
					_faint(e.at + Vector3.UP * 0.72, e.shot.def.blast_radius)
					continue
				if e.shot.def.look == &"frost":
					_burst(e.at + Vector3.UP * 0.6, 0.82, Color("a0e6ff"), 0.25)
					continue
				if e.shot.def.look == &"snowball":
					_melts.append(Vector4(e.at.x, e.at.y, e.at.z, 0.0))
					if not e.faint:
						_burst(e.at + Vector3.UP * 0.28, e.shot.def.blast_radius * 0.68, Color("ffe5db"), 0.16)
					continue
				var from: Resource = _sauce_of.get(e.shot.def.origin())
				# 没炸成的只是落地，不画那一大朵。
				_burst(e.at + Vector3.UP * 0.72, maxf(e.shot.def.blast_radius, 0.22) if e.bang else 0.22, from.color if from != null else Color("fff3d6"), 0.24 if e.bang else 0.12)
				if from != null:
					_splat(e.at, maxf(e.shot.def.radius * 3.2, e.shot.def.span * 0.7), from.color)
			&"blast":
				if e.faint:
					_faint(e.at + Vector3.UP * 0.45, e.radius)
					continue
				# by 空着的是弹自己命中时炸的，用弹的颜色。
				var from: Resource = _sauce_of.get(e.by if e.by != &"" else e.shot.def.origin())
				_burst(e.at + Vector3.UP * 0.45, e.radius, from.color if from != null else (TRIGGER if e.by != &"" else WEAPON), 0.26)
				if from != null:
					_splat(e.at, e.radius * 1.9, from.color)
			&"spray":
				var from: Resource = _sauce_of.get(e.shot.origin())
				if from != null:
					_burst(e.at + Vector3.UP * 0.75, 0.55, from.color, 0.16)
			&"commit":
				if e.run.owner is Fighter and e.run.sauce != null:
					_spill(e.run)
			&"foe_down":
				_burst(e.at + Vector3.UP * 0.5, 1.1, Color("f7efe2"), 0.34)
			&"foe_left":
				# 寿司放出来的小东西各有各的散法，见 sushi_view.gd。
				if not e.foe is Morsel:
					_burst(e.at + Vector3.UP * 0.6, 2.4 if e.foe.leaving else 0.9, SHIELD if e.foe.leaving else Color("f7efe2"), 0.34)
			&"foe_enter":
				if e.foe.keeper != null:
					_burst(e.foe.global_position + Vector3.UP * 0.2, 0.9, Color("c3e2e6"), 0.24)
					var hole := _on_floor(e.foe.global_position)
					surf.drops.ring(hole + Vector3.UP * 0.06, 0.3, 12, 1.0, 2.2, 0.036, 0.6, hole.y)
			&"cracked":
				_burst(e.foe.global_position + Vector3.UP * 1.0, 1.9, SHIELD, 0.36)
				numbers.word(e.foe.global_position, "破盾", NumbersView.Look.WORD)
			&"plate_broken":
				numbers.word(e.foe.global_position, "盾碎", NumbersView.Look.WORD)
			&"shield_moved":
				_burst(e.to.global_position + Vector3.UP * chest(e.to), 0.8, SHIELD, 0.2)
			&"shield_back":
				_burst(e.foe.global_position + Vector3.UP * 1.1, 1.2, SHIELD, 0.26)
			&"slam":
				# 每次砸地都溅一圈水珠；放出冲击波时，水浪那边还会再溅一圈大的。
				if e.foe.def.look in Strokes.DRY:
					continue
				var hole := _on_floor(e.at)
				surf.drops.ring(hole + Vector3.UP * 0.06, e.strike.reach * 0.75, 12, 1.3, 1.9, 0.036, 0.6, hole.y)
			&"seed_burst":
				_burst(e.at + Vector3.UP * 0.4, e.seed.def.radius * 1.3, Color("c3e2e6"), 0.26)
				var pool := _on_floor(e.at)
				surf.drops.ring(pool + Vector3.UP * 0.1, 0.22, 26, 1.7, 4.0, 0.05, 0.95, pool.y)
				surf.drops.ring(pool + Vector3.UP * 0.06, e.seed.def.radius * 0.7, 14, 1.2, 1.9, 0.036, 0.6, pool.y)
			&"broken":
				_burst(e.foe.global_position + Vector3.UP * 0.8, 1.6, Color("ffe08a"), 0.34)
				numbers.word(e.foe.global_position, "破韧", NumbersView.Look.WORD)
			&"converted":
				_burst(e.at + Vector3.UP * 0.72, 0.44, Color("84ebcb"), 0.18)
			&"perfect_dodge":
				_burst(e.at + Vector3.UP * 0.8, 1.3, Color("bfe4ff"), 0.3)
				numbers.word(e.fighter.global_position, "完美闪避", NumbersView.Look.WORD)
			&"gold":
				numbers.word(e.at, "+%d 金" % e.amount, NumbersView.Look.GOLD)
			&"healed":
				numbers.word(e.fighter.global_position, "+%d" % roundi(e.amount), NumbersView.Look.HEAL)
			&"pulled":
				_ribbon(e.from, e.to)
			&"revived" when not rebirth.holds(e.fighter):
				# 有专门演出的归 twin/rebirth.gd，别的只在脚下荡一圈。
				scraps._ring(_on_floor(e.fighter.global_position), 1.5, SHIELD, Color("f7efe2"), 0.55, 0.12, 1.0)
			&"revive" when not rebirth.holds(e.fighter):
				_burst(e.fighter.global_position + Vector3.UP * 0.8, 1.4, Color("d9ffe9"), 0.4)
	for beam in battle.beams:
		if beam.run.clock % 4 == 0:
			_burst(beam.to + Vector3.UP * 0.9, beam.strike.beam.radius * (2.6 if beam.blocked else 1.8), Color("ffe9c4"), 0.14)
			_splat(beam.from.lerp(beam.to, randf_range(0.25, 1.0)), beam.strike.beam.radius * 2.2, Color("ffeac5" if beam.strike.beam.look == &"milk" else "5c2110"))
	_show_melts(delta)
	for i in range(_marked, _marks.size()):
		_marks[i].hide()
	_show_sparks(delta)
	_show_splats(delta)
	_show_ribbons(delta)
	_show_link(delta)
	numbers.present(delta)
	moves.present(battle.events, delta)
	carpets.present(battle.goos, delta)
	strokes.present(battle, _on_floor)
	scraps.present(battle, delta, _on_floor)
	more.present(battle, delta, _on_floor)
	items.present(battle, delta, _on_floor)
	talents.present(battle, delta, _on_floor)
	surf.present(battle, delta, _on_floor)
	sesame.present(battle, delta, _on_floor)
	rebirth.present(battle, delta, _on_floor)
	tide.present(battle, delta, _on_floor)
	lilies.present(battle, delta)


func _show_melts(delta: float) -> void:
	if battle.patches.is_empty():
		_melts.clear()
	for i in range(_melts.size() - 1, -1, -1):
		var spot := _melts[i]
		spot.w += delta
		if spot.w >= MELT_SECONDS:
			_melts.remove_at(i)
			continue
		_melts[i] = spot
		var at := Vector3(spot.x, spot.y, spot.z)
		var sheet := Basis(Vector3.UP, at.x + at.z).scaled(Vector3(2.4, 1, 2.4))
		_mark(at, sheet, MELT).set_shader_parameter("age", spot.w / MELT_SECONDS)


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


## 紧挨着刚炸过一处：只留一圈很淡的边，不再叠火花和酱渍。伤害和范围照旧。
func _faint(at: Vector3, size: float) -> void:
	_burst(at, size, Color(1.0, 0.96, 0.86, 0.30), 0.12)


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
		_sparks.set_instance_color(shown, Color(_tint[i], (1.0 - t) * 0.55 * _tint[i].a))
		shown += 1
	_sparks.visible_instance_count = shown


## 武器打出来的用暖白；酱引出来的、或正在出的是酱招，就用那种酱的颜色；其余道具用青色。
func _hit_tint(e: Dictionary) -> Color:
	if _sauce_of.has(e.by):
		return _sauce_of[e.by].color.lightened(0.25)
	if e.by != &"":
		return TRIGGER
	# 敌人死了，他留下的飞行物还会打中人。
	var from: Variant = e.get("owner")
	if is_instance_valid(from) and from is Fighter and from.run != null and from.run.id == e.action and from.run.sauce != null:
		return from.run.sauce.color.lightened(0.25)
	return WEAPON


# --- 地上的酱 -----------------------------------------------------------

func _lay_splats() -> void:
	_splat_at.resize(MAX_SPLATS)
	_splat_tint.resize(MAX_SPLATS)
	_splat_left.resize(MAX_SPLATS)
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE
	_splats.transform_format = MultiMesh.TRANSFORM_3D
	_splats.use_colors = true
	_splats.use_custom_data = true
	_splats.mesh = sheet
	_splats.instance_count = MAX_SPLATS
	_splats.visible_instance_count = 0
	_splats.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800))
	var node := MultiMeshInstance3D.new()
	node.multimesh = _splats
	node.material_override = ShaderMaterial.new()
	node.material_override.shader = SPLAT
	# 压在攻击预警下面，不挡提示。
	node.material_override.render_priority = -2
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## 横扫和甩酱沿途洒在地上的几滩。
func _spill(run: RefCounted) -> void:
	var s: StrikeDef = run.def.strikes[0]
	if s.shape != StrikeDef.Shape.ARC:
		return
	var middle: Vector3 = run.owner.global_position
	for i in 4:
		var way: Vector3 = Vector3(run.owner.facing).rotated(Vector3.UP, WeaponPath.angle(s, (i + 0.5) / 4.0))
		_splat(middle + way * (s.reach + randf_range(-0.7, 0.25)), randf_range(0.45, 0.95), run.sauce.color)


func _splat(at: Vector3, size: float, color: Color) -> void:
	var i := _splat_next
	_splat_next = (_splat_next + 1) % MAX_SPLATS
	# 错开一点高度，几滩叠在一起时不闪。
	_splat_at[i] = Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(size, 1, size)), _on_floor(at) + Vector3.UP * (0.012 + 0.0002 * i))
	_splat_tint[i] = SauceShots.ink(color)
	_splat_left[i] = 1.0


## 地面有高低的场地改写它。
func _on_floor(at: Vector3) -> Vector3:
	return Vector3(at.x, 0.0, at.z)


func _show_splats(delta: float) -> void:
	var shown := 0
	for i in MAX_SPLATS:
		if _splat_left[i] <= 0.0:
			continue
		_splat_left[i] -= delta / 1.3
		_splats.set_instance_transform(shown, _splat_at[i])
		_splats.set_instance_color(shown, Color(_splat_tint[i], 0.72 * clampf(_splat_left[i] * 1.8, 0.0, 1.0)))
		_splats.set_instance_custom_data(shown, Color(fposmod(i * 0.377, 1.0), 0, 0, 0))
		shown += 1
	_splats.visible_instance_count = shown


# --- 一下打中两个 -------------------------------------------------------

## 打在身上哪么高的地方。飘着的、待在碗里的、躺在地上的各不一样，火花才在各自身上。
static func chest(body: Node3D) -> float:
	if "nested" in body:
		return 1.28 if body.nested else (0.4 if body.fallen else 1.15)
	return 0.5 if body.get("duo") != null else 0.7


## 武器碰到身子外面那层水晶片的地方。
static func _face_of(e: Dictionary) -> Vector3:
	var who: Variant = e.get("owner")
	var way: Vector3 = who.global_position - e.at if is_instance_valid(who) else Vector3.ZERO
	way.y = 0.0
	return e.at + way.normalized() * minf(way.length(), e.target.def.radius + 0.22) + Vector3.UP * chest(e.target)


## 两头尖、中间粗的一条，长 1 米，沿 Z。
func _spindle() -> ArrayMesh:
	var points := PackedVector3Array()
	for side: Vector3 in [Vector3.RIGHT, Vector3.UP]:
		points.append_array([Vector3.FORWARD * 0.5, side, -side, Vector3.BACK * 0.5, -side, side])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## 两处火花中间闪一道短光。叠在一起的两个身体，光就竖着。
func _link(from: Vector3, to: Vector3) -> void:
	var way := to - from
	if way.length() < 0.5:
		way = Vector3.UP * 0.5
	var long := way.length() + 0.5
	var side := way.normalized().cross(Vector3.UP if absf(way.normalized().y) < 0.9 else Vector3.RIGHT).normalized()
	_flash_line.global_transform = Transform3D(Basis(side, way.normalized().cross(side), way.normalized()), (from + to) * 0.5)
	_flash_line.set_meta(&"long", long)
	_flash_line.visible = true
	_flash_age = 0.0


func _show_link(delta: float) -> void:
	if not _flash_line.visible:
		return
	var t := _flash_age / LINK_SECONDS
	_flash_age += delta
	if t >= 1.0:
		_flash_line.visible = false
		return
	var thick := 0.15 * (1.0 - t * t)
	_flash_line.scale = Vector3(thick, thick, _flash_line.get_meta(&"long") * lerpf(0.75, 1.1, t))
	_flash_line.material_override.albedo_color.a = 0.85 * (1.0 - t)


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
