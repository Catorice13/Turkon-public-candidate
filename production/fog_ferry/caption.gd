extends Control

const PAPER := Color("fff6da")
const INK := Color("302b28")
const SEAL := Color("a73f30")
var font := SystemFont.new()
var hint := Vector2.ZERO
var prompt := "F"
var choice := false
var words := ""
var action := ""
var reply := ""
var answering := false
var progress := 0.
var confirm_box := Rect2()
var cancel_box := Rect2()
var notice := Label.new()
var veil := 0.


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	# The frozen hall B prompt's font order, ink edge and offset shadow.
	font.font_names=PackedStringArray(["STXingkai","KaiTi","STKaiti","Microsoft YaHei","Noto Serif CJK SC"])
	add_child(notice)
	notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	notice.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	notice.add_theme_font_override("font",font)
	notice.add_theme_color_override("font_color",PAPER)
	notice.add_theme_color_override("font_outline_color",Color("282322b8"))
	notice.add_theme_color_override("font_shadow_color",Color("1a1716cf"))
	notice.add_theme_constant_override("outline_size",5)
	notice.add_theme_constant_override("shadow_offset_y",3)
	notice.mouse_filter=Control.MOUSE_FILTER_IGNORE
	notice.hide()
	print("Dialogue font: ",font.get_font_name()," glyphs: ",font.has_char("谈".unicode_at(0)))


func line(mall: bool,lift: bool,count: int) -> void:
	choice=false
	action="上船吧"
	reply="船来了。对岸见。"
	if lift:
		action="上楼去" if mall else "回百货"
		words="楼上正起早雾。要去赶个早市吗？" if mall else "井底就是百货。要下去逛逛吗？"
		reply="请进。楼上见。" if mall else "放心，井底有灯。"
	elif mall:
		words="还没散市呢。要回去喝碗热粥吗？"
	else:
		words="雾还没散。要去对岸吗？" if count==1 else "雾还没散。两艘船，够坐了。走吗？"


func _ink(at: Vector2,s: String,h: int,c: Color) -> void:
	var width := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,h).x
	var base := (font.get_ascent(h)-font.get_descent(h))*.5
	draw_string(font,at+Vector2(-width*.5,base),s,HORIZONTAL_ALIGNMENT_LEFT,-1,h,Color(c,progress))


func _wash(box: Rect2,c: Color,seed_value: int) -> void:
	# Build up the stroke from an uneven loaded centre to dry brush ends.
	var top := box.position
	var span := box.size
	var prev := Vector2.ZERO
	var last := Vector2.ZERO
	for j in 49:
		var y := j/48.
		var a := sin(j*41.87+seed_value)
		var b := sin(j*3.23+seed_value)
		var edge := absf(y-.5)*2.
		var dry := pow(edge,5.)
		var x := top.x+17.*(1.-y)+a*2.+4.*sin(y*10.)+dry*13.
		var end := top.x+span.x-16.*y-12.*dry+b*(4.+dry*8.)+sin(y*12.)*3.
		var h := top.y+span.y*y
		var tint := c.darkened(.018*b*b+.082*edge)
		var left := Vector2(x,h+5)
		var right := Vector2(end,h-3)
		if j:
			draw_colored_polygon(PackedVector2Array([prev,last,right,left]),Color(tint,c.a*progress*(1.-.52*dry)))
		prev=left
		last=right
		if j%7==1 or dry>.53:
			draw_line(right-Vector2(3,0),right+Vector2(14.+a*11.,-.5),Color(tint,.58*progress),1.2,true)


func _draw() -> void:
	var u := minf(size.y/900.,size.x/1450.)
	notice.visible=hint!=Vector2.ZERO and progress<=0.
	if veil>0.:
		draw_rect(Rect2(Vector2.ZERO,size),Color(0,0,0,veil))
	if notice.visible:
		var px := maxi(24,roundi(40*u))
		if notice.get_theme_font_size("font_size")!=px:
			notice.add_theme_font_size_override("font_size",px)
		notice.text=prompt+"  交谈"
		notice.size=Vector2(9,2)*px
		notice.position=(hint-notice.size*.5).round()
	if progress<=0.:
		return
	var origin := size*.5+Vector2(0,(1.-progress)*43.*u)
	draw_set_transform(origin,0.,Vector2.ONE*u)
	var panel := Rect2(-678,215,969,137)
	_wash(Rect2(panel.position+Vector2(-5,8),panel.size),Color(INK,.55),5)
	_wash(panel,Color("fff3d6",.97),11)
	var seal := Rect2(-628,232,63,103)
	draw_rect(seal,Color(SEAL,progress))
	draw_rect(seal.grow(-4),Color(PAPER,.85*progress),false,1.4)
	_ink(seal.get_center()+Vector2.UP*21,"阿",41,PAPER)
	_ink(seal.get_center()+Vector2.DOWN*21,"折",41,PAPER)
	var s := reply if answering else words
	var h := 47
	var w := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,h).x
	_ink(Vector2(-530+w*.5,283),s,h,INK)
	if answering:
		return
	for i in 2:
		var selected := choice==(i==1)
		var box := Rect2(367,135+124*i,302,91)
		_wash(box,Color("302c2c",.93) if not selected else Color("f9e6bc"),i+1)
		if selected:
			var start := box.get_center()+Vector2.LEFT*112
			draw_colored_polygon(PackedVector2Array([start+Vector2(-15,-18),start+Vector2(19,0),start+Vector2(-15,18),start+Vector2(-7,0)]),Color(SEAL,progress))
			draw_line(start+Vector2(-7,0),start+Vector2(19,0),Color(PAPER,progress),1.3)
		_ink(box.get_center(),"再等等" if i else action,45,INK if selected else PAPER)
		var target := Rect2(origin+box.position*u,box.size*u)
		if i:
			cancel_box=target
		else:
			confirm_box=target
