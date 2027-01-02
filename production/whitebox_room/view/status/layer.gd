extends Node3D
## 五种状态里“长在身边”的那些东西，所有敌人和玩家共用，一次画完：
##   冰晶   冻伤时从脚边长出来一圈，冻结时更大
##   画片   燃烧的火苗、中毒的黏泡、反胃时头顶的漩涡
##   碎屑   每跳掉的冰屑、蹦的火星、破泡溅的黏液，抛出去就不管
##   画面   单人反胃时整个画面慢慢歪，见 reel.gdshader
## 贴在身上的霜、焦边和霉斑见 marks.gd。要在所有画面都摆到最后的位置以后再调 present。
## 数量有上限：中状态的越多，碎屑先没，再是每只身上的份数变少，每种至少留一份看得见的。

const Battle = preload("res://combat/battle.gd")
const Statuses = preload("res://combat/statuses.gd")
const Marks = preload("marks.gd")
const Models = preload("../models.gd")
const Toss = preload("../toss.gd")
const CARDS = preload("cards.gdshader")
const REEL = preload("reel.gdshader")
const MAX_CARDS := 420
const MAX_ICE := 480
## 这么多只以内全画；到 FULL 只时只剩最少的一份。
const FEW := 10
const FULL := 40
## 同一步里最多给几次跳伤抛碎屑。
const MOST_BITES := 10
enum { FLAME, BUBBLE, SWIRL }

## 单人反胃时画面歪几成，0 关掉，1 是原本的样子。以后做设置时改这一个数。
static var reeling := 1.0

var battle: Battle

var _now := 0.0
var _cards := MultiMesh.new()
var _card_node := MultiMeshInstance3D.new()
var _ice := MultiMesh.new()
var _ice_node := MultiMeshInstance3D.new()
var _flakes: Toss
var _sparks: Toss
var _drips: Toss
var _glass := ColorRect.new()
var _reel := ShaderMaterial.new()
var _card_count := 0
var _ice_count := 0


func _init() -> void:
	top_level = true
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE
	var paint := ShaderMaterial.new()
	paint.shader = CARDS
	paint.render_priority = 2
	_cards.use_custom_data = true
	_many(_card_node, _cards, sheet, MAX_CARDS, paint)
	var frost := Models.paint(Color("d3e4ea"), 0.34, 0.10)
	frost.vertex_color_use_as_albedo = true
	_many(_ice_node, _ice, _crystal(), MAX_ICE, frost)
	_flakes = Toss.new(_crystal(), 72, {"pale": Color("eef5f5"), "dark": Color("a9c4d0"), "gravity": 7.5, "bounce": 0.25, "spin": 9.0, "roughness": 0.35, "glow": 0.12})
	var bead := SphereMesh.new()
	bead.radius = 0.5
	bead.height = 1.0
	bead.radial_segments = 8
	bead.rings = 4
	_sparks = Toss.new(bead, 48, {"pale": Color("f2b765"), "dark": Color("d9702c"), "gravity": 5.5, "bounce": 0.35, "stretch": 1.1, "roughness": 0.9, "glow": 0.85})
	_drips = Toss.new(bead, 48, {"pale": Color("8fb69f"), "dark": Color("3f7264"), "gravity": 9.0, "bounce": 0.0, "stretch": 0.5, "roughness": 0.25, "glow": 0.0})
	for toss: Toss in [_flakes, _sparks, _drips]:
		add_child(toss)
	# 比界面低一层：只歪场景，血条、提示和准星都不动。
	var under := CanvasLayer.new()
	under.layer = 0
	add_child(under)
	_reel.shader = REEL
	_glass.material = _reel
	_glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glass.hide()
	under.add_child(_glass)


func _many(node: MultiMeshInstance3D, many: MultiMesh, mesh: Mesh, count: int, paint: Material) -> void:
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = count
	many.visible_instance_count = 0
	# 实例到处移动，不为裁剪反复重算范围。
	many.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 40, 800))
	node.multimesh = many
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.hide()
	add_child(node)


## 一根六棱的冰晶，底下粗、尖朝上，长 1。底色发青，尖上发白。
static func _crystal() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var low := Color("8fb0c0")
	var high := Color("f4f9f8")
	for i in 6:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0) * (0.17 if i % 2 == 0 else 0.13)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 6.0) * (0.13 if i % 2 == 0 else 0.17)
		var up_a := a * 0.86 + Vector3.UP * 0.62
		var up_b := b * 0.86 + Vector3.UP * 0.62
		for corner: Array in [[a, low], [up_a, high.lerp(low, 0.45)], [b, low], [b, low], [up_a, high.lerp(low, 0.45)], [up_b, high.lerp(low, 0.45)], [up_a, high.lerp(low, 0.45)], [Vector3(0.02, 1.0, 0.03), high], [up_b, high.lerp(low, 0.45)]]:
			tool.set_color(corner[1])
			tool.add_vertex(corner[0])
	tool.generate_normals()
	return tool.commit()


func setup(target: Battle) -> void:
	battle = target


## bodies 是 [目标, marks] 的一串，玩家放在前面。
func present(delta: float, bodies: Array[Array]) -> void:
	_now += delta
	var busy := 0
	var found := {}
	for pair in bodies:
		found[pair[0]] = pair[1]
		if pair[1].any():
			busy += 1
	_hear(found, busy)
	_card_count = 0
	_ice_count = 0
	if busy > 0:
		var crowd := clampf(1.0 - float(busy - FEW) / (FULL - FEW), 0.0, 1.0)
		var eye := get_viewport().get_camera_3d()
		for pair in bodies:
			if pair[1].any():
				pair[1].dress(_now)
				_surround(pair[1], crowd, eye.global_basis if eye != null else Basis.IDENTITY)
	_cards.visible_instance_count = _card_count
	_card_node.visible = _card_count > 0
	_ice.visible_instance_count = _ice_count
	_ice_node.visible = _ice_count > 0
	if _card_count > 0:
		_card_node.material_override.set_shader_parameter("now", fposmod(_now, 600.0))
	for toss: Toss in [_flakes, _sparks, _drips]:
		toss.present(delta)
	_lurch(bodies)


# --- 事件 ---------------------------------------------------------------

func _hear(found: Dictionary, busy: int) -> void:
	var bites := 0
	for e in battle.events:
		match e.kind:
			&"status_on":
				if found.has(e.target):
					found[e.target].kick(e.status, 1.0 if e.fresh else 0.4)
			&"status_bite":
				var marks: Marks = found.get(e.target)
				if marks != null:
					marks.kick(e.status, 0.55)
				bites += 1
				if bites <= MOST_BITES and busy < FULL:
					_shed(e.status, marks, e.at, 1 if busy > FEW * 2 else 2)


## 跳一下掉的东西。marks 是空的说明这一下把它打没了，就从原地掉。
func _shed(id: StringName, marks: Marks, at: Vector3, count: int) -> void:
	var size := 0.5
	var from := at + Vector3.UP * 0.5
	var out := Vector3.ZERO
	if marks != null:
		marks.measure()
		var body: Transform3D = marks.place.call()
		size = marks.girth(body)
		var list: Array = {&"frostbite": marks.feet, &"burn": marks.rim, &"poison": marks.sides}.get(id, [])
		if not list.is_empty():
			from = list[floori(_now * 7.0 + marks.seed * 20.0) % list.size()].world()
		out = (from - body.origin) * Vector3(1, 0, 1)
		out = out.normalized() * 0.9
		if id == &"frostbite":
			from.y += size * 0.35
	var low := at.y if marks == null else (marks.place.call() as Transform3D).origin.y
	match id:
		&"frostbite":
			# 一片大的，旁边带一两粒碎的。
			_flakes.throw(from, out * 0.9 + Vector3.UP * 1.9, clampf(size * 0.50, 0.16, 0.46), 0.75, 0.15, low)
			for i in count:
				_flakes.throw(from, (out * 1.3 + Vector3.UP * 1.5).rotated(Vector3.UP, 1.1 * (i * 2 - 1)), clampf(size * 0.22, 0.09, 0.2), 0.6, 0.6, low)
		&"burn":
			_sparks.throw(from, out * 0.6 + Vector3.UP * 2.7, clampf(size * 0.13, 0.055, 0.12), 0.85, 0.0, low)
			if count > 1:
				_sparks.throw(from, out.rotated(Vector3.UP, 1.4) * 0.9 + Vector3.UP * 1.9, clampf(size * 0.08, 0.04, 0.08), 0.6, 0.8, low)
		&"poison":
			for i in count + 1:
				_drips.throw(from, out.rotated(Vector3.UP, 0.9 * (i - 1)) * 0.8 + Vector3.UP * (1.3 + 0.3 * i), clampf(size * 0.12, 0.05, 0.11), 0.6, 0.35 * i, low)


# --- 身边 ---------------------------------------------------------------

func _surround(marks: Marks, crowd: float, eye: Basis) -> void:
	marks.measure()
	var body: Transform3D = marks.place.call()
	var size := marks.girth(body)
	var high := marks.tall(body)
	var cold: float = marks.shown[&"frostbite"]
	var iced: float = marks.shown[&"freeze"]
	if cold > 0.0 or iced > 0.0:
		_grow_ice(marks, body, size, maxf(cold, iced), iced, crowd)
	if marks.shown[&"burn"] > 0.0:
		_light(marks, size, marks.shown[&"burn"], crowd, eye)
	if marks.shown[&"poison"] > 0.0:
		_froth(marks, size, marks.shown[&"poison"], crowd, eye)
	if marks.shown[&"nausea"] > 0.0:
		_spin(marks, body, size, high, marks.shown[&"nausea"], eye)


## 脚边一圈冰晶，朝外斜着长。
func _grow_ice(marks: Marks, body: Transform3D, size: float, cold: float, iced: float, crowd: float) -> void:
	var step := 1 if crowd > 0.45 else 2
	for i in range(0, marks.feet.size(), step):
		if _ice_count >= MAX_ICE:
			return
		var at := marks.feet[i].world()
		var out := (at - body.origin) * Vector3(1, 0, 1)
		if out.length() < 0.02:
			continue
		out = out.normalized()
		at.y = lerpf(at.y, (body * Vector3(0, marks.box.position.y, 0)).y, 0.6)
		for k in 2 if crowd > 0.2 else 1:
			var odd := _odd(marks.seed, i * 2 + k)
			var way := out.rotated(Vector3.UP, (odd - 0.5) * 1.1 + 0.34 * k)
			var up := (Vector3.UP * lerpf(0.75, 1.7, _odd(marks.seed, i + 31 * k)) + way).normalized()
			# 一根一根先后冒出来，跳伤时一起抖长一点。
			var grown := smoothstep(0.35 * odd, 0.55 + 0.45 * odd, cold)
			var length := size * lerpf(0.42, 0.78, _odd(marks.seed, i * 5 + k)) * (0.62 if k == 1 else 1.0)
			length *= grown * (1.0 + 0.34 * iced + 0.16 * marks.pop[&"frostbite"] + 0.30 * marks.pop[&"freeze"]) * lerpf(0.72, 1.0, marks.weight)
			if length < 0.02 or _ice_count >= MAX_ICE:
				continue
			var side := up.cross(Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT).normalized()
			_ice.set_instance_transform(_ice_count, Transform3D(Basis(side, up, side.cross(up)).scaled_local(Vector3(length * 0.9, length, length * 0.9)), at - way * size * 0.10 - up * length * 0.12))
			_ice_count += 1


## 轮廓上沿的几簇火苗。
func _light(marks: Marks, size: float, strength: float, crowd: float, eye: Basis) -> void:
	var most := mini(marks.rim.size(), 5 if marks.weight >= 1.0 else 3)
	var count := maxi(roundi(most * lerpf(0.4, 1.0, crowd)), mini(most, 2))
	var side := eye.x
	for i in count:
		var spot: Marks.Spot = marks.rim[i * marks.rim.size() / count]
		if not spot.seen():
			continue
		var odd := _odd(marks.seed, i + 3)
		var tall := clampf(size * lerpf(0.66, 1.08, odd), 0.20, 1.20) * smoothstep(0.25 * odd, 0.6 + 0.4 * odd, strength)
		tall *= (1.0 + 0.40 * marks.pop[&"burn"]) * lerpf(0.60, 1.0, marks.weight)
		# 正对镜头左右，竖着往上。
		var at := spot.world() + Vector3.UP * tall * 0.33 + eye.z * 0.06
		_card(Transform3D(Basis(side * tall * 0.95, Vector3.UP * tall, eye.z), at), FLAME, odd, minf(strength * 1.4, 1.0), 0.0)


## 霉斑上冒的黏泡：鼓起来、破掉、换一处再冒。
func _froth(marks: Marks, size: float, strength: float, crowd: float, eye: Basis) -> void:
	var count := mini(marks.sides.size(), maxi(roundi(4 * lerpf(0.3, 1.0, crowd) * lerpf(0.6, 1.0, marks.weight)), 1))
	for i in count:
		var odd := _odd(marks.seed, i + 11)
		var turn := _now * lerpf(0.62, 0.95, odd) + odd * 7.0
		var along := fposmod(turn, 1.0)
		var which := (floori(turn) * 2 + i * marks.sides.size() / count) % marks.sides.size()
		var spot: Marks.Spot = marks.sides[which]
		if not spot.seen():
			continue
		var big := clampf(size * lerpf(0.26, 0.44, _odd(marks.seed, floori(turn) + i * 9)), 0.09, 0.42) * lerpf(0.60, 1.0, strength)
		# 慢慢鼓、快到头时颤一下，破的时候散开。
		big *= ease(minf(along / 0.72, 1.0), 0.45) * (1.0 + 0.05 * sin(_now * 21.0) * smoothstep(0.6, 0.86, along)) * (1.0 + 0.5 * smoothstep(0.87, 1.0, along))
		var at := spot.world() + eye.z * (big * 0.5 + 0.05) + Vector3.UP * big * (0.15 + 0.35 * along)
		_card(Transform3D(Basis(eye.x * big, eye.y * big, eye.z), at), BUBBLE, odd, minf(strength * 1.6, 1.0), along)


## 头顶一圈歪歪扭扭的漩涡，平躺着，朝镜头抬起来一些。
func _spin(marks: Marks, body: Transform3D, size: float, high: float, strength: float, eye: Basis) -> void:
	var wide: float = clampf(size * 1.85, 0.72, 2.3) * strength * (1.0 + 0.15 * marks.pop[&"nausea"]) * lerpf(0.80, 1.0, marks.weight)
	var t := _now * 1.7 + marks.seed * 20.0
	var at := body.origin + Vector3.UP * (body.basis * Vector3.UP).normalized().y * (high + marks.box.position.y * body.basis.y.length() + clampf(size * 0.46, 0.22, 0.75))
	at += (eye.x * sin(t) + Vector3.UP * 0.35 * sin(t * 1.63)) * wide * 0.07
	var flat := eye.x.cross(Vector3.UP).normalized()
	# 抬到能看清一圈一圈，又还像个顶在头上的圈。
	var face := (Vector3.UP * 0.62 + eye.z * 0.80).normalized().rotated(eye.x, 0.13 * sin(t * 0.81)).rotated(flat, 0.16 * sin(t * 0.67))
	var right := eye.x.slide(face).normalized()
	_card(Transform3D(Basis(right * wide, face.cross(right) * wide, face), at), SWIRL, marks.seed, strength, 0.0)


func _card(at: Transform3D, kind: int, odd: float, strength: float, along: float) -> void:
	if _card_count >= MAX_CARDS:
		return
	_cards.set_instance_transform(_card_count, at)
	_cards.set_instance_custom_data(_card_count, Color(kind, odd, strength, along))
	_card_count += 1


## 每个身体的花样不同，但不用真的随机数，重放时一样。
static func _odd(from: float, i: int) -> float:
	return fposmod(sin((from * 91.0 + i * 13.0) * 12.9898) * 43758.5453, 1.0)


# --- 画面 ---------------------------------------------------------------

## 只有一个人玩时才歪；几个人共用一个画面，不能让别人跟着晕。
func _lurch(bodies: Array[Array]) -> void:
	var much := 0.0
	if battle.fighters.size() == 1 and reeling > 0.0:
		for pair in bodies:
			if pair[0] == battle.fighters[0]:
				much = pair[1].shown[&"nausea"]
	_glass.visible = much > 0.0
	if much > 0.0:
		_reel.set_shader_parameter("amount", smoothstep(0.0, 1.0, much) * reeling)
		_reel.set_shader_parameter("now", fposmod(_now, 600.0))


# --- 预热 ---------------------------------------------------------------

## 每样各亮一份，第一次中状态时不用现编译。
func show_off(at: Vector3) -> void:
	for kind in 3:
		_cards.set_instance_transform(kind, Transform3D(Basis.from_scale(Vector3.ONE * 0.5), at + Vector3(0.3 * kind, 1.0, 0)))
		_cards.set_instance_custom_data(kind, Color(kind, 0.3, 1.0, 0.5))
	_cards.visible_instance_count = 3
	_card_node.show()
	_ice.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.4), at + Vector3.UP * 0.2))
	_ice.visible_instance_count = 1
	_ice_node.show()
	for toss: Toss in [_flakes, _sparks, _drips]:
		toss.throw(at + Vector3.UP, Vector3.UP, 0.2, 2.0)
		toss.present(0.0)
	_reel.set_shader_parameter("amount", 0.0)
	_glass.show()


func rest() -> void:
	_cards.visible_instance_count = 0
	_card_node.hide()
	_ice.visible_instance_count = 0
	_ice_node.hide()
	for toss: Toss in [_flakes, _sparks, _drips]:
		toss.rest()
	_glass.hide()
