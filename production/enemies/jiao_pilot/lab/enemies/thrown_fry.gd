extends Node3D

var source: Node3D
var action_id: int
var strike_id: int
var origin: Vector3
var destination: Vector3
var heading: Vector3
var age := 0
var flight := 1
var hit_radius: float
var previous := Vector3.ZERO
var mesh := MeshInstance3D.new()
var smears: Array[MeshInstance3D] = []

func _ready() -> void:
	var cut := BoxMesh.new()
	cut.size = Vector3(.105,.105,.42)
	mesh.mesh = cut
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("edc071")
	gold.roughness = 1.
	mesh.material_override = gold
	add_child(mesh)
	for i in 4:
		var shadow := MeshInstance3D.new()
		var brush := SphereMesh.new()
		brush.radius = .105 - i * .015
		brush.height = .40 - i * .056
		shadow.mesh = brush
		var ink := StandardMaterial3D.new()
		ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = Color(.51,.31,.15,.25 - .046 * i)
		shadow.material_override = ink
		shadow.rotation.z = PI/2.
		add_child(shadow)
		smears.append(shadow)

func flight_point(fraction: float) -> Vector3:
	var t := clampf(fraction,0.,1.)
	return origin.lerp(destination,t) + Vector3.UP * (1.09 + .10 * sin(PI*t) - .56 * t)

func advance() -> Vector3:
	var t := float(age) / flight
	var tip := flight_point(t)
	position = tip
	rotation.y = atan2(heading.x, heading.z)
	mesh.rotation.z = sin(9. * t) * .24
	for i in smears.size():
		var lag := t - (i + 1) * .075
		smears[i].visible = lag > 0.
		smears[i].position = to_local(flight_point(lag))
		smears[i].rotation = Vector3(PI/2., 0., 0.)
	return Vector3(tip.x, 0., tip.z)

