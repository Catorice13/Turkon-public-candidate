extends Node3D
## 五种状态里“长在身边”的那些东西，所有敌人和玩家共用，一次画完：
##   冰晶   冻伤时从脚边长出来一圈，冻结时更大
##   雾     燃烧往上飘的热雾、中毒绕着身子沉下去的毒雾，几层前后错开，身前身后都有，走动时拖在后面
##   漩涡   反胃时头顶那一圈
##   碎屑   每跳掉的冰屑、飘的火星，抛出去就不管
##   画面   单人反胃时整个画面慢慢歪，见 reel.gdshader
## 贴在身上的霜、焦边和霉斑见 marks.gd。要在所有画面都摆到最后的位置以后再调 present。
## 数量有上限：中状态的越多，碎屑和外圈的薄雾先没，再是每只身上的份数变少，每种至少留一份看得见的。

const Battle = preload("res://combat/battle.gd")
const Statuses = preload("res://combat/statuses.gd")
const Marks = preload("marks.gd")
const Models = preload("../models.gd")
const Toss = preload("../toss.gd")
const CARDS = preload("cards.gdshader")
const SWIRL = preload("swirl.gdshader")
const REEL = preload("reel.gdshader")
const MAX_CARDS := 420
const MAX_ICE := 480
const MAX_SWIRLS := 96
## 身子没了以后最多留几张雾慢慢散。
const MAX_GONE := 48
## 云纹一边多少格。
const GRAIN := 128
## 这么多只以内全画；到 FULL 只时只剩最少的一份。
const FEW := 10
const FULL := 40
## 同一步里最多给几次跳伤抛碎屑。
const MOST_BITES := 10
## 和 cards.gdshader 里的编号一样。
enum { FIRE, FUME, POOL, PUFF }

## 单人反胃时画面歪几成，0 关掉，1 是原本的样子。以后做设置时改这一个数。
static var reeling := 1.0

var battle: Battle

var _now := 0.0
var _cards := MultiMesh.new()
var _card_node := MultiMeshInstance3D.new()
var _swirls := MultiMesh.new()
var _swirl_node := MultiMeshInstance3D.new()
var _ice := MultiMesh.new()
var _ice_node := MultiMeshInstance3D.new()
var _flakes: Toss
var _sparks: Toss
var _glass := ColorRect.new()
var _reel := ShaderMaterial.new()
var _card_count := 0
var _swirl_count := 0
## 这一步摆下的雾，身子突然没了时照着它散。
var _at: Array[Transform3D] = []
var _own := PackedColorArray()
var _field := PackedColorArray()
## 目标 → 它的雾从第几张到第几张。
var _mine := {}
## 还在散的：[在哪, 自带的数, 花纹, 散了几成]。
var _gone: Array[Array] = []
var _ice_count := 0


func _init() -> void:
	top_level = true
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE
	var paint := ShaderMaterial.new()
	paint.shader = CARDS
	paint.set_shader_parameter("grain", _weave())
	# 比地面的红色预警和敌人的轮廓线都先画，盖不住它们。
	paint.render_priority = 1
	_cards.use_custom_data = true
	_cards.use_colors = true
	_at.resize(MAX_CARDS)
	_own.resize(MAX_CARDS)
	_field.resize(MAX_CARDS)
	_many(_card_node, _cards, sheet, MAX_CARDS, paint)
	var ink := ShaderMaterial.new()
	ink.shader = SWIRL
	ink.render_priority = 2
	_swirls.use_custom_data = true
	_many(_swirl_node, _swirls, sheet, MAX_SWIRLS, ink)
	var frost := Models.paint(Color("d3e4ea"), 0.34, 0.10)
	frost.vertex_color_use_as_albedo = true
	_many(_ice_node, _ice, _crystal(), MAX_ICE, frost)
	_flakes = Toss.new(_crystal(), 72, {"pale": Color("eef5f5"), "dark": Color("a9c4d0"), "gravity": 7.5, "bounce": 0.25, "spin": 9.0, "roughness": 0.35, "glow": 0.12})
	var bead := SphereMesh.new()
	bead.radius = 0.5
	bead.height = 1.0
	bead.radial_segments = 8
	bead.rings = 4
	_sparks = Toss.new(bead, 48, {"pale": Color("f2b765"), "dark": Color("d9702c"), "gravity": 0.5, "bounce": 0.0, "stretch": 1.4, "roughness": 0.9, "glow": 0.85})
	for toss: Toss in [_flakes, _sparks]:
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


## 三张云纹叠成一张图，雾的浓淡、扭动和翻卷都从这里取，不用每个像素现算。
static func _weave() -> ImageTexture:
	var sheets: Array[PackedByteArray] = []
	for i in 3:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.seed = 17 + i * 31
		noise.frequency = 0.036
		noise.fractal_octaves = 3
		var sheet := noise.get_seamless_image(GRAIN, GRAIN)
		sheet.convert(Image.FORMAT_L8)
		sheets.append(sheet.get_data())
	var mixed := PackedByteArray()
	mixed.resize(GRAIN * GRAIN * 3)
	for i in GRAIN * GRAIN:
		for k in 3:
			mixed[i * 3 + k] = sheets[k][i]
	var image := Image.create_from_data(GRAIN, GRAIN, false, Image.FORMAT_RGB8, mixed)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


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
	_mine.clear()
	_gone.clear()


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
	_scatter(delta, found)
	_card_count = 0
	_swirl_count = 0
	_ice_count = 0
	if busy > 0 or not _gone.is_empty():
		var crowd := clampf(1.0 - float(busy - FEW) / (FULL - FEW), 0.0, 1.0)
		var eye := get_viewport().get_camera_3d()
		for pair in bodies:
			if pair[1].any():
				var from := _card_count
				pair[1].trail(pair[1].place.call().origin, delta)
				pair[1].dress(_now)
				_surround(pair[1], crowd, eye.global_basis if eye != null else Basis.IDENTITY)
				if _card_count > from:
					_mine[pair[0]] = Vector2i(from, _card_count)
	_linger()
	_cards.visible_instance_count = _card_count
	_card_node.visible = _card_count > 0
	_swirls.visible_instance_count = _swirl_count
	_swirl_node.visible = _swirl_count > 0
	_ice.visible_instance_count = _ice_count
	_ice_node.visible = _ice_count > 0
	for node: MultiMeshInstance3D in [_card_node, _swirl_node]:
		if node.visible:
			node.material_override.set_shader_parameter("now", fposmod(_now, 600.0))
	for toss: Toss in [_flakes, _sparks]:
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
					if e.status == &"poison":
						marks.swelled = _now
				bites += 1
				if bites <= MOST_BITES and busy < FULL:
					_shed(e.status, marks, e.at, 1 if busy > FEW * 2 else 2)


## 跳一下掉的东西。marks 是空的说明这一下把它打没了，就从原地掉。
func _shed(id: StringName, marks: Marks, at: Vector3, count: int) -> void:
	if id == &"poison":
		# 毒伤只在雾里鼓一团，见 _swell。
		return
	var size := 0.5
	var from := at + Vector3.UP * 0.5
	var out := Vector3.ZERO
	if marks != null:
		marks.measure()
		var body: Transform3D = marks.place.call()
		size = marks.girth(body)
		var list: Array = {&"frostbite": marks.feet, &"burn": marks.rim}.get(id, [])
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
			# 少而细，跟着热气慢慢飘上去。
			_sparks.throw(from, out * 0.25 + Vector3.UP * 1.15, clampf(size * 0.065, 0.028, 0.06), 1.0, 0.0, low)
			if count > 1:
				_sparks.throw(from + Vector3.UP * size * 0.2, out.rotated(Vector3.UP, 1.7) * 0.35 + Vector3.UP * 0.8, clampf(size * 0.045, 0.022, 0.045), 0.8, 0.7, low)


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
	# 身后的先画，身前的后画，叠起来才有前后。
	for rear: bool in [true, false]:
		if marks.shown[&"burn"] > 0.0:
			_blaze(marks, body, size, high, crowd, eye, rear)
		if marks.shown[&"poison"] > 0.0:
			_fume(marks, body, size, high, crowd, eye, rear)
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


## 燃烧：热雾从上半身漫出来往上飘。身后垫一大片，上沿每处再起一股，各在各的深浅，连起来是一整团。
func _blaze(marks: Marks, body: Transform3D, size: float, high: float, crowd: float, eye: Basis, rear: bool) -> void:
	var strength: float = marks.shown[&"burn"]
	var loose: float = marks.loose[&"burn"]
	var full := lerpf(0.72, 1.0, marks.weight)
	var wide := _half(marks, body)
	var flare: float = (1.0 + 0.22 * marks.pop[&"burn"]) * full * (1.0 + 0.30 * loose)
	if rear:
		var thin := strength * smoothstep(0.05, 0.45, crowd) * 0.72 * marks.weight
		if thin > 0.01:
			var tall := (high * 0.50 + size * 1.15) * flare
			var up := Vector3.UP * tall + marks.drag * 0.85
			var low := body.origin + Vector3.UP * high * 0.46 - _toward(eye) * wide * 0.55 + marks.drag * 0.25
			_mist(marks, body, size, eye, Transform3D(Basis(eye.x * (wide * 2.1 + size * 1.0) * full, up, eye.z), low + up * 0.5), FIRE, thin, loose)
		return
	var most := mini(marks.rim.size(), 5 if marks.weight >= 1.0 else 3)
	var count := maxi(roundi(most * lerpf(0.4, 1.0, crowd)), mini(most, 2))
	for i in count:
		var spot: Marks.Spot = marks.rim[i * marks.rim.size() / count]
		if not spot.seen():
			continue
		var odd := _odd(marks.seed, i + 3)
		var tall := clampf(size * lerpf(1.35, 2.05, odd), 0.34, 2.5) * flare * smoothstep(0.0, 0.5 + 0.5 * odd, strength)
		var at := spot.world()
		# 往中间收一点，几股才拢成一团；身子走动时上头落在后面。
		var inward := (body.origin - at) * Vector3(1, 0, 1)
		var up := Vector3.UP * tall + inward * 0.45 + marks.drag * lerpf(0.75, 1.15, odd)
		_mist(marks, body, size, eye, Transform3D(Basis(eye.x * maxf(tall * 0.80, size * 1.15), up, eye.z), at + up * 0.34 + inward * 0.10), FIRE, minf(strength * 1.3, 1.0) * lerpf(0.72, 1.0, marks.weight), loose, odd)


## 中毒：绕着身子中下段慢慢转的雾，越低越宽，到脚边摊开一层。脸那一面让得低、让得淡。
func _fume(marks: Marks, body: Transform3D, size: float, high: float, crowd: float, eye: Basis, rear: bool) -> void:
	var strength: float = marks.shown[&"poison"]
	var loose: float = marks.loose[&"poison"]
	var wide := _half(marks, body)
	var full := lerpf(0.78, 1.0, marks.weight)
	var foot := body * Vector3(0, marks.box.position.y, 0)
	# 一跳比一跳轻，雾也一层层变薄。
	var thick := strength * lerpf(0.72, 1.0, marks.weight)
	var spread: float = 1.0 + 0.45 * loose + 0.06 * marks.pop[&"poison"]
	if rear:
		var flat := thick * smoothstep(0.15, 0.60, crowd)
		if flat > 0.01:
			var across := (wide * 2.9 + size * 0.9) * full * spread
			_mist(marks, body, size, eye, Transform3D(Basis(eye.x * across, -_toward(eye) * across, Vector3.UP), foot + Vector3.UP * 0.05 + marks.drag * Vector3(0.5, 0, 0.5)), POOL, flat, loose)
	var count := maxi(roundi((5 if marks.weight >= 1.0 else 4) * lerpf(0.4, 1.0, crowd)), 2)
	var ahead := (body.basis.z * Vector3(1, 0, 1)).normalized()
	for i in count:
		var odd := _odd(marks.seed, i + 11)
		var way := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 0.4 * odd) / count + _now * 0.95 + marks.seed * 20.0)
		if (way.dot(eye.z) < 0.0) != rear:
			continue
		var face := smoothstep(-0.05, 0.70, way.dot(ahead))
		var level := lerpf(lerpf(0.14, 0.52, fposmod(i * 0.618 + marks.seed, 1.0)), 0.04, face) + 0.035 * sin(_now * 1.3 + i * 2.1)
		var big := size * lerpf(1.55, 2.05, odd) * full * spread
		var tall := minf(big * 0.66, high * 0.80) * lerpf(1.0, 0.62, face)
		var at := foot + Vector3.UP * high * level + way * (wide * 0.92 + size * 0.16) * spread + marks.drag * lerpf(0.30, 1.0, odd)
		_mist(marks, body, size, eye, Transform3D(Basis(eye.x * big, Vector3.UP * tall, eye.z), at), FUME, thick * (1.0 - 0.35 * face), loose, odd)
	if not rear:
		_swell(marks, body, size, crowd, eye, thick)


## 雾里偶尔鼓起一团，鼓到头就化开。每跳伤害鼓一下；平时隔好一阵才自己冒一个，敌人多了就不冒。
func _swell(marks: Marks, body: Transform3D, size: float, crowd: float, eye: Basis, thick: float) -> void:
	if marks.sides.is_empty():
		return
	_puff(marks, body, size, eye, thick, (_now - marks.swelled) / 0.95, floori(marks.swelled * 3.0 + marks.seed * 9.0) if is_finite(marks.swelled) else 0)
	if crowd > 0.6 and marks.weight >= 1.0:
		var turn := _now * 0.55 + marks.seed * 7.0
		_puff(marks, body, size, eye, thick, fposmod(turn, 1.0) * 1.9, floori(turn) * 2 + 1)


func _puff(marks: Marks, body: Transform3D, size: float, eye: Basis, thick: float, along: float, which: int) -> void:
	if along >= 1.0:
		return
	var ahead := (body.basis.z * Vector3(1, 0, 1)).normalized()
	var at := body.origin
	var out := Vector3.ZERO
	# 脸那一面不鼓，轮到了就换旁边一处。
	for k in marks.sides.size():
		var spot: Marks.Spot = marks.sides[posmod(which + k, marks.sides.size())]
		at = spot.world()
		out = ((at - body.origin) * Vector3(1, 0, 1)).normalized()
		if spot.seen() and out.dot(ahead) < 0.3:
			break
		out = Vector3.ZERO
	if out == Vector3.ZERO:
		return
	at.y = minf(at.y, body.origin.y + marks.tall(body) * 0.55)
	var big := clampf(size * lerpf(0.55, 0.85, _odd(marks.seed, which)), 0.16, 0.95) * lerpf(0.55, 1.0, ease(along, 0.45))
	at += out * size * lerpf(0.05, 0.30, along) + eye.z * big * 0.35 + Vector3.UP * size * 0.16 * along + marks.drag * along * 0.8
	_mist(marks, body, size, eye, Transform3D(Basis(eye.x * big, eye.y * big, eye.z), at), PUFF, minf(thick * 1.25, 1.0), along, _odd(marks.seed, which + 5))


## 身子的半宽，米。
func _half(marks: Marks, body: Transform3D) -> float:
	return body.basis.x.length() * (marks.box.size.x + marks.box.size.z) * 0.25


## 地面上朝着镜头的方向。
static func _toward(eye: Basis) -> Vector3:
	return eye.x.cross(Vector3.UP).normalized()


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
	if _swirl_count < MAX_SWIRLS:
		_swirls.set_instance_transform(_swirl_count, Transform3D(Basis(right * wide, face.cross(right) * wide, face), at))
		_swirls.set_instance_custom_data(_swirl_count, Color(0, marks.seed, strength, 0))
		_swirl_count += 1


## 摆一张雾。同一个身子的几张按离身子中心多远取花纹，深浅不同的再错开一点。
func _mist(marks: Marks, body: Transform3D, size: float, eye: Basis, at: Transform3D, kind: int, strength: float, loose: float, odd := 0.0) -> void:
	var off := at.origin - body.origin
	var field := Color(at.basis.x.length() / size, at.basis.y.length() / size, off.dot(eye.x) / size + off.dot(eye.z) * 0.4 / size + marks.seed * 30.0, off.y / size)
	_lay(at, Color(kind, fposmod(marks.seed * 3.0 + odd, 1.0), strength, loose), field)


func _lay(at: Transform3D, own: Color, field: Color) -> void:
	if _card_count >= MAX_CARDS:
		return
	_cards.set_instance_transform(_card_count, at)
	_cards.set_instance_custom_data(_card_count, own)
	_cards.set_instance_color(_card_count, field)
	_at[_card_count] = at
	_own[_card_count] = own
	_field[_card_count] = field
	_card_count += 1


## 身子没了，留在原地的雾再散一小会儿。
func _scatter(delta: float, found: Dictionary) -> void:
	for target: Variant in _mine:
		if not found.has(target):
			for i in range(_mine[target].x, mini(_mine[target].y, _mine[target].x + 8)):
				if _gone.size() < MAX_GONE:
					_gone.append([_at[i], _own[i], _field[i], 0.0])
	_mine.clear()
	_gone = _gone.filter(func(one: Array) -> bool:
		one[3] += delta / 0.45
		return one[3] < 1.0)


func _linger() -> void:
	for one: Array in _gone:
		var at: Transform3D = one[0]
		var own: Color = one[1]
		at.basis = at.basis.scaled_local(Vector3.ONE * (1.0 + 0.45 * one[3]))
		at.origin.y += 0.25 * one[3] * (1.0 if own.r < 0.5 else 0.0)
		_lay(at, Color(own.r, own.g, own.b * (1.0 - one[3]), maxf(own.a, one[3])), one[2])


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
	for kind in 4:
		_cards.set_instance_transform(kind, Transform3D(Basis.from_scale(Vector3.ONE * 0.5), at + Vector3(0.3 * kind, 1.0, 0)))
		_cards.set_instance_custom_data(kind, Color(kind, 0.3, 1.0, 0.4))
		_cards.set_instance_color(kind, Color(1, 1, 0, 0))
	_cards.visible_instance_count = 4
	_card_node.show()
	_swirls.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.5), at + Vector3(1.3, 1.0, 0)))
	_swirls.set_instance_custom_data(0, Color(0, 0.3, 1.0, 0))
	_swirls.visible_instance_count = 1
	_swirl_node.show()
	_ice.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.4), at + Vector3.UP * 0.2))
	_ice.visible_instance_count = 1
	_ice_node.show()
	for toss: Toss in [_flakes, _sparks]:
		toss.throw(at + Vector3.UP, Vector3.UP, 0.2, 2.0)
		toss.present(0.0)
	_reel.set_shader_parameter("amount", 0.0)
	_glass.show()


func rest() -> void:
	_cards.visible_instance_count = 0
	_card_node.hide()
	_swirls.visible_instance_count = 0
	_swirl_node.hide()
	_mine.clear()
	_gone.clear()
	_ice.visible_instance_count = 0
	_ice_node.hide()
	for toss: Toss in [_flakes, _sparks]:
		toss.rest()
	_glass.hide()
