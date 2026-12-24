extends Node3D

const WASH = preload("pigment.gdshader")
const FIBRE = preload("art/fibre.png")
const LIGHTS = ["bfcfcb", "ffb28c", "9acde6", "bde0c2", "ffa075"]
const LIT = ["ffcf76", "fa6531", "cef4eb", "fee49a", "ffb843", "ffb335", "ff6929", "e84a20"]
const SHARED := 32
const HALL := 64
const SIDE := 1.84
const WINGS = [preload("art/wings0.glb"), preload("art/wings1.glb"), preload("art/wings2.glb"), preload("art/wings3.glb"), preload("art/wings4.glb")]
const PRINTS = [preload("art/ink0.jpg"), preload("art/ink1.jpg"), preload("art/ink2.jpg"), preload("art/ink3.jpg"), preload("art/ink4.jpg"), preload("art/hills.jpg")]
var shadow: MeshInstance3D
var cache := {}


func _ready() -> void:
	assemble(preload("art/landing.glb"),HALL,0.,0)
	picture(6,Vector3(-3.18,2.238,.056),Vector2(2.79,2.08),5)
	for i in WINGS.size():
		assemble(WINGS[i],1<<i,SIDE,i)
		artwork(i,SIDE)
	var mat := ShaderMaterial.new()
	mat.shader = preload("atmosphere.gdshader")
	mat.set_shader_parameter("fibres",FIBRE)
	shadow = panel(SHARED,Vector3.ZERO,Vector2(1.13,.68),mat)
	shadow.rotation.x = -PI/2.
	var vapour := mat.duplicate()
	vapour.set_shader_parameter("steam",true)
	panel(HALL,Vector3(2.128,1.109,.47),Vector2(.68,.72),vapour)
	panel(1,Vector3(-3.06,1.82,.94+SIDE),Vector2(1.08,1.34),vapour)
	for side in [-1,1]:
		panel(2,Vector3(2.52*side,1.63,2.62+SIDE),Vector2(1.08,1.34),vapour)
	for y in [.067,3.334]:
		var rod := CylinderMesh.new()
		rod.top_radius=.054
		rod.bottom_radius=.054
		rod.height=2.75
		var bar := MeshInstance3D.new()
		bar.layers=HALL
		bar.mesh=rod
		bar.material_override=wash("293e38",0)
		bar.position=Vector3(0,y,.073)
		bar.rotation.z=PI/2.
		add_child(bar)


func artwork(i: int, offset: float) -> void:
	if i == 2:
		for side in [-1,1]:
			for j in 3:
				var x: float = side*(2.16+j*.856)
				picture(i,Vector3(x,2.04,.412+offset),Vector2(.584,1.708),(j+side+5)%5)
				picture(i,Vector3(x,1.17,2.262+offset),Vector2(.584,1.708),(j+side+7)%5)
	if i == 3:
		picture(i,Vector3(3.07,2.09,.39+offset),Vector2(1.56,2.46),2)


func assemble(resource: PackedScene, mask: int, offset: float, index: int) -> void:
	var scene: Node3D = resource.instantiate()
	scene.position.z = offset
	add_child(scene)
	for mesh: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		mesh.layers = mask
		var dye := mesh.mesh.surface_get_material(0).resource_name.trim_prefix("Wash_").left(6)
		mesh.material_override = wash(dye,index)


func wash(dye: String, index: int) -> ShaderMaterial:
	var key := str(index)+dye
	if cache.has(key):
		return cache[key]
	var mat := ShaderMaterial.new()
	mat.shader = WASH
	mat.set_shader_parameter("fibres",FIBRE)
	mat.set_shader_parameter("skylight",Color(LIGHTS[index]))
	mat.set_shader_parameter("dye",Color(dye))
	mat.set_shader_parameter("glaze",float(dye in LIT))
	mat.set_shader_parameter("kitchen",float(index==0))
	cache[key] = mat
	return mat


func picture(index: int, at: Vector3, extent: Vector2, print_id: int) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = PRINTS[print_id]
	panel(1 << index,at,extent,mat)


func panel(mask: int, at: Vector3, extent: Vector2, mat: Material) -> MeshInstance3D:
	var sheet := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = extent
	sheet.mesh = quad
	sheet.layers = mask
	sheet.position = at
	sheet.material_override = mat
	add_child(sheet)
	return sheet
