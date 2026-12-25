extends RefCounted
## 由地图算出全部墙段。只做数据计算。
## 镜头从固定方向俯拍，墙太高会挡住后面的人。这里算出每一小段墙后多远开始有人能站的地面，外观据此决定砌多高。

const Plan = preload("floor_plan.gd")
const PartyFrame = preload("res://combat/party_frame.gd")
const THICK := 0.4
## 每隔这么长量一次墙后的距离。
const PIECE := 2.0
## 再远就挡不到了。
const FAR := 14.0


class Wall:
	extends RefCounted
	## 墙厚中线的两端。
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	## 指向地面外侧。
	var outward := Vector2.UP
	## 从 from 到 to 逐段量出的墙后距离。
	var behind := PackedFloat32Array()

	func piece(i: int) -> Array[Vector2]:
		var n := behind.size()
		return [from.lerp(to, float(i) / n), from.lerp(to, float(i + 1) / n)]


## 房间按编号在前，走廊接在后面；每处一组墙段。
static func of(plan: Plan) -> Array[Array]:
	var out: Array[Array] = []
	for room in plan.rooms:
		out.append(_room_walls(plan, room))
	for link in plan.links:
		out.append(_lane_walls(link))
	var floors: Array[Rect2] = []
	for room in plan.rooms:
		for rect in Plan.rects_of(room.bounds, room.cuts):
			floors.append(Rect2(rect))
	for link in plan.links:
		for i in link.points.size() - 1:
			floors.append(Rect2(Plan.lane_rect(link, i)))
	for group in out:
		for wall: Wall in group:
			_look_behind(wall, floors)
	return out


## 沿轮廓砌墙，遇到门就断开。凸角处多砌一截，把角补满。
static func _room_walls(plan: Plan, room: Plan.Room) -> Array[Wall]:
	var out: Array[Wall] = []
	var shape := room.outline
	var n := shape.size()
	for i in n:
		var a := shape[i]
		var b := shape[(i + 1) % n]
		var along := a.direction_to(b)
		var length := a.distance_to(b)
		var outward := along.orthogonal()
		var next := b.direction_to(shape[(i + 2) % n])
		var before := shape[(i + n - 1) % n].direction_to(a)
		var cuts: Array[Vector2] = [Vector2(-_corner(before, along, false), length + _corner(along, next, true))]
		var doors: Array[float] = []
		for link in room.links:
			var at := plan.links[link].door(room.index)[0]
			var t := (at - a).dot(along)
			if absf((at - a).dot(outward)) < 0.01 and t > 0.0 and t < length:
				doors.append(t)
		doors.sort()
		for t in doors:
			var rest: Vector2 = cuts.pop_back()
			cuts.append(Vector2(rest.x, t - plan.door_width * 0.5))
			cuts.append(Vector2(t + plan.door_width * 0.5, rest.y))
		for cut in cuts:
			out.append(_wall(a + along * cut.x + outward * THICK * 0.5, a + along * cut.y + outward * THICK * 0.5, outward))
	return out


## 直角的凸角由前一段墙补满；斜角两边各补一点；凹角不补，否则墙会伸进屋里。
static func _corner(into: Vector2, out: Vector2, first: bool) -> float:
	var turn := into.angle_to(out)
	if turn < 0.01:
		return 0.0
	if turn > 1.5:
		return THICK if first else 0.0
	return THICK * tan(turn * 0.5)


## 走廊只有两侧的墙，两端归房间。
static func _lane_walls(link: Plan.Link) -> Array[Wall]:
	var out: Array[Wall] = []
	var p := link.points
	var last := p.size() - 2
	for side: float in [-1.0, 1.0]:
		for i in last + 1:
			var along := p[i].direction_to(p[i + 1])
			var outward := along.orthogonal() * side
			var shift := outward * (link.width * 0.5 + THICK * 0.5)
			var from := p[i] + shift
			var to := p[i + 1] + shift
			var half := link.width * 0.5
			if i == 0:
				from += along * THICK
			else:
				# 外侧拐角墙要绕远，内侧拐角墙要缩短。
				from += along * (half if p[i - 1].direction_to(p[i]).dot(outward) < 0.0 else -half)
			if i == last:
				to -= along * THICK
			else:
				var outer := p[i + 1].direction_to(p[i + 2]).dot(outward) < 0.0
				to += along * (half + THICK if outer else -half)
			out.append(_wall(from, to, outward))
	return out


static func _wall(from: Vector2, to: Vector2, outward: Vector2) -> Wall:
	var wall := Wall.new()
	wall.from = from
	wall.to = to
	wall.outward = outward
	return wall


static func _look_behind(wall: Wall, floors: Array[Rect2]) -> void:
	var ahead := Vector2(PartyFrame.ahead().x, PartyFrame.ahead().z)
	var box := Rect2(wall.from, Vector2.ZERO).expand(wall.to)
	box = box.merge(Rect2(box.position + ahead * FAR, box.size))
	var near: Array[Rect2] = []
	for rect in floors:
		if box.intersects(rect):
			near.append(rect)
	var pieces := maxi(1, roundi(wall.from.distance_to(wall.to) / PIECE))
	var samples := PackedFloat32Array()
	for i in pieces * 2 + 1:
		var at := wall.from.lerp(wall.to, i / (pieces * 2.0)) + ahead * THICK * 0.25
		var best := FAR
		for rect in near:
			best = minf(best, _enters(at, ahead, rect))
		samples.append(best)
	for i in pieces:
		wall.behind.append(minf(samples[i * 2], minf(samples[i * 2 + 1], samples[i * 2 + 2])))


## 射线从 at 朝 way 走多远进入矩形，碰不到为 FAR。
static func _enters(at: Vector2, way: Vector2, rect: Rect2) -> float:
	var low := (rect.position - at) / way
	var high := (rect.end - at) / way
	var first := maxf(minf(low.x, high.x), minf(low.y, high.y))
	var last := minf(maxf(low.x, high.x), maxf(low.y, high.y))
	return FAR if last < maxf(first, 0.0) else maxf(first, 0.0)
