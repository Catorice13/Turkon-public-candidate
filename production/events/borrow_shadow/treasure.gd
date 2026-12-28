extends Node3D
## The room already owns the claim. This finite display only spends the coins on screen.
const Reflection = preload("reflection.gd")
const S = Reflection.S
const P = Reflection.P
const Models = Reflection.Models
const FAN = preload("gold.gdshader")
const RELEASE := 19
const END := 112
var _lamp := OmniLight3D.new()
var _lining := Models.paint(Color("ff9a0d"),0.45,3.4)
var _seam: MeshInstance3D
var _fan: MeshInstance3D
var _gold := ShaderMaterial.new()
var _money := MultiMesh.new()
var _flecks := MultiMesh.new()


func build(finish: ShaderMaterial) -> void:
	hide()
	_lamp.light_color = Color("ffaf39")
	_lamp.light_volumetric_fog_energy = 0.0
	_lamp.omni_range = 3.55
	_lamp.position = Vector3(0,0.91,0.14)
	add_child(_lamp)
	var lining := BoxMesh.new()
	lining.size = Vector3(1.116,0.04,0.783)
	_seam = Models.part(lining,_lining)
	_seam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_seam)
	var fan := QuadMesh.new()
	fan.size = Vector2(7.2,7.2)
	_gold.shader = FAN
	_gold.set_shader_parameter("cloud",Reflection.Weather.cloud())
	_fan = Models.part(fan,_gold,Vector3(0,0.61,0.16))
	_fan.layers = Reflection.Weather.Mirror.REAL
	_fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_fan)
	_batch(_money,_coin(),finish,9)
	_batch(_flecks,_star(),Models.paint(Color("ffe498"),0.4,5.0),44)


func _batch(batch: MultiMesh, mesh: Mesh, paint: Material, count: int) -> void:
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = count
	var part := MultiMeshInstance3D.new()
	part.multimesh = batch
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.layers = Reflection.Weather.Mirror.REAL
	add_child(part)


func _coin() -> ArrayMesh:
	var s := S.new()
	s.lathe(Transform3D.IDENTITY,PackedVector2Array([Vector2(0.135,-0.022),
		Vector2(0.145,-0.014),Vector2(0.145,0.014),Vector2(0.135,0.022)]),P._c("af5810",S.GLAZE),24)
	for side: float in [-1,1]:
		var face := Transform3D(Basis(Vector3.RIGHT,0 if side > 0 else PI),Vector3.UP*0.02*side)
		s.tube(face,0.137,0.136,0.006,P._c("ffb120",S.GLAZE),24)
		s.lathe(face,PackedVector2Array([Vector2(0.139,0.003),Vector2(0.13,0.015),
			Vector2(0.107,0.015),Vector2(0.099,0.005)]),P._c("ffcc55",S.GLOW),24)
		s.box(face.translated_local(Vector3.UP*0.007),Vector3(0.087,0.006,0.087),P.BARK)
	return s.mesh()


func _star() -> ArrayMesh:
	var s := S.new()
	for i in 4:
		var axis := Basis(Vector3.BACK,i*PI*0.5)
		s.quad(Vector3.ZERO,axis*Vector3.UP,axis*Vector3(0.16,0.16,0),axis*Vector3.RIGHT,Color.WHITE)
	return s.mesh()


func open(age: int, box: Node3D, lid: Node3D, player: Vector3) -> void:
	visible = age > 0 and age < END
	if age >= END:
		lid.rotation.x = -1.99
		return
	var wind := smoothstep(0,13,age)*(1.0-smoothstep(15,RELEASE,age))
	var rattle := sin(age*0.97)*wind
	var pull := smoothstep(3,16,age)
	var snap := smoothstep(RELEASE,RELEASE+8,age)
	var after := maxf(0.0,age-RELEASE-8)
	var bounce := sin(after*0.38)*exp(-0.105*after)
	var hop := clampf((age-RELEASE)/15.0,0.0,1.0)
	box.rotation.z += 0.072*rattle+0.045*bounce
	box.rotation.x += 0.061*sin(age*1.33)*wind-0.095*sin(PI*hop)
	box.position.x += 0.037*rattle
	box.position.y += 0.041*absf(rattle)+0.14*4*hop*(1-hop)
	lid.rotation.x = -0.088*pull*(1-snap)-0.028*absf(rattle)-1.99*snap-0.28*bounce
	var flash := smoothstep(RELEASE,RELEASE+4,age)*(1.0-smoothstep(26,59,age))
	var ember := pull*(1.0-smoothstep(39,87,age))
	_lamp.light_energy = 0.91*ember+3.7*flash+0.44*absf(rattle)
	_lamp.visible = _lamp.light_energy > 0.001
	_seam.visible = age < 35
	var fade := smoothstep(21,35,age)
	_lining.emission_energy_multiplier = 3.4*pull*(1.0-fade)
	_seam.position.y = 0.517+0.017*pull-0.06*fade
	_seam.scale = Vector3(1.0-0.36*fade,0.4+1.65*pull+0.6*absf(rattle)-1.6*fade,1.0-0.75*fade)
	var view := get_viewport().get_camera_3d().global_basis
	_fan.global_basis = view
	_gold.set_shader_parameter("tick",float(age))
	_fan.visible = age < 89
	_coins(age,to_local(player+Vector3.UP*0.89))
	_sparks(age,global_basis.inverse()*view)


func _coins(age: int, destination: Vector3) -> void:
	for i in _money.instance_count:
		var side := (i-4)*0.25
		var t := clampf((age-RELEASE-2-(i*7)%13)/(49.0+2*(i%4)),0.0,1.0)
		var arc := 4.0*t*(1.0-t)
		var peak := 2.89-1.37*side*side+0.29*sin(4.5*i)
		var start := Vector3((i%3-1)*0.31,0.57,(i/3-1)*0.184)
		var p := start+Vector3(2.04*side,peak,0.4*sin(i*2.3))*arc
		p = p.lerp(destination,smoothstep(0.54,1.0,t))
		var spin := Basis(Vector3.FORWARD,side*arc*0.72)*Basis(Vector3.RIGHT,t*TAU*(1.7+0.23*(i%3)))
		var size := 0.65+0.58*smoothstep(0.0,0.25,t)-1.23*smoothstep(0.82,1.0,t)
		_money.set_instance_transform(i,Transform3D(spin.scaled(Vector3.ONE*maxf(0.001,size)),p))


func _sparks(age: int, view: Basis) -> void:
	for i in _flecks.instance_count:
		var t := clampf((age-RELEASE-(i*17)%33)/(32.0+(i*13)%28),0.0,1.0)
		var a := sin(i*2.4)*1.48
		var travel := (1.27+1.68*absf(sin(i*8.3)))*t*(2.0-t)
		var p := Vector3(sin(a)*travel,0.69+cos(a)*travel-0.8*t*t,0.31+sin(i*5.2)*t)
		var size := (0.031+0.094*pow(cos(i*1.94),4))*sin(PI*t)*(0.75+0.25*cos(17*t))
		var spin := view*Basis(Vector3.BACK,a*0.21+0.46*t)
		var scale_axes := Basis.from_scale(Vector3(0.68,1.48,1)*maxf(0.001,size))
		_flecks.set_instance_transform(i,Transform3D(spin*scale_axes,p))
