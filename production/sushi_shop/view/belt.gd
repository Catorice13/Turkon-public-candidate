extends Node3D
## 回转台桌：一整圈石英柜台，中间嵌着月牙形不锈钢片的传送带，两边是放碟子、放手肘的石英台沿。
## 设计者定：整圈是圆角矩形，转角是平滑的圆弧；带面离地约 0.75 米；寿司上下带子都是高高跃起，不是走上去；
## 不用柱子撑，做成回转寿司店常见的石英台桌；钢片的明暗要鲜明，远处看得清一道道折痕。
## 路线是带子的中线，地面上的一串点（米），首尾相接或只有一段都行。里侧（朝场地）窄，外侧（朝墙）宽，外侧朝 outer 那边。
## 钢片和碟子会走：每个画面步调用 roll(走过多少米)。整圈里可以有一段“活板门”，平时沉在地下让人进出，开战升起来。

const Forge = preload("../../mall_room/view/forge.gd")
const Coat = preload("../../mall_room/view/coat.gd")
const QUARTZ_SOLID = preload("quartz.gdshader")
const QUARTZ_FADED = preload("quartz_faded.gdshader")

## 带面离地多高。坐在带上的东西由画面抬高这么多，规则不管高度。
const TOP := 0.75
## 钢片那一道的半宽；台沿里侧、外侧各到哪里（从带子中线算）。里侧正好是场地的边，见 sushi_party_def.gd。
const LANE := 0.80
const INNER := 1.0
const OUTER := 1.2
const TRIM := 0.045
## 台面比带面高出一点，钢片嵌在里面。
const DECK := 0.785
## 台面往外挑出多少，圆边半径。
const LIP := 0.06
const ROUND := 0.032
## 立面每隔多远一道细缝；踢脚多高、往里收多少。
const JOINT := 1.75
const KICK := 0.11
const KICK_IN := 0.10
const PITCH := 0.36
const BOW := 0.19
const DISH_GAP := 1.7
const SUNK := 0.86
const DISHES := [Color("d94f45"), Color("f2c14e"), Color("4f9fc4"), Color("f7f3ea"), Color("7dbb6a")]

static var CHROME := Coat.new(Color("e9eef3"), 0.13, 0.85, 0.0, 0.26)
static var STEP := Coat.new(Color("15181d"), 0.34, 0.2, 0.0, 0.12)
static var SEAM := Coat.new(Color("6e625b"), 0.45, 0.0, 0.0, 0.10)

var line := PackedVector2Array()
var closed := false
var long := 0.0
## 活板门占带子的哪一段（走多少米到多少米），沉下去几成。
var gate := Vector2(-1.0, -1.0)
var sunk := 0.0
## 里外两侧的石英材质，要跟着虚化的话交给 SeeThrough.adopt。
var quartz := ShaderMaterial.new()

var _at := PackedFloat32Array()
var _slats := MultiMesh.new()
var _dishes: Array[MultiMesh] = []
## 前进方向的右手边是不是外侧。
var _turn := 1.0
var _door: Node3D
var _gone := 0.0


## paint 是顶点色网格的材质（SeeThrough.paint 出来的）。outer 是墙那边的任意一点方向：封闭的一圈自己会算，单独一段才要给。
func build(points: PackedVector2Array, loop: bool, paint: Material, door := Vector2(-1.0, -1.0), outer := 0.0) -> void:
	line = points
	closed = loop
	gate = door
	quartz.shader = QUARTZ_SOLID
	var veil := ShaderMaterial.new()
	veil.shader = QUARTZ_FADED
	veil.render_priority = -10
	quartz.next_pass = veil
	_measure()
	if outer != 0.0:
		_turn = outer
	else:
		var area := 0.0
		for i in line.size():
			area += line[i].cross(line[(i + 1) % line.size()])
		_turn = -signf(area)
	_body(self, 0.0, long, paint, true)
	if gate.y > gate.x:
		_door = Node3D.new()
		_door.name = "Door"
		add_child(_door)
		_body(_door, gate.x, gate.y, paint, false)
	_slats.transform_format = MultiMesh.TRANSFORM_3D
	_slats.mesh = _slat()
	_slats.instance_count = floori(long / PITCH) if closed else ceili(long / PITCH)
	_row("Slats", _slats, paint)
	for kind in 4:
		var row := MultiMesh.new()
		row.transform_format = MultiMesh.TRANSFORM_3D
		row.use_colors = false
		row.mesh = dish(kind)
		row.instance_count = maxi(floori(long / DISH_GAP / 4.0), 1)
		_dishes.append(row)
		_row("Dishes%d" % kind, row, paint)
	roll(0.0)


func _row(word: String, what: MultiMesh, paint: Material) -> void:
	var node := MultiMeshInstance3D.new()
	node.name = word
	node.multimesh = what
	node.material_override = paint
	node.custom_aabb = AABB(Vector3(-60, -2, -60), Vector3(120, 6, 120))
	add_child(node)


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
	var cuts: Array[float] = []
	for s in _at:
		if s > from + 0.001 and s < to - 0.001:
			cuts.append(s)
	cuts.append_array([from, to])
	var has_gate := around and gate.y > gate.x
	if has_gate:
		cuts.append_array([gate.x, gate.y])
	cuts.sort()
	var stone := Forge.new()
	var metal := Forge.new()
	for i in cuts.size() - 1:
		var a := cuts[i]
		var b := cuts[i + 1]
		if b - a < 0.002 or (has_gate and a > gate.x - 0.001 and b < gate.y + 0.001):
			continue
		_slice(stone, metal, _cross(a), _cross(b))
	if has_gate:
		for s: Array in [[gate.x, 1.0], [gate.y, -1.0]]:
			_cap(metal, s[0], s[1])
	elif not around:
		_cap(metal, from, -1.0)
		_cap(metal, to, 1.0)
	elif not closed:
		_cap(metal, from, -1.0)
		_cap(metal, to, 1.0)
	# 立面上的细缝，只有朝场地的一面看得见。
	var joints := maxi(1, roundi((to - from) / JOINT))
	for i in joints:
		var s := from + (to - from) * (i + 0.5) / joints
		if has_gate and s > gate.x - 0.05 and s < gate.y + 0.05:
			continue
		var here := _cross(s)
		var out: Vector3 = -here.basis.z
		var face := here.origin + out * (INNER - LIP + 0.0015)
		metal.face([face - here.basis.x * 0.004 + Vector3.UP * (KICK + 0.03), face + here.basis.x * 0.004 + Vector3.UP * (KICK + 0.03),
			face + here.basis.x * 0.004 + Vector3.UP * (DECK - 0.07), face - here.basis.x * 0.004 + Vector3.UP * (DECK - 0.07)], out, SEAM)
	for row: Array in [["Stone", stone, quartz], ["Metal", metal, paint]]:
		var node := MeshInstance3D.new()
		node.name = row[0]
		node.mesh = row[1].mesh()
		node.material_override = row[2]
		on.add_child(node)


## 走到 s 米处的断面：x 朝前进方向，z 朝外侧，原点在地上。
func _cross(s: float) -> Transform3D:
	var here := at(s)
	var out := here.basis.z * _turn
	return Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), Vector3(here.origin.x, 0, here.origin.z))


## 两个断面之间的一截。断面是从里到外的一条折线，每一条边拉成一片面；圆边用平滑的法线。
func _slice(stone: Forge, metal: Forge, a: Transform3D, b: Transform3D) -> void:
	for side: float in [-1.0, 1.0]:
		var end := INNER if side < 0.0 else OUTER
		var face := end - LIP
		# 踢脚、底下一线冷光、立面、圆边台沿、台面，再下到钢片。[离中线, 高, 法线(往边上, 往上)]
		_ribbon(metal, a, b, side, [[face - KICK_IN, 0.0, Vector2.RIGHT], [face - KICK_IN, KICK - 0.028, Vector2.RIGHT]], STEP)
		_ribbon(metal, a, b, side, [[face - KICK_IN + 0.004, KICK - 0.028, Vector2.RIGHT], [face - KICK_IN + 0.004, KICK, Vector2.RIGHT]], Coat.cool)
		_ribbon(stone, a, b, side, [[face, KICK, Vector2.RIGHT], [face, DECK - ROUND * 2.0, Vector2.RIGHT]], CHROME)
		var nose := []
		for k in 7:
			var way := Vector2.from_angle(-PI * 0.5 + PI * k / 6.0)
			nose.append([end - ROUND + way.x * ROUND, DECK - ROUND + way.y * ROUND, way])
		_ribbon(stone, a, b, side, nose, CHROME)
		_ribbon(stone, a, b, side, [[end - ROUND, DECK, Vector2.DOWN], [LANE + TRIM, DECK, Vector2.DOWN]], CHROME)
		_ribbon(metal, a, b, side, [[LANE + TRIM + 0.001, DECK + 0.004, Vector2.DOWN], [LANE + 0.008, DECK + 0.004, Vector2.DOWN]], CHROME)
		_ribbon(metal, a, b, side, [[LANE + 0.008, DECK + 0.004, Vector2(-0.8, 0.6)], [LANE, DECK - 0.006, Vector2(-0.8, 0.6)]], CHROME)
		_ribbon(metal, a, b, side, [[LANE, DECK - 0.006, Vector2.LEFT], [LANE, TOP - 0.09, Vector2.LEFT]], STEP)
	_ribbon(metal, a, b, 1.0, [[-LANE, TOP - 0.07, Vector2.DOWN], [LANE, TOP - 0.07, Vector2.DOWN]], STEP)


## 折线拉成一条带。法线里 y 是往上（Vector2.DOWN 就是 +1，正好朝上）。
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
		to.face([spot.call(edge[0], TOP - 0.07), spot.call(edge[1], TOP - 0.07), spot.call(edge[1], DECK), spot.call(edge[0], DECK)], out, CHROME)


# --- 钢片和碟子 ---------------------------------------------------------

## gone 是带子走过多少米。busy 是被寿司占着的位置（带子上的米数），那里的碟子先收掉。
func roll(gone: float, busy: Array[float] = []) -> void:
	_gone = gone
	var step := long / _slats.instance_count
	for i in _slats.instance_count:
		_slats.set_instance_transform(i, _dip(fposmod(i * step + gone, long)))
	var many := _dishes.size() * _dishes[0].instance_count
	var gap := long / many
	for i in many:
		var s := fposmod((i + 0.5) * gap + gone, long)
		var here := _dip(s)
		var size := 1.0
		for other in busy:
			size = minf(size, smoothstep(1.15, 1.75, absf(wrapf(s - other, -long * 0.5, long * 0.5))))
		# 跟着活板门沉下去的碟子到地面就收掉，不然会贴着地板滑过门口。
		size *= smoothstep(0.35, 0.75, here.origin.y / TOP)
		here = here.translated_local(Vector3(0, 0.004, 0.22 * sin(i * 2.4))) * Transform3D(Basis(Vector3.UP, i * 1.7).scaled(Vector3.ONE * maxf(size, 0.001)), Vector3.ZERO)
		_dishes[i % _dishes.size()].set_instance_transform(i / _dishes.size(), here)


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


## 一片月牙钢片：后沿压在后一片底下，整片往前微微翘。
## 明暗写在顶点上：后面被压住的一截是深色的折痕，往前越来越亮，前沿一道最亮的唇边，再直直折下去。
## 只靠反光的话，天光一均匀就糊成一片灰，远处看不出一片片。
func _slat() -> ArrayMesh:
	var f := Forge.new()
	const N := 18
	var row := [[-0.30, -0.040, Color("0d1014"), 0.55, 0.10], [-0.150, -0.030, Color("14181d"), 0.50, 0.15], [-0.105, -0.026, Color("565f69"), 0.40, 0.45],
		[0.02, -0.014, Color("98a3ae"), 0.32, 0.60], [0.145, -0.002, Color("d3dbe2"), 0.27, 0.60], [0.170, 0.0, Color("ffffff"), 0.16, 0.45], [0.186, -0.007, Color("ffffff"), 0.16, 0.45]]
	var bow := func(z: float) -> float: return BOW * (1.0 - pow(z / LANE, 2.0))
	for i in N:
		var z0 := LANE * (2.0 * i / N - 1.0)
		var z1 := LANE * (2.0 * (i + 1) / N - 1.0)
		for k in row.size() - 1:
			var p: Array = row[k]
			var q: Array = row[k + 1]
			var normal := Vector3(-(q[1] - p[1]), q[0] - p[0], 0).normalized()
			for n: Array in [[p, z0], [q, z0], [q, z1], [p, z0], [q, z1], [p, z1]]:
				var c: Array = n[0]
				var z: float = n[1]
				f.corner(Vector3(c[0] + bow.call(z), c[1], z), normal, Coat.new(c[2], c[3], c[4], 0.0, 0.12))
		var x0: float = 0.186 + bow.call(z0)
		var x1: float = 0.186 + bow.call(z1)
		f.face([Vector3(x0, -0.007, z0), Vector3(x0, -0.045, z0), Vector3(x1, -0.045, z1), Vector3(x1, -0.007, z1)], Vector3.RIGHT, STEP)
	return f.mesh()


## 四种碟：空彩碟、一盏绿茶、一碟姜片、一小碟芥末和酱油。
static func dish(kind: int) -> ArrayMesh:
	var f := Forge.new()
	var tint: Color = DISHES[[0, 1, 2, 4][kind]]
	var glaze := Coat.new(tint, 0.12)
	var inner := Coat.new(tint.lerp(Color.WHITE, 0.55), 0.12)
	f.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.16, 0), Vector2(0.16, 0.03), Vector2(0.33, 0.080), Vector2(0.335, 0.095), Vector2(0.31, 0.095)]), glaze, 32)
	f.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.31, 0.095), Vector2(0.17, 0.05), Vector2(0.0, 0.05)]), inner, 32)
	match kind:
		1:
			f.lathe(Transform3D.IDENTITY.translated(Vector3(0, 0.05, 0)), PackedVector2Array([Vector2(0.10, 0), Vector2(0.125, 0.10), Vector2(0.125, 0.22), Vector2(0.105, 0.22), Vector2(0.105, 0.18)]), Coat.new(Color("3f6a5a"), 0.12), 24)
			f.tube(Transform3D.IDENTITY.translated(Vector3(0, 0.05, 0)), 0.105, 0.105, 0.18, Coat.new(Color("8fae4a"), 0.06), 24)
		2:
			for k in 5:
				f.ball(Transform3D(Basis(Vector3.UP, k * 1.4), Vector3(0.10 * cos(k * 1.9), 0.085 + 0.02 * (k % 2), 0.10 * sin(k * 1.9))), Vector3(0.10, 0.03, 0.065), Coat.new(Color("f6b9a6"), 0.18), 12)
		3:
			f.tube(Transform3D.IDENTITY.translated(Vector3(-0.07, 0.05, 0)), 0.10, 0.12, 0.05, Coat.new(Color("f7f3ea"), 0.12), 20, 0.008)
			f.tube(Transform3D.IDENTITY.translated(Vector3(-0.07, 0.05, 0)), 0.095, 0.095, 0.053, Coat.new(Color("2a0f08"), 0.05), 20)
			f.ball(Transform3D(Basis.IDENTITY, Vector3(0.13, 0.075, 0.03)), Vector3(0.06, 0.05, 0.055), Coat.new(Color("9cc45a"), 0.5), 12)
	return f.mesh()
