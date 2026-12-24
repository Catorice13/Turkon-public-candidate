extends Node3D
## Whitebox returning disc. Never calculates the path or catch position.
const VISIBLE_STATES := ["Guided", "Away", "Return", "Caught"]
const DEFAULT_RADIUS := 0.21
const SPIN_RAD_PER_TICK := 0.072

var _shell: MeshInstance3D
var _mark: MeshInstance3D
var _bread: StandardMaterial3D
var _ink: StandardMaterial3D


func _ready() -> void:
	var disk := CylinderMesh.new()
	disk.top_radius = 1.0
	disk.bottom_radius = 1.0
	disk.height = 0.10
	disk.radial_segments = 24
	_shell = MeshInstance3D.new()
	_shell.mesh = disk
	add_child(_shell)
	_bread = _material(Color("e5d2a5"))
	_ink = _material(Color("101825"))
	var line := BoxMesh.new()
	line.size = Vector3(0.92, 0.008, 0.19)
	_mark = MeshInstance3D.new()
	_mark.mesh = line
	_mark.position = Vector3(0.03, 0.054, 0.17)
	_mark.rotation.y = 0.38
	_mark.material_override = _material(Color("a38e61"))
	_shell.add_child(_mark)
	hide()


func present(sample: Dictionary, clean: bool) -> void:
	var state := str(sample.get("state", ""))
	var at: Variant = sample.get("position")
	if state not in VISIBLE_STATES or not at is Vector3 or not is_instance_valid(_shell):
		hide()
		return
	var segment: Dictionary = sample.get("segment", {})
	var radius := maxf(0.01, float(sample.get("radius", segment.get("radius", DEFAULT_RADIUS))))
	global_position = at
	rotation.y = fposmod(float(sample.get("tick", 0)) * SPIN_RAD_PER_TICK, TAU)
	_shell.scale = Vector3(radius, 1.0, radius)
	_shell.material_override = _ink if clean else _bread
	_mark.visible = not clean
	show()


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.91
	return material
