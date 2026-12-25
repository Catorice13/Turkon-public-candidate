extends RefCounted
## 一层的完整图纸：地图、墙段、每间房的敌人和摆设。只由种子、规则和主题决定，不含场景节点，可以在别的线程里算。

const Plan = preload("floor_plan.gd")
const Maker = preload("floor_maker.gd")
const Rules = preload("floor_rules.gd")
const Walls = preload("floor_walls.gd")
const FloorTheme = preload("data/floor_theme.gd")
const EncounterDef = preload("data/encounter_def.gd")
const PropDef = preload("data/prop_def.gd")
## 摆设和墙、摆设之间留出的通道，要容得下最胖的敌人绕行。
const AISLE := 2.2
## 门前多大范围不放东西。
const DOOR_CLEAR := 4.5
## 首领房中间留空，打完后出口开在这里。
const BOSS_CLEAR := 5.5


class Prop:
	extends RefCounted
	var def: PropDef
	var at := Vector2.ZERO
	var turn := 0.0

	func reach() -> float:
		return Vector2(def.size.x, def.size.z).length() * 0.5


## 一间房里的内容。
class Fitting:
	extends RefCounted
	var encounter: EncounterDef
	var props: Array[Prop] = []
	## 奖励、事件、休息处的互动点，和首领房的出口。
	var center := Vector2.ZERO
	var dummy := Vector2.ZERO
	var starts: Array[Vector2] = []


var theme: FloorTheme
var plan: Plan
## 与地图同序：先房间，后走廊。
var walls: Array[Array] = []
var fittings: Array[Fitting] = []


static func draft(rules: Rules, from_theme: FloorTheme, seed_value: int) -> RefCounted:
	var sheet := new()
	sheet.theme = from_theme
	sheet.plan = Maker.make(rules, seed_value)
	sheet.walls = Walls.of(sheet.plan)
	var rng := RandomNumberGenerator.new()
	for room in sheet.plan.rooms:
		# 每间房各用各的随机数，改一间不影响别的。
		rng.seed = hash([seed_value, room.index, "fit"])
		sheet.fittings.append(sheet._fit(room, rng))
	return sheet


## 下一层的种子。日志里记下任何一层的种子，都能从那一层重新开始。
static func next_seed(seed_value: int) -> int:
	return hash([seed_value, "next"])


func _fit(room: Plan.Room, rng: RandomNumberGenerator) -> Fitting:
	var out := Fitting.new()
	var taken: Array[Vector3] = []
	for i in room.links:
		var door := plan.links[i].door(room.index)
		taken.append(Vector3(door[0].x, door[0].y, DOOR_CLEAR))
	out.center = _middle(room)
	match room.kind:
		Plan.Kind.FIGHT:
			out.encounter = _pick(theme.encounters, rng)
			_furnish(room, out, theme.fight_props, taken, rng)
		Plan.Kind.BOSS:
			out.encounter = _pick(theme.boss_encounters, rng)
			taken.append(Vector3(out.center.x, out.center.y, BOSS_CLEAR))
			_furnish(room, out, theme.boss_props, taken, rng)
		Plan.Kind.REST:
			# 灶台居中，出生点和木桩分在长边两侧。
			var on := Vector2.RIGHT if room.bounds.size.x >= room.bounds.size.y else Vector2.DOWN
			if rng.randf() < 0.5:
				on = -on
			for shift: Vector2 in [Vector2(3.0, 0.7), Vector2(3.0, -0.7), Vector2(4.2, 0.7), Vector2(4.2, -0.7)]:
				out.starts.append(out.center + on * shift.x + on.orthogonal() * shift.y)
			out.dummy = out.center - on * 4.2
	return out


## 房间中央附近、离墙最远的位置。缺口很大的房间，几何中心可能贴着墙角。
func _middle(room: Plan.Room) -> Vector2:
	var best := room.center()
	var best_room := -INF
	for x in range(-3, 4):
		for y in range(-3, 4):
			var at := room.center() + Vector2(x, y)
			var score := room_to_wall(room, at) - Vector2(x, y).length() * 0.35
			if score > best_room:
				best_room = score
				best = at
	return best


## 到最近的墙有多远，在屋外为负。
static func room_to_wall(room: Plan.Room, at: Vector2) -> float:
	var near := INF
	var n := room.outline.size()
	for i in n:
		near = minf(near, at.distance_to(Geometry2D.get_closest_point_to_segment(at, room.outline[i], room.outline[(i + 1) % n])))
	return near if Geometry2D.is_point_in_polygon(at, room.outline) else -near


func _furnish(room: Plan.Room, out: Fitting, amount: Vector2i, taken: Array[Vector3], rng: RandomNumberGenerator) -> void:
	if theme.props.is_empty():
		return
	for i in rng.randi_range(amount.x, amount.y):
		var prop := Prop.new()
		prop.def = _pick(theme.props, rng)
		prop.turn = rng.randi_range(0, 1) * PI * 0.5 + (rng.randf_range(-0.35, 0.35) if rng.randf() < 0.4 else 0.0)
		for attempt in 24:
			var at := Vector2(room.bounds.position) + Vector2(room.bounds.size) * Vector2(rng.randf(), rng.randf())
			if room_to_wall(room, at) < prop.reach() + AISLE:
				continue
			if taken.any(func(t: Vector3) -> bool: return at.distance_to(Vector2(t.x, t.y)) < t.z + prop.reach()):
				continue
			prop.at = at
			out.props.append(prop)
			taken.append(Vector3(at.x, at.y, prop.reach() + AISLE))
			break


func _pick(from: Array, rng: RandomNumberGenerator) -> Resource:
	var sum := 0.0
	for def: Resource in from:
		sum += def.weight
	var roll := rng.randf() * sum
	for def: Resource in from:
		roll -= def.weight
		if roll < 0.0:
			return def
	return from[-1] if not from.is_empty() else null
