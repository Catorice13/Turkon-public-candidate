extends MeshInstance3D
## 手与武器之间的牵引：木叶是风带，织丝者是丝线。只作画面。

const Performer = preload("res://players/look/performer.gd")

var performer: Performer
var threads := false
var _mesh := ImmediateMesh.new()
var _show := 0.0


func setup(owner_performer: Performer, use_threads: bool) -> void:
	performer = owner_performer
	threads = use_threads
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material_override = material


func present(delta: float, toward_camera: Vector3) -> void:
	var fighter := performer.fighter
	var busy := fighter.state == fighter.State.ATTACK or fighter.state == fighter.State.CHARGE
	_show = move_toward(_show, 1.0 if busy else (0.45 if threads else 0.18), delta * 6.0)
	_mesh.clear_surfaces()
	if not fighter.alive():
		return
	var weapon := performer.weapon
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 2:
		var hand := performer.pose.wrist[i]
		if threads:
			var slack := 0.10 * (1.0 - _show)
			for n in 3:
				var end := weapon.hub.lerp(weapon.tip, 0.04 + 0.42 * n + 0.08 * i)
				_strip(hand, end, 0.007, slack + 0.02 * n, Color(1.0, 0.97, 1.0, 0.95 * _show), toward_camera, 0.0)
		elif busy or i == 1:
			for n in 2:
				var end := weapon.hub.lerp(weapon.tip, 0.12 + 0.5 * n)
				_strip(hand, end, 0.045, -0.05, Color(0.80, 0.96, 0.92, 0.42 * _show), toward_camera, 0.05 * (1.0 + n))
	_mesh.surface_end()


func _strip(from: Vector3, to: Vector3, width: float, sag: float, color: Color, eye: Vector3, swirl: float) -> void:
	var steps := 9
	var last_a := Vector3.ZERO
	var last_b := Vector3.ZERO
	var last_alpha := 0.0
	var along := (to - from).normalized()
	var side := along.cross(eye).normalized()
	for i in steps + 1:
		var t := float(i) / steps
		var arch := sin(t * PI)
		var at := from.lerp(to, t) + Vector3.DOWN * sag * arch
		at += side * sin(t * 7.0 - performer.clock * 11.0) * swirl * arch
		var half := side * width * (0.5 if threads else (0.25 + 0.75 * arch) * 0.5)
		var alpha := color.a * (1.0 if threads else arch)
		var a := at - half
		var b := at + half
		if i > 0:
			for v: Array in [[last_a, last_alpha], [last_b, last_alpha], [b, alpha], [last_a, last_alpha], [b, alpha], [a, alpha]]:
				_mesh.surface_set_color(Color(color, v[1]))
				_mesh.surface_add_vertex(v[0])
		last_a = a
		last_b = b
		last_alpha = alpha
