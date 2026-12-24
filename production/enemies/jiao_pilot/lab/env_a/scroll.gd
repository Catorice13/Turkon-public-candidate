extends Node3D
## Pine Rest. Terrain is one painted surface and a hanging brush illustration.
## The shared trial owns the collider. Independent cards supply the recession.

const SEA = preload("res://env_a/paper_sea.png")
const FAR = preload("res://env_a/mist_range.png")
const MID = preload("res://env_a/blue_peaks.png")
const TABLE = preload("res://env_a/stone_table.png")
const WALL = preload("res://env_a/hanging_rock.png")
const PINE = preload("res://env_a/ferry_pine.png")
const MIST = preload("res://env_a/curling_mist.png")
const OUTCROP = preload("res://env_a/kettle_ledge.png")
const DISTANCE_TILT := -38.0
var far_range: MeshInstance3D
var middle_range: MeshInstance3D
var sea: MeshInstance3D
var far_mist: MeshInstance3D


func ink(texture: Texture2D, transparent: bool, cut: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = texture
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.texture_repeat = false
	if transparent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR if cut else BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.alpha_scissor_threshold = 0.30
	return mat


func card(title: String, texture: Texture2D, size: Vector2, pos: Vector3, tilt: float, transparent: bool = true, cut: bool = false) -> MeshInstance3D:
	var panel := MeshInstance3D.new()
	panel.name = title
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = ink(texture, transparent, cut)
	panel.mesh = quad
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.position = pos
	panel.rotation_degrees.x = tilt
	add_child(panel)
	return panel


func _ready() -> void:
	sea = card("DiluteIndigoSea", SEA, Vector2(46, 24), Vector3(0,-10.4,-13), DISTANCE_TILT, false)
	far_range = card("WhiteWashDistantRange", FAR, Vector2(36,8.9), Vector3(-1.8,-7.0,-12.2), DISTANCE_TILT)
	middle_range = card("BlueStoneShoulders", MID, Vector2(27,7.1), Vector3(0.4,-4.6,-9.1), DISTANCE_TILT)
	far_mist = card("FogThroughValley", MIST, Vector2(23,3.4), Vector3(-1.3,-4.1,-7.7), DISTANCE_TILT)
	card("WornSlateAndMoss", TABLE, Vector2(12.14,8.51), Vector3.ZERO, -90.0, true, true)
	make_cliff()
	# Position by painted root pixels, including transparent margins.
	card("RibbonPine", PINE, Vector2(3.40,3.1), Vector3(-4.38,1.50,-2.01), -5.0, true, true)
	card("WarmKettleOnWindbreak", OUTCROP, Vector2(2.50,1.45), Vector3(4.52,.70,-1.81), -4.0, true, true)
	card("CloudBelowLedge", MIST, Vector2(8,1.0), Vector3(3.1,-1.33,4.76), DISTANCE_TILT)


func make_cliff() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A single painted skirt follows only the camera-facing half of the rim.
	# Using forty-eight spans avoids parallax gaps without sculpting rock.
	for i in range(48):
		var u0 := float(i)/48.0
		var u1 := float(i+1)/48.0
		for corner in [Vector2(u0,0),Vector2(u0,1),Vector2(u1,0),Vector2(u1,0),Vector2(u0,1),Vector2(u1,1)]:
			var a: float = PI * (1.0-corner.x)
			var lip := 0.985
			var point := Vector3(6.0 * cos(a)*lip, -.008 - corner.y * 2.18, 4.2*sin(a)*lip)
			point.x *= 1.0 - .036 * corner.y
			point.z *= 1.0 - .10 * corner.y
			st.set_uv(corner)
			st.set_normal(Vector3(0,0,1))
			st.add_vertex(point)
	var wall := MeshInstance3D.new()
	wall.name = "HangingInkIllustration"
	wall.mesh = st.commit()
	wall.material_override = ink(WALL,true,true)
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wall)


func set_view(target: Vector3, _yaw: float) -> void:
	if not is_instance_valid(far_range):
		return
	# Recession for an orthographic camera. Anchored ground stays registered
	# to the common collider under both translation and yaw.
	sea.position.x = target.x * .91
	sea.position.z = -13.0 + target.z * .91
	far_range.position.x = -1.8 + target.x * .76
	far_range.position.z = -12.2 + target.z * .76
	middle_range.position.x = .4 + target.x * .53
	middle_range.position.z = -9.1 + target.z * .53
	far_mist.position.x = -1.3 + target.x * .38
	far_mist.position.z = -7.7 + target.z * .38
