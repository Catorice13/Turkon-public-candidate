extends Node3D
## Two wardrobe snapshots. The paper, hat and fold turn at one neck pivot.
const Models = preload("../whitebox_room/view/models.gd")
const DIR := "characters/azhe/"
const INK = preload("eyes.gdshader")
const HEIGHT := 1.19
const BLINK := [0,15,18,19,18,16,14,0]
const GREET := [0,9,11,13,13,13,13,12,11,10,9,0,0,1,2,3,4,4,4,4,3,2,1,0]
const CALL := [0,20,22,24,24,24,24,24,24,23,21,20,0,1,2,3,4,5,6,7,8,8,8,8,8,7,6,5,4,3,2,1,0]
var face := ShaderMaterial.new()
var neck: Node3D
var rest: Basis
var mall := false
var tile := -1
var triangles := 0


static func inks() -> Array[Texture2D]:
	var pair: Array[Texture2D]=[]
	for side in ["L","R"]:
		var img := Image.load_from_file(Models.production()+DIR+"paint/dialogue"+side+".png")
		img.generate_mipmaps()
		pair.append(ImageTexture.create_from_image(img))
	return pair


func dress(at_mall: bool, pair: Array[Texture2D]) -> void:
	mall=at_mall
	var outfit := "mall" if mall else "market"
	var model := Models.read(DIR+"exports/shore/CH_AZhe_"+outfit+".glb")
	add_child(model)
	neck=model.find_child("HeadTilt",true,false)
	rest=neck.basis
	face.shader=INK
	face.set_shader_parameter("left_ink",pair[0])
	face.set_shader_parameter("right_ink",pair[1])
	var paper_found := false
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var paint := part.mesh.surface_get_material(i) as BaseMaterial3D
			triangles+=part.mesh.surface_get_array_index_len(i)/3
			if paint.resource_name=="Ivory":
				assert(part.mesh.surface_get_format(i)&Mesh.ARRAY_FORMAT_TEX_UV2)
				face.set_shader_parameter("stock",paint.albedo_texture)
				part.set_surface_override_material(i,face)
				paper_found=true
	assert(paper_found and absf(neck.position.y-.896)<.001)
	var light := OmniLight3D.new()
	light.position=Vector3(-.27,1.21,.77)
	light.light_color=Color("ffe5c4") if not mall else Color("fff1df")
	light.light_energy=.63
	light.light_volumetric_fog_energy=0.
	light.omni_range=1.54
	add_child(light)
	scale=Vector3.ONE*HEIGHT
	print("AZHE ",outfit," tris=",triangles," neck=",neck.position)


func act(ambient: float, talk: float, call: float, yaw: float) -> void:
	# Stay within the portrait cone even as the camera swings down the canal.
	rotation.y=clampf(yaw+.105,-.22,.39)
	var blink := int(fposmod(ambient+1.2,4.73)*24.)
	var k: int=BLINK[blink] if blink<BLINK.size() else 0
	var dip := .008*sin(ambient*2.3)
	var glance := 0.
	if talk>=0.:
		var f := int(maxf(0.,talk-.39)*24.)
		if f<GREET.size():
			k=GREET[f]
		dip+=.046*sin(minf(1.,talk/1.26)*PI)
	if call>=0.:
		k=CALL[mini(CALL.size()-1,int(call*24.))]
		glance=.09*sin(PI*clampf(call/.6,0.,1.))
		dip-=.081*sin(PI*clampf((call-.41)/.96,0.,1.))
	if tile!=k:
		tile=k
		face.set_shader_parameter("tile",tile)
	neck.basis=Basis(Vector3.UP,glance)*Basis(Vector3.RIGHT,-dip)*rest
