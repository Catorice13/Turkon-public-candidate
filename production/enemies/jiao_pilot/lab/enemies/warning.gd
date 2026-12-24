extends Node3D
## Draws the aim supplied by the controller. The final shape is held at release.
var card := MeshInstance3D.new()
var paint := ShaderMaterial.new()
var plane := PlaneMesh.new()

func _ready() -> void:
	paint.shader = preload("res://enemies/warning.gdshader")
	paint.render_priority = -9
	card.mesh = plane
	card.material_override = paint
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(card)
	hide()

func set_shape(start: Vector3, end: Vector3, direction: Vector3, radius: float) -> void:
	var length := start.distance_to(end)
	position = (start + end) * .5 + Vector3.UP * .034
	rotation.y = atan2(direction.x, direction.z)
	plane.size = Vector2(2. * radius, length + 2. * radius)
	paint.set_shader_parameter("half_run", length * .5)
	paint.set_shader_parameter("radius", radius)

func set_readiness(value: float) -> void:
	paint.set_shader_parameter("readiness", value)

func set_locked(value: bool) -> void:
	paint.set_shader_parameter("locked", value)
