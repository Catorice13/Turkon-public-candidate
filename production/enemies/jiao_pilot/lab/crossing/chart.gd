extends CanvasLayer

var ink := Control.new()
var current := "market"
var lit := {"market":true}
var dots := {"market":Vector2(95,89),"fork":Vector2(95,32)}
var names := {"market":"早市","fork":"望潮亭","rest":"歇脚处","arena":"潮坪"}
var font := SystemFont.new()


func setup(fight: int) -> void:
	layer = 2
	dots.arena = Vector2(95+fight*71,32)
	dots.rest = Vector2(95-fight*71,32)
	font.font_names = ["STXingkai","KaiTi","Microsoft YaHei"]
	add_child(ink)
	ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ink.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ink.offset_left = -227.
	ink.offset_top = 32.
	ink.draw.connect(paint)
	ink.queue_redraw()


func mark(key: String, rooms: Dictionary) -> void:
	current = key
	lit = rooms
	ink.queue_redraw()


func paint() -> void:
	var paper := Color("fcf5de")
	var dark := Color("264341")
	for key in ["market","arena","rest"]:
		ink.draw_line(dots.fork,dots[key],Color("f7f5e1bf"),4.,true)
		ink.draw_line(dots.fork,dots[key],dark,1.4,true)
	for key in dots:
		var centre: Vector2 = dots[key]
		ink.draw_circle(centre,8.,paper,true,-1.,true)
		ink.draw_circle(centre,6.,dark,false,1.6,true)
		if lit.has(key):
			ink.draw_circle(centre,4.8,Color("ae4225") if key == current else dark,true,-1.,true)
		if key == current: ink.draw_arc(centre,11.,.45,6.15,32,Color("ae4225"),2.,true)
		var top := centre+Vector2(-35,28 if key == "market" else -17)
		ink.draw_string_outline(font,top,names[key],HORIZONTAL_ALIGNMENT_CENTER,70.,17,4,paper)
		ink.draw_string(font,top,names[key],HORIZONTAL_ALIGNMENT_CENTER,70.,17,dark)
