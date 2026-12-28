extends Node3D
## 一部自动扶梯和它两侧的墙、柱子、挑空走廊。形状全部从 riser.gd 的数据算出来，换个长度、换个方向也能用。
## 朝镜头的一侧（near）故意砌满墙、立柱子、挑出一层楼板：人坐上去以后，它们在人周围变淡。

const Riser = preload("../rules/riser.gd")
const Forge = preload("forge.gd")
const Coat = preload("coat.gd")
const Posters = preload("posters.gd")
const PartyFrame = preload("res://combat/party_frame.gd")
const TREAD = preload("tread.gdshader")
## 每这么长切一段，坡面看起来是连续的。
const CUT := 0.4
## 两侧墙从梯级往上多高、墙有多厚。
const WALL := 3.0
const THICK := 0.24
## 楼板和楼板边的厚度。
const DECK := 0.42
const RAIL_TALL := 0.98
## 朝镜头一侧的挑空走廊：离扶梯多远、多宽。
const GALLERY_GAP := 2.5
const GALLERY_WIDE := 2.4

var riser: Riser
## 朝镜头的一侧在 across 的哪个方向。
var near := 1.0
var _treads := {}


func setup(of: Riser) -> void:
	riser = of
	name = "Escalator"
	near = -signf(riser.right.dot(Vector2(PartyFrame.ahead().x, PartyFrame.ahead().z)))


func at(along: float, across: float, up: float) -> Vector3:
	var flat := riser.place(along, across)
	return Vector3(flat.x, up, flat.y)


func floor_at(along: float) -> float:
	return lerpf(riser.a_height, riser.b_height, riser.climb(along))


## 局部坐标系：y 向上，z 朝 side 那一侧，挂海报用。
func turned(side: float) -> Basis:
	var z := Vector3(riser.right.x, 0, riser.right.y) * side
	return Basis(Vector3.UP.cross(z), Vector3.UP, z)


## 会动的梯级，每条一个，全部用一份模型。
func lay_treads() -> void:
	var band := riser.lane()
	var paint := ShaderMaterial.new()
	paint.shader = TREAD
	var mesh := _tread_mesh(band.y - band.x)
	for side: float in [1.0, -1.0]:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = mesh
		many.instance_count = ceili(riser.length / Riser.PITCH) + 1
		var middle := at(riser.length * 0.5, 0, (riser.a_height + riser.b_height) * 0.5)
		many.custom_aabb = AABB(middle - Vector3.ONE * riser.length, Vector3.ONE * riser.length * 2.0)
		var node := MultiMeshInstance3D.new()
		node.name = "Treads"
		node.multimesh = many
		node.material_override = paint
		add_child(node)
		_treads[side] = many
	move(0.0)


func move(clock: float) -> void:
	for side: float in _treads:
		var many: MultiMesh = _treads[side]
		var spots := riser.treads(side, clock)
		# 台阶的竖面永远朝向低的一头。
		var down := riser.way * (1.0 if riser.b_height < riser.a_height else -1.0)
		var facing := Basis(Vector3(down.y, 0, -down.x), Vector3.UP, Vector3(down.x, 0, down.y))
		for i in spots.size():
			many.set_instance_transform(i, Transform3D(facing, spots[i]))
		many.visible_instance_count = spots.size()


## 踏面在原点，+z 是低的一头。
func _tread_mesh(wide: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := wide * 0.5
	var d := Riser.PITCH * 0.5
	var rows := [
		[[Vector3(-w, 0, -d), Vector3(w, 0, -d), Vector3(w, 0, d), Vector3(-w, 0, d)], Vector3.UP, 0.0],
		[[Vector3(-w, 0, d), Vector3(w, 0, d), Vector3(w, -0.34, d - 0.04), Vector3(-w, -0.34, d - 0.04)], Vector3.BACK, 1.0]]
	for row: Array in rows:
		for i: int in [0, 1, 2, 0, 2, 3]:
			tool.set_normal(row[1])
			tool.set_uv(Vector2([0.0, 1.0, 1.0, 0.0][i], [0.0, 0.0, 1.0, 1.0][i]))
			tool.set_uv2(Vector2(row[2], 0))
			tool.add_vertex(row[0][i])
	return tool.commit()


# --- 扶手、底座和两侧的墙 -----------------------------------------------

## 朝镜头那一侧的墙进 wall，其余进 solid 和 glass，由外面分三层画。每一份里都从远到近搭，见 Forge.far_first()。
func build(solid: Forge, glass: Forge, wall: Forge) -> void:
	var half: float = riser.link.width * 0.5
	var steps := roundi(riser.length / CUT)
	var ends := Forge.far_first(at(1, 0, 0) - at(0, 0, 0))
	# 每段：[起点, 终点, 起点高, 终点高]
	var cuts: Array[Array] = []
	for i in steps:
		var s0 := riser.length * i / steps
		var s1 := riser.length * (i + 1) / steps
		cuts.append([s0, s1, floor_at(s0), floor_at(s1)])
	if ends[0] > 0.0:
		cuts.reverse()
	_side(solid, -near, cuts, ends)
	# 桁架：梯级下面的钢箱和底边一条灯。
	for cut in cuts:
		_beam(solid, cut[0], cut[1], 0.0, half * 2.0, cut[2] - 0.86, cut[3] - 0.86, 0.50, Coat.dark_steel)
	# 两头的梳齿板。
	for end in ends:
		var s := riser.length * maxf(end, 0.0)
		var y := floor_at(s) - 0.1
		_beam(solid, s - 0.12 if end < 0.0 else s - 0.16, s + 0.16 if end < 0.0 else s + 0.12, 0.0, half * 2.0, y, y, 0.112, Coat.steel)
	# 两侧的裙板和两条梯级之间的隔板，扶手架在上面。
	var glow := Coat.strip(Color("6fc4ff"), 2.2)
	var skirt := near * (half - Riser.RAIL * 0.5)
	for lane: Vector2 in [Vector2(-skirt, Riser.RAIL), Vector2(0.0, Riser.DIVIDER * 2.0), Vector2(skirt, Riser.RAIL)]:
		if lane.x == 0.0 and riser.lane().x < 0.0:
			continue # A continuous one-way tread has no centre divider.
		var rails := [-0.09 * near, 0.09 * near] if lane.x == 0.0 else [0.0]
		_heads(solid, lane.x, rails, ends[0])
		for cut in cuts:
			var s0: float = cut[0]
			var s1: float = cut[1]
			var y0: float = cut[2]
			var y1: float = cut[3]
			_beam(solid, s0, s1, lane.x, lane.y, y0 - 0.30, y1 - 0.30, 0.52, Coat.steel)
			_beam(solid, s0, s1, lane.x, lane.y * 0.42, y0 + 0.22, y1 + 0.22, 0.03, glow)
			for shift: float in rails:
				glass.face([at(s0, lane.x + shift, y0 + 0.24), at(s1, lane.x + shift, y1 + 0.24), at(s1, lane.x + shift, y1 + RAIL_TALL - 0.05), at(s0, lane.x + shift, y0 + RAIL_TALL - 0.05)], at(0, near, 0) - at(0, 0, 0), Coat.white)
				_beam(solid, s0, s1, lane.x + shift, 0.085, y0 + RAIL_TALL - 0.06, y1 + RAIL_TALL - 0.06, 0.06, Coat.rubber)
		_heads(solid, lane.x, rails, ends[1])
	if riser.lane().x>=0.:
		_side(wall, near, cuts, ends)
	else:
		# The outward flight spans a light well, with no shop wall on the near side.
		for cut in cuts:
			_beam(solid,cut[0],cut[1],skirt,Riser.RAIL+.018,cut[2]-.87,cut[3]-.87,.62,Coat.trim)
			_beam(solid,cut[0],cut[1],skirt,Riser.RAIL+.031,cut[2]-.68,cut[3]-.68,.046,Coat.warm)


## 一侧的墙，顶边跟着坡走，两端各一根方柱收口。朝镜头的一侧一直砌到楼下。
func _side(f: Forge, side: float, cuts: Array[Array], ends: Array[float]) -> void:
	var r := side * (riser.link.width * 0.5 + THICK * 0.5 + 0.02)
	var low := minf(riser.a_height, riser.b_height) - 0.6
	var line := Coat.strip(Color("ffce8c"), 1.9)
	# 方柱比墙厚，墙插在它中间：远的一根沿墙面切开，后半截先画，前半截最后画。
	var posts: Array[Forge] = []
	for end in ends:
		var s := riser.length * maxf(end, 0.0)
		var y := floor_at(s)
		var foot := low if side == near else y - 1.0
		var post := Forge.new()
		post.box(Transform3D(turned(near), at(s, r, foot)), Vector3(0.44, y + WALL + 0.12 - foot, THICK + 0.16), Coat.trim, 0.03)
		posts.append(post)
	var toward := at(0, near, 0) - at(0, 0, 0)
	var halves := posts[0].cut(Plane(toward, at(0, r + near * THICK * 0.5, 0)))
	f.join(halves[0], Vector3.ZERO)
	for cut in cuts:
		var foot0: float = low if side == near else cut[2] - 1.0
		var foot1: float = low if side == near else cut[3] - 1.0
		_beam(f, cut[0], cut[1], r, THICK, foot0, foot1, cut[2] + WALL - foot0, Coat.white, cut[3] + WALL - foot1)
	for cut in cuts:
		_beam(f, cut[0], cut[1], r, THICK + 0.08, cut[2] + WALL, cut[3] + WALL, 0.09, Coat.trim)
		for face: float in [-1.0, 1.0]:
			_beam(f, cut[0], cut[1], r + face * (THICK * 0.5 + 0.012), 0.03, cut[2] + WALL - 0.16, cut[3] + WALL - 0.16, 0.045, line, -1.0, face)
			_beam(f, cut[0], cut[1], r + face * (THICK * 0.5 + 0.008), 0.02, cut[2] + 0.02, cut[3] + 0.02, 0.14, Coat.stone, -1.0, face)
	f.join(halves[1], Vector3.ZERO)
	f.join(posts[1], Vector3.ZERO)


## 扶手在一头的圆头：扶手带绕半圈回到底座里。
func _heads(f: Forge, lane: float, rails: Array, end: float) -> void:
	var s := riser.length * maxf(end, 0.0)
	var y := floor_at(s)
	for shift: float in rails:
		f.box(Transform3D(turned(near), at(s + end * 0.16, lane + shift, y)), Vector3(0.42, 0.24, 0.16), Coat.steel, 0.02)
		_loop(f, s, end, lane + shift, y)


## 扶手带在端头绕的半圈，一条连续的带子，接缝处不留缺口。
func _loop(f: Forge, s: float, out: float, lane: float, y: float) -> void:
	var radius := (RAIL_TALL - 0.28) * 0.5
	var points := [Vector2(-0.05, RAIL_TALL - 0.03)]
	for k in 17:
		var turn := PI * k / 16.0
		points.append(Vector2(0.22 + sin(turn) * radius * 0.8, RAIL_TALL - 0.03 - radius + cos(turn) * radius))
	var rims := []
	for i in points.size():
		var way: Vector2 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := way.orthogonal() * 0.03
		var ring := []
		for corner: Array in [[side, -0.0425], [side, 0.0425], [-side, 0.0425], [-side, -0.0425]]:
			var p: Vector2 = points[i] + corner[0]
			ring.append(at(s + out * p.x, lane + corner[1], y + p.y))
		rims.append(ring)
	for i in rims.size() - 1:
		var core: Vector3 = (rims[i][0] + rims[i][2] + rims[i + 1][0] + rims[i + 1][2]) * 0.25
		for k in 4:
			var quad := [rims[i][k], rims[i + 1][k], rims[i + 1][(k + 1) % 4], rims[i][(k + 1) % 4]]
			f.face(quad, (quad[0] + quad[1] + quad[2] + quad[3]) * 0.25 - core, Coat.rubber)


## 顺着坡的一截梁：底边从 y0 到 y1，两端各高 tall0、tall1。
## only 不为零时只做 across 那一侧的面，贴在墙上的灯条用它：背面藏在墙里，墙一变淡就会透出来。
func _beam(f: Forge, s0: float, s1: float, across: float, wide: float, y0: float, y1: float, tall0: float, coat: Coat, tall1 := -1.0, only := 0.0) -> void:
	if tall1 < 0.0:
		tall1 = tall0
	var c := []
	for r: float in [-wide * 0.5, wide * 0.5]:
		c.append([at(s0, across + r, y0), at(s1, across + r, y1), at(s1, across + r, y1 + tall1), at(s0, across + r, y0 + tall0)])
	var side := at(0, 1, 0) - at(0, 0, 0)
	if only <= 0.0:
		f.face(c[0], -side, coat)
	if only >= 0.0:
		f.face(c[1], side, coat)
	f.face([c[0][3], c[0][2], c[1][2], c[1][3]], Vector3.UP, coat)
	var way := at(1, 0, 0) - at(0, 0, 0)
	# 段与段之间的端面平时看不见，虚化时却会一层层叠上去，所以只封最外面的两头。
	if s0 <= 0.001:
		f.face([c[0][0], c[1][0], c[1][3], c[0][3]], -way, coat)
	if s1 >= riser.length - 0.001:
		f.face([c[0][1], c[1][1], c[1][2], c[0][2]], way, coat)


## 海报顺着坡一张比一张低。两侧的墙朝里挂竖版，朝镜头那面墙的外侧挂横版。
func hang(root: Node3D, paint: Material, place: Callable) -> void:
	var half: float = riser.link.width * 0.5
	for i in 4:
		var s := riser.length * (0.16 + 0.225 * i)
		var inside := Transform3D(turned(near), at(s, -near * (half + 0.01), floor_at(s) + 0.42))
		place.call(root, Posters.mesh((i + 1) % 5, true), paint, inside)
	if riser.lane().x<0.:
		return
	for i in 3:
		var s := riser.length * (0.18 + 0.32 * i)
		var outside := Transform3D(turned(near), at(s, near * (half + THICK + 0.03), floor_at(s) + 1.05))
		place.call(root, Posters.mesh((i * 2 + 3) % 5, false), paint, outside)


# --- 挑空走廊 -----------------------------------------------------------

## 高的一层朝镜头挑出来的走廊，占地（平面）。外观脚本先看这里有没有别的房间，有就不建。
func gallery() -> Array[Rect2]:
	var half: float = riser.link.width * 0.5
	var top_first := riser.a_height > riser.b_height
	var out: Array[Rect2] = []
	# 先从高的一头接出来一块，再拐过去顺着扶梯走。
	var s0 := -4.2 if top_first else riser.length + 4.2
	var s1 := -0.4 if top_first else riser.length + 0.4
	var s2 := riser.length + 3.2 if top_first else -3.2
	out.append(_span(s0, s1, half + THICK * 2.0, half + GALLERY_GAP + GALLERY_WIDE))
	out.append(_span(s1, s2, half + GALLERY_GAP, half + GALLERY_GAP + GALLERY_WIDE))
	return out


func _span(s0: float, s1: float, r0: float, r1: float) -> Rect2:
	var a := riser.place(s0, near * r0)
	return Rect2(a, Vector2.ZERO).expand(riser.place(s1, near * r1))


func gallery_height() -> float:
	return maxf(riser.a_height, riser.b_height)


## 柱子的位置，在走廊中线上。
func columns() -> Array[Vector2]:
	var r := near * (riser.link.width * 0.5 + GALLERY_GAP + GALLERY_WIDE * 0.5)
	var out: Array[Vector2] = []
	for t: float in [0.12, 0.52, 0.92]:
		out.append(riser.place(riser.length * t, r))
	return out
