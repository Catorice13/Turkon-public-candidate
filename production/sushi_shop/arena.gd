extends "res://rooms/battle_room.gd"
## 泗寿司的房间：靠墙一整圈石英台桌，四角圆弧，人只能走到台桌里侧。
## 门口那一段是活板，没开战时沉在地下让人进出，跟着锁门一起升起来。
## 挡人的台身只有 0.55 米高：弹丸和光都在 0.6 米高处算，从台面上飞过去，不会被台桌挡掉。

const Counter = preload("res://combat/foes/sushi_counter.gd")
const LOW := 0.55
## 里侧的边离墙多远以内不许站人，活板升起来才不会夹到人。
const CLEAR := 0.5

## 走得到的场地（圆角）和传送带的中线，和战斗规则用同一套算法。
var field := PackedVector2Array()
var belt := PackedVector2Array()
## 活板在场地这一侧的中点和宽度。
var gap_at := Vector3.ZERO
var gap_wide := 0.0

var _free := PackedVector2Array()
var _flap: StaticBody3D


## outline 是到墙的轮廓；def 是 sushi_party_def.gd 的数据，台桌多宽、圆角多大都从那里读。
func lay(outline: PackedVector2Array, def: Resource, door: Vector3, wide: float) -> void:
	floor_shape = outline
	field = Counter.rounded(Counter._shrink(outline, def.counter_inset), def.corner, Counter.FIELD_ARC)
	belt = Counter.rounded(Counter._shrink(outline, def.belt_inset), def.corner + def.counter_inset - def.belt_inset, Counter.BELT_ARC)
	_free = Counter._shrink(field, CLEAR)
	gap_wide = wide
	var middle := Vector2.ZERO
	for p in outline:
		middle += p / outline.size()
	for i in field.size():
		var a := Vector3(field[i].x, 0, field[i].y)
		var b := Vector3(field[(i + 1) % field.size()].x, 0, field[(i + 1) % field.size()].y)
		var along := a.direction_to(b)
		var out := along.cross(Vector3.UP)
		if out.dot(a - Vector3(middle.x, 0, middle.y)) < 0.0:
			out = -out
		var long := a.distance_to(b)
		var t := (door - a).dot(along)
		var off := (door - a).dot(out)
		if t > wide * 0.5 and t < long - wide * 0.5 and off > 0.0 and off < def.counter_inset + 1.0:
			gap_at = a + along * t
			_block(a, along, out, 0.0, t - wide * 0.5, def.counter_inset)
			_block(a, along, out, t + wide * 0.5, long, def.counter_inset)
			_flap = _block(a, along, out, t - wide * 0.5, t + wide * 0.5, def.counter_inset)
			_flap.collision_layer = 0
		else:
			_block(a, along, out, 0.0, long, def.counter_inset)


func _block(a: Vector3, along: Vector3, out: Vector3, from: float, to: float, deep: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Battle.WALL
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(to - from, LOW, deep)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	body.transform = Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), a + along * (from + to) * 0.5 + out * deep * 0.5 + Vector3.UP * LOW * 0.5)
	return body


## 走进台桌里侧才算进房，还站在活板上的会先被带进来。
func contains(at: Vector3, depth := 0.0) -> bool:
	return super(at, depth) and (depth <= 0.0 or Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), _free))


func _set_blocked(blocked: bool) -> void:
	super(blocked)
	if _flap != null:
		_flap.collision_layer = Battle.WALL if blocked else 0
