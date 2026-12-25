extends RefCounted
## 高度场：平面上每个位置的地面有多高。只给画面用，规则始终在同一个平面上计算。
## 角色、武器、弹丸、影子、数字和镜头都问它，所以会一起升降。

const Plan = preload("res://floors/floor_plan.gd")
const Riser = preload("riser.gd")
## 贴着墙、压着门线的东西也算在这一处地面上。
const EDGE := 0.7

var plan: Plan
## 每间房的高度，与 plan.rooms 同序。没有扶梯的走廊两端必须一样高。
var levels := PackedFloat32Array()
var risers: Array[Riser] = []
## 开局以来的秒数，梯级的位置由它决定。
var clock := 0.0


func _init(of: Plan, room_levels := PackedFloat32Array()) -> void:
	plan = of
	levels = room_levels
	if levels.is_empty():
		levels.resize(plan.rooms.size())


func riser_on(link: Plan.Link) -> Riser:
	for riser in risers:
		if riser.link == link:
			return riser
	return null


static func flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


## 坡面高度，平滑。
func height(at: Vector3) -> float:
	return _height(flat(at), false)


## 脚踩的高度，在扶梯上按梯级一级一级。
func footing(at: Vector3) -> float:
	return _height(flat(at), true)


func lifted(at: Vector3) -> Vector3:
	return at + Vector3.UP * height(at)


## 这个位置在哪部扶梯的梯级上，不在为 null。
func riding(at: Vector3) -> Riser:
	for riser in risers:
		if riser.riding(flat(at)):
			return riser
	return null


func _height(at: Vector2, by_step: bool) -> float:
	for riser in risers:
		var p := riser.local(at)
		if p.x > -riser.from - EDGE and p.x < riser.link.length() - riser.from + EDGE and absf(p.y) < riser.link.width * 0.5 + EDGE:
			return riser.step_at(at, clock) if by_step else riser.slope_at(at)
	var best := INF
	var out := 0.0
	for room in plan.rooms:
		var box := Rect2(room.bounds)
		var gap := at.distance_squared_to(at.clamp(box.position, box.end))
		if gap < best:
			best = gap
			out = levels[room.index]
	if best > EDGE * EDGE and levels.size() > 1:
		for link in plan.links:
			for i in link.points.size() - 1:
				var gap := Geometry2D.get_closest_point_to_segment(at, link.points[i], link.points[i + 1]).distance_squared_to(at)
				if gap < best:
					best = gap
					out = levels[link.a]
	return out
