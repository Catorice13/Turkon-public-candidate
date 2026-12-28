extends Node3D
## Only the test alcove. The cabinet and the simulation have no dependency on it.
const E = preload("enamel.gd")
const F = E.F
const C = E.C
const Court = preload("../../mall_room/view/food_court.gd")
const Dining = preload("../../mall_room/view/dining.gd")
const Light = preload("../../mall_room/view/light.gd")
const TILE = preload("../../mall_room/view/tile.gdshader")
var ambient: Environment
var houselights := {}
var shops: ShaderMaterial


func _wall(at: Vector3, dimensions: Vector3) -> void:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	collider.shape.size = dimensions
	body.add_child(collider)
	add_child(body)
	body.position = at


func build(live: bool) -> void:
	rotation.y = F.PartyFrame.YAW
	_wall(Vector3(0,1.0,0.18),Vector3(3.69,2.1,2.465))
	_wall(Vector3(0,1,-1.16),Vector3(17,2,1.0))
	_wall(Vector3(0,1,9.3),Vector3(17,2,1.0))
	for side: float in [-1,1]:
		_wall(Vector3(side*7.73,1,4),Vector3(1,2,11))
		_wall(Vector3(side*2.885,0.61,-0.103),Vector3(1.52,1.22,1.33))
	if not live:
		return
	var rig := Light.new()
	get_parent().add_child(rig)
	for part in rig.get_children():
		if part is Light3D:
			houselights[part] = part.light_energy
		elif part is WorldEnvironment:
			# Do not dim the shared mall environment or other rooms.
			ambient = part.environment.duplicate()
			part.environment = ambient
	var tiles := F.new()
	tiles.face([Vector3(-24,0,-5),Vector3(24,0,-5),Vector3(24,0,38),Vector3(-24,0,38)],Vector3.UP,C.new(Color("f9f7f6"),0))
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = TILE
	E.attach(self,tiles).material_override = floor_mat
	var f := F.new()
	f.box(E.at(0,0,-2.603),Vector3(42,10,0.15),E.ink)
	f.box(E.at(0,0,-1.728),Vector3(5.48,6.28,1.39),C.new(Color("275260"),0.34))
	for i in 35:
		f.box(E.at((i-17)*0.156,0,-1.003),Vector3(0.063,5.94,0.114),E.ink,0.027)
	for side: float in [-1,1]:
		f.box(E.at(side*2.507,0,-0.954),Vector3(0.057,5.92,0.044),E.mint)
		f.box(E.at(side*2.679,0,-1.228),Vector3(0.246,6.0,0.676),C.steel,0.063)
		if side > 0:
			Dining.planter(f,E.at(side*2.87,0,-0.03))
		var shop := Court.new()
		var id := Court.SODA if side < 0 else Court.TEA
		shop.build(id,1)
		var place := E.at(side*4.891,0,-1.37)
		for part: F in [shop.f,shop.motion,shop.letters,shop.glass]:
			if not part.empty():
				var pose := place.translated_local(shop.pivot) if part == shop.motion else place
				E.attach(self,part,pose,part == shop.glass)
		_light(Vector3(side*4.875,2.24,-0.613),Court.LIGHT[id],1.37,4.78)
		f.box(E.at(side*11.32,0,-1.57),Vector3(8.52,5.21,0.25),C.dark_steel)
		for i in 25:
			f.box(E.at(side*11.32,i*0.163,-1.35),Vector3(8.5,0.151,0.24),C.steel,0.021)
	f.box(E.at(0,4.139,-1.654),Vector3(34,2.5,0.215),C.stone)
	f.box(E.at(0,4.183,-1.49),Vector3(34,0.051,0.154),C.warm)
	E.attach(self,f)
	_light(Vector3(-2.32,4.45,3.4),Color("fff0d8"),2.56,7.42)
	_light(Vector3(0,0.53,1.9),Color("87ffed"),0.51,2.04)
	shops = E.solid.duplicate()
	for part in get_children():
		if part is MeshInstance3D and part.material_override == E.solid:
			part.material_override = shops


func dim(amount: float) -> void:
	for lamp: Light3D in houselights:
		lamp.light_energy = houselights[lamp]*lerpf(1,0.028,amount)
	ambient.ambient_light_energy = lerpf(0.30,0.036,amount)
	shops.set_shader_parameter("glow_power",lerpf(1.0,0.023,amount))


func _light(at: Vector3,tint: Color,power: float,reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_energy = power
	lamp.light_color = tint
	lamp.omni_range = reach
	lamp.light_specular = 0.21
	add_child(lamp)
	houselights[lamp] = power
