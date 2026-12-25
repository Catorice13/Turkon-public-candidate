extends CanvasLayer
## 开场预热时盖住画面的“准备中”。接口见 res://crossing/crossing.gd。


func _init() -> void:
	layer = 50
	var cover := ColorRect.new()
	cover.color = Color("dfe6e6")
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(cover)
	var words := Label.new()
	words.text = "准备中…"
	words.set_anchors_preset(Control.PRESET_FULL_RECT)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.add_theme_font_size_override("font_size", 26)
	words.add_theme_color_override("font_color", Color("22343a"))
	add_child(words)


func close() -> void:
	show()


func closed() -> bool:
	return true


func open() -> void:
	hide()


func opened() -> bool:
	return not visible


func show_progress(_ratio: float) -> void:
	pass
