extends Control
## 小地图：只画走过的和与之相邻的房间，方向与画面一致（上方就是镜头前方）。
## 只向规则要 known_rooms() 和 known_links()，没找到的暗门在那里就已经被滤掉。

const Dungeon = preload("res://floors/dungeon_session.gd")
const Plan = preload("res://floors/floor_plan.gd")
const PartyFrame = preload("res://combat/party_frame.gd")
const Marks = preload("marks.gd")
const Dots = preload("../../whitebox_room/view/status_dots.gd")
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
var drawn_stops: Array[int] = []

# 底图保留绘图指令，平移不必重新剖分房间和走廊。标记单独更新。
var _ink := Node2D.new()
var _pins := Node2D.new()
var _plan: Plan
var _seen := {}
var _known := {}
var _secret := false
var _large := false
var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _place := Transform2D.IDENTITY
var _anchor := Vector2.ZERO
var _zoom := SCALE


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink.draw.connect(_draw_plan)
	_pins.draw.connect(_draw_party)
	add_child(_ink)
	add_child(_pins)


func _turn() -> Transform2D:
	var right := PartyFrame.right()
	var ahead := PartyFrame.ahead()
	return Transform2D(Vector2(right.x, -ahead.x), Vector2(right.z, -ahead.z), Vector2.ZERO)


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	if session == null or session.world == null:
		if _plan != null:
			_plan = null
			drawn_rooms.clear()
			drawn_links.clear()
			drawn_stops.clear()
			_ink.hide()
			_pins.hide()
			queue_redraw()
		return
	var full := get_parent_area_size()
	var box := Rect2(full * 0.14, full * 0.72) if large else Rect2(SMALL.position + Vector2(full.x, 0), SMALL.size)
	var layout := size != box.size or large != _large
	if position != box.position:
		position = box.position
	if layout or _plan == null:
		size = box.size
		_large = large
		_ink.show()
		_pins.show()
		queue_redraw()
	var changed := _plan != session.world.plan or _secret != session.world.secret_open or _seen != session.seen_rooms
	if changed:
		_plan = session.world.plan
		_secret = session.world.secret_open
		_seen = session.seen_rooms.duplicate()
		_known = session.known_rooms()
	var moved := _update_party()
	if layout or changed or moved:
		_frame_map(changed)


func _update_party() -> bool:
	var party := session.battle.fighters
	var moved := party.size() != _points.size()
	if moved:
		_points.resize(party.size())
		_colors.resize(party.size())
	for i in party.size():
		var fighter := party[i]
		var point := Dungeon.flat(fighter.global_position)
		var color: Color = tints[fighter.slot] if fighter.alive() else Color("7a7a7a")
		if point != _points[i] or color != _colors[i]:
			_points[i] = point
			_colors[i] = color
			moved = true
	return moved


func _visible_stops() -> Array:
	var out := []
	if "stops" in session:
		for room: int in session.stops:
			if _secret or (_seen.has(room) and session.accessible(room)):
				out.append(session.stops[room])
	return out


func _frame_map(changed: bool) -> void:
	var turn := _turn()
	var zoom := SCALE
	var focus := Vector2.ZERO
	for point in _points:
		focus += turn * point / _points.size()
	if large:
		var bounds := Rect2(focus, Vector2.ZERO)
		for room: int in _known:
			for p in _plan.rooms[room].outline:
				bounds = bounds.expand(turn * p)
		for dock in _visible_stops():
			bounds=bounds.merge(turn * dock.yard)
		focus = bounds.get_center()
		zoom = minf(SCALE * 3.0, minf(size.x / (bounds.size.x + 12.0), size.y / (bounds.size.y + 12.0)))
	_place = Transform2D(0.0, size * 0.5 - focus * zoom) * Transform2D.IDENTITY.scaled(Vector2(zoom, zoom)) * turn
	if changed or zoom != _zoom:
		_zoom = zoom
		_anchor = _place.origin
		_ink.queue_redraw()
	_ink.position = _place.origin - _anchor
	_pins.queue_redraw()


func _draw() -> void:
	if _plan != null:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.80 if large else 0.55))


func _draw_plan() -> void:
	drawn_rooms.clear()
	drawn_links.clear()
	drawn_stops.clear()
	if _plan == null or session == null or session.world == null or _plan != session.world.plan:
		return
	var links := session.known_links()
	var local := _place
	local.origin = _anchor
	_ink.draw_set_transform_matrix(local)
	for dock in _visible_stops():
		drawn_stops.append(dock.room)
		var tint := Color("8a5a2a")
		_ink.draw_rect(dock.hall,tint)
		_ink.draw_rect(dock.yard,Color("fcf5e6"))
		_ink.draw_rect(dock.yard,tint,false,.69)
		_ink.draw_circle(dock.yard.get_center(),1.36,tint)
	for i in links:
		drawn_links.append(i)
		var link := _plan.links[i]
		var ink := Color("2f8288") if link.way == Plan.Way.ONE_WAY else (Color("8a5a2a") if link.way == Plan.Way.SECRET else Color(INK, 0.55))
		if link.way == Plan.Way.SECRET and "stops" in session and not session.stops.is_empty():
			continue
		_ink.draw_polyline(link.points, ink, link.width * 0.62)
	for room: int in _known:
		drawn_rooms.append(room)
		var been: bool = _known[room]
		var color: Color = Marks.COLORS[_plan.rooms[room].kind]
		var shape := _plan.rooms[room].outline
		_ink.draw_colored_polygon(shape, color if been else Color("eef1ef"))
		var edge := shape.duplicate()
		edge.append(shape[0])
		_ink.draw_polyline(edge, INK if been else Color(color, 0.8), 0.9 if been else 1.3)
	var one_way := _plan.one_way()
	if one_way.index in links:
		var tip := one_way.along(session.world.one_way_line())
		var side := tip[1].orthogonal() * 3.4
		_ink.draw_colored_polygon(PackedVector2Array([tip[0] + tip[1] * 4.6, tip[0] + side - tip[1] * 1.6, tip[0] - side - tip[1] * 1.6]), Color("2f8288"))


func _draw_party() -> void:
	if _plan == null or session == null or session.world == null or _plan != session.world.plan:
		return
	# 文字按屏幕位置栅格化，避免平移底图时字形随小数偏移。
	var font := ThemeDB.fallback_font
	var px := clampi(roundi(_zoom * 6.5), 11, 26)
	for room: int in _known:
		var kind := _plan.rooms[room].kind
		var at := _place * session.world.sheet.fittings[room].center
		_pins.draw_string(font, at + Vector2(-px, px * 0.36), Marks.WORDS[kind], HORIZONTAL_ALIGNMENT_CENTER, px * 2.0, px, Color.WHITE if _known[room] else Marks.COLORS[kind])
	for i in _points.size():
		var at := _place * _points[i]
		Dots.draw(_pins, at, 5.2, Color.WHITE)
		Dots.draw(_pins, at, 3.8, _colors[i])
