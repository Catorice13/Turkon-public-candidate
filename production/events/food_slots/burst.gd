extends Node3D
## One animated mesh per blast. UV encodes the origin of each puff / shard,
## UV2 the layer and its phase. Geometry is shared across all companions.
const F = preload("../../mall_room/view/forge.gd")
const C = F.Coat
const LIFE := 69
static var _mesh: ArrayMesh
var _paint := ShaderMaterial.new()
var age := 0


static func _part(kind: int, i: int, n: int, tint: Color) -> C:
	return C.new(tint,cos(TAU*i/n),sin(TAU*i/n),kind,fposmod(i*0.618034,1.0))


static func _build() -> ArrayMesh:
	var f := F.new()
	for i in 19:
		var tint := Color("ffdf8b") if i%4 == 0 else Color("affff0")
		var r := 0.14+0.066*sin(4.17*i)
		f.ball(Transform3D.IDENTITY,Vector3(r,1.3*r,r),_part(1,i,19,tint),10)
	for i in 29:
		var tint := [Color("ffbe46"),Color("74e9dc"),Color("fff4ce")][i%3] as Color
		var coat := _part(2,i,29,tint)
		for k in 4:
			var t := Basis(Vector3.BACK,k*PI/2.0)
			f.face([t*Vector3(-0.024,0,0),t*Vector3(0,0.124,0),t*Vector3(0.024,0,0)],Vector3.BACK,coat)
	for i in 23:
		var coat := _part(3,i,23,Color("ffe58a") if i%3 == 0 else Color("62f5dc"))
		f.face([Vector3(-0.032,0,0),Vector3(0,0.54,0),Vector3(0.032,0,0)],Vector3.BACK,coat)
	for i in 72:
		var a := Vector3.BACK.rotated(Vector3.UP,i*TAU/72)
		var b := Vector3.BACK.rotated(Vector3.UP,(i+1)*TAU/72)
		f.face([a,b,b*0.966,a*0.966],Vector3.UP,_part(4,0,1,Color("aaffed")))
	return f.mesh()


func setup(at: Vector3, way: Vector3, radius: float, friendly: bool) -> void:
	if _mesh == null:
		_mesh = _build()
	global_position = at+Vector3.UP*0.061
	var view := MeshInstance3D.new()
	view.mesh = _mesh
	view.extra_cull_margin = 3.0
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint.shader = preload("burst.gdshader")
	_paint.set_shader_parameter("radius",radius)
	_paint.set_shader_parameter("forward",global_basis.inverse()*way)
	_paint.set_shader_parameter("friendly",friendly)
	view.material_override = _paint
	add_child(view)


func advance() -> bool:
	_paint.set_shader_parameter("t",float(age)/LIFE)
	age += 1
	return age > LIFE
