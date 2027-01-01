extends Node3D
## 回转台桌：一整圈石英柜台，中间嵌着月牙形不锈钢片的传送带，两边是放碟子、放手肘的石英台沿。
## 设计者定：整圈是圆角矩形，转角是平滑的圆弧；带面离地约 0.75 米；寿司上下带子都是高高跃起，不是走上去；
## 不用柱子撑，做成回转寿司店常见的石英台桌；钢片的明暗要鲜明，远处看得清一道道折痕。
## 路线是带子的中线，地面上的一串点（米），首尾相接或只有一段都行。里侧（朝场地）窄，外侧（朝墙）宽，外侧朝 outer 那边。
## 钢片和碟子会走：每个画面步调用 roll(走过多少米)。整圈里可以有一段“活板门”，平时沉在地下让人进出，开战升起来。

const Forge = preload("../../mall_room/view/forge.gd")
const Coat = preload("../../mall_room/view/coat.gd")
const QUARTZ_SOLID = preload("counter.gdshader")
const QUARTZ_FADED = preload("counter_faded.gdshader")
const STEEL_SOLID = preload("steel.gdshader")
const STEEL_FADED = preload("steel_faded.gdshader")
const DISH_SOLID = preload("dish.gdshader")
const DISH_FADED = preload("dish_faded.gdshader")
const SHADE = preload("dish_shade.gdshader")
const HALO_SKIN = preload("kick_glow.gdshader")

## 带面离地多高。坐在带上的东西由画面抬高这么多，规则不管高度。
const TOP := 0.75
## 钢片那一道的半宽；台沿里侧、外侧各到哪里（从带子中线算）。里侧正好是场地的边，见 sushi_party_def.gd。
const LANE := 0.80
const INNER := 1.0
const OUTER := 1.2
## 台面比带面高出一点，钢片嵌在里面。
const DECK := 0.785
## 台面往外挑出多少，圆边半径。台沿底下留一道凹进去的暗缝，再往下才是立面的石板。
const LIP := 0.06
const ROUND := 0.032
const SHADOW_GAP := 0.045
## 钢片槽两侧，从台面往里依次是：橡胶垫圈、拱起的不锈钢导轨、斜下去贴着钢片的橡胶刮边。
const GASKET := 0.874
const RAIL := Vector2(0.862, 0.814)
const RAIL_TALL := 0.020
## 踢脚多高、往里收多少，灯光在地上漫出去多宽。
const KICK := 0.11
const KICK_IN := 0.10
const HALO := 0.42
const PITCH := 0.36
const BOW := 0.19
## 碟子中心平均隔多远。实际有疏有密，见 _lay。
const DISH_GAP := 1.36
const SUNK := 0.86
## 展示柜里摆的器皿还用这几个颜色。
const DISHES := [Color("d94f45"), Color("f2c14e"), Color("4f9fc4"), Color("f7f3ea"), Color("7dbb6a")]

## 釉色，按价位分：象牙白、青瓷、赭黄、砖红、靛蓝、天目黑。
const IVORY := Color("b8af9b")
const CELADON := Color("78937f")
const OCHRE := Color("8c6f42")
const BRICK := Color("743c2d")
const INDIGO := Color("2e4358")
const TENMOKU := Color("2b221e")
## 十六种小菜：配哪几种釉（挑能衬出菜的），影子是不是方的，能不能随便转（木台和托盘只歪一点点），排到的机会。
const MENU := {
	&"Salmon": [[INDIGO, TENMOKU, CELADON], false, true, 3], &"Tuna": [[IVORY, CELADON, OCHRE], false, true, 3],
	&"Shrimp": [[INDIGO, CELADON, TENMOKU], false, true, 3], &"Scallop": [[TENMOKU, BRICK, INDIGO], false, true, 3],
	&"Tamago": [[INDIGO, BRICK, TENMOKU], true, true, 3], &"Hosomaki": [[IVORY], true, false, 3],
	&"Chawan": [[CELADON, OCHRE, INDIGO], false, true, 2], &"Edamame": [[IVORY, TENMOKU, INDIGO], true, true, 2],
	&"Miso": [[IVORY], false, true, 2], &"Pudding": [[IVORY, CELADON, INDIGO], false, true, 2],
	&"Melon": [[IVORY, INDIGO, OCHRE], false, true, 2], &"Tea": [[CELADON, OCHRE, INDIGO], true, false, 2],
	&"Tempura": [[TENMOKU, BRICK, CELADON], false, true, 3], &"Ginger": [[IVORY, TENMOKU, CELADON], true, true, 2],
	&"Lidded": [[BRICK, TENMOKU, INDIGO], false, true, 2], &"Stack": [[OCHRE, IVORY, BRICK], false, true, 1],
}

static var STEP := Coat.new(Color("15181d"), 0.34, 0.2, 0.0, 0.12)
static var RUBBER := Coat.new(Color("0c0d0f"), 0.55, 0.0, 0.0, 0.12)
static var CAP := Coat.new(Color("b9c0c9"), 0.27, 0.85, 0.0, 0.26)
static var _food := {}

var line := PackedVector2Array()
var closed := false
var long := 0.0
## 活板门占带子的哪一段（走多少米到多少米），沉下去几成。
var gate := Vector2(-1.0, -1.0)
var sunk := 0.0
## 石英、钢、小菜、碟子的影子、踢脚漫光。要跟着虚化的话逐个交给 SeeThrough.adopt。
var quartz := _pair(QUARTZ_SOLID, QUARTZ_FADED)
var steel := _pair(STEEL_SOLID, STEEL_FADED)
var plate := _pair(DISH_SOLID, DISH_FADED)
var shade := _lone(SHADE, -8)
var halo := _lone(HALO_SKIN, -20)
var skins: Array[ShaderMaterial] = [quartz, steel, plate, shade, halo]

var _at := PackedFloat32Array()
var _slats := MultiMesh.new()
var _rows := {}
var _shades := MultiMesh.new()
## 一只碟子一行，见 _lay。
var _laid: Array[Array] = []
## 石板的拼缝、导轨的接缝各在哪里。两样错开，也不等距。
var _joints: Array[float] = []
var _welds: Array[float] = []
## 前进方向的右手边是不是外侧。
var _turn := 1.0
var _door: Node3D
var _gone := 0.0


static func _pair(solid: Shader, faded: Shader) -> ShaderMaterial:
	var out := _lone(solid, 0)
	out.next_pass = _lone(faded, -10)
	return out


static func _lone(look: Shader, order: int) -> ShaderMaterial:
	var out := ShaderMaterial.new()
	out.shader = look
	out.render_priority = order
	return out


## paint 是顶点色网格的材质（SeeThrough.paint 出来的）。outer 是墙那边的任意一点方向：封闭的一圈自己会算，单独一段才要给。
func build(points: PackedVector2Array, loop: bool, paint: Material, door := Vector2(-1.0, -1.0), outer := 0.0) -> void:
	line = points
	closed = loop
	gate = door
	_measure()
	if outer != 0.0:
		_turn = outer
	else:
		var area := 0.0
		for i in line.size():
			area += line[i].cross(line[(i + 1) % line.size()])
		_turn = -signf(area)
	steel.set_shader_parameter("long_side", 1.0)
	_joints = _split(17, 1.15, 2.45)
	_welds = _split(29, 2.3, 3.7)
	_body(self, 0.0, long, paint, true)
	if gate.y > gate.x:
		_door = Node3D.new()
		_door.name = "Door"
		add_child(_door)
		_body(_door, gate.x, gate.y, paint, false)
	_slats.transform_format = MultiMesh.TRANSFORM_3D
	_slats.mesh = _slat()
	_slats.instance_count = floori(long / PITCH) if closed else ceili(long / PITCH)
	_row("Slats", _slats, steel)
	_lay()
	roll(0.0)


func _row(word: String, what: MultiMesh, paint: Material) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = word
	node.multimesh = what
	node.material_override = paint
	node.custom_aabb = AABB(Vector3(-60, -2, -60), Vector3(120, 6, 120))
	add_child(node)
	return node


## 不等距的一串接缝。活板门的两头一定是缝。
func _split(dice: int, short: float, wide: float) -> Array[float]:
	var luck := RandomNumberGenerator.new()
	luck.seed = dice
	var out: Array[float] = []
	var s := luck.randf_range(short, wide) * 0.5
	while s < long - short * 0.5:
		if gate.y <= gate.x or (absf(s - gate.x) > short * 0.5 and absf(s - gate.y) > short * 0.5):
			out.append(s)
		s += luck.randf_range(short, wide)
	if gate.y > gate.x:
		out.append_array([gate.x, gate.y])
	out.sort()
	return out


func _measure() -> void:
	var many := line.size() if closed else line.size() - 1
	_at = PackedFloat32Array([0.0])
	for i in many:
		_at.append(_at[i] + line[i].distance_to(line[(i + 1) % line.size()]))
	long = _at[many]


## 圆角矩形的一整圈，half 是带子中线的半长半宽，corner 是中线的圆角半径。
static func rounded(half: Vector2, corner := 3.2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 4:
		var turn := PI * 0.5 * k
		var way := Vector2(1, 1).rotated(turn).round()
		var middle := way * (half - Vector2.ONE * corner)
		for i in 19:
			out.append(middle + Vector2.from_angle(turn + PI * 0.5 * i / 18.0) * corner)
	return out


# --- 台身 ---------------------------------------------------------------

## 从 from 到 to 的一段台身。around 为真时跳过活板门那一段。
func _body(on: Node3D, from: float, to: float, paint: Material, around: bool) -> void:
	var cuts: Array[float] = [from, to]
	var marks: Array[float] = []
	marks.append_array(_at)
	for row: Array[float] in [_joints, _welds]:
		for i in row.size():
			marks.append(row[i])
			if i > 0:
				marks.append((row[i] + row[i - 1]) * 0.5)
	for s in marks:
		if s > from + 0.001 and s < to - 0.001:
			cuts.append(s)
	var has_gate := around and gate.y > gate.x
	if has_gate:
		cuts.append_array([gate.x, gate.y])
	cuts.sort()
	var stone := Sheet.new()
	var rail := Sheet.new()
	var glow := Sheet.new()
	var metal := Forge.new()
	for i in cuts.size() - 1:
		var a := cuts[i]
		var b := cuts[i + 1]
		if b - a < 0.0005 or (has_gate and a > gate.x - 0.001 and b < gate.y + 0.001):
			continue
		_slice(stone, rail, glow, metal, a, b)
	if has_gate:
		for s: Array in [[gate.x, 1.0], [gate.y, -1.0]]:
			_cap(metal, s[0], s[1])
	elif not around or not closed:
		_cap(metal, from, -1.0)
		_cap(metal, to, 1.0)
	for row: Array in [["Stone", stone.mesh(), quartz], ["Rail", rail.mesh(), steel], ["Glow", glow.mesh(), halo], ["Metal", metal.mesh(), paint]]:
		var node := MeshInstance3D.new()
		node.name = row[0]
		node.mesh = row[1]
		node.material_override = row[2]
		on.add_child(node)
	(on.get_node("Glow") as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 走到 s 米处的断面：x 朝前进方向，z 朝外侧，原点在地上。
func _cross(s: float) -> Transform3D:
	var here := at(s)
	var out := here.basis.z * _turn
	return Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), Vector3(here.origin.x, 0, here.origin.z))


## 离 s 最近的一道缝，隔多远，缝前面是负的。middle 是这一截的正中，用来认是哪一边。
static func _gap(row: Array[float], s: float, middle: float) -> float:
	var best := row[0]
	for one in row:
		if absf(one - middle) < absf(best - middle):
			best = one
	return maxf(absf(s - best), 0.00001) * signf(middle - best)


## 从 s 到 t 的一截台身。断面是从里到外的一条折线，每一条边拉成一片面；圆边用平滑的法线。
## 折线的一个点是 [离中线, 高, 法线(往边上, 往上), 明暗]。
func _slice(stone: Sheet, rail: Sheet, glow: Sheet, metal: Forge, s: float, t: float) -> void:
	var a := _cross(s)
	var b := _cross(t)
	var half := (s + t) * 0.5
	var slab := 0
	for one in _joints:
		slab += 1 if one < half else 0
	var tone := fposmod(slab * 0.618 + 0.2, 1.0)
	var near := Vector2(_gap(_joints, s, half), _gap(_joints, t, half))
	var weld := Vector2(absf(_gap(_welds, s, half)), absf(_gap(_welds, t, half)))
	const UPWARD := Vector2(0, 1)
	for side: float in [-1.0, 1.0]:
		var end := INNER if side < 0.0 else OUTER
		var face := end - LIP
		var brow := DECK - ROUND * 2.0
		# 踢脚、底下一线冷光、石板底边的钢条。
		_ribbon(metal, a, b, side, [[face - KICK_IN, 0.0, Vector2.RIGHT], [face - KICK_IN, KICK - 0.028, Vector2.RIGHT]], STEP)
		_ribbon(metal, a, b, side, [[face - KICK_IN + 0.004, KICK - 0.028, Vector2.RIGHT], [face - KICK_IN + 0.004, KICK, Vector2.RIGHT]], Coat.cool)
		var lay := func(skin: Sheet, row: Array, u: Callable, extra: Array) -> void:
			for k in row.size() - 1:
				var spots := []
				for pair: Array in [[a, row[k], s, 0], [b, row[k], t, 1], [b, row[k + 1], t, 1], [a, row[k + 1], s, 0]]:
					var frame: Transform3D = pair[0]
					var point: Array = pair[1]
					spots.append([frame * Vector3(0, point[1], side * point[0]), (frame.basis * Vector3(0, point[2].y, side * point[2].x)).normalized(),
						frame.basis.x, point[3], u.call(point, pair[2]), extra[pair[3]]])
				skin.quad(spots)
		var by_steel := func(point: Array, where: float) -> Vector2: return Vector2(point[0] + point[1], where)
		var by_stone := func(point: Array, where: float) -> Vector2: return Vector2(where, point[1])
		var welded := [Vector2(side, weld.x), Vector2(side, weld.y)]
		var slabbed := [Vector2(tone, near.x), Vector2(tone, near.y)]
		lay.call(rail, [[face + 0.003, KICK, Vector2.RIGHT, 0.42], [face + 0.003, KICK + 0.014, Vector2.RIGHT, 0.62], [face, KICK + 0.016, UPWARD, 0.5]], by_steel, welded)
		# 立面的石板，上沿倒角；台沿底下的暗缝。
		lay.call(stone, [[face, KICK + 0.014, Vector2.RIGHT, 1.0], [face, brow - SHADOW_GAP - 0.008, Vector2.RIGHT, 1.0], [face - 0.008, brow - SHADOW_GAP, Vector2(0.4, 0.9), 1.0]], by_stone, slabbed)
		_ribbon(metal, a, b, side, [[face - 0.008, brow - SHADOW_GAP, UPWARD], [face - 0.030, brow - SHADOW_GAP, UPWARD]], RUBBER)
		_ribbon(metal, a, b, side, [[face - 0.030, brow - SHADOW_GAP, Vector2.RIGHT], [face - 0.030, brow, Vector2.RIGHT]], RUBBER)
		# 圆边台沿、台面、台面里侧的小倒角。
		var nose := []
		for k in 7:
			var way := Vector2.from_angle(-PI * 0.5 + PI * k / 6.0)
			nose.append([end - ROUND + way.x * ROUND, DECK - ROUND + way.y * ROUND, way, 0.0])
		nose.append([GASKET + 0.006, DECK, UPWARD, 0.0])
		lay.call(stone, nose, by_stone, slabbed)
		lay.call(stone, [[GASKET + 0.006, DECK, Vector2(-0.5, 0.86), 0.0], [GASKET, DECK - 0.006, Vector2(-0.8, 0.6), 0.0]], by_stone, slabbed)
		_ribbon(metal, a, b, side, [[GASKET, DECK - 0.007, UPWARD], [RAIL.x, DECK - 0.007, UPWARD]], RUBBER)
		# 拱起的导轨：顶上亮，两边暗下去。
		var arch := []
		for k in 7:
			var way := Vector2.from_angle(PI * k / 6.0)
			var middle := (RAIL.x + RAIL.y) * 0.5
			arch.append([middle + way.x * (RAIL.x - RAIL.y) * 0.5, DECK - 0.007 + way.y * RAIL_TALL, way, lerpf(0.16, 0.95, pow(way.y, 1.4))])
		lay.call(rail, arch, by_steel, welded)
		_ribbon(metal, a, b, side, [[RAIL.y, DECK - 0.007, Vector2(-0.5, 0.86)], [LANE + 0.002, TOP + 0.004, Vector2(-0.8, 0.6)]], RUBBER)
		lay.call(rail, [[LANE + 0.002, TOP + 0.004, Vector2.LEFT, 0.30], [LANE + 0.002, TOP - 0.030, Vector2.LEFT, 0.10], [LANE + 0.002, TOP - 0.09, Vector2.LEFT, 0.02]], by_steel, welded)
		lay.call(glow, [[face - KICK_IN, 0.006, UPWARD, 1.0], [face - KICK_IN + HALO, 0.006, UPWARD, 1.0]],
			func(point: Array, _where: float) -> Vector2: return Vector2((point[0] - face + KICK_IN) / HALO, 0.0), slabbed)
	_ribbon(metal, a, b, 1.0, [[-LANE, TOP - 0.07, UPWARD], [LANE, TOP - 0.07, UPWARD]], STEP)


## 折线拉成一条带，给不需要花纹的橡胶、踢脚用。
func _ribbon(to: Forge, a: Transform3D, b: Transform3D, side: float, row: Array, coat: Coat) -> void:
	for k in row.size() - 1:
		var p: Array = row[k]
		var q: Array = row[k + 1]
		var spots := []
		var ways := []
		for pair: Array in [[a, p], [b, p], [b, q], [a, q]]:
			var frame: Transform3D = pair[0]
			var point: Array = pair[1]
			spots.append(frame * Vector3(0, point[1], side * point[0]))
			ways.append((frame.basis * Vector3(0, point[2].y, side * point[2].x)).normalized())
		var flat: Vector3 = (spots[2] - spots[0]).cross(spots[1] - spots[0])
		var order := [0, 1, 2, 0, 2, 3] if flat.dot(ways[0] + ways[2]) > 0.0 else [0, 2, 1, 0, 3, 2]
		for n: int in order:
			to.corner(spots[n], ways[n], coat)


## 活板门两头的封板：不锈钢边框。
func _cap(to: Forge, s: float, way: float) -> void:
	var here := _cross(s)
	var out := here.basis.x * signf(here.basis.x.dot(at(s).basis.x)) * way
	var spot := func(z: float, y: float) -> Vector3: return here * Vector3(0, y, z)
	to.face([spot.call(-(INNER - LIP), 0.0), spot.call(OUTER - LIP, 0.0), spot.call(OUTER - LIP, TOP - 0.07), spot.call(-(INNER - LIP), TOP - 0.07)], out, STEP)
	for edge: Array in [[-INNER, -LANE], [LANE, OUTER]]:
		to.face([spot.call(edge[0], TOP - 0.07), spot.call(edge[1], TOP - 0.07), spot.call(edge[1], DECK), spot.call(edge[0], DECK)], out, CAP)


# --- 钢片和碟子 ---------------------------------------------------------

## gone 是带子走过多少米。busy 是被寿司占着的位置（带子上的米数），那里的碟子先收掉。
func roll(gone: float, busy: Array[float] = []) -> void:
	_gone = gone
	var step := long / _slats.instance_count
	for i in _slats.instance_count:
		_slats.set_instance_transform(i, _dip(fposmod(i * step + gone, long)))
	for i in _laid.size():
		var one := _laid[i]
		var s := fposmod(one[0] + gone, long)
		var here := _dip(s)
		var size := 1.0
		for other in busy:
			size = minf(size, smoothstep(1.15, 1.75, absf(wrapf(s - other, -long * 0.5, long * 0.5))))
		# 跟着活板门沉下去的碟子到地面就收掉，不然会贴着地板滑过门口。
		size = maxf(size * smoothstep(0.35, 0.75, here.origin.y / TOP), 0.001)
		here = here.translated_local(Vector3(0, 0.004, one[1])) * Transform3D(Basis(Vector3.UP, one[2]).scaled(Vector3.ONE * size), Vector3.ZERO)
		(one[3] as MultiMesh).set_instance_transform(one[4], here)
		_shades.set_instance_transform(i, here * Transform3D(Basis.from_scale(one[5]), Vector3(0, -0.0005, 0)))


## 排碟子：间距有疏有密，偶尔空出一个位置；离中线远近、朝向各不相同；同一种隔开至少五只，挨着的两只釉色不一样。
## 排法固定，每次进店都是同一圈，两台机器上也一样。
func _lay() -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = 41
	var many := maxi(floori(long / DISH_GAP), 1)
	var gaps := PackedFloat32Array()
	var total := 0.0
	for i in many:
		var gap := luck.randf_range(0.72, 1.28)
		if luck.randf() < 0.15:
			gap += 0.85
		gaps.append(gap)
		total += gap
	var count := {}
	var order: Array[StringName] = []
	for kind: StringName in MENU:
		count[kind] = 0
	for i in many:
		var best: StringName
		var least := INF
		for kind: StringName in MENU:
			var close := false
			for k in range(1, 6):
				close = close or (i - k >= 0 and order[i - k] == kind) or (closed and i + k >= many and i + k - many < order.size() and order[i + k - many] == kind)
			var score: float = (count[kind] + luck.randf()) / MENU[kind][3] + (100.0 if close else 0.0)
			if score < least:
				least = score
				best = kind
		order.append(best)
		count[best] += 1
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	_shades.transform_format = MultiMesh.TRANSFORM_3D
	_shades.use_custom_data = true
	_shades.mesh = quad
	_shades.instance_count = many
	for kind: StringName in MENU:
		if count[kind] == 0:
			continue
		var row := MultiMesh.new()
		row.transform_format = MultiMesh.TRANSFORM_3D
		row.use_custom_data = true
		row.mesh = food(kind)
		row.instance_count = count[kind]
		_rows[kind] = row
		_row(kind, row, plate).set_meta(&"moving", true)
		count[kind] = 0
	var under := _row("Shades", _shades, shade)
	under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.set_meta(&"moving", true)
	var s := 0.0
	var last := Color.BLACK
	for i in many:
		var kind := order[i]
		var facts: Array = MENU[kind]
		var row: MultiMesh = _rows[kind]
		var box := row.mesh.get_aabb().size
		var room := maxf(LANE - 0.05 - (minf(box.x, box.z) if not facts[2] else maxf(box.x, box.z)) * 0.5, 0.0)
		var tint: Color = facts[0][count[kind] % facts[0].size()]
		if tint == last:
			tint = facts[0][(count[kind] + 1) % facts[0].size()]
		last = tint
		# 木台和托盘是人顺手摆上去的，只歪一点；圆的方的碟子朝哪边都有。
		var spin := luck.randf_range(-0.30, 0.30) if not facts[2] else luck.randf_range(-PI, PI)
		_laid.append([s, room * luck.randf_range(-1.0, 1.0), spin, row, count[kind], Vector3(box.x * 1.34, 1.0, box.z * 1.34)])
		row.set_instance_custom_data(count[kind], Color(tint.r, tint.g, tint.b, luck.randf()))
		_shades.set_instance_custom_data(i, Color(1.0 if facts[1] else 0.0, 1.0, 0.0, 0.0))
		count[kind] += 1
		s += gaps[i] / total * long


## 一种小菜的模型，名字见 MENU。全部在一份 GLB 里，由 production/sushi_shop/build/10_dishes.py 导出。
static func food(kind: StringName) -> Mesh:
	if _food.is_empty():
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		var file := ProjectSettings.globalize_path("res://").path_join("../production/sushi_shop/view/dishes/dishes.glb").simplify_path()
		var got := document.append_from_file(file, state)
		assert(got == OK, "读不到小菜模型 " + file)
		var scene := document.generate_scene(state)
		for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_food[StringName(part.name)] = part.mesh
		scene.free()
	return _food[kind]


## 活板门沉下去几成：台身和这一段的钢片、碟子一起沉。
func sink(amount: float) -> void:
	sunk = amount
	if _door != null:
		_door.position.y = -SUNK * amount
		_door.visible = amount < 0.999


func _dip(s: float) -> Transform3D:
	var here := at(s)
	if sunk > 0.0 and s > gate.x and s < gate.y:
		here.origin.y -= SUNK * sunk * smoothstep(0.0, 0.18, minf(s - gate.x, gate.y - s))
	return here


## 带子走 s 米处的带面，x 朝前进方向。
func at(s: float) -> Transform3D:
	var i := clampi(_at.bsearch(s) - 1, 0, _at.size() - 2)
	var t := (s - _at[i]) / maxf(_at[i + 1] - _at[i], 0.0001)
	var j := (i + 1) % line.size()
	var p := line[i].lerp(line[j], t)
	var side := _side(i).lerp(_side(j), t).normalized()
	var z := Vector3(side.x, 0, side.y)
	return Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), Vector3(p.x, TOP, p.y))


## 离这个地面点最近的带子位置。
func near(spot: Vector3) -> float:
	var p := Vector2(spot.x, spot.z)
	var best := 0.0
	var least := INF
	for i in _at.size() - 1:
		var a := line[i]
		var q := Geometry2D.get_closest_point_to_segment(p, a, line[(i + 1) % line.size()])
		if p.distance_to(q) < least:
			least = p.distance_to(q)
			best = _at[i] + a.distance_to(q)
	return best


## 第 i 个点上，前进方向的右手边。
func _side(i: int) -> Vector2:
	var n := line.size()
	var before := line[posmod(i - 1, n)] if closed or i > 0 else line[i]
	var after := line[(i + 1) % n] if closed or i < n - 1 else line[i]
	var way := (after - before).normalized()
	return Vector2(-way.y, way.x)


## 一片月牙钢片：后沿压在后一片底下，整片往前微微翘，前沿卷成一道圆边再折下去，看得出厚度。
## 明暗写在顶点上：只有被压住的那一窄条是黑的，露出来的大片是拉丝钢本来的灰，前沿一道最亮。
## 只靠反光的话，天光一均匀就糊成一片灰，远处看不出一片片。
func _slat() -> ArrayMesh:
	const N := 14
	# [往前, 高, 明暗]
	const ROW := [[-0.300, -0.046, 0.006], [-0.176, -0.036, 0.008], [-0.150, -0.033, 0.016], [-0.126, -0.030, 0.09], [-0.098, -0.027, 0.20], [-0.030, -0.020, 0.33], [0.060, -0.011, 0.47],
		[0.134, -0.004, 0.58], [0.147, -0.001, 0.92], [0.160, 0.002, 1.0], [0.173, 0.001, 1.0], [0.182, -0.005, 0.62], [0.186, -0.014, 0.22], [0.186, -0.050, 0.02]]
	var out := Sheet.new()
	var ways: Array[Vector2] = []
	for k in ROW.size():
		var p: Array = ROW[maxi(k - 1, 0)]
		var q: Array = ROW[mini(k + 1, ROW.size() - 1)]
		ways.append(Vector2(p[1] - q[1], q[0] - p[0]).normalized())
	for i in N:
		for k in ROW.size() - 1:
			var spots := []
			for pair: Array in [[k, i], [k + 1, i], [k + 1, i + 1], [k, i + 1]]:
				var c: Array = ROW[pair[0]]
				var z: float = LANE * (2.0 * pair[1] / N - 1.0)
				var slope := -2.0 * BOW * z / (LANE * LANE)
				var way := ways[pair[0]]
				spots.append([Vector3(c[0] + BOW * (1.0 - z * z / (LANE * LANE)), c[1], z), Vector3(way.x, way.y, -way.x * slope).normalized(),
					Vector3(slope, 0, 1).normalized(), c[2], Vector2(c[0], z), Vector2(z / LANE * _turn, 9.0)])
			out.quad(spots)
	return out.mesh()


## 带拉丝方向的网格，给钢和石英用。一个角是 [位置, 法线, 拉丝或台身的方向, 明暗, UV, UV2]。
class Sheet:
	extends RefCounted
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var tints := PackedColorArray()
	var a := PackedVector2Array()
	var b := PackedVector2Array()

	func quad(spots: Array) -> void:
		var flat: Vector3 = (spots[2][0] - spots[0][0]).cross(spots[1][0] - spots[0][0])
		for n: int in ([0, 1, 2, 0, 2, 3] if flat.dot(spots[0][1] + spots[2][1]) > 0.0 else [0, 2, 1, 0, 3, 2]):
			var c: Array = spots[n]
			points.append(c[0])
			normals.append(c[1])
			tangents.append_array([c[2].x, c[2].y, c[2].z, 1.0])
			tints.append(Color(c[3], c[3], c[3]))
			a.append(c[4])
			b.append(c[5])

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = tangents
		arrays[Mesh.ARRAY_COLOR] = tints
		arrays[Mesh.ARRAY_TEX_UV] = a
		arrays[Mesh.ARRAY_TEX_UV2] = b
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return out
