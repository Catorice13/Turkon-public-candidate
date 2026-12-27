extends SceneTree
## Record review views separately from the interactive scene. No changes to the camera rules.
const Preview = preload("../preview.gd")
const Tea = preload("../tea.gd")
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
	for v: int in ([3] if "bridge" in args else [0,1,2]):
		scene.dungeon.restart()
		scene._react()
		index = scene.find_room(v)
		if index < 0:
			quit(1)
			return
		prefix = "tea" if v==3 else ("queue" if mall else "dock")+"ABC"[v]
		var f: Preview.Layout = scene.world.sheet.fittings[index]
		var room := scene.world.plan.rooms[index]
		var near := f.center+Vector2(.55,.68)
		if mall and v == 1:
			near = f.center+Vector2(1.68,2.15)
		elif mall and v == 2:
			near = f.center+Vector2(.15,-.52).rotated(-f.axis)
		elif f is Tea:
			near = f.point(-.76,.06)
		var safe := nav.grid.get_point_position(nav.open_cell(near))
		fighter.relocate(World.solid(safe),0)
		scene.actors[0].snap()
		scene.effects.present(1.0/60)
		for fight: bool in [false,true]:
			camera.mix = float(fight)
			camera.fighting = fight
			camera.snap()
			camera.advance(1.0/60)
			scene.actors[0].present(1.0/60,camera.global_basis.z)
			scene._present_place()
			await snap("32" if fight else "13")
		if f is Tea:
			var table := f.props[0]
			fighter.relocate(World.solid(f.point(-Tea.LANDING,f.local(table.at).y)),0)
			scene.actors[0].snap()
			camera.mix = 0
			camera.fighting = false
			camera.snap()
			camera.advance(1.0/60)
			scene.actors[0].present(1.0/60,camera.global_basis.z)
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
	quit()


func snap(label: String,wait := 8) -> void:
	for i in wait:
		await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame.save_png(output.path_join(prefix+"_"+label+".png")) != OK:
		quit(1)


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
	for p in fit.props:
		if p.def.look == &"channel":
			continue
		var half := Vector2(p.def.size.x,p.def.size.z)*.5
		var points := PackedVector2Array()
		for corner: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1),Vector2(-1,-1)]:
			points.append(screen(p.at+(corner*half).rotated(-p.turn)))
		panel.draw_polyline(points,ink,5*s,true)
		if not p is Fragile:
			panel.draw_colored_polygon(points.slice(0,4),Color("19304687"))
		panel.draw_polyline(points,gold if p is Fragile else white,2.5*s,true)
	var title: String = "茶座 A   一水独桥" if fit is Tea else ("排队区 " if mall else "卸货码头 ")+"ABC"[fit.variant]+"   "+NAMES[fit.variant+3*int(mall)]
	panel.draw_rect(Rect2(Vector2(22,22)*s,Vector2(320,88)*s),Color(ink,.94))
	panel.draw_string(font,Vector2(39,59)*s,title,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(24*s),white)
	var detail := "房间 %02d    %d × %d m    %d 处接口" % [index+1,room.bounds.size.x,room.bounds.size.y,room.links.size()]
	panel.draw_string(font,Vector2(39,90)*s,detail,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(17*s),mint)
