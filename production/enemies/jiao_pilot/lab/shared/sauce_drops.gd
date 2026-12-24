extends Node3D

var bulb:=SphereMesh.new()
var pigment:=StandardMaterial3D.new()
var paper:=PlaneMesh.new()
var hanging:Array[MeshInstance3D]=[]
var drops:Array[Dictionary]=[]
var stains:Array[Dictionary]=[]
var idle_age:=0.
var drip_count:=0
var last_tip:=Vector3.INF
var fling_axis:=Vector3.ZERO
var fling_count:=0

func _ready():
	bulb.radius=1.
	bulb.height=2.
	bulb.radial_segments=9
	bulb.rings=5
	pigment.albedo_color=Color("#9e4532")
	pigment.roughness=.31
	paper.size=Vector2.ONE
	for i in 4:
		var part:=bead()
		part.hide()
		hanging.append(part)

func bead()->MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=bulb
	node.material_override=pigment
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func reset():
	for group in [drops,stains]:
		for effect in group:effect.node.queue_free()
		group.clear()
	idle_age=0.
	drip_count=0
	fling_count=0
	last_tip=Vector3.INF

func release(origin:Vector3,velocity:Vector3,radius:float,land:bool):
	if drops.size()>=18:return
	var node:=bead()
	node.position=origin
	node.scale=Vector3(radius,radius*1.35,radius)
	drops.append({"node":node,"velocity":velocity,"radius":radius,"land":land,"age":0.})

func stain(point:Vector3,radius:float):
	if stains.size()>=8:return
	var node:=MeshInstance3D.new()
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shared/sauce_wash.gdshader")
	mat.set_shader_parameter("seed_phase",point.x*17.+point.z*4.)
	mat.render_priority=1
	node.material_override=mat
	node.mesh=paper
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.position=Vector3(point.x,.022+stains.size()*.0002,point.z)
	node.rotation.y=point.z*13.
	node.scale=Vector3(7.5*radius,1.,5.4*radius)
	stains.append({"node":node,"age":0.})

func advance(dt:float,loaf:Node3D,slot:int,resting:bool):
	var tip:=loaf.to_global(Vector3(0,.035,1.3))
	var velocity:=Vector3.ZERO if last_tip==Vector3.INF else (tip-last_tip)/dt
	last_tip=tip
	var coated:=slot>=0
	for part in hanging:part.visible=coated
	if coated:
		var band:float=[1.03,.70,.40][slot]
		if resting:idle_age+=dt
		var interval:=1.9+.42*sin(drip_count*2.1)
		var load:=clampf(idle_age/interval,0.,1.)
		for i in 2:
			var anchor:=loaf.to_global(Vector3(0.,0.,band+.11*i)) + Vector3.DOWN*.046
			var length:=.028+(.082 if i==0 else .036)*load
			var radius:=(.030 if i==0 else .021)*(.62+.38*load)
			hanging[2*i].position=anchor+Vector3.DOWN*length*.42
			hanging[2*i].scale=Vector3(radius*.55,length*.65,radius*.55)
			hanging[2*i+1].position=anchor+Vector3.DOWN*length
			hanging[2*i+1].scale=Vector3(radius,radius*1.20,radius)
			if i==0 and resting and load>=1.:
				release(hanging[1].position,Vector3.DOWN*.30,radius,true)
		if resting and load>=1.:
			drip_count+=1
			idle_age=0.
		if fling_count>0:
			var tangent:=velocity.slide(Vector3.UP).limit_length(4.)*.42
			var across:=fling_axis.cross(Vector3.UP)
			for i in fling_count:
				var speed:=2.7+.42*i
				release(tip,fling_axis*speed+tangent+across*(i-1)*.65+Vector3.UP*(.48+.23*i),.026+.009*i,i==1)
			idle_age*=.3
	else:idle_age=0.
	fling_count=0
	for i in range(drops.size()-1,-1,-1):
		var drop:=drops[i]
		drop.age+=dt
		var drag:=exp(-3.8*dt)
		drop.velocity.x*=drag
		drop.velocity.z*=drag
		drop.velocity+=Vector3.DOWN*10.6*dt
		drop.node.position+=drop.velocity*dt
		if not drop.land:
			var size:float=drop.radius*(1.-smoothstep(.16,.38,drop.age))
			drop.node.scale=Vector3.ONE*maxf(size,.001)
		if drop.node.position.y<=.032 or (not drop.land and drop.age>=.38):
			var p:Vector3=drop.node.position
			if drop.land and Vector2(p.x/6.,p.z/4.2).length_squared()<1.:stain(p,drop.radius)
			drop.node.queue_free()
			drops.remove_at(i)
	for i in range(stains.size()-1,-1,-1):
		var mark:=stains[i]
		mark.age+=dt
		mark.node.material_override.set_shader_parameter("drying",mark.age/2.6)
		if mark.age>=2.6:
			mark.node.queue_free()
			stains.remove_at(i)
