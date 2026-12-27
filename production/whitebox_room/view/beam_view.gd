extends MeshInstance3D
## 一束持续喷出的光束。每帧告诉它从哪到哪，不告诉就自己收细消失。敌我都能用。

const SHADER = preload("beam.gdshader")
## 光束外观 → [主色, 泡沫或高光的颜色]
const LOOKS := {&"cola": [Color(0.19, 0.075, 0.035), Color(1.0, 0.86, 0.66)],
	&"milk": [Color("d8e7d5"), Color("fff6d8")]}
const CLOSE := 0.10

static var _tube: CylinderMesh

var _left := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _girth := 0.3


func _init() -> void:
	if _tube == null:
		_tube = CylinderMesh.new()
		_tube.top_radius = 1.0
		_tube.bottom_radius = 1.0
		_tube.height = 1.0
		_tube.radial_segments = 16
		_tube.rings = 72
	mesh = _tube
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = ShaderMaterial.new()
	material_override.shader = SHADER
	visible = false


func aim(from: Vector3, to: Vector3, girth: float, look: StringName) -> void:
	_left = CLOSE
	_from = from
	_to = to
	_girth = girth
	var colors: Array = LOOKS.get(look, LOOKS[&"cola"])
	material_override.set_shader_parameter("tint", colors[0])
	material_override.set_shader_parameter("foam", colors[1])


func present(delta: float) -> void:
	visible = _left > 0.0 and _from.distance_to(_to) > 0.05
	if not visible:
		return
	var long := _from.distance_to(_to)
	var ahead := _from.direction_to(_to)
	var side := ahead.cross(Vector3.UP).normalized()
	var wide := _girth * _left / CLOSE
	global_transform = Transform3D(Basis(side * wide, ahead * long, side.cross(ahead) * wide), (_from + _to) * 0.5)
	material_override.set_shader_parameter("reach", long)
	material_override.set_shader_parameter("girth", _girth)
	_left -= delta
