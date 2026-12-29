extends RefCounted
## 鞠躬、糖浆与装珠跟随战斗时钟。朝向、受击和提示边线由 FoeView 负责。
const M = preload("../../../whitebox_room/view/models.gd")
const FILE := "enemies/mall_four/tea/Tea.glb"
const PEARL = preload("pearl.gdshader")
const ROUND := Vector3(1./.92,1./.96,1./.84)
const FLIGHT_SCALE := 2.4
# Height quantiles of the filled cavity (70.34% by volume), sampled every 5 degrees.
const LEVEL := [.865,.8621,.8518,.8348,.8116,.7822,.7475,.7072,.6624,.6133,
	.5609,.5054,.4479,.3893,.3302,.2719,.2154,.1602,.1053]
var body: Node3D
var bow: Node3D
var cup: Node3D
var tube: Node3D
var tip: Node3D
var loaded: MeshInstance3D
var liquid: ShaderMaterial
var surface: ShaderMaterial
var pearls: Array[Node3D] = []
var wheels: Array[Node3D] = []
var eyes: Array[Node3D] = []
var gaze: Array[Node3D] = []
var wave := 0.
var velocity := 0.
var tilt := 0.
var roll := 0.
var last_tick := -1
var current := 0.
var eddy := 0.
var spread := 0.


static func _paint(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat


static func _free_pearl(mesh: Mesh) -> MeshInstance3D:
	var paint := _paint(PEARL)
	paint.set_shader_parameter("free", true)
	var pearl := M.part(mesh, paint)
	pearl.scale = ROUND
	return pearl


## 飞弹可能先于敌人预热。只在建池时取一次网格，不依赖活着的发射者。
static func projectile(radius: float) -> MeshInstance3D:
	var model := M.read(FILE)
	if model == null:
		return null
	var pearl := _free_pearl(model.find_child("Pearl0", true, false).mesh)
	model.free()
	pearl.material_override.set_shader_parameter("in_flight", true)
	var tail := M.part(M.ball(radius * .44), M.paint(Color("ffbb63"), .2, 1.1))
	tail.position = Vector3.BACK * .096
	tail.scale = Vector3(.62, .62, 2.2)
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pearl.add_child(tail)
	return pearl


func build() -> Node3D:
	body = M.read(FILE)
	if body == null:
		return null
	bow = body.find_child("Bow",true,false)
	cup = bow.get_node("Cup")
	tube = cup.get_node("Straw")
	tip = tube.get_node("SOCKET_tip")
	var drink: MeshInstance3D = cup.get_node("Drink")
	drink.set_blend_shape_value(0,1.)
	liquid = _paint(preload("drink.gdshader"))
	# 预热直接画静止姿态，不能等第一次 pose 才给切面法线。
	liquid.set_shader_parameter("plane", Vector4(0, 1, 0, LEVEL[0]))
	for i in drink.mesh.get_surface_count():
		var mat := drink.mesh.surface_get_material(i) as StandardMaterial3D
		if mat != null and mat.albedo_texture != null:
			liquid.set_shader_parameter("syrup",mat.albedo_texture)
	assert(liquid.get_shader_parameter("syrup") != null)
	drink.material_override = liquid
	drink.set_meta("skip_edge",true)
	drink.set_meta("skip_overlay",true)
	surface = liquid.duplicate()
	surface.set_shader_parameter("surface",true)
	var disk := PlaneMesh.new()
	disk.size = Vector2(1.45,1.45)
	var top := M.part(disk,surface)
	top.name = "Meniscus"
	top.extra_cull_margin = 1.3
	top.set_meta("skip_edge",true)
	top.set_meta("skip_overlay",true)
	cup.add_child(top)
	var seal := _paint(preload("depth.gdshader"))
	seal.render_priority = 2
	var pet := _paint(preload("pet.gdshader"))
	for key in ["Wall","Hood","Rim"]:
		var shell: MeshInstance3D = cup.get_node(key)
		var plastic := pet.duplicate() as ShaderMaterial
		plastic.render_priority = -2 if key == "Wall" else -1
		plastic.set_shader_parameter("base",.12 if key == "Wall" else (.10 if key == "Hood" else .28))
		plastic.set_shader_parameter("edge",.55 if key == "Wall" else .60)
		plastic.next_pass = seal
		shell.material_override = plastic
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 4:
		cup.get_node("Bead%d"%i).set_meta("skip_edge",true)
		wheels.append(body.find_child("Wheel%d"%i,true,false))
	var iris := _paint(preload("iris.gdshader"))
	for side in ["L","R"]:
		eyes.append(cup.get_node("Eye_"+side))
		eyes.back().rotation.x = .117
		eyes.back().position += eyes.back().basis.z.normalized()*.006
		gaze.append(eyes.back().get_node("Focus_"+side))
		gaze.back().get_node("Pupil_"+side).material_override = iris
	var boba := _paint(PEARL)
	for i in 18:
		var pearl: MeshInstance3D = cup.get_node("Pearl%d"%i)
		pearl.set_meta("skip_edge",true)
		pearl.set_meta("skip_overlay",true)
		pearl.material_override = boba
		pearls.append(pearl)
	loaded = _free_pearl(pearls[0].mesh)
	loaded.name = "Loaded"
	loaded.set_meta("skip_edge",true)
	body.add_child(loaded)
	loaded.hide()
	return body


func pose(foe, time: float, _gait: float) -> void:
	var s = foe.def.attacks[0].strikes[0]
	var t: int = foe.run.clock if foe.run != null else -1
	var age: int = t-s.open_tick
	var phase: int = posmod(age,s.every_ticks)
	var kick := 0.
	var lean := 0.
	var anticipation := 0.
	if t >= 0:
		anticipation = sin(PI*clampf(t/15.,0.,1.))
		lean = smoothstep(8.,s.open_tick-6.,t)*(1.-smoothstep(s.close_tick+5.,foe.run.def.total_ticks-3.,t))
		if age >= 0:
			kick = sin(PI*clampf(phase/11.,0.,1.))*exp(-phase*.091)
	var angle := deg_to_rad(64.)*lean - .085*anticipation - .067*kick
	angle += (1.-lean)*.021*sin(time*4.1)
	if foe.run == null:
		angle = move_toward(tilt,angle,.127)
		lean = clampf(angle/deg_to_rad(64.),0.,1.)
	var advance: bool = last_tick != foe.battle.ticks
	if advance:
		last_tick = foe.battle.ticks
		var change := angle-tilt
		velocity += change*.058 - wave*.058
		if age >= 0 and phase == 0 and t <= s.close_tick and foe.hold == 0:
			velocity -= .036
		velocity *= .867
		wave = clampf(wave+velocity,-.245,.245)
		# Viscous return current lags the free surface; reversal spreads the wash.
		var impulse := change if absf(change)>.002 else 0.
		var prev := current
		current = lerpf(current,impulse*6.8+velocity*7.,.19)
		var hit := absf(wave)*smoothstep(.003,.018,absf(current-prev))
		spread = clampf(spread*.937+hit*.52+absf(impulse)*.35,0.,1.)
		eddy = lerpf(eddy,current,.092)
		if absf(velocity)<.001 and impulse==0. and spread<.008:
			current = 0.
			eddy = 0.
			spread = 0.
		roll += (lean-roll)*.112
		tilt = angle
		var motion: Vector3 = body.global_basis.inverse()*foe.last_motion
		for wheel in wheels:
			wheel.rotate(Vector3.RIGHT,motion.z/.10)
			wheel.rotate(Vector3.BACK,-motion.x/.10)
	var stretch := 1.-.165*lean-.043*anticipation-.028*kick
	bow.basis = Basis(Vector3.RIGHT,angle).scaled_local(Vector3(1.,stretch,1.))
	bow.position = Vector3(0.,.17,.16-.205*lean-.024*kick)
	var direction := Vector3(.225*(1.-lean),1.,stretch*tan(deg_to_rad(26.))*lean+.043*kick).normalized()
	var mouth := Vector3(.043*(1.-lean),1.137+.023*lean,.020*lean)
	# Solve the endpoint in the squashed cup's coordinates, not the rest model.
	var launch := cup.to_local(body.to_global(Vector3(0.,.72,s.reach)))
	var end := mouth + direction*(.335-.131*lean-.092*kick)
	end = end.lerp(launch,smoothstep(.95,1.,lean)*(1.-smoothstep(0.,.15,kick)))
	tube.basis = Basis(Quaternion(Vector3.UP,direction)).scaled_local(Vector3(1.,1.-.23*lean,1.))
	tube.position = end - tube.basis.y*.335
	var to_fire: int = -age if age < 0 else s.every_ticks-phase
	loaded.visible = t >= 0 and t < s.close_tick and to_fire <= 13
	if loaded.visible:
		var insert := smoothstep(4.,13.,to_fire)
		loaded.scale = ROUND*lerpf(1.,.84,insert)
		loaded.global_position = tip.global_position+tip.global_basis.y.normalized()*(.017-.155*insert)
	var blink := smoothstep(.0,.08,absf(fposmod(time+1.2,3.75)-.14))
	for i in 2:
		eyes[i].scale.y = .12+.88*blink
		var look := 0.
		if is_instance_valid(foe.target):
			look = body.global_basis.x.dot(body.global_position.direction_to(foe.target.global_position))
		gaze[i].position.x = (.007 if i==0 else -.007)+look*.018
		gaze[i].position.y = .004+.009*lean
	_liquid(time,kick)


func _liquid(time: float, kick: float) -> void:
	var up := (cup.global_basis.transposed()*Vector3.UP).normalized()
	up = up.rotated(Vector3.RIGHT,wave+.013*sin(time*4.))
	var index := clampf(rad_to_deg(acos(clampf(up.y,-1.,1.)))/5.,0.,17.999)
	var level := lerpf(LEVEL[int(index)],LEVEL[int(index)+1],fmod(index,1.))
	var plane := Vector4(up.x,up.y,up.z,level)
	for mat in [liquid,surface]:
		mat.set_shader_parameter("plane",plane)
		mat.set_shader_parameter("flow",Vector3(current,eddy,spread))
	for i in pearls.size():
		var a := TAU*(i+.5*floorf(i/9.))/9.
		var turn := a-.06*roll*sin(a)+.11*wave
		var surge := .5+.5*cos(a)
		var h := .118+.137*floorf(i/9.)+.008*sin(3.*a+.7)
		h += surge*(roll*(.083+.028*sin(3.*a))+.075*wave-.021*kick)
		var r := .190+.174*(h-.10)
		pearls[i].position = Vector3(r*sin(turn),h,r*cos(turn))
		pearls[i].rotation = Vector3(0.,turn,1.9*roll*surge+wave)
