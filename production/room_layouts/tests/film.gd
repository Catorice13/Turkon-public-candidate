extends SceneTree
## Record review views separately from the interactive scene. No changes to the camera rules.
const Preview = preload("../preview.gd")
const Tea = preload("../tea.gd")
const Dessert = preload("../dessert.gd")
const Village = preload("../village.gd")
const Strand = preload("../strand.gd")
const Hall = Preview.Hall
const Kit = preload("../../whitebox_room/tests/kit.gd")
const Driver = preload("lanes.gd").Driver
const Frame = preload("res://combat/party_frame.gd")
const World = preload("res://floors/floor_world.gd")
const Plan = preload("res://floors/floor_plan.gd")
const Pilot = preload("../../dungeon_floor/pilot.gd")
const Fragile = preload("../../room_props/fragile.gd")
const Forge = preload("../../mall_room/view/forge.gd")
const NAMES := ["横槽绕行","双列滚台","八字绞盘","错位花池","拱廊分流","冰轨取餐"]
var scene: Preview
var output := ""
var mall := false
var prefix := ""
var panel := Control.new()
var nav: Pilot.Nav
var index := 0
var kit := Kit.new(self)


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	mall = "mall" in args
	for arg in args:
		if arg.begins_with("out="):
			output = arg.trim_prefix("out=")
	if not output.is_absolute_path() or DisplayServer.get_name() == "headless":
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(output)
	scene = load("res://../production/room_layouts/preview.tscn").instantiate()
	scene.live = false
	scene.crossing.least_seconds = 0
	root.add_child(scene)
	scene.set_physics_process(false)
	while scene.crossing.busy or not scene.curtain.opened():
		await process_frame
	scene.hud.hide()
	nav = Pilot.Nav.new(scene.world)
	root.add_child(panel)
	panel.draw.connect(_annotate)
	panel.hide()
	var fighter := scene.dungeon.battle.fighters[0]
	var camera := scene.camera
	var views := [3] if "bridge" in args else [0,1,2]
	if "terrace" in args:
		views = [scene.dungeon.bridge.variant]
	if "dessert" in args:
		views = [Dessert.RING,Dessert.PAIR,Dessert.MOON]
	if "village" in args:
		views = [Village.ALLEY,Village.MILL,Village.FERRY]
	if "strand" in args:
		views = [Strand.SKY,Strand.SPINE,Strand.COVE].filter(func(v): return scene.find_room(v)>=0)
		kit.expect(not views.is_empty(),"expected a rain quay")
	if "halls" in args:
		views = range(Hall.WINDOW,Hall.CINEMA+1)
	for v: int in views:
		scene.dungeon.restart()
		scene._react()
		index = scene.find_room(v)
		if index < 0:
			quit(1)
			return
		if v>=Hall.WINDOW:
			prefix = "mall"+"ABCDEF"[v-Hall.WINDOW]
		elif v>=Strand.SKY:
			prefix = "strand"+"ABC"[v-Strand.SKY]
		elif v>=Village.ALLEY:
			prefix = "street"+"ABC"[v-Village.ALLEY]
		elif v>=Dessert.RING:
			prefix = "sweet"+"ABC"[v-Dessert.RING]
		else:
			prefix = ["tea","walk","isles"][v-3] if v>=3 else ("queue" if mall else "dock")+"ABC"[v]
		var f: Preview.Layout = scene.world.sheet.fittings[index]
		if (f is Dessert or f is Village or f is Strand or f is Hall) and "reel" in args:
			await _reel(f)
			continue
		var room := scene.world.plan.rooms[index]
		var near := f.center+Vector2(.55,.68)
		if f is Hall:
			near = f.point([Vector2(-1.89,.76),Vector2(-.95,.21),Vector2(0,1.42),
				Vector2(-.95,-.96),Vector2(-1.06,.62),Vector2(.48,.65)][v-Hall.WINDOW])
		elif f is Village or f is Strand:
			near = f.center
		elif f is Dessert:
			near = f.point([Vector2(1.58,3.49),Vector2(0,1),Vector2(0,1.55)][v-Dessert.RING])
		elif mall and v == 1:
			near = f.center+Vector2(1.68,2.15)
		elif mall and v == 2:
			near = f.center+Vector2(.15,-.52).rotated(-f.axis)
		elif f is Preview.Terrace:
			near = f.center
		elif f is Tea:
			near = f.point(-.76,.06)
		var safe := nav.grid.get_point_position(nav.open_cell(near))
		fighter.relocate(World.solid(safe),0)
		scene.actors[0].snap()
		scene.effects.present(1.0/60)
		for fight: bool in [false,true]:
			if fight and v==Dessert.RING:
				fighter.relocate(World.solid(f.point(Vector2(3.68,1.25))),0)
				scene.actors[0].snap()
			camera.mix = float(fight)
			camera.fighting = fight
			camera.snap()
			camera.advance(1.0/60)
			scene.actors[0].present(1.0/60,camera.global_basis.z)
			scene._present_place()
			await snap("32" if fight else "13")
		if f is Preview.Terrace or f is Dessert or f is Village or f is Strand or f is Hall:
			await silhouette()
		if f is Hall:
			var rear: Vector2 = f.point([Vector2(-.91,-4.74),Vector2(0,-4.66),Vector2(0,-6.44),
				Vector2(0,-5.27),Vector2(-2.46,-4.89),Vector2(0,-7.36)][v-Hall.WINDOW])
			fighter.relocate(World.solid(nav.grid.get_point_position(nav.open_cell(rear))),0)
			scene.actors[0].snap()
			camera.snap()
			camera.advance(1.0/60)
			scene.actors[0].present(1.0/60,camera.global_basis.z)
			for i in 20:
				scene._present_place()
			await snap("rear")
		if f is Strand:
			var bank: Vector2 = f.point([Vector2(3.51,-1.35),Vector2(0,3.4),Vector2(4.5,-2.45)][v-Strand.SKY])
			fighter.relocate(World.solid(nav.grid.get_point_position(nav.open_cell(bank))),0)
			scene.actors[0].snap()
			camera.mix = 0
			camera.fighting = false
			camera.snap()
			camera.advance(1.0/60)
			scene.actors[0].present(1.0/60,camera.global_basis.z)
			scene._present_place()
			await snap("bank")
		if f is Village:
			var x := 2.47 if f.axis==0 else -2.47
			if v==Village.MILL:
				x = .72 if f.axis==0 else -3.18
			elif v==Village.FERRY:
				x = .24
			var quay: Vector2 = f.point(x,1.43-Village.DEPTH[v-Village.ALLEY])
			for label: String in ["bank","shore","rear"]:
				var stand := quay
				if label=="rear":
					stand = f.props[0].at+Vector2.UP.rotated(-f.props[0].turn)*1.211
				elif label=="shore" and v==Village.FERRY:
					stand = f.point(-.32,-4.56)
				fighter.relocate(World.solid(stand),0)
				scene.actors[0].snap()
				camera.fighting = label!="bank"
				camera.mix = float(camera.fighting)
				camera.snap()
				camera.advance(1.0/60)
				scene.actors[0].present(1.0/60,camera.global_basis.z)
				for i in 20:
					scene._present_place()
				await snap(label)
			for p in f.props:
				if p.def.look in [&"draw_well",&"winnow"]:
					var station := p.at+Vector2.DOWN.rotated(-p.turn)*2.41
					fighter.relocate(World.solid(station),0)
					scene.actors[0].snap()
					camera.snap()
					camera.advance(1.0/60)
					scene.actors[0].present(1.0/60,camera.global_basis.z)
					for i in 20:
						scene._present_place()
					await snap("yard")
		if f is Dessert:
			var rear: Vector2 = f.point([Vector2(0,-3.58),Vector2(-2.93,-5.54),Vector2(0,-4.84)][v-Dessert.RING])
			fighter.relocate(World.solid(rear),0)
			scene.actors[0].snap()
			camera.snap()
			camera.advance(1.0/60)
			scene.actors[0].present(1.0/60,camera.global_basis.z)
			for i in 20:
				scene._present_place()
			await snap("rear")
		if f is Tea:
			var table := f.props[0]
			var stand: Vector2 = f.point(-Tea.LANDING,f.local(table.at).y)
			if f is Preview.Terrace:
				stand = f.point(-5.82,f.local(table.at).y) if v==4 else f.point(.3,-4.71)
			fighter.relocate(World.solid(stand),0)
			scene.actors[0].snap()
			camera.mix = 0
			camera.fighting = false
			camera.snap()
			camera.advance(1.0/60)
			scene.actors[0].present(1.0/60,camera.global_basis.z)
			scene._present_place()
			if f is Preview.Terrace:
				for i in 20:
					scene._present_place()
			await snap("table")
		camera.keep_aspect = Camera3D.KEEP_HEIGHT
		camera.size = room.bounds.size.y+11
		camera.height = camera.size
		var basis := Basis(Vector3.RIGHT,deg_to_rad(-75))
		var mid := World.solid(room.center())+Vector3.FORWARD*1.3
		camera.global_transform = Transform3D(basis,mid+basis.z*50)
		scene._present_place()
		if mall:
			scene.scenery._backdrop.hide()
		await snap("wide")
		panel.show()
		panel.queue_redraw()
		await snap("plan")
		panel.hide()
		if mall:
			scene.scenery._backdrop.show()
		if "action" in args:
			fighter.relocate(World.solid(f.center),0)
			scene.actors[0].snap()
			camera.snap()
			camera.fighting = false
			camera.mix = 0
			scene.pilots.assign([Pilot.new()])
			for t in 300:
				await physics_frame
				scene.advance()
				if t == 60:
					print("BEGIN ",prefix," ",Engine.get_frames_drawn())
				if t == 113:
					await snap("combat",1)
			print("END ",prefix," ",Engine.get_frames_drawn())
	scene.dungeon.restart()
	scene._react()
	for i in 8:
		await process_frame
	scene.queue_free()
	await process_frame
	await process_frame
	quit(int(kit.failures>0))


func _reel(fit: Preview.Layout) -> void:
	var hero := scene.dungeon.battle.fighters[0]
	var driver := Driver.new()
	var route: Array[Vector2] = []
	match fit.variant:
		Hall.WINDOW:
			route.assign([Vector2(4.37,-.34),Vector2(-4.35,-.34),Vector2(-4.35,1.41),Vector2(-.31,1.41)])
		Hall.TRAIN:
			route.assign([Vector2(-5.12,-2.78),Vector2(-5.12,-.26),Vector2(5.16,-.26),Vector2(5.16,-2.01)])
		Hall.NOOK:
			route.assign([Vector2(-3.09,.35),Vector2(-2.48,-2.36),Vector2(2.46,-2.36),
				Vector2(2.66,.38),Vector2(-.25,1.26)])
		Hall.MOON:
			route.assign([Vector2(-4.32,-.61),Vector2(3.11,-.61),Vector2(-.41,3.17)])
		Hall.TEA:
			route.assign([Vector2(4.15,-1.6),Vector2(-4.15,1.6),Vector2(.04,.01)])
		Hall.CINEMA:
			for k in 13:
				route.append(Hall.HUB+Vector2.DOWN.rotated(.851-k*.14)*(Hall.RADIUS+1.327))
			route.append(Vector2(.52,.076))
		Dessert.RING:
			for k in 15:
				route.append(Vector2.DOWN.rotated(-k*PI/14)*4.03)
		Dessert.PAIR:
			route.assign([Vector2(0,5.2),Vector2(0,-5.2),Vector2(2.96,-5.2)])
		Dessert.MOON:
			route.assign([Vector2(-5.68,1.19),Vector2(-5.45,3.85),Vector2(-2.44,3.85),
				Vector2(-1.79,.64),Vector2(1.63,-.14)])
		Village.ALLEY:
			route.assign([Vector2(2.62,-4.69),Vector2(0,-4.63),Vector2(0,3.24),Vector2(-3.83,3.24)])
		Village.MILL:
			route.assign([Vector2(.12,-5.29),Vector2(3.67,-4.83),Vector2(3.67,-.55),
				Vector2(-1.32,-.55),Vector2(-1.32,1.43)])
		Village.FERRY:
			route.assign([Vector2(-3.73,-4.74),Vector2(2.78,-4.74),Vector2(2.78,.04),Vector2(-1.92,.04)])
		Strand.SKY:
			route.assign([Vector2(-3.73,-2.33),Vector2(2.68,2.23),Vector2(3.17,-1.98),Vector2(.4,-.56)])
		Strand.SPINE:
			route.assign([Vector2(0,5.96),Vector2(0,-5.14),Vector2(3.83,-5.14)])
		Strand.COVE:
			for k in 14:
				route.append(Vector2(0,-Strand.RADIUS-2)+Vector2.DOWN.rotated(.96-k*.15)*7.34)
	for i in route.size():
		route[i] = fit.center+route[i].rotated(-fit.axis) if fit is Village else fit.point(route[i])
	for fight: bool in [false,true]:
		scene.dungeon.restart()
		scene._react()
		scene.pilots.assign([driver])
		if not fight:
			var arena: Kit.Session.BattleRoom = scene.world.battle_rooms[index]
			arena.phase = arena.Phase.CLEARED
		var start: Vector2 = fit.center if fight else route.pop_front()
		hero.relocate(World.solid(start),0)
		scene.actors[0].snap()
		scene.camera.mix = 0
		scene.camera.fighting = false
		scene.camera.snap()
		var hit := false
		for t in range(-20,330):
			await physics_frame
			if t==0:
				print("TAKE ",prefix," ",int(fight)," ",Engine.get_frames_drawn())
			driver.command = kit.frame()
			if fight and t==0:
				scene.pilots.assign([Pilot.new()])
			elif not fight and t>=16 and not route.is_empty():
				var delta := World.solid(route[0])-hero.global_position
				if delta.length()<.19:
					route.pop_front()
				driver.command = kit.frame(delta*6)
			scene.advance()
			hit = hit or scene.dungeon.battle.events.any(func(e): return e.kind==&"hit")
		kit.expect(hit if fight else route.is_empty(),prefix+(" combat hit" if fight else " walk remaining "+str(route)))


func snap(label: String,wait := 8) -> void:
	for i in wait:
		await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame.save_png(output.path_join(prefix+"_"+label+".png")) != OK:
		quit(1)


func silhouette() -> void:
	var camera := scene.camera
	var mask := camera.cull_mask
	var sky := camera.environment
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color.WHITE
	camera.cull_mask = 1<<18
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color.BLACK
	var restore := {}
	var village := scene.world.sheet.fittings[index] is Village
	var hall := scene.world.sheet.fittings[index] is Hall
	for node in scene.scenery.pieces[index].get_children():
		if not node is MeshInstance3D:
			continue
		if village and not node.name.begins_with("Street_"):
			continue
		if node.name in ["RainStone","DryRidge","Footfall"]:
			continue
		if (node.name.begins_with("Hall_" if hall else "DessertCounter") if mall else node.material_override!=scene.scenery._stone):
			restore[node] = [node.layers,node.material_override]
			node.layers = camera.cull_mask
			node.material_override = ink
	await snap("silhouette")
	for node in restore:
		node.layers = restore[node][0]
		node.material_override = restore[node][1]
	camera.cull_mask = mask
	camera.environment = sky


func screen(point: Vector2) -> Vector2:
	return scene.camera.unproject_position(World.solid(point))


func _annotate() -> void:
	var plan := scene.world.plan
	var room := plan.rooms[index]
	var fit: Preview.Layout = scene.world.sheet.fittings[index]
	var ink := Color("153438")
	var mint := Color("67ffcc")
	var gold := Color("ffc551")
	var white := Color("f7fcff")
	var s := root.get_visible_rect().size.y/720.0
	var font := Forge.font()
	if fit is Preview.Terrace and fit.variant==Preview.Terrace.ISLES:
		var bypass := PackedVector2Array()
		for v: Vector2 in [Vector2(-6.65,-3.25),Vector2(-6.65,3.25),Vector2(1.78,3.25),
			Vector2(1.78,5.65),Vector2(6.65,5.65),Vector2(6.65,-3.25)]:
			bypass.append(screen(fit.point(v.x,v.y)))
		panel.draw_polyline(bypass,Color(ink,.82),5*s,true)
		panel.draw_polyline(bypass,Color("f0ece1"),2*s,true)
	for k in room.links:
		var link := plan.links[k]
		var door := link.door(index)
		var color := mint if link.way == Plan.Way.OPEN else Color("9bc6ff")
		var trail := PackedVector2Array([screen(door[0])])
		for point in nav.path(door[0]+door[1]*1.5,fit.center):
			trail.append(screen(point))
		panel.draw_polyline(trail,Color(ink,.8),5*s,true)
		panel.draw_polyline(trail,color,2*s,true)
		var h := door[1].orthogonal()*plan.door_width*.5
		var a := screen(door[0]+h)
		var b := screen(door[0]-h)
		panel.draw_line(a,b,ink,11*s,true)
		panel.draw_line(a,b,color,6*s,true)
		var mid := screen(door[0]-door[1]*1.05)
		var text := str(link.other(index)+1)
		if link.way == Plan.Way.SECRET:
			text = "暗"
		elif link.way == Plan.Way.ONE_WAY:
			text = "出" if index == link.a else "入"
		panel.draw_circle(mid,15*s,ink,true,-1,true)
		panel.draw_string(font,mid+Vector2(-15,6)*s,text,HORIZONTAL_ALIGNMENT_CENTER,30*s,roundi(16*s),white)
	if fit is Hall and fit.variant==Hall.CINEMA:
		var fan := PackedVector2Array([screen(fit.point(Hall.HUB))])
		for j in Hall.SLICES+1:
			fan.append(screen(fit.point(Hall.HUB+Vector2.DOWN.rotated(-Hall.angle(j))*Hall.RADIUS)))
		panel.draw_colored_polygon(fan,Color("19304687"))
		fan.append(fan[0])
		panel.draw_polyline(fan,ink,5*s,true)
		panel.draw_polyline(fan,white,2.5*s,true)
	for p in fit.props:
		if p.def.look in [&"channel",&"patisserie",&"auditorium"]:
			continue
		var half := Vector2(p.def.size.x,p.def.size.z)*.5
		var points := PackedVector2Array()
		for corner: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1),Vector2(-1,-1)]:
			points.append(screen(p.at+(corner*half).rotated(-p.turn)))
		panel.draw_polyline(points,ink,5*s,true)
		if not p is Fragile:
			panel.draw_colored_polygon(points.slice(0,4),Color("19304687"))
		panel.draw_polyline(points,gold if p is Fragile else white,2.5*s,true)
	var title: String
	if fit is Hall:
		title = fit.title()
	elif fit is Strand:
		title = "空石埠 "+"ABC"[fit.variant-Strand.SKY]+"   "+Strand.NAMES[fit.variant-Strand.SKY]
	elif fit is Village:
		title = "早点街 "+"ABC"[fit.variant-Village.ALLEY]+"   "+Village.NAMES[fit.variant-Village.ALLEY]
	elif fit is Dessert:
		title = "甜品岛 "+"ABC"[fit.variant-Dessert.RING]+"   "+Dessert.NAMES[fit.variant-Dessert.RING]
	elif fit is Tea:
		title = "茶座 "+"ABC"[fit.variant-3]+"   "+Tea.NAMES[fit.variant-3]
	else:
		title = ("排队区 " if mall else "卸货码头 ")+"ABC"[fit.variant]+"   "+NAMES[fit.variant+3*int(mall)]
	panel.draw_rect(Rect2(Vector2(22,22)*s,Vector2(320,88)*s),Color(ink,.94))
	panel.draw_string(font,Vector2(39,59)*s,title,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(24*s),white)
	var detail := "房间 %02d    %d × %d m    %d 处接口" % [index+1,room.bounds.size.x,room.bounds.size.y,room.links.size()]
	panel.draw_string(font,Vector2(39,90)*s,detail,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(17*s),mint)
