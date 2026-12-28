extends CanvasLayer
## The first brush lands at the projected bun. After that the ink is on the
## player's side of the glass: camera movement must not drag the dry marks.
const Weather = preload("../../morning_room/view/weather.gd")
const INK = preload("ink.gdshader")
var wash := ShaderMaterial.new()
var age := 0
var lifetime := 0


func setup() -> void:
	layer = 0
	var sheet := ColorRect.new()
	add_child(sheet)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wash.shader = INK
	wash.set_shader_parameter("cloud",Weather.cloud())
	sheet.material = wash
	hide()


func burst(where: Vector3, large: bool, escaping: bool) -> void:
	var camera := get_viewport().get_camera_3d()
	var uv := camera.unproject_position(where + Vector3.UP*1.08) / get_viewport().get_visible_rect().size
	wash.set_shader_parameter("source",uv)
	wash.set_shader_parameter("large",1.0 if large else 0.0)
	age = 0
	lifetime = 138 if large else (72 if escaping else 112)
	show()


func advance() -> void:
	if not visible:
		return
	age += 1
	wash.set_shader_parameter("age",float(age)/lifetime)
	if age >= lifetime:
		hide()
