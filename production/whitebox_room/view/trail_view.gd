extends MeshInstance3D
## 挥砍留下的薄水幕和甩出的水滴。弧线取自武器真实轨迹。

const WeaponView = preload("res://players/look/weapon_view.gd")
const LIFE := 0.20
const FILL := 4

var weapon: WeaponView
var _mesh := ImmediateMesh.new()
var _samples: Array[Array] = []
var _age := 0.0
var _drops := GPUParticles3D.new()
var _flow := ParticleProcessMaterial.new()
var _last_tip := Vector3.ZERO


func setup(view: WeaponView) -> void:
	weapon = view
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material_override = material
	_flow.direction = Vector3.UP
	_flow.spread = 28.0
	_flow.initial_velocity_min = 1.6
	_flow.initial_velocity_max = 4.2
	_flow.gravity = Vector3(0, -7.5, 0)
	_flow.scale_min = 0.45
	_flow.scale_max = 1.3
	_flow.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_flow.emission_sphere_radius = 0.16
	_drops.process_material = _flow
	var drop := SphereMesh.new()
	drop.radius = 0.016
	drop.height = 0.046
	drop.radial_segments = 6
	drop.rings = 4
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.86, 0.95, 1.0, 0.72)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.05
	water.emission_enabled = true
	water.emission = Color(0.5, 0.62, 0.68)
	drop.material = water
	_drops.draw_pass_1 = drop
	_drops.amount = 70
	_drops.lifetime = 0.5
	_drops.local_coords = false
	_drops.emitting = false
	_drops.visibility_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 5, 8))
	add_child(_drops)


## 预热用：画一小片水幕，甩几滴水。
func show_off() -> void:
	_drops.global_position = weapon.tip
	_drops.emitting = true
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector3 in [Vector3.ZERO, Vector3.RIGHT * 0.3, Vector3.UP * 0.3]:
		_mesh.surface_set_color(Color(0.86, 0.98, 0.97, 0.9))
		_mesh.surface_add_vertex(weapon.tip + corner)
	_mesh.surface_end()


func present(delta: float) -> void:
	_age += delta
	var motion := weapon.tip - _last_tip
	_last_tip = weapon.tip
	if weapon.striking:
		_samples.append([weapon.hub.lerp(weapon.tip, 0.42), weapon.tip, _age])
		_drops.global_position = weapon.tip
		if motion.length() > 0.02:
			_flow.direction = (motion.normalized() + Vector3.UP * 0.5).normalized()
	_drops.emitting = weapon.striking
	_samples = _samples.filter(func(s: Array) -> bool: return _age - s[2] < LIFE)
	_mesh.clear_surfaces()
	if _samples.size() < 2:
		return
	var strip := PackedVector3Array()
	var alphas := PackedFloat32Array()
	for i in range(1, _samples.size()):
		var a: Array = _samples[i - 1]
		var b: Array = _samples[i]
		# 两段攻击之间不连成一片。
		if a[1].distance_to(b[1]) > 1.6:
			continue
		# 绕身体转过去补出中间的弧，边缘才不会有折角。
		var middle := weapon.fighter.global_position
		for n in FILL:
			var u := float(n) / FILL
			var v := float(n + 1) / FILL
			var fa := _fade(lerpf(a[2], b[2], u))
			var fb := _fade(lerpf(a[2], b[2], v))
			var root_a := _around(middle, a[0], b[0], u)
			var root_b := _around(middle, a[0], b[0], v)
			var tip_a := _around(middle, a[1], b[1], u)
			var tip_b := _around(middle, a[1], b[1], v)
			var rim_a := root_a.lerp(tip_a, 0.84)
			var rim_b := root_b.lerp(tip_b, 0.84)
			strip.append_array([root_a, rim_a, rim_b, root_a, rim_b, root_b, rim_a, tip_a, tip_b, rim_a, tip_b, rim_b])
			alphas.append_array([0.0, fa * 0.32, fb * 0.32, 0.0, fb * 0.32, 0.0, fa * 0.32, fa, fb, fa * 0.32, fb, fb * 0.32])
	if strip.is_empty():
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in strip.size():
		_mesh.surface_set_color(Color(0.86, 0.98, 0.97, 0.9 * alphas[i]))
		_mesh.surface_add_vertex(strip[i])
	_mesh.surface_end()


func _fade(born: float) -> float:
	return pow(clampf(1.0 - (_age - born) / LIFE, 0.0, 1.0), 1.4)


static func _around(middle: Vector3, a: Vector3, b: Vector3, t: float) -> Vector3:
	var from := (a - middle) * Vector3(1, 0, 1)
	var to := (b - middle) * Vector3(1, 0, 1)
	if from.length() < 0.05 or to.length() < 0.05:
		return a.lerp(b, t)
	var flat := from.normalized().rotated(Vector3.UP, from.signed_angle_to(to, Vector3.UP) * t) * lerpf(from.length(), to.length(), t)
	return Vector3(middle.x + flat.x, lerpf(a.y, b.y, t), middle.z + flat.z)
