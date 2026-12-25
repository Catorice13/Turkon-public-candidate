extends Control
## 小地图：只画走过的和与之相邻的房间，方向与画面一致（上方就是镜头前方）。
## 只向规则要 known_rooms() 和 known_links()，没找到的暗门在那里就已经被滤掉。

const Dungeon = preload("res://floors/dungeon_session.gd")
const Plan = preload("res://floors/floor_plan.gd")
const PartyFrame = preload("res://combat/party_frame.gd")
const Marks = preload("marks.gd")
const INK := Color("22343a")
const SMALL := Rect2(-246, 42, 236, 196)
## 小图一米画多少像素。
const SCALE := 1.9

var session: Dungeon
var tints: Array = []
## 按 M 放大，看走过的全部。
var large := false
## 这一次画出来的房间和走廊，测试用。
var drawn_rooms: Array[int] = []
var drawn_links: Array[int] = []


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _turn() -> Transform2D:
	var right := PartyFrame.right()
	var ahead := PartyFrame.ahead()
	return Transform2D(Vector2(right.x, -ahead.x), Vector2(right.z, -ahead.z), Vector2.ZERO)


func _process(_delta: float) -> void:
	var full := get_parent_area_size()
	var box := Rect2(full * 0.14, full * 0.72) if large else Rect2(SMALL.position + Vector2(full.x, 0), SMALL.size)
	position = box.position
	size = box.size
	queue_redraw()


func _draw() -> void:
	drawn_rooms.clear()
	drawn_links.clear()
	if session == null or session.world == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.80 if large else 0.55))
	var plan := session.world.plan
	var known := session.known_rooms()
	var links := session.known_links()
	var turn := _turn()
	var zoom := SCALE
	var focus := Vector2.ZERO
	for fighter in session.battle.fighters:
		focus += turn * Dungeon.flat(fighter.global_position) / session.battle.fighters.size()
	if large:
		var box := Rect2(focus, Vector2.ZERO)
		for room: int in known:
			for p in plan.rooms[room].outline:
				box = box.expand(turn * p)
		focus = box.get_center()
		zoom = minf(SCALE * 3.0, minf(size.x / (box.size.x + 12.0), size.y / (box.size.y + 12.0)))
	var place := Transform2D(0.0, size * 0.5 - focus * zoom) * Transform2D.IDENTITY.scaled(Vector2(zoom, zoom)) * turn
	draw_set_transform_matrix(place)
	for i in links:
		drawn_links.append(i)
		var link := plan.links[i]
		var ink := Color("2f8288") if link.way == Plan.Way.ONE_WAY else (Color("8a5a2a") if link.way == Plan.Way.SECRET else Color(INK, 0.55))
		draw_polyline(link.points, ink, link.width * 0.62)
	for room: int in known:
		drawn_rooms.append(room)
		var been: bool = known[room]
		var color: Color = Marks.COLORS[plan.rooms[room].kind]
		var shape := plan.rooms[room].outline
		draw_colored_polygon(shape, color if been else Color("eef1ef"))
		var edge := shape.duplicate()
		edge.append(shape[0])
		draw_polyline(edge, INK if been else Color(color, 0.8), 0.9 if been else 1.3)
	var one_way := plan.one_way()
	if one_way.index in links:
		var tip := one_way.along(session.world.one_way_line())
		var side := tip[1].orthogonal() * 3.4
		draw_colored_polygon(PackedVector2Array([tip[0] + tip[1] * 4.6, tip[0] + side - tip[1] * 1.6, tip[0] - side - tip[1] * 1.6]), Color("2f8288"))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var font := ThemeDB.fallback_font
	for room: int in known:
		var kind := plan.rooms[room].kind
		var px := clampi(roundi(zoom * 6.5), 11, 26)
		var at := place * Dungeon.flat(session.world.solid(session.world.sheet.fittings[room].center))
		draw_string(font, at + Vector2(-px, px * 0.36), Marks.WORDS[kind], HORIZONTAL_ALIGNMENT_CENTER, px * 2.0, px, Color.WHITE if known[room] else Marks.COLORS[kind])
	for fighter in session.battle.fighters:
		var at := place * Dungeon.flat(fighter.global_position)
		draw_circle(at, 5.2, Color.WHITE)
		draw_circle(at, 3.8, tints[fighter.slot] if fighter.alive() else Color("7a7a7a"))
