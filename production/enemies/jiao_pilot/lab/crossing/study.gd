extends "res://market/battle.gd"
## Isolated override of the market trial: movement, dash, both original
## waves and the combat resolver continue to run in the parent.

const Route = preload("route.gd")
var islands: Route
var layout_seed := 28
var from_west := false
var on_path := false
var side_started: bool:
	get: return visited.has("arena")
var side_cleared := false
var rest_visited: bool:
	get: return visited.has("rest")
var gift_taken := false
var gate_stop: StaticBody3D
var latch: Node3D
var camera_weight := 0.
var show_debug := false
var current_room := "market"
var visited := {"market":true}
var chart


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--from-west": from_west = true
		if arg.begins_with("--layout="): layout_seed = int(arg.trim_prefix("--layout="))
	if get_tree().has_meta("island_seed"): layout_seed = get_tree().get_meta("island_seed")
	super()
	for child in get_children():
		if child.get_script() == preload("res://market/entry_menu.gd"):
			child.queue_free()
	camera_hint.get_parent().hide()
	low_pitch_degrees = DEFAULT_LOW_PITCH_DEGREES
	islands = Route.new()
	add_child(islands)
	islands.build(quay,layout_seed)
	chart = preload("chart.gd").new()
	add_child(chart)
	chart.setup(islands.battle_side)
	var barriers := Node3D.new()
	islands.add_child(barriers)
	for x in [-1.42,1.42]:
		block(barriers,Vector3(x,1.,0.),Vector3(.48,2.,.49))
	block(barriers,Vector3(0.,.83,-.1),Vector3(2.65,1.66,.18))
	gate_stop = barriers.get_child(-1)
	for island in [islands.middle,islands.ends[-1],islands.ends[1]]:
		for part in island.pieces:
			var point: Vector3 = island.berth+part.at
			var key: String = part.item.name
			if key.begins_with("Willow"):
				block(barriers,point+Vector3.UP*.76,Vector3(.74,1.52,.74))
			if key.begins_with("Reef"):
				block(barriers,point+Vector3.UP*.42,Vector3(1.82,.84,1.09))
			if key == "Frame":
				for x in [-1.42,1.42]:
					for z in [0.,-1.16]:
						block(barriers,point+Vector3(x,.8,z),Vector3(.41,1.6,.41))
			if key in ["Cart","Steam","Soy"]:
				block(barriers,point+Vector3.UP*.62,Vector3(2.81,1.24,1.51),part.yaw)
	if not from_west:
		# Preview starts on an already empty quay. No artificial kills or drops.
		for actor in targets:
			actor.hide()
			actor.collision_layer = 0
			actor.collision_mask = 0
			for solid in actor.find_children("*","StaticBody3D",true,false):
				solid.collision_layer = 0
		targets.clear()
		for pickup in pickups: pickup.anchor.queue_free()
		pickups.clear()
		hero.position = islands.to_global(Vector3(0.,0.,4.35))
		followed_position = hero.position
		rig.last_pos = Vector3.INF
		result = "cleared"
		wave = 2
		facing = quay.fwd
		unlock()
		camera_weight = 1.
	update_room_hud()
	camera_step()


func build_colliders() -> void:
	var entry: Array = quay.layout.Gate
	quay.layout.erase("Gate")
	super()
	quay.layout.Gate = entry


func unlock() -> void:
	gate_stop.collision_layer = 0
	islands.opened = true


func reach_clear(death: Dictionary) -> void:
	super(death)
	if result != "cleared": return
	if side_started:
		side_cleared = true
		latch.hide()
	else:
		unlock()


func hero_destination(point: Vector3) -> Vector3:
	if not islands or not islands.opened: return super(point)
	var p: Vector3 = islands.to_local(point)
	if on_path or (p.z < 1.38 and absf(p.x) <= .99):
		return islands.to_global(islands.constrain(p,side_started and not side_cleared))
	return super(point)


func project_ground(point: Vector3, margin: float) -> Vector3:
	if islands and side_started and not side_cleared:
		return islands.to_global(islands.clamp_end(islands.to_local(point),islands.battle_side,margin+.12))
	return super(point,margin)


func after_hero_motion() -> void:
	super()
	if not islands or not islands.opened: return
	var p := islands.to_local(hero.position)
	if p.z < .5 and absf(p.x) < 1.07: on_path = true
	if p.z > 1.28: on_path = false
	if not on_path:
		visit("market")
		return
	if -p.z >= Route.SHORE and absf(p.x) < Route.JETTY and visit("fork"):
		sound("page",-21.,.86)
	var x := p.x*float(islands.battle_side)
	if x < -Route.SIDE+Route.WIDTH-.54 and visit("rest"):
		var counter: Vector3 = islands.ends[-islands.battle_side].berth
		if inventory.has("milk_ray"):
			make_pickup("tomato","西红柿",islands.to_global(counter),TOMATO.instantiate())
		else:
			make_pickup("quay_gift","歇脚礼",islands.to_global(counter),breakfast())
		sound("page",-18.,1.34)
	if x >= Route.SIDE-Route.WIDTH+.63 and visit("arena"):
		result = "battle"
		var centre: Vector3 = islands.ends[islands.battle_side].berth
		spawn_enemy("QuayBao",true,islands.to_global(centre+Vector3(.46,0.,.83)),layout_seed+21)
		add_resident("JiaoShore",islands.to_global(centre+Vector3(1.58*islands.battle_side,0.,-1.13)))
		apply_readability()
		log_event("room_entered",{"room":"quay_shore","enemies":2,"action":0,"strike":0,"weapon":""})
		latch = Node3D.new()
		islands.add_child(latch)
		latch.position = Vector3((Route.SIDE-Route.WIDTH)*islands.battle_side,0.,-Route.FORK)
		latch.rotation.y = PI*.5
		latch.scale.x = .43
		islands.kit.furnish(latch,"Railing")
		sound("page",-17.,.73)


func visit(key: String) -> bool:
	if key == current_room: return false
	var first := not visited.has(key)
	current_room = key
	visited[key] = true
	chart.mark(key,visited)
	return first


func try_interact() -> void:
	var nearby := nearest_pickup()
	if nearby.get("id") not in ["quay_gift","tomato"]:
		super()
		return
	if gift_taken: return
	if nearby.id == "tomato":
		super()
		if nearby.anchor.visible: return
	else:
		nearby.anchor.hide()
		equip_set()
	gift_taken = true
	log_event("quay_gift_taken",{"action":0,"strike":0,"weapon":"","parent":0})
	sound("page",-17.,1.18)


func _physics_process(dt: float) -> void:
	super(dt)
	if not islands: return
	var p := islands.to_local(hero.position)
	# Movement parallel to the coast is not an approach to the next island.
	if not on_path: p.z = absf(p.z)
	islands.advance(p)


func camera_step() -> void:
	var dt := camera_delta
	super()
	if not islands or not islands.opened: return
	var p := islands.to_local(followed_position)
	var near := 1. - smoothstep(4.3,8.7,p.length())
	var target := 1. if on_path else near
	camera_weight = lerpf(camera_weight,target,1.-exp(-dt*6.))
	if camera_weight < .001: return
	var q := smoothstep(0.,1.,camera_weight)
	var crossing := smoothstep(4.2,-.6,p.z) * (1.-smoothstep(7.,14.4,-p.z))
	var fork := smoothstep(8.4,15.4,-p.z)
	var branch := smoothstep(1.,7.,absf(p.x))*(1.-smoothstep(10.,17.6,absf(p.x)))
	var shore := smoothstep(11.,17.,absf(p.x))*fork
	var pitch := deg_to_rad(13.+crossing*4.6+fork*16.+shore*3.)
	var look := Vector3(.38,1.85,-4.6).lerp(Vector3(0.,2.04,-7.4),crossing)
	look = look.lerp(Vector3(signf(p.x)*branch*2.8,.93,-.71),fork)
	var focus := followed_position + islands.basis*look
	var offset := -quay.fwd as Vector3
	var eye := focus+(offset*cos(pitch)+Vector3.UP*sin(pitch))*38.
	var desired := Transform3D(Basis.IDENTITY,eye).looking_at(focus)
	camera.transform = camera.transform.interpolate_with(desired,q)
	var height := lerpf(8.9,11.45,crossing)
	height = lerpf(height,12.4-3.25*shore,fork)
	camera.size = lerpf(camera.size,height,q)
	quay.update_layers(focus)


func update_room_hud() -> void:
	super()
	if not islands: return
	room_state_label.get_parent().get_parent().visible = result in ["battle","failed","approach"] or show_debug
	if side_started and result == "battle":
		room_state_label.text = "潮坪　%d / 2\n木叶 %d" % [defeated-(TOTAL if from_west else 0),player_hp]
	elif result == "cleared":
		var p := islands.to_local(hero.position)
		var title := "港雾早市"
		if on_path:
			title = "望潮亭" if -p.z >= Route.SHORE else "接云桥"
			if p.x*islands.battle_side > 12.6: title = "潮坪"
			if p.x*islands.battle_side < -12.6: title = "歇脚处"
		room_state_label.text = "%s　木叶 %d\n布局 %d" % [title,player_hp,layout_seed]
		var pickup := nearest_pickup()
		if pickup.get("id") in ["quay_gift","tomato"]:
			room_state_label.get_parent().get_parent().show()
			room_state_label.text = "F　取"+str(pickup.caption)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				get_tree().quit()
				return
			KEY_N:
				get_tree().set_meta("island_seed",layout_seed+1)
				get_tree().reload_current_scene()
				return
			KEY_F2:
				show_debug = not show_debug
				return
			KEY_F1:
				chart.visible = not chart.visible
				return
	super(event)
