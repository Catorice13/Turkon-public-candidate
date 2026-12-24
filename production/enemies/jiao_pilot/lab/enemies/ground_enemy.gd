extends CharacterBody3D
## Shared floor movement for the existing bao and new residents. All distances are metres.
enum Edge { NONE, FAR, NEAR, WARNING }
const TICK_SECONDS := 1.0 / 60.0
const Impact = preload("res://impact.gd")
const KNOCKBACK_FRACTION := .26
const OUTLINE = preload("res://shared/hint_outline.gdshader")
const FLASH = preload("res://shared/contact_flash.gdshader")
const EDGE_COLORS := [Color.TRANSPARENT, Color("272c298a"), Color("fff7d5d6"), Color("c73529ee")]
const EDGE_WIDTHS := [0.,1.2,1.9,2.5]

var room: Node3D
var radius := .37
var facing := Vector3.FORWARD
var model: Node3D
var shells: Array[MeshInstance3D] = []
var flash_meshes: Array[MeshInstance3D] = []
var flash_paint := ShaderMaterial.new()
var current_edge := Edge.NONE
var impact_ticks := 0
var poise := Impact.Poise.LOW
var super_armor := false:
	set(value):
		super_armor = value
		if value:
			knockback_remaining = Vector3.ZERO
			flow_step = Vector3.ZERO
var knockback_remaining := Vector3.ZERO
var flow_step := Vector3.ZERO
var flow_axis := Vector3.ZERO
var flow_brace := 0.

func ray_contact_height() -> float:
	return 1.08

func add_flow_pressure(axis: Vector3, step_m: float) -> void:
	if super_armor:
		return
	flow_axis = axis
	flow_brace = float(Impact.POISE_MULTIPLIER[poise])
	flow_step = (flow_step + axis * step_m * flow_brace).limit_length(step_m * flow_brace)

func queue_impact(incoming: Vector3, level: int) -> bool:
	if super_armor or level < 0:
		return false
	var axis := incoming.slide(Vector3.UP).normalized()
	if axis == Vector3.ZERO:
		axis = -facing
	knockback_remaining = axis * float(Impact.KNOCKBACK_M[level]) * float(Impact.POISE_MULTIPLIER[poise])
	return level >= Impact.INTERRUPT_LEVEL[poise]

func advance_knockback() -> Vector3:
	var before := position
	if flow_step.length_squared() > .00000001:
		move_on_floor(flow_step)
		flow_step = Vector3.ZERO
	else:
		flow_brace = move_toward(flow_brace,0.,TICK_SECONDS*12.)
	if knockback_remaining.length_squared() < .00000001:
		knockback_remaining = Vector3.ZERO
		return position - before
	var step := knockback_remaining * KNOCKBACK_FRACTION
	if move_on_floor(step):
		knockback_remaining = Vector3.ZERO
	else:
		knockback_remaining -= step
	return position - before

func move_at_speed(axis: Vector3, metres_per_second: float, dt: float = TICK_SECONDS) -> bool:
	var delta := axis.limit_length(1.0) * metres_per_second * dt
	if flow_brace > 0.:
		delta = delta.lerp(flow_axis*maxf(0.,delta.dot(flow_axis)),flow_brace*.88)
	return move_on_floor(delta)
func move_on_floor(delta: Vector3) -> bool:
	var requested := position + delta
	var safe: Vector3 = room.enemy_ground(requested, radius + .14)
	if safe.distance_to(position) < .00001:
		return delta.length_squared() > .00001
	return move_and_collide(safe - position) != null or safe.distance_to(requested) > .1

func turn(axis: Vector3, amount: float) -> void:
	if axis.length_squared() < .001:
		return
	model.rotation.y = rotate_toward(model.rotation.y,atan2(axis.x,axis.z),amount)
	facing = Vector3(sin(model.rotation.y),0.,cos(model.rotation.y))

## Register just the visible silhouette. Filling, facial details and effects are excluded.
func register_surface(original: MeshInstance3D, receives_flash := true) -> void:
	if receives_flash:
		flash_meshes.append(original)
	var shell := MeshInstance3D.new()
	shell.mesh = original.mesh
	var pigment := ShaderMaterial.new()
	pigment.shader = OUTLINE
	pigment.render_priority = -2
	# A deep bias clips off the underside of a low, prone food against the floor.
	pigment.set_shader_parameter("depth_offset", .18)
	pigment.set_shader_parameter("pivot_local", original.get_aabb().get_center())
	shell.material_override = pigment
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	original.add_child(shell)
	if original.skin != null:
		# A skinned shell must use the exact same deformed vertices as its source.
		shell.skin = original.skin
		shell.skeleton = shell.get_path_to(original.get_node(original.skeleton))
	shell.hide()
	shells.append(shell)

func set_edge(value: int) -> void:
	if value == current_edge:
		return
	current_edge = value
	for shell in shells:
		shell.visible = value != Edge.NONE
		shell.material_override.set_shader_parameter("pigment", EDGE_COLORS[value])
		shell.material_override.set_shader_parameter("line_px", EDGE_WIDTHS[value])

func show_impact(direction: Vector3, height := .68) -> void:
	flash_paint.shader = FLASH
	flash_paint.set_shader_parameter("impact_center", global_position)
	flash_paint.set_shader_parameter("height", height)
	flash_paint.set_shader_parameter("incoming", direction if direction.length_squared() > .01 else -facing)
	impact_ticks = 6
	flash_paint.set_shader_parameter("strength", .92)
	for patch in flash_meshes:
		patch.material_overlay = flash_paint

func advance_feedback() -> void:
	if impact_ticks == 0: return
	impact_ticks -= 1
	if impact_ticks > 0:
		flash_paint.set_shader_parameter("strength", .32 + impact_ticks * .10)
	else:
		for patch in flash_meshes:
			patch.material_overlay = null

# Compatibility hooks for the old training dummy driver. Residents animate in advance_tick.
func advance_move(_ignored: Vector3) -> void:
	pass

func press_body(_incoming: Vector3, _amount: float) -> void:
	pass
