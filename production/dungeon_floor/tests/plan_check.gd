extends RefCounted
## 逐张检查生成的地图。故意不用生成器自己的避让算法，全部按多边形重新算一遍。

const Plan = preload("res://floors/floor_plan.gd")
const PartyFrame = preload("res://combat/party_frame.gd")
const WALL := 0.4


## 返回这张图的全部毛病，没有则为空。
static func problems(plan: Plan) -> PackedStringArray:
	var out := PackedStringArray()
	if plan == null:
		return PackedStringArray(["没有生成出来"])
	_numbers(plan, out)
	_shapes(plan, out)
	_doors(plan, out)
	_walk(plan, out)
	return out


static func _numbers(plan: Plan, out: PackedStringArray) -> void:
	for rule: Array in [[Plan.Kind.REST, 1, 1], [Plan.Kind.BOSS, 1, 1], [Plan.Kind.FIGHT, 3, 8], [Plan.Kind.REWARD, 1, 3], [Plan.Kind.EVENT, 2, 3]]:
		var n := plan.count(rule[0])
		if n < rule[1] or n > rule[2]:
			out.append("%s房 %d 间" % [Plan.LABELS[rule[0]], n])
	if plan.rooms[plan.start].kind != Plan.Kind.REST or plan.rooms[plan.start].plot != 0:
		out.append("起点不是第一地块的休息处")
	if plan.rooms[plan.boss].kind != Plan.Kind.BOSS or plan.rooms[plan.boss].plot != 1:
		out.append("首领房不在第二地块")
	for way: Array in [[Plan.Way.ONE_WAY, "单向门"], [Plan.Way.SECRET, "暗门"]]:
		if plan.links.filter(func(l: Plan.Link) -> bool: return l.way == way[0]).size() != 1:
			out.append("%s不是正好一道" % way[1])


## 走廊的地面，两端各缩进 trim 米。
static func lane(link: Plan.Link, trim: float) -> PackedVector2Array:
	var line := link.points.duplicate()
	line[0] += line[0].direction_to(line[1]) * trim
	line[-1] += line[-1].direction_to(line[-2]) * trim
	return Geometry2D.offset_polyline(line, link.width * 0.5, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT)[0]


static func _grown(shape: PackedVector2Array) -> PackedVector2Array:
	return Geometry2D.offset_polygon(shape, WALL, Geometry2D.JOIN_MITER)[0]


static func _box(shape: PackedVector2Array) -> Rect2:
	var out := Rect2(shape[0], Vector2.ZERO)
	for p in shape:
		out = out.expand(p)
	return out


static func _touch(a: PackedVector2Array, box_a: Rect2, b: PackedVector2Array, box_b: Rect2) -> bool:
	return box_a.intersects(box_b) and not Geometry2D.intersect_polygons(a, b).is_empty()


## 连墙一起算，任何两处地面都不能重叠。
static func _shapes(plan: Plan, out: PackedStringArray) -> void:
	var rooms: Array[PackedVector2Array] = []
	var room_boxes: Array[Rect2] = []
	for room in plan.rooms:
		if room.outline.size() < 4 or Geometry2D.triangulate_polygon(room.outline).is_empty():
			out.append("%d 号房轮廓不成形" % (room.index + 1))
		rooms.append(_grown(room.outline))
		room_boxes.append(_box(rooms[-1]))
		if room.kind == Plan.Kind.FIGHT or room.kind == Plan.Kind.BOSS:
			var corners: Array[Vector3] = []
			for p in room.outline:
				corners.append(Vector3(p.x, 0, p.y))
			var span := PartyFrame.spread(corners)
			if span.z <= PartyFrame.limit().x and span.w <= PartyFrame.limit().y:
				out.append("%d 号房整间能装进镜头" % (room.index + 1))
	for i in rooms.size():
		for j in i:
			if _touch(rooms[i], room_boxes[i], rooms[j], room_boxes[j]):
				out.append("%d 号和 %d 号房重叠" % [j + 1, i + 1])
	var lanes: Array[PackedVector2Array] = []
	var lane_boxes: Array[Rect2] = []
	for link in plan.links:
		lanes.append(_grown(lane(link, 0.0)))
		lane_boxes.append(_box(lanes[-1]))
	for link in plan.links:
		var trimmed := _grown(lane(link, WALL * 2.0 + 0.05))
		var trimmed_box := _box(trimmed)
		for i in rooms.size():
			var own := i == link.a or i == link.b
			if _touch(trimmed if own else lanes[link.index], trimmed_box if own else lane_boxes[link.index], rooms[i], room_boxes[i]):
				out.append("%d 号走廊压到 %d 号房" % [link.index + 1, i + 1])
		for j in link.index:
			if _touch(lanes[link.index], lane_boxes[link.index], lanes[j], lane_boxes[j]):
				out.append("%d 号和 %d 号走廊重叠" % [j + 1, link.index + 1])


## 每个门口都开在一段够宽的直墙上，里面是房间，外面是走廊。
static func _doors(plan: Plan, out: PackedStringArray) -> void:
	for link in plan.links:
		for room: int in [link.a, link.b]:
			var door := link.door(room)
			var shape := plan.rooms[room].outline
			var fits := false
			for i in shape.size():
				var from := shape[i]
				var to := shape[(i + 1) % shape.size()]
				var near := Geometry2D.get_closest_point_to_segment(door[0], from, to)
				if near.distance_to(door[0]) < 0.01 and absf(from.direction_to(to).dot(door[1])) < 0.01:
					fits = fits or minf(from.distance_to(near), to.distance_to(near)) >= plan.door_width * 0.5 + WALL
			if not fits:
				out.append("%d 号走廊在 %d 号房的门没开在直墙上" % [link.index + 1, room + 1])
			if plan.room_at(door[0] + door[1]) != room or plan.room_at(door[0] - door[1]) != -1 or plan.link_at(door[0] - door[1]) != link.index:
				out.append("%d 号走廊在 %d 号房的门朝向不对" % [link.index + 1, room + 1])
	for room in plan.rooms:
		for i in room.links:
			for j in room.links:
				if i < j and plan.links[i].door(room.index)[0].distance_to(plan.links[j].door(room.index)[0]) < plan.door_width + WALL * 2.0:
					out.append("%d 号房两扇门挨在一起" % (room.index + 1))


## 从 from 能走到的全部房间。ways 是允许走的通道种类。
static func reach(plan: Plan, from: int, ways: Array) -> Dictionary:
	var out := {from: 1}
	var grew := true
	while grew:
		grew = false
		for link in plan.links:
			if link.way not in ways:
				continue
			if out.has(link.a) and out.get(link.b, 99) > out[link.a] + 1:
				out[link.b] = out[link.a] + 1
				grew = true
			if link.way != Plan.Way.ONE_WAY and out.has(link.b) and out.get(link.a, 99) > out[link.b] + 1:
				out[link.a] = out[link.b] + 1
				grew = true
	return out


static func _walk(plan: Plan, out: PackedStringArray) -> void:
	var usual := [Plan.Way.OPEN, Plan.Way.ONE_WAY]
	var all := [Plan.Way.OPEN, Plan.Way.ONE_WAY, Plan.Way.SECRET]
	var from_start := reach(plan, plan.start, usual)
	if from_start.size() != plan.rooms.size():
		out.append("有 %d 间房从起点走不到" % (plan.rooms.size() - from_start.size()))
	# 去掉单向门和暗门，每间房只能走到自己地块里的房间，而且能走遍。
	for room in plan.rooms:
		var near := reach(plan, room.index, [Plan.Way.OPEN])
		for other in plan.rooms:
			if near.has(other.index) != (other.plot == room.plot):
				out.append("%d 号和 %d 号房的地块划分不对" % [room.index + 1, other.index + 1])
		# 站在任何一间房，不靠暗门也能到首领。
		if not reach(plan, room.index, usual).has(plan.boss):
			out.append("困在 %d 号房到不了首领" % (room.index + 1))
	if plan.rooms[plan.boss].links.size() != 1:
		out.append("首领房不是死胡同，别的房间可能要穿过它")
	var one_way := plan.one_way()
	var secret := plan.secret()
	if one_way == null or secret == null:
		return
	if plan.rooms[one_way.a].plot != 0 or plan.rooms[one_way.b].plot != 1:
		out.append("单向门方向不对")
	if plan.rooms[secret.a].plot == plan.rooms[secret.b].plot or plan.boss in [secret.a, secret.b]:
		out.append("暗门的位置不对")
	if from_start.get(plan.boss, 0) < 4 or reach(plan, plan.start, all).get(plan.boss, 0) < 4:
		out.append("首领早于第 4 间")
	if from_start.get(plan.boss, 0) != plan.boss_order():
		out.append("首领是第几间，两种算法对不上")
	var path := plan.rooms.filter(func(r: Plan.Room) -> bool: return r.on_path)
	if path.size() != plan.boss_order():
		out.append("最短路线标错了")
	if not path.any(func(r: Plan.Room) -> bool: return r.kind == Plan.Kind.FIGHT):
		out.append("直奔首领一场都不用打")
	if path.size() >= plan.rooms.size():
		out.append("必须走遍全图")
