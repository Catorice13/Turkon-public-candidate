extends Node3D

const AZ = deg_to_rad(42.)
const EL = deg_to_rad(32.)
const HOME = Vector3(-16.1,0,0)
const SITES = [HOME, Vector3(-10,0,-1),Vector3(-6.2,0,-4.5),Vector3.ZERO,
	Vector3(6.1,0,-4.04),Vector3(9,0,2.17),Vector3(-2.,0,4.),Vector3(-2.5,0,-4.6)]
const TITLES = ["bridge","arrival","steamer","middle","ferry","east","cart","gate"]
const TOUR = [HOME,Vector3(-10,0,0),Vector3(-6.41,0,-4.73),Vector3(-2.71,0,-5.3),
	Vector3(.4,0,.9),Vector3(6.24,0,-4.08),Vector3(8.94,0,-5.07),Vector3(9.23,0,3.83)]
const PAUSES = [.6,.56,1.05,.55,.4,1.32,.44,0.]
const LOCALS = {"Bao":Vector3(-8.4,0,-3.86),"Jiao":Vector3(-5.3,0,-1.7),
	"Stick":Vector3(3.8,0,-4.21),"Soy":Vector3(7.46,0,-.55),"Milk":Vector3(7.82,0,4.52)}
const LABELS = {"Steam":"蒸笼 · 肉包与水饺","Fry":"沥架 · 油条","Soy":"豆浆桶 · 豆浆","Milk":"奶瓶车 · 鲜奶"}
const ROOT_TEXTURE = preload("ao.png")
var scenery_path: String = ROOT_TEXTURE.resource_path.get_base_dir() + "/"
var layout:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(scenery_path+"layout.json"))
var trees:Array = JSON.parse_string(FileAccess.get_file_as_string(scenery_path+"trees.json"))
var outline:=PackedVector2Array()
var paper:=CanvasLayer.new()
var mist:Array[MeshInstance3D]=[]
var sky_offsets:Array[Vector2]=[]
var sky_sizes:Array[Vector2]=[]
var parallax:Array[Vector2]=[]
var cargo:Array=JSON.parse_string(FileAccess.get_file_as_string(scenery_path+"cargo.json"))
var cam: Camera3D
var actor: Node3D
var residents: Node3D
var scenery_only := false
var stage := preload("EN_DawnQuay.glb").instantiate()
var stone := ShaderMaterial.new()
var fwd := Vector3(sin(AZ),0,-cos(AZ))
var backdrop : Array[MeshInstance3D] = []
var puffs : Array[MeshInstance3D] = []
var sockets := {}
var labels := Node3D.new()
var elapsed := 0.
var wide := false
var closeup := false
var lookout := false
var frame := 0
var mode := ""
var randomizer := RandomNumberGenerator.new()
var out := ProjectSettings.globalize_path("res://../review/")

func card(parent: Node3D, at: Vector3, size: Vector2, image: String, alpha:=true) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = size
	obj.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.texture_repeat=false
	mat.albedo_texture = load(scenery_path+image)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha: mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	obj.material_override = mat
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj.position = at
	parent.add_child(obj)
	return obj

func contact(parent: Node3D, at: Vector3, size: Vector2):
	var shade := card(parent,at+Vector3.UP*.009,size,"ao.png")
	shade.rotation.x = -PI*.5
	shade.material_override.albedo_color = Color("142d39ff")
	var penumbra=card(parent,at+Vector3(.19,.006,.09),size*1.64,"ao.png")
	penumbra.rotation.x=-PI*.5
	penumbra.material_override.albedo_color=Color("354f5ebb")

func sky(image:String, extent:Vector2, offset:Vector2, speed:Vector2, opacity:float):
	var q=card(self,Vector3.ZERO,Vector2.ONE,image,opacity<1.)
	q.material_override.render_priority=-95+backdrop.size()
	q.material_override.albedo_color.a=opacity
	backdrop.append(q)
	sky_sizes.append(extent)
	sky_offsets.append(offset)
	parallax.append(speed)

func atmosphere():
	sky("pass_sky.png",Vector2(22,12.375),Vector2.ZERO,Vector2(.023,.015),1.)
	sky("pass_range_0.png",Vector2(30,10),Vector2(-.63,1.2),Vector2(.063,.041),.63)
	sky("pass_range_1.png",Vector2(27,9),Vector2(.42,.96),Vector2(.128,.066),.62)
	sky("harbour.png",Vector2(26,4.74),Vector2(.25,3.18),Vector2(.154,.059),.85)
	sky("vapour.png",Vector2(23,4.2),Vector2(.1,2.35),Vector2(.22,.084),.94)
	sky("sail.png",Vector2(1.24,.696),Vector2(2.96,3.57),Vector2(.248,.107),.46)
	for i in 17:
		var cloud=card(self,Vector3.ZERO,Vector2(randomizer.randf_range(7.,13.),randomizer.randf_range(1.9,3.62)),"vapour.png")
		var place=Vector3(-13.41,-2.83,-6.9+i*2.4) if i<7 else Vector3(-11.7+(i-7)*3.66,-2.16,9.17)
		if i in [4,5,6]:place=Vector3(-12.+(i-4)*6.,-.83,-12.1)
		if i>=15:
			place=Vector3(2.9+(i-15)*4.6,-.57,-11.48)
			cloud.mesh.size=Vector2(5.3,1.59)
		cloud.position=place
		cloud.set_meta("rest",place)
		cloud.material_override.render_priority=-3
		cloud.material_override.albedo_color.a=.59 if i<15 else .42
		mist.append(cloud)
	var screen:=ColorRect.new()
	paper.layer=0
	add_child(paper)
	paper.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var paint:=ShaderMaterial.new()
	paint.shader=preload("paper.gdshader")
	screen.material=paint

func build_quay():
	add_child(stage)
	stone.shader=preload("stone.gdshader")
	stone.set_shader_parameter("paving",preload("quay.png"))
	stone.set_shader_parameter("puddles",preload("wet.png"))
	for pt in JSON.parse_string(FileAccess.get_file_as_string(scenery_path+"outline.json")):
		outline.append(Vector2(pt[0],pt[1]))
	var brushes=[]
	for i in 4:
		var brush:=ShaderMaterial.new()
		brush.shader=preload("brush.gdshader")
		brush.set_shader_parameter("family",i)
		brushes.append(brush)
	var far=["LowerLane","FarLanding","Bank"]
	for mesh:MeshInstance3D in stage.find_children("*","MeshInstance3D",true,false):
		var part=mesh.name.get_slice("_",2)
		var family=1 if part in ["Bridge","Docks","Pier"] else 2 if part=="Grove" else 3 if part=="Gate" else 0
		mesh.material_override=stone if part=="Paving" else brushes[family]
		if part in far:
			var lane=ShaderMaterial.new()
			lane.shader=preload("distance.gdshader")
			lane.set_shader_parameter("layer",far.find(part))
			lane.set_shader_parameter("cliff_ink",preload("hanging_rock.png"))
			lane.render_priority=-60+far.find(part)
			mesh.material_override=lane
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var font=SystemFont.new()
	font.font_names=["Microsoft YaHei","SimHei"]
	add_child(labels)
	labels.hide()
	for tag in layout:
		var info=layout[tag]
		var base := Node3D.new()
		base.position=Vector3(info[0],0,info[1])
		base.rotation.y=deg_to_rad(info[2])
		base.name=tag
		add_child(base)
		contact(base,Vector3.ZERO,Vector2(info[3]*3,info[4]*3))
		for s in [-1.,1.]:
			contact(base,Vector3((1.42 if tag=="Gate" else info[3]*.77)*s,0,0 if tag=="Gate" else info[4]*.7),Vector2(.74,.69))
		if info[5].is_empty():continue
		var marker:=Marker3D.new()
		marker.name="Spawn_"+tag
		base.add_child(marker)
		marker.position=Vector3(0,0,info[4]+1.18)
		marker.rotation.y=PI
		marker.set_meta("residents",info[5])
		sockets[tag]=marker
		var caption=Label3D.new()
		caption.font=font
		caption.text=LABELS[tag]
		caption.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		caption.pixel_size=.009
		caption.font_size=27
		caption.outline_size=9
		caption.outline_modulate=Color("163a38")
		caption.no_depth_test=true
		labels.add_child(caption)
		caption.position=marker.position.rotated(Vector3.UP,base.rotation.y)+base.position+Vector3.UP*.27
		if tag in ["Steam","Soy"]:
			for j in 5:
				var plume:=card(base,Vector3.ZERO,Vector2(.96,1.06),"steam.png")
				plume.rotation.y=-AZ-base.rotation.y
				plume.material_override.render_priority=4
				puffs.append(plume)
	for site in cargo:
		contact(self,Vector3(site[0],0,site[1]),Vector2(3.44,3.2)*site[2])
	for tree in trees:
		contact(self,Vector3(tree[0],0,tree[1]),Vector2(1.83,1.61))
	for pos in JSON.parse_string(FileAccess.get_file_as_string(scenery_path+"crowns.json")):
		var width=randomizer.randf_range(1.28,2.56)
		var branch=card(self,Vector3(pos[0],pos[1],pos[2]),Vector2(width,width*.79),"leaves%d.png"%randomizer.randi_range(0,2))
		branch.rotation=Vector3(-EL,-AZ,randomizer.randf_range(-.4,.4))
		branch.material_override.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		branch.material_override.cull_mode=BaseMaterial3D.CULL_DISABLED
		branch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	for i in 9:
		var tree=trees[i/3]
		var pos=Vector3(tree[0]+(i%3-1)*.823,3.09+(i%3)*.194,tree[1]-.11)
		if i>=6:pos.x+=.81
		elif i<3:pos+=Vector3(-.36,.59,-.68)
		var willow=card(self,pos,Vector2(1.43,2.91-.3*(i%3)),"willow.png")
		willow.rotation=Vector3(0,-AZ,.115*sin(i))
		willow.material_override.albedo_color=Color("edece0ce")
	for side in 2:
		for i in 24:
			var t=randomizer.randf_range(-7.74,7.74) if side else randomizer.randf_range(-11.79,11.79)
			if side and (abs(t)<1.92 or abs(t)>5.9):continue
			if not side and abs(t)>8.44:continue
			if not side and abs(t+2.4)<1.34:continue
			var h=1.16+.71*sin(t*1.6)+randomizer.randf_range(-.29,.39)
			var at=Vector3(-12.82,-h*.45-.12,t) if side else Vector3(t,-h*.45-.12,8.83)
			var ivy=card(self,at,Vector2(1.42,h),"vine.png")
			ivy.rotation.y=-PI/2 if side else 0.
			ivy.material_override.albedo_color=Color("d9e5db9b")
	atmosphere()

func neighbours():
	residents = Node3D.new()
	add_child(residents)
	var paints:Dictionary={}
	for tag in LOCALS:
		var resident=load(scenery_path+"models/CR_"+tag+".glb").instantiate()
		residents.add_child(resident)
		resident.name=tag
		resident.position=LOCALS[tag]
		resident.rotation.y=-AZ+randomizer.randf_range(-.36,.36)
		for part in resident.find_children("*","MeshInstance3D",true,false):
			var key=part.mesh.surface_get_material(0).resource_name
			if not paints.has(key):
				var m=ShaderMaterial.new()
				m.shader=preload("film.gdshader") if "DoughFilm" in key else preload("wash.gdshader")
				var finish=-1. if "Fried" in key else 0.
				if "Glaze" in key:finish=1.
				if "Glass" in key:finish=2.
				if "Eye" in key or "Ink" in key:finish=3.
				m.set_shader_parameter("finish",finish)
				paints[key]=m
			part.material_override=paints[key]
		contact(resident,Vector3.ZERO,Vector2(1.48,1.17) if tag not in ["Milk","Stick"] else Vector2(.86,.72))

func _ready():
	randomizer.seed=1612
	if scenery_only:
		configure_lighting()
		build_quay()
		return
	for arg in OS.get_cmdline_user_args():
		if arg in ["--stills","--check","--tour"]:mode=arg
	cam = Camera3D.new()
	add_child(cam)
	cam.current=true
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	configure_lighting()
	build_quay()
	neighbours()
	actor = (load(scenery_path+"walker.gd") as GDScript).new()
	add_child(actor)
	actor.position=HOME
	actor.rotation.y=PI*.5
	contact(actor,Vector3.ZERO,Vector2(1.03,.84))
	camera_step()
	if mode=="--check": check()

func configure_lighting():
	cam.environment=Environment.new()
	cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color=Color("d1e1ed")
	cam.environment.ambient_light_energy=.49
	var sun=DirectionalLight3D.new()
	add_child(sun)
	sun.light_color=Color("ffedcf")
	sun.light_energy=.405
	sun.light_cull_mask=1048575
	sun.rotation_degrees=Vector3(-47,-116,0)
	sun.shadow_enabled=true
	sun.shadow_opacity=.68
	sun.shadow_blur=2.24
	sun.directional_shadow_max_distance=65.
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL

func camera_step():
	var focus:=actor.position+Vector3(0,.61,0)+fwd*.96
	if wide: focus=Vector3(-2.7,1.28,.25)
	if lookout:focus=actor.position+Vector3.UP*1.18+fwd*4.25
	cam.size=23.9 if wide else 14.7 if lookout else 5.6 if closeup else 9.15
	cam.position=focus+(-fwd*cos(EL)+Vector3.UP*sin(EL))*38.
	cam.look_at(focus)
	update_layers(focus)

func update_layers(focus: Vector3):
	var right=cam.basis.x
	var up=cam.basis.y
	var k=cam.size/9.15
	var dx=focus.dot(right)
	var dy=focus.dot(fwd)
	var offset=sin(elapsed*.33)*.42
	for i in backdrop.size():
		var q=backdrop[i]
		var drift=sky_offsets[i]-Vector2(dx,dy)*parallax[i]
		if i==4:drift.x+=offset
		if i==5:drift+=Vector2(offset,.025*cos(elapsed*.51))
		q.basis=cam.basis
		q.scale=Vector3(sky_sizes[i].x,sky_sizes[i].y,1.)*k
		q.position=focus-cam.basis.z*(63.-i*3.)+right*drift.x*k+up*drift.y*k
	for i in mist.size():
		var q=mist[i]
		q.basis=cam.basis
		q.position=q.get_meta("rest")+right*(.72*sin(.17*elapsed+i)) + up*.116*cos(.27*elapsed+i)
	stone.set_shader_parameter("phase",elapsed)
	for j in puffs.size():
		var p = puffs[j]
		var a = fposmod(elapsed*.63+j*.2,1.)
		# The front of the countertop is local +Z after glTF conversion.
		# Curl past the front flap before the vapour rises above the awning.
		var drift=smoothstep(0.,.64,a)
		p.position=Vector3((-.34 if j<5 else -.66)-drift*.49+.088*sin(7.*a+j),
			(1.58 if j<5 else 1.76)+a*1.68, .43+.82*drift)
		p.scale=Vector3(.43+a*.92,.5+a*.57,1.)
		p.material_override.albedo_color=Color(1,1,1,sin(a*PI)*(.77 if j<5 else .28))
	for key in labels.get_children():key.pixel_size=.02 if wide else .009

func inside(p:Vector3) -> bool:
	if p.x< -11.66:
		return p.x>=-18.66 and abs(p.z)<1.23
	if abs(p.z)>7.65 or p.x>11.66:return false
	if abs(p.x)>8. and abs(p.z)>4.9:
		for i in outline.size():
			var a=outline[i]
			var b=outline[(i+1)%outline.size()]
			if Geometry2D.get_closest_point_to_segment(Vector2(p.x,p.z),a,b).distance_to(Vector2(p.x,p.z))<.34:return false
		if not Geometry2D.is_point_in_polygon(Vector2(p.x,p.z),outline):return false
	for site in cargo:
		if Vector2(p.x-site[0],p.z-site[1]).length()<site[2]+.29:return false
	for key in layout:
		var d=layout[key]
		var q=(p-Vector3(d[0],0,d[1])).rotated(Vector3.UP,-deg_to_rad(d[2]))
		if abs(q.x)<d[3]+.34 and abs(q.z)<d[4]+.34:return false
	for tree in trees:
		if p.distance_squared_to(Vector3(tree[0],0,tree[1]))<.69*.69:return false
	return true

func walk(step:Vector3):
	for movement in [Vector3(step.x,0,0),Vector3(0,0,step.z)]:
		if inside(actor.position+movement):actor.position+=movement

func _unhandled_key_input(ev):
	if scenery_only or not ev.pressed or ev.echo or not mode.is_empty():return
	match ev.physical_keycode:
		KEY_H:labels.visible=not labels.visible
		KEY_P:paper.visible=not paper.visible
		KEY_B:residents.visible=not residents.visible
		KEY_TAB:
			lookout=false
			wide=not wide
		KEY_9:
			wide=false
			closeup=false
			actor.position=SITES[7]
			lookout=true
		KEY_V:
			wide=false
			lookout=false
			closeup=not closeup
		KEY_R:
			actor.position=HOME
			wide=false
			lookout=false
			closeup=false
		KEY_ESCAPE:get_tree().quit()
		_:
			var index=ev.physical_keycode-KEY_1
			if index>=0 and index<SITES.size():
				actor.position=SITES[index]
				wide=false
				lookout=false
				closeup=false

func tour_position(t:float) -> Vector3:
	for i in range(TOUR.size()-1):
		t-=PAUSES[i]
		if t<=0: return TOUR[i]
		var length:float=TOUR[i].distance_to(TOUR[i+1])
		if t*2.91<length:return TOUR[i].move_toward(TOUR[i+1],t*2.91)
		t-=length/2.91
	return TOUR.back()

func _process(dt):
	if mode=="--check":return
	elapsed+=dt
	if scenery_only:return
	var old=actor.position
	var shot=""
	if mode=="--stills":
		var idx=frame/3
		if idx>=13:
			get_tree().quit()
			return
		wide=idx in [8,9]
		closeup=idx in [10,11]
		lookout=idx==12
		labels.visible=idx==9
		actor.position=SITES[idx] if idx<8 else [SITES[3],SITES[3],SITES[2],Vector3(5.38,0,-4.67),SITES[7]][idx-8]
		actor.rotation.y=PI*.5 if idx<2 else PI-AZ
		old=actor.position
		if frame%3==2:
			shot=TITLES[idx] if idx<8 else ["island","sources","bamboo","wok","lookout"][idx-8]
	elif mode=="--tour":
		actor.position=tour_position(frame/30.)
	else:
		var x=int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A))
		var z=int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))
		walk(Vector3(x,0,z).normalized().rotated(Vector3.UP,-AZ)*minf(dt,.05)*3.24)
	var stride=actor.position-old
	if stride.length()>.0001:actor.rotation.y=lerp_angle(actor.rotation.y,atan2(stride.x,stride.z),1.-exp(-dt*18.))
	actor.pose(dt,stride.length(),0.)
	camera_step()
	frame+=1
	if not shot.is_empty():
		await RenderingServer.frame_post_draw
		var err=get_viewport().get_texture().get_image().save_png(out+shot+".png")
		if err!=OK:get_tree().quit(1)

func check():
	var failures=[]
	var report={}
	for i in 320: walk(Vector3(1,0,-1).normalized().rotated(Vector3.UP,-AZ)*.054)
	report.entry=actor.position.x>0
	for i in 600:
		if not inside(tour_position(i/30.)):
			failures.append("tour frame "+str(i))
			break
	report.tour_end=tour_position(599./30.).is_equal_approx(TOUR.back())
	var approach=get_node("Gate").to_global(Vector3(0,0,1.26))
	for i in 101:
		if not inside(Vector3.ZERO.lerp(approach,i*.01)):
			failures.append("gate approach")
			break
	var n=0
	for x in range(-90,91):
		for z in range(-50,51):
			if not inside(Vector3(x*.1,0,z*.1)):n+=1
	report.middle_blocked=n
	report.spawns={}
	for key in sockets:
		var origin=sockets[key].global_position
		var clear=true
		for i in 16:
			if not inside(origin+Vector3.RIGHT.rotated(Vector3.UP,TAU*i/16.)*.43):clear=false
		if not clear:failures.append(key)
		report.spawns[key]={"position":str(origin),"clear":clear}
	for tag in layout:
		var node=stage.find_child("EN_DawnQuay_"+tag+"_LOD0",true,false)
		if not node or node.position.distance_to(get_node(tag).position)>.001 or inside(node.position):failures.append(tag)
	for p in SITES:
		if not inside(p):failures.append(str(p))
	var floor_mesh=stage.find_child("EN_DawnQuay_Paving_LOD0",true,false)
	report.paving=str(floor_mesh.get_aabb().size)
	var dims=floor_mesh.get_aabb().size
	report.failures=failures
	report.passed=failures.is_empty() and report.entry and report.tour_end and n==0 and sockets.size()==4 and is_equal_approx(dims.x,24.) and is_equal_approx(dims.z,16.)
	var file=FileAccess.open(out+"walk.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	file.close()
	print(JSON.stringify(report))
	get_tree().quit(0 if report.passed else 1)
