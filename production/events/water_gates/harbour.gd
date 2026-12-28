extends "../../rewards/morning_scale/quay.gd"
const W = preload("encounter.gd")
const Craft = preload("craft.gd")
const Treasure = preload("../borrow_shadow/treasure.gd")
const Reflection = Treasure.Reflection
const GATE = preload("gate.gdshader")
const BEAM_FX = preload("sunbeam.gdshader")
var gates: Array[MeshInstance3D] = []
var beams: Array[MeshInstance3D] = []
var lights: Array[MeshInstance3D] = []
var drums: Array[MeshInstance3D] = []
var hit_at := [-200,-200,-200,-200]
var ember: MeshInstance3D
var pie: MeshInstance3D
var falling: MeshInstance3D
var dropped := -100
var fall_origin: Vector2
var fall_dir: Vector2
var chest: MeshInstance3D
var lid: MeshInstance3D
var gift := Treasure.new()
var nozzle: Vector3
var _jets: Array[MultiMesh] = []
var _origins: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var _batches: Array[MultiMesh] = []
var _bursts: Array[Dictionary] = []
var _next := 0


static func xyz(p: Vector2,y := 0.0) -> Vector3:
	return Vector3(p.x,y,p.y)


func dress(w: W,weather: Weather) -> void:
	rotation.y = W.PartyFrame.YAW
	solid.shader = SOLID
	solid.set_shader_parameter("cloud",Weather.cloud())
	stone.shader = STONE
	stone.set_shader_parameter("stone",Color("82948e"))
	stone.set_shader_parameter("soak",0.49)
	weather.add_wet(stone)
	var surface := Shape.new()
	var side := Shape.new()
	for r in w.banks:
		_bank(surface,side,r.position,r.end)
		_edge(side,r)
	for part in [Models.part(surface.mesh(),stone),Models.part(side.mesh(),solid)]:
		part.layers = Weather.Mirror.REAL
		add_child(part)
	var mask := Image.create(128,128,false,Image.FORMAT_L8)
	for z in 128:
		for x in 128:
			if w.bank(W.flat(Vector3(x-64,0,z-64)/4.0),-0.24) >= 0:
				mask.set_pixel(x,z,Color.WHITE)
	weather.set_ground([mask,Rect2(-16,-16,32,32)])
	_docks(w.scene)
	_fixtures(w)
	for i in 3:
		gates.append(_sheet(GATE,Vector2.ONE*2.38))
		gates[i].material_override.render_priority = 4+i
	for i in 2:
		var drops := _drops(28,Color("ffbd50") if i else Color("6df5fe"))
		_jets.append(drops.multimesh)
	for i in 6:
		var spray := _drops(25,Color.WHITE)
		_batches.append(spray.multimesh)
		_bursts.append({"age":-1,"spray":spray})
	chest = Models.part(Reflection.chest_body(),solid)
	lid = Models.part(Reflection.chest_lid(),solid,Vector3(0,0.554,-0.42))
	add_child(chest)
	chest.add_child(lid)
	chest.add_child(gift)
	gift.build(solid)


func _drops(count: int,color: Color) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.instance_count = count
	batch.visible_instance_count = 0
	batch.mesh = Models.ball(1.0)
	var spray := MultiMeshInstance3D.new()
	spray.multimesh = batch
	spray.layers = Weather.Mirror.REAL
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.material_override = Models.paint(color,0.14,0.91)
	add_child(spray)
	return spray


func _edge(s: Shape,r: Rect2) -> void:
	for axis in 2:
		var count := ceili(r.size[axis]/0.92)
		var step := r.size[axis]/count
		for d: float in [-1,1]:
			var p := r.get_center()
			p[1-axis] += d*r.size[1-axis]*0.5
			for i in count:
				p[axis] = r.position[axis]+(i+0.5)*step
				s.dressed(Props._at(p.x,-0.19,p.y,PI*axis*0.5),Vector3(step-0.019,0.239,0.235),0.029,CAP)
	for x in [r.position.x,r.end.x]:
		for z in [r.position.y,r.end.y]:
			s.dressed(Props._at(x,-0.51,z),Vector3(0.396,0.66,0.396),0.049,MASONRY)
			s.dressed(Props._at(x,0.124,z),Vector3(0.435,0.089,0.435),0.036,CAP)
			s.tube(Props._at(x,0.209,z),0.085,0.067,0.023,Props.GOLD,8)


func _docks(index: int) -> void:
	var stalls := [&"boat_buns",&"boat_fruit",&"boat_tea"]
	var rear := -5.67 if index==W.FIRE else -6.64
	_boats.append(_prop(stalls[index],-5.6,-0.41,rear,0.31))
	_boats.append(_prop(stalls[(index+1)%3],5.51,-0.41,rear,-0.32))
	_prop(stalls[(index+2)%3],0.18,-0.41,-8.11,0.03)
	var s := Shape.new()
	for d: float in [-1,1]:
		_prop(&"lamp",8.03*d,-0.18,-3.94,0.32 if d<0 else PI-0.32)
		for i in 4:
			var z := -3.95+2.57*i
			_prop(&"pile_tall" if i==0 else &"pile_low",8.03*d,0,z)
			if i>0:
				for k in 10:
					var rope := func(u: float) -> Vector3:
						return Vector3(d*8.03,0.23-0.38*sin(PI*u),z-2.57*u)
					s.stick(rope.call(k/10.0),rope.call((k+1)/10.0),0.023,Props.HEMP)
		for i in 29:
			var a := i*2.39996
			var base := Vector3(d*(7.98+0.38*cos(a)),-0.58,3.72+0.74*sin(a))
			var tip := Vector3(cos(a)*0.53,0.84+0.41*sin(i*4.1),sin(a)*0.54)
			var leaf := func(u: float,v: float) -> Vector3:
				return base+v*tip+Vector3.UP*0.41*sin(PI*v)+Vector3.RIGHT*0.097*(u-0.5)*(1-v*v)
			s.sheet(leaf,func(_u,_v): return Color("82944e" if i%3 else "c7bd79",Shape.CLOTH),1,6)
		var boat := _prop(stalls[(index+2)%3],d*7.4,-0.46,8.38,0.21*d)
		boat.scale *= 0.9
	add_child(Models.part(s.mesh(),solid))


func _sheet(shader: Shader,size: Vector2) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var plane := PlaneMesh.new()
	plane.size = size
	if shader == BEAM_FX:
		plane.subdivide_width = 72
	var part := Models.part(plane,mat)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.layers = Weather.Mirror.REAL
	part.extra_cull_margin = 10.0
	add_child(part)
	return part


func _glow(node: Node3D,power: float) -> void:
	var bulb := OmniLight3D.new()
	bulb.light_color = Color("ffae43")
	bulb.omni_range = 2.78
	bulb.light_energy = power
	bulb.light_volumetric_fog_energy = 0
	bulb.position.y = 0.23
	node.add_child(bulb)


func _fixtures(w: W) -> void:
	var base := Craft.gong_frame() if w.scene==W.CAKE else Craft.lamp(w.scene==W.SUN)
	var fire := Craft.flame()
	for p in w.fixtures:
		var fixture := Models.part(base,solid,xyz(p))
		add_child(fixture)
		if w.scene==W.SUN:
			fixture.scale.y = 0.686
		var light: MeshInstance3D
		match w.scene:
			W.FIRE:
				light = Models.part(fire,solid,xyz(p,0.694))
			W.SUN:
				light = Models.part(Models.ball(0.269),Models.paint(Color("ffca4c"),0.1,3.6),xyz(p,0.546))
			W.CAKE:
				var drum := Models.part(Craft.gong(),solid,xyz(p,0.875))
				drums.append(drum)
				add_child(drum)
				light = Models.part(Models.ball(0.161),Models.paint(Color("ffde69"),0.13,4),Vector3(0,0.049,0.108))
				drum.add_child(light)
		if w.scene != W.CAKE:
			add_child(light)
		_glow(light,2.16)
		lights.append(light)
	match w.scene:
		W.FIRE:
			ember = Models.part(fire,solid)
			_glow(ember,1.12)
			add_child(ember)
		W.SUN:
			add_child(Models.part(Craft.sun(),solid,xyz(W.SOURCE)))
			for i in 2:
				var ray := _sheet(BEAM_FX,Vector2.ONE)
				ray.material_override.render_priority = 8
				beams.append(ray)
		W.CAKE:
			var oven := Models.part(Craft.oven(),solid,xyz(W.OVEN))
			_glow(oven,0.66)
			add_child(oven)
			pie = Models.part(Craft.cake(),solid)
			add_child(pie)
			falling = Models.part(pie.mesh,solid)
			add_child(falling)


func draw_room(w: W,cam: Camera3D,p: Vector2,drag: int,aim: Vector2) -> void:
	var t := w.ticks*W.DT
	present(t)
	for e in w.events:
		match e.kind:
			&"cross",&"skip":
				_burst(W.flat(e.at),0.08,Color("b5ffff") if e.entry else Color("ffcd6a"))
				_burst(W.flat(e.from_at),0.045,Color("bff8ef"))
			&"cast":
				_origins[e.door] = nozzle
				_burst(W.flat(e.at),0.025,Color("ffbb47") if e.door else Color("60edff"))
			&"bloom",&"gong":
				hit_at[e.index] = w.ticks
				_burst(W.flat(e.at),0.81,Color("ffe48b"))
			&"plop":
				dropped = w.ticks
				fall_origin = W.flat(e.at)
				fall_dir = e.way
			&"complete",&"hiss": _burst(W.flat(e.at),0.01 if e.kind!=&"hiss" else 1.13,Color("bffffc"))
	_spray()
	_jets_at(w)
	_mouths(w,cam,p,drag,aim,t)
	for i in lights.size():
		lights[i].visible = w.lit[i]
		var k := w.ticks-int(hit_at[i])
		var swell := sin(0.31*k)*exp(-0.065*k)
		lights[i].scale = Vector3.ONE*(1+0.51*swell)
		if w.scene == W.FIRE:
			lights[i].scale.y *= 1.0+0.14*sin(13.2*t+i*3.1)
			lights[i].rotation.y = t*3.15+i
		elif w.scene == W.CAKE:
			drums[i].rotation.x = 0.68*swell
			drums[i].rotation.y = 0.19*swell
	if ember:
		ember.visible = w.fire
		ember.position = to_local(w.fighters[0].global_position)+Vector3(-0.49,1.4+0.11*sin(t*5.4),0)
		ember.scale = Vector3.ONE*(0.74+0.061*sin(t*19.1))
		ember.rotation.y = 4*t
	if pie:
		pie.visible = w.phase==W.ACTIVE
		var u := clampf(w.flight*1.57,0,1)
		pie.position = xyz(w.cake,lerpf(1.047,0.54,u)+0.68*sin(PI*u)+0.069*sin(w.flight*12))
		pie.rotation = Vector3(PI*u*2+0.21*sin(w.flight*8),w.flight*5,0.12*cos(w.flight*6))
		pie.scale = Vector3.ONE*maxf(0.01,smoothstep(-1.03,-0.52,w.flight))
		var elapsed := w.ticks-dropped
		falling.visible = elapsed<24
		if falling.visible:
			var v := elapsed/24.0
			var spot := fall_origin+fall_dir*0.67*v
			falling.position = xyz(spot,0.54+0.17*v-1.47*v*v)
			falling.rotation = Vector3(3.4*v,5*v,1.22*v)
			falling.scale = Vector3.ONE*(1.0-smoothstep(0.72,1,v))
			if elapsed==19:
				_burst(spot,-0.32,Color("bffffc"))
	for i in beams.size():
		var ray := beams[i]
		ray.visible = w.beams_2d.size()>2*i
		if ray.visible:
			var a := w.beams_2d[i*2]
			var b := w.beams_2d[i*2+1]
			ray.rotation.y = -(b-a).angle()
			ray.position = xyz((a+b)*0.5)
			ray.material_override.set_shader_parameter("span",a.distance_to(b))
			ray.material_override.set_shader_parameter("clock",t)
			ray.material_override.set_shader_parameter("sink",i==0 and w.beams_2d.size()==4)
			ray.material_override.set_shader_parameter("drift",w.beam_drift)
			ray.material_override.set_shader_parameter("emerge",i==1)
	_box(w)


func _jets_at(w: W) -> void:
	for i in 2:
		var batch := _jets[i]
		var elapsed: int = w.ticks-w.fired[i]
		if not w.doors[i].is_finite() or elapsed>=14:
			batch.visible_instance_count = 0
			continue
		batch.visible_instance_count = -1
		var a := _origins[i]
		var b := xyz(w.doors[i],0.06)
		for k in batch.instance_count:
			var u := clampf((elapsed-k*0.28)/6.0,0,1)
			var width := sin(PI*u)
			var q := a.lerp(b,u)+Vector3(0.044*sin(k),0.34+0.05*cos(k*2),0.058*cos(k))*width
			var r := maxf(0.001,width*(0.053-0.0014*k))
			batch.set_instance_transform(k,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*r),q))


func _mouths(w: W,cam: Camera3D,p: Vector2,drag: int,aim: Vector2,t: float) -> void:
	var size := get_viewport().get_visible_rect().size
	for i in 3:
		var node := gates[i]
		var hover := i==2
		var pos := p if hover else w.doors[i]
		node.visible = w.phase==W.ACTIVE and pos.is_finite() and (not hover or w.bank(pos)>=0)
		if not node.visible:
			continue
		var mat: ShaderMaterial = node.material_override
		var age := 1.0 if hover else (w.ticks-int(w.fired[i]))*W.DT
		node.position = xyz(pos,0.055 if hover else 0.038)
		node.scale = Vector3.ONE*(0.27+0.73*smoothstep(-0.01,0.167,age))
		mat.set_shader_parameter("clock",t)
		mat.set_shader_parameter("age",age)
		mat.set_shader_parameter("cursor",hover)
		mat.set_shader_parameter("sun",drag==1 if hover else i==1)
		mat.set_shader_parameter("aim",aim if hover else w.facing[i])
		mat.set_shader_parameter("paired",drag>=0 if hover else w.paired())
		if hover:
			mat.set_shader_parameter("allowed",w.allowed(drag,pos) if drag>=0 else w.allowed(0,pos) or w.allowed(1,pos))
		elif w.paired():
			mat.set_shader_parameter("here",cam.unproject_position(node.global_position)/size)
			mat.set_shader_parameter("there",cam.unproject_position(W.point(w.doors[1-i])+Vector3.UP*0.48)/size)


func _burst(p: Vector2,h: float,color: Color) -> void:
	var burst := _bursts[_next]
	burst.age = 0
	burst.spray.position = xyz(p,h)
	burst.spray.material_override.albedo_color = color
	burst.spray.material_override.emission = color
	_batches[_next].visible_instance_count = -1
	_next = (_next+1)%_batches.size()


func _spray() -> void:
	for i in _batches.size():
		var burst := _bursts[i]
		if burst.age<0:
			continue
		var t: float = burst.age*W.DT
		var batch := _batches[i]
		for k in batch.instance_count:
			var dir := Vector3.RIGHT.rotated(Vector3.UP,k*2.39996)
			var h := t*(3.14+1.79*sin(k*7.14)-8.7*t)
			var q := dir*(0.24+t*(1.65+0.67*cos(k*2.1)))+Vector3.UP*h
			var r := maxf(0.001,(0.031+0.016*cos(3*k))*smoothstep(0.0,0.14,h))
			batch.set_instance_transform(k,Transform3D(Basis(dir.cross(Vector3.UP),-0.49).scaled(Vector3(1,1.8,1)*r),q))
		burst.age += 1
		if t>0.58:
			burst.age = -1
			batch.visible_instance_count = 0


func _box(w: W) -> void:
	chest.visible = w.phase in [W.REVEAL,W.CLAIMED]
	if not chest.visible:
		return
	var u := smoothstep(0,43,w.age) if w.phase==W.REVEAL else 1.0
	chest.position = xyz(w.prize,0.01+1.98*sin(PI*u))
	chest.rotation = Vector3(-0.2*sin(TAU*u),-0.14+0.61*sin(PI*u),0.2*sin(TAU*u))
	chest.scale = Vector3.ONE*maxf(0.01,smoothstep(0,0.31,u))
	if w.phase==W.CLAIMED:
		gift.open(w.age,chest,lid,w.fighters[0].global_position)
