extends RefCounted
## 韧性条。每个首领和精英以后有自己主题的精细图案：在 _pattern 里按 look 加一条，画法另写一个函数。
## 没登记的都用素条。平时从满往下掉，打空就破韧；破韧时换成亮色，从空往回长，长满它就醒。

const Foe = preload("res://combat/foe.gd")
const FULL := Color("6f8f86")
const BACK := Color(0.10, 0.16, 0.17, 0.30)
const GROWING := Color("f0b13a")
const TIP := Color("fff3cf")


static func draw(on: CanvasItem, box: Rect2, foe: Foe, clock: float) -> void:
	var ratio := clampf(foe.poise / foe.def.poise, 0.0, 1.0)
	if foe.hp > 0.0:
		# 新形态开场时，跟着血条一起从空涨满。
		ratio *= foe.hp_shown() / foe.hp
	var broken := foe.state == Foe.State.BROKEN
	match foe.def.look:
		# &"qingtuan": 图案定下来以后接在这里。
		_:
			_plain(on, box, ratio, broken, clock)


static func _plain(on: CanvasItem, box: Rect2, ratio: float, broken: bool, clock: float) -> void:
	on.draw_rect(box, BACK)
	var fill := Rect2(box.position, Vector2(box.size.x * ratio, box.size.y))
	if not broken:
		on.draw_rect(fill, FULL)
		return
	on.draw_rect(fill, GROWING.lerp(TIP, 0.16 + 0.16 * sin(clock * 7.0)))
	# 前头一个亮点，再有一道光一直往前跑，看得出是在往回长。
	var run := fposmod(clock * 0.9, 1.0) * fill.size.x
	var streak := minf(26.0, fill.size.x - run)
	if streak > 1.0:
		on.draw_rect(Rect2(box.position.x + run, box.position.y, streak, box.size.y), Color(TIP, 0.55))
	var tip := Vector2(fill.end.x, box.get_center().y)
	var high := box.size.y * 0.5 + 3.0
	on.draw_colored_polygon(PackedVector2Array([tip + Vector2(-1.5, -high), tip + Vector2(high + 0.5, 0), tip + Vector2(-1.5, high)]), TIP)
