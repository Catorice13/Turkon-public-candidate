extends MeshInstance3D

const Painter = preload("res://shared/ink_fx.gd")
const RADIUS := .87
const HALF_ANGLE := PI / 10.0

func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shared/ink/pigment.gdshader")
	paint.render_priority = 2
	material_override = paint
	var sheet := Painter.Sheet.new()
	# The arc stays near the feet across all recipes.
	for lane in 2:
		var path := PackedVector3Array()
		for i in 29:
			var angle := lerpf(-HALF_ANGLE, HALF_ANGLE, i / 28.0)
			var r := RADIUS + (.018 if lane == 0 else 0.)
			path.append(Vector3(sin(angle)*r, .003*lane, cos(angle)*r))
		sheet.strip(path, .016 if lane == 0 else .030,
			Color("#f0e6cba3") if lane == 0 else Color("#324642a8"))
	mesh = sheet.bake()
	hide()

func point(origin:Vector3, axis:Vector3, strength:float) -> void:
	position = origin + Vector3.UP*.043
	rotation.y = atan2(axis.x,axis.z)
	material_override.set_shader_parameter("opacity",strength)
	show()
