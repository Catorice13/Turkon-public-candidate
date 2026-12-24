extends Node3D

const Ink=preload("res://shared/ink_fx.gd")
var brush:=MeshInstance3D.new()
var ripple:=MeshInstance3D.new()
var water:=ShaderMaterial.new()
var blink:=0
var burst_tick:=-1
var released_power:=0.
var sweep_history:Array[Transform3D]=[]

func _ready():
	var paint:=ShaderMaterial.new()
	paint.shader=preload("res://shared/ink/pigment.gdshader")
	brush.material_override=paint
	brush.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(brush)
	var plane:=PlaneMesh.new()
	plane.size=Vector2(4.3,4.3)
	ripple.mesh=plane
	water.shader=preload("res://shared/pressure_wash.gdshader")
	water.render_priority=-5
	ripple.material_override=water
	ripple.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ripple)
	reset()

func reset():
	blink=0
	burst_tick=-1
	sweep_history.clear()
	brush.hide()
	ripple.hide()

func full():
	blink=7

func release_wave(origin:Vector3,power:float):
	burst_tick=0
	released_power=power
	sweep_history.clear()
	ripple.position=origin+Vector3.UP*.055

func advance(loaf:Node3D,feet:Vector3,ticks:int,camera:Camera3D):
	if burst_tick>=0:
		water.set_shader_parameter("release_age",burst_tick/18.)
		water.set_shader_parameter("power",released_power)
		burst_tick+=1
		if burst_tick>18:burst_tick=-1
	elif ticks>=0:
		ripple.position=feet+Vector3.UP*.055
		water.set_shader_parameter("release_age",-1.)
		water.set_shader_parameter("power",smoothstep(10.,110.,ticks))
	ripple.visible=burst_tick>=0 or ticks>10
	if ripple.visible:
		var right:=camera.global_basis.x
		var up:=camera.global_basis.y
		water.set_shader_parameter("camera_x",Vector2(right.x,right.z))
		water.set_shader_parameter("camera_y",Vector2(up.x,up.z))
		water.set_shader_parameter("clock_phase",maxi(ticks,0)/60.)
	brush.visible=ticks>=0 or blink>0 or burst_tick>=0
	if not brush.visible:return
	var sheet:=Ink.Sheet.new()
	var strength:=clampf(ticks/120.,0.,1.)
	var time:=maxi(ticks,0)/60.
	var tip:=loaf.to_global(Vector3(0,.035,1.23))
	if burst_tick>=0 and burst_tick<=14:
		sweep_history.append(loaf.global_transform)
		if sweep_history.size()>5:sweep_history.pop_front()
		for lane in 3:
			var path:=PackedVector3Array()
			for i in range(1,sweep_history.size()):
				for j in range(0 if i==1 else 1,6):
					var xf:=sweep_history[i-1].interpolate_with(sweep_history[i],j/5.)
					path.append(xf*Vector3(0,.045,1.23-.105*lane))
			if path.size()>1:
				sheet.strip(path,(.075-.020*lane)*(.65+released_power*.55),[Color("#a45641cf"),Color("#dcaa71d9"),Color("#f8e8c4c0")][lane],4.,true)
	if ticks>=0:
		# Two unequal wet edges travel up the loaf, opening towards its end.
		for lane in 3:
			var ribbon:=PackedVector3Array()
			for k in 25:
				var u:=k/24.
				var a:=time*(5.+2.2*strength)+u*4.8+lane*2.07
				var radius:=(.075+.15*strength)*sin(.25+u*2.52)*(1.+.14*sin(a*2.))
				ribbon.append(loaf.to_global(Vector3(radius*cos(a),radius*sin(a),.34+u*.92)))
			sheet.strip(ribbon,(.021+.043*strength)*(1. if lane==0 else .68),
				[Color("#963f30e6"),Color("#dda15ccc"),Color("#ffedbcd9")][lane],0.,true)
		# Separate world-space streams leave the face and the centre of the island open.
		if ticks>5:
			for j in 4:
				var phase:=fposmod(time*(.85+.30*strength)+j*.257,1.)
				var path:=PackedVector3Array()
				for k in 19:
					var u:=k/18.
					var v:=clampf(phase*.79+u*.21,0.,1.)
					var a:=j*1.63+v*1.92+time*.32
					var r:=(1.-v)*(.52+.94*strength)
					path.append(tip+Vector3(cos(a)*r,(1.-v)*(.10+.35*sin(a))+.11*sin(v*PI),sin(a)*r))
				var tone:=Color("#506c66") if j%2==0 else Color("#f0dfb3")
				tone.a=(.23+.46*strength)*sin(PI*phase)
				sheet.strip(path,.018+.026*strength,tone,4.,true)
	if blink>0:
		var flash:=sin(PI*(8.-blink)/8.)
		for i in 4:
			var a:=.28+i*PI*.5
			var axis:=camera.global_basis.x*cos(a)+camera.global_basis.y*sin(a)
			var end:=tip+axis*(.2+.47*flash)*(1. if i%2==0 else .65)
			sheet.quill(tip,end,Vector3.ZERO,.050*flash,Color("#fff5ce"),0.,true)
		blink-=1
	brush.mesh=sheet.bake()
