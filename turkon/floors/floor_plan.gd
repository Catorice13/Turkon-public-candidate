extends RefCounted
## 一层地图的纯数据：房间、走廊、单向门和暗门。不含场景节点，可以在别的线程里生成。
## 平面坐标的 x 对应世界 x，y 对应世界 z，单位是米。

enum Kind { REST, FIGHT, REWARD, EVENT, BOSS }
## 普通走廊、只能前进的单向门、没找到时是一面墙的暗门。
enum Way { OPEN, ONE_WAY, SECRET }

const LABELS := {Kind.REST: "休息", Kind.FIGHT: "战斗", Kind.REWARD: "奖励", Kind.EVENT: "事件", Kind.BOSS: "首领"}
const NO_CUT := Vector3i.ZERO
## 切角方式：直角缺口、45 度斜角。
const STEP := 1
const CHAMFER := 2


class Room:
	extends RefCounted
	var index := 0
	var kind := Kind.FIGHT
	## 所在地块，0 是起点一侧，1 是首领一侧。
	var plot := 0
	var bounds := Rect2i()
	## 四个角的缺口：宽、深、切角方式。顺序为左上、右上、右下、左下。
	var cuts: Array[Vector3i] = [NO_CUT, NO_CUT, NO_CUT, NO_CUT]
	## 地面轮廓，从上往下看顺时针。
	var outline := PackedVector2Array()
	var links: Array[int] = []
	var on_path := false

	func center() -> Vector2:
		return Vector2(bounds.position) + Vector2(bounds.size) * 0.5


class Link:
	extends RefCounted
	var index := 0
	var way := Way.OPEN
	## 单向门只能从 a 走到 b。
	var a := 0
	var b := 0
	## 走廊中线，从 a 的门口到 b 的门口，两端都落在房间轮廓上。
	var points := PackedVector2Array()
	var width := 4

	func other(room: int) -> int:
		return b if room == a else a

	func length() -> float:
		var sum := 0.0
		for i in points.size() - 1:
			sum += points[i].distance_to(points[i + 1])
		return sum

	## 沿中线走到最近处时已经走了多远。
	func progress(at: Vector2) -> float:
		var best := INF
		var out := 0.0
		var walked := 0.0
		for i in points.size() - 1:
			var near := Geometry2D.get_closest_point_to_segment(at, points[i], points[i + 1])
			var gap := near.distance_squared_to(at)
			if gap < best:
				best = gap
				out = walked + points[i].distance_to(near)
			walked += points[i].distance_to(points[i + 1])
		return out

	## 走了 distance 米时的位置和前进方向。
	func along(distance: float) -> Array[Vector2]:
		for i in points.size() - 1:
			var step := points[i].distance_to(points[i + 1])
			if distance <= step or i == points.size() - 2:
				var way_on := points[i].direction_to(points[i + 1])
				return [points[i] + way_on * distance, way_on]
			distance -= step
		return [points[0], Vector2.RIGHT]

	## 门口：位置和指向房内的方向。
	func door(room: int) -> Array[Vector2]:
		if room == a:
			return [points[0], points[1].direction_to(points[0])]
		return [points[-1], points[-2].direction_to(points[-1])]


var seed_used := 0
## 重试过几次才排得下。
var retries := 0
var rooms: Array[Room] = []
var links: Array[Link] = []
var start := 0
var boss := 0
var door_width := 3.2


func one_way() -> Link:
	return _first(Way.ONE_WAY)


func secret() -> Link:
	return _first(Way.SECRET)


func _first(way: Way) -> Link:
	for link in links:
		if link.way == way:
			return link
	return null


func count(kind: Kind) -> int:
	return rooms.filter(func(r: Room) -> bool: return r.kind == kind).size()


## 从 from 出发到每间房要经过几间（含起点自己），到不了的为 0。
func orders(from: int, with_secret := false, skip: Link = null) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(rooms.size())
	out[from] = 1
	var line: Array[int] = [from]
	while not line.is_empty():
		var here: int = line.pop_front()
		for i in rooms[here].links:
			var link := links[i]
			if link == skip or (link.way == Way.SECRET and not with_secret) or (link.way == Way.ONE_WAY and link.a != here):
				continue
			var next := link.other(here)
			if out[next] == 0:
				out[next] = out[here] + 1
				line.append(next)
	return out


func boss_order(with_secret := false) -> int:
	return orders(start, with_secret)[boss]


## 从 from 到 to 依次经过的走廊。到不了时为空。
func route(from: int, to: int, with_secret := false) -> Array[Link]:
	var came := {from: null}
	var line: Array[int] = [from]
	while not line.is_empty() and not came.has(to):
		var here: int = line.pop_front()
		for i in rooms[here].links:
			var link := links[i]
			var next := link.other(here)
			if came.has(next) or (link.way == Way.SECRET and not with_secret) or (link.way == Way.ONE_WAY and link.a != here):
				continue
			came[next] = link
			line.append(next)
	var out: Array[Link] = []
	if not came.has(to):
		return out
	var at := to
	while at != from:
		var link: Link = came[at]
		out.push_front(link)
		at = link.other(at)
	return out


## 这个位置在哪间房，不在房里为 -1。
func room_at(at: Vector2) -> int:
	for room in rooms:
		if Rect2(room.bounds).grow(0.2).has_point(at) and Geometry2D.is_point_in_polygon(at, room.outline):
			return room.index
	return -1


## 这个位置在哪条走廊（含两端门洞），不在走廊里为 -1。
func link_at(at: Vector2) -> int:
	for link in links:
		for i in link.points.size() - 1:
			if Geometry2D.get_closest_point_to_segment(at, link.points[i], link.points[i + 1]).distance_to(at) <= link.width * 0.71:
				var rect := lane_rect(link, i)
				if Rect2(rect).grow(0.05).has_point(at):
					return link.index
	return -1


## 走廊第 i 段占的矩形，拐角处补满。
static func lane_rect(link: Link, i: int) -> Rect2i:
	return segment_rect(link.points, i, link.width)


static func segment_rect(points: PackedVector2Array, i: int, width: int) -> Rect2i:
	var from := Vector2i(points[i])
	var to := Vector2i(points[i + 1])
	var half := width / 2
	var on := (to - from).sign()
	if i > 0:
		from -= on * half
	if i < points.size() - 2:
		to += on * half
	var low := Vector2i(mini(from.x, to.x), mini(from.y, to.y))
	var high := Vector2i(maxi(from.x, to.x), maxi(from.y, to.y))
	var side := Vector2i(on.y, on.x).abs() * half
	return Rect2i(low - side, high - low + side * 2)


static func outline_of(bounds: Rect2i, cuts: Array[Vector3i]) -> PackedVector2Array:
	var low := bounds.position
	var high := bounds.end
	var corners: Array[Vector2i] = [low, Vector2i(high.x, low.y), high, Vector2i(low.x, high.y)]
	## 每个角指向房内的两个方向。
	var into: Array[Vector2i] = [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(1, -1)]
	var out := PackedVector2Array()
	for i in 4:
		var cut := cuts[i]
		if cut.z == 0:
			out.append(corners[i])
			continue
		var on_x := corners[i] + Vector2i(into[i].x * cut.x, 0)
		var on_y := corners[i] + Vector2i(0, into[i].y * cut.y)
		var inner := corners[i] + into[i] * Vector2i(cut.x, cut.y)
		var first := on_y if i % 2 == 0 else on_x
		var last := on_x if i % 2 == 0 else on_y
		out.append(first)
		if cut.z == STEP:
			out.append(inner)
		out.append(last)
	return out


## 房间占的矩形。直角缺口不算在内，斜角按整块算。
static func rects_of(bounds: Rect2i, cuts: Array[Vector3i]) -> Array[Rect2i]:
	var steps: Array[Vector2i] = []
	for cut in cuts:
		steps.append(Vector2i(cut.x, cut.y) if cut.z == STEP else Vector2i.ZERO)
	var marks: Array[int] = [bounds.position.y, bounds.end.y]
	for i in 4:
		var y := bounds.position.y + steps[i].y if i < 2 else bounds.end.y - steps[i].y
		if not marks.has(y):
			marks.append(y)
	marks.sort()
	var out: Array[Rect2i] = []
	for i in marks.size() - 1:
		var top := marks[i]
		var left := bounds.position.x
		var right := bounds.end.x
		if top < bounds.position.y + steps[0].y:
			left += steps[0].x
		if top >= bounds.end.y - steps[3].y:
			left = maxi(left, bounds.position.x + steps[3].x)
		if top < bounds.position.y + steps[1].y:
			right -= steps[1].x
		if top >= bounds.end.y - steps[2].y:
			right = mini(right, bounds.end.x - steps[2].x)
		out.append(Rect2i(left, top, right - left, marks[i + 1] - top))
	return out


## 一行文字，写进日志用来核对是不是同一张图。
func summary() -> String:
	var parts := PackedStringArray()
	for room in rooms:
		parts.append("%d%s%s %d×%d" % [room.index + 1, LABELS[room.kind], "甲" if room.plot == 0 else "乙", room.bounds.size.x, room.bounds.size.y])
	return "，".join(parts)


## 全部内容的指纹。同一种子必须得到同一个值。
func fingerprint() -> int:
	var all := []
	for room in rooms:
		all.append([room.kind, room.plot, room.bounds, room.cuts])
	for link in links:
		all.append([link.way, link.a, link.b, link.points])
	return hash(all)
