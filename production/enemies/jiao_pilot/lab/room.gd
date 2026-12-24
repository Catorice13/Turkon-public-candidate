extends "res://arena.gd"
## The playable first-room slice. Damage facts, not Model nodes, drive the room lifecycle.

const ENEMY = preload("res://enemies/enemy.gd")
const FLYING_FRY = preload("res://enemies/thrown_fry.gd")
const TOMATO = preload("res://shared/ingredients/tomato.glb")
const EGG = preload("res://shared/ingredients/egg.glb")
const BAGUETTE = preload("res://shared/baguette.glb")
const BAG = preload("res://weapon_bag.gd")
const BAG_KEYS := {&"room_inventory":KEY_B,&"room_switch_weapon":KEY_TAB,&"room_drop_weapon":KEY_Q}
const WEAPON_LIMIT := 2
const PASSAGE = preload("res://room_threshold.gd")
const PLAYER_MAX_HP := 100
const FRY_RANGE := 4.15
const FRY_SPEED := .28 # Metres per physics tick.
const START := Vector3(-8.66,0.,PASSAGE.CENTER_Z)
const PICK_RADIUS := 1.07
var player_hp := PLAYER_MAX_HP
var player_invulnerable_until := 0
var result := "approach"
var defeated := 0
var returned_to_corridor := false
var clear_event_id := 0
var inventory := {}
var carried_weapons: Array[String] = ["lab_baguette_1"]
var bag := BAG.new()
var pickups: Array[Dictionary] = []
var airborne: Array[Node3D] = []
var entry_held := false
var room_initialized := false
var hint_text := ""
var hint_until := 0
var room_state_label := Label.new()
var health_fill := ColorRect.new()
var passage := PASSAGE.new()
var verify_case := ""
var verify_output := ""
var verifier: RefCounted
var debug_show := false
var damage_applied := {}

func _ready() -> void:
	super()
	contacts.clear()
	for old in targets:
		old.free()
	targets.clear()
	enemy_hints.clear()
	crusts.clear()
	wall.position = Vector3(4.20,.80,1.5)
	wall.hide()
	wall.collision_layer = 0
	wall.collision_mask = 0
	add_child(passage)
	hero.position = START
	facing = Vector3.RIGHT
	rig.last_pos = Vector3.INF
	food_rng.seed = 1728
	look_rng.seed = 867
	var bao := spawn_residents()
	primary = bao
	bob = bao
	body = bao.get_child(0)
	make_pickup("tomato", "西红柿", START+Vector3(.54,0.,.54), TOMATO.instantiate())
	make_pickup("sauce", "番茄吐司酱", START+Vector3(1.78,0.,-.54), make_sauce_jar())
	put_weapon_on_ground("lab_baguette_2",START+Vector3(2.69,0.,.50))
	for key: StringName in BAG_KEYS:
		if not InputMap.has_action(key):
			InputMap.add_action(key)
			var binding := InputEventKey.new()
			binding.physical_keycode = BAG_KEYS[key]
			InputMap.action_add_event(key,binding)
	build_hud()
	room_initialized = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--verify="):
			verify_case = arg.trim_prefix("--verify=")
		if arg.begins_with("--report="):
			verify_output = arg.trim_prefix("--report=")
	if not verify_case.is_empty():
		verifier = load("res://room_verify.gd").new()
		verifier.setup(self,verify_case,verify_output)
	camera_step()

func spawn_residents() -> CharacterBody3D:
	var bao := spawn_enemy("Bao",true,Vector3(.60,0.,.08),103)
	spawn_enemy("Fries",false,Vector3(2.50,0.,-1.27),147)
	return bao

func spawn_enemy(key: String, bao: bool, point: Vector3, seed_value: int) -> CharacterBody3D:
	var enemy := ENEMY.new()
	enemy.name = key
	enemy.position = point
	add_child(enemy)
	enemy.setup(self,bao,seed_value)
	targets.append(enemy)
	enemy_hints[enemy] = enemy
	crusts[enemy] = []
	return enemy

func targetable(target: Node3D) -> bool:
	return super(target) and (not room_initialized or (result == "battle" and int(target.hp) > 0))

func melee_targets(thrust: bool, heavy: bool) -> Array:
	return super(thrust,heavy).filter(targetable)

func crust_contact(target: CharacterBody3D, axis: Vector3, height := .82) -> Vector3:
	if not room_initialized:
		return super(target,axis,height)
	return target.position - axis * (.47 if target.is_bao else .32) + Vector3.UP * (.50 if target.is_bao else .68)

func apply_recoil_and_notify(_fact: Dictionary, _dir: Vector3, _push: float) -> void:
	# The Damage subscriber applies one impulse per accepted damage fact.
	pass

func on_fact(entry: Dictionary) -> void:
	if entry.get("faction", "player") == "enemy":
		return
	if not room_initialized:
		return
	super(entry)
	if entry.kind == "damage" and entry.has("target") and not damage_applied.has(entry.id):
		var enemy := get_node_or_null(NodePath(str(entry.target))) as CharacterBody3D
		if not targetable(enemy):
			return
		damage_applied[entry.id] = true
		var parent_id := int(entry.get("parent",0))
		var incoming := direction
		if entry.source != "melee":
			incoming = hero.position.direction_to(enemy.position)
			for i in range(events.size()-2,maxi(-1,events.size()-28),-1):
				var hit := events[i]
				if hit.id == parent_id and hit.has("incoming"):
					incoming = Vector3(hit.incoming[0],hit.incoming[1],hit.incoming[2])
					break
		if entry.has("incoming"):
			incoming = Vector3(entry.incoming[0],entry.incoming[1],entry.incoming[2])
		# Food and other unclassified trial attacks default to light.
		var impact_level := int(entry.get("impact_level", Impact.Level.LIGHT))
		if enemy.receive_damage(roundi(entry.amount), incoming, -1 if entry.get("flow_damage",false) else impact_level):
			var death := log_event("enemy_died",{"target":enemy.name,"parent":entry.id,"action":entry.action,"strike":entry.strike,"weapon":entry.weapon})
			defeated += 1
			if defeated == targets.size():
				reach_clear(death)

func reach_clear(death: Dictionary) -> void:
	if result != "battle":
		return
	result = "cleared"
	passage.seal(false)
	for projectile in airborne:
		projectile.queue_free()
	airborne.clear()
	var last_enemy := get_node(NodePath(str(death.target))) as Node3D
	var reward_point := find_reward_ground(last_enemy.position)
	var clear := log_event("room_cleared", {"action":0,"strike":0,"weapon":"","parent":death.id,"defeated":defeated})
	clear_event_id = clear.id
	var reward := log_event("room_reward_spawned", {"action":0,"strike":0,"weapon":"","parent":clear_event_id,
		"item":"egg","position":str(reward_point),"death_position":str(last_enemy.position)})
	make_pickup("egg", "水煮蛋", reward_point, EGG.instantiate(), reward.id)
	sound("page",-15.,1.14)

func find_reward_ground(origin: Vector3) -> Vector3:
	# Search near the final enemy first. A wider search also covers deaths against a wall.
	var angle := Vector3.RIGHT.signed_angle_to(origin.direction_to(hero.position),Vector3.UP) + PI / 3.
	for ring in range(24):
		var distance := .95 + .26 * ring
		for offset in range(20):
			var direction := Vector3.RIGHT.rotated(Vector3.UP, angle + TAU * offset / 20.)
			var point := origin + direction * distance
			if reward_ground_is_clear(point):
				return point
	return Vector3.ZERO # With two enemies and two starters, the rings cannot all be occupied.

func reward_ground_is_clear(point: Vector3, ignore_pickup: Node3D = null) -> bool:
	if point.x < PASSAGE.INSIDE_EDGE + .24 or not point.is_equal_approx(project_ground(point,.53)):
		return false
	if point.distance_to(hero.position) < .68:
		return false
	for target in targets:
		if point.distance_to(target.position) < .78:
			return false
	for pickup in pickups:
		if pickup.anchor != ignore_pickup and pickup.anchor.visible and point.distance_to(pickup.anchor.position) < .60:
			return false
	return true

func enemy_fact(kind: String, owner: Node3D, data: Dictionary) -> Dictionary:
	var fields := {"faction":"enemy","weapon":"","strike":0,"source":str(owner.name),"direct_source":str(owner.name),"original_source":str(owner.name)}
	fields.merge(data,true)
	return log_event(kind,fields)

func enemy_can_see(origin: Vector3) -> bool:
	return segment_wall(origin,hero.position).is_empty()

func segment_wall(from: Vector3, to: Vector3, height := .45) -> Dictionary:
	var ignore: Array[RID] = [hero.get_rid()]
	for target in targets:
		ignore.append(target.get_rid())
	var offset := Vector3.UP * height
	var ray := PhysicsRayQueryParameters3D.create(from + offset, to + offset, 2, ignore)
	return get_world_3d().direct_space_state.intersect_ray(ray)

func fry_endpoint(from: Vector3, axis: Vector3) -> Vector3:
	# Cap at the room edge along the launch ray so projectile, warning, and aim stay collinear.
	var maximum := FRY_RANGE
	var end := from + axis * maximum
	if end.distance_to(project_ground(end,.25)) > .001:
		var low := 0.
		var high := maximum
		for i in 12:
			var middle := (low+high)*.5
			var sample := from + axis * middle
			if sample.distance_to(project_ground(sample,.25)) < .001:
				low = middle
			else:
				high = middle
		end = from + axis * low
	var wall_hit := segment_wall(from,end)
	if not wall_hit.is_empty():
		var stop: Vector3 = wall_hit.position
		stop.y = 0.
		return from + axis * maxf(0.,from.distance_to(stop)-ENEMY.FRY_CONTACT_RADIUS)
	return end

func throw_fry(owner: Node3D, from: Vector3, to: Vector3, axis: Vector3, action_id: int, strike_id: int, radius: float) -> void:
	var projectile := FLYING_FRY.new()
	projectile.hit_radius = radius
	projectile.source = owner
	projectile.origin = from
	projectile.destination = to
	projectile.heading = axis
	projectile.action_id = action_id
	projectile.strike_id = strike_id
	projectile.flight = maxi(1,ceili(from.distance_to(to) / FRY_SPEED))
	projectile.previous = from
	add_child(projectile)
	projectile.advance()
	airborne.append(projectile)
	var launch := enemy_fact("enemy_projectile_spawn", owner,{"action":action_id,"strike":1,"parent":strike_id,"from":str(from),"to":str(to)})
	projectile.set_meta("launch_id", launch.id)

func resolve_landing(owner: Node3D, point: Vector3, radius: float, axis: Vector3, action_id: int, strike_id: int) -> void:
	if hero.position.distance_to(point) <= radius:
		damage_player(owner, axis, 24, action_id, strike_id, "landing")
	else:
		enemy_fact("enemy_miss",owner,{"action":action_id,"strike":1,"parent":strike_id,"attack":"landing"})

func damage_player(owner: Node3D, axis: Vector3, amount: int, action_id: int, parent_id: int, attack: String, provenance: Dictionary = {}) -> void:
	if result != "battle":
		return
	var fields := {"action":action_id,"strike":1,"parent":parent_id,"target":"Traveler","attack":attack}
	fields.merge(provenance)
	if dash_ticks >= 3 or world_tick < player_invulnerable_until:
		enemy_fact("enemy_evaded",owner,fields)
		return
	if attack == "fry": fields.direct_source = "fry_projectile"
	var hit := enemy_fact("hit",owner,fields)
	player_hp = maxi(0,player_hp-amount)
	player_invulnerable_until = world_tick + 26
	fields.merge({"parent":hit.id,"parent_event_id":hit.id,"amount":amount,"hp":player_hp},true)
	var damage := enemy_fact("damage",owner,fields)
	if dash_ticks > 0:
		dash_ticks = 0
	hurt_probe()
	step_hero(axis * (.17 if amount == 24 else .09))
	ink.paint_contact(hit,"heavy" if amount == 24 else "thrust",hero.position + Vector3.UP*.75,axis,.83 if amount == 24 else .48)
	figures.stamp(hero.position+Vector3.UP*1.07,amount,amount == 24,true)
	shake = .052 if amount == 24 else .021
	shake_age = 0
	shake_vector = Vector2(axis.dot(camera.global_basis.x), .46)
	sound("heavy_hit" if amount == 24 else "hit",-15.,.84 if amount == 24 else 1.14)
	if player_hp <= 0:
		result = "failed"
		clear_input()
		for target in targets:
			target.cancel_attack("player_defeated")
		for projectile in airborne:
			projectile.queue_free()
		airborne.clear()
		log_event("room_failed",{"action":0,"strike":0,"weapon":"","parent":damage.id})

func land_puff(owner: Node3D, where: Vector3, axis: Vector3) -> void:
	var wash := enemy_fact("enemy_landed", owner,{"action":owner.attack_id,"strike":0,"position":str(where)})
	ink.paint_contact(wash,"heavy",where + Vector3.UP*.14,axis,.68)
	sound("heavy_hit",-21.,.68)

func update_targets() -> void:
	if not room_initialized:
		super()

func hero_destination(point: Vector3) -> Vector3:
	if point.x > PASSAGE.GATE_X:
		return project_ground(point,.29)
	# Rails and jambs handle lateral movement, including diagonal movement at the seam.
	return Vector3(maxf(point.x,PASSAGE.CORRIDOR_WEST + PASSAGE.HERO_RADIUS),0.,point.z)

func enemy_ground(point: Vector3, margin: float) -> Vector3:
	point = project_ground(point,margin)
	point.x = maxf(point.x,PASSAGE.GATE_X + PASSAGE.GATE_DEPTH * .5 + margin)
	return point

func entry_edge() -> float:
	return PASSAGE.INSIDE_EDGE

func exit_edge() -> float:
	return PASSAGE.OUTSIDE_EDGE

func after_hero_motion() -> void:
	if result == "approach" and hero.position.x >= entry_edge():
		# The full capsule has cleared the slab. Seal before advancing any enemy.
		passage.seal(true)
		result = "battle"
		log_event("room_entered", {"action":0,"strike":0,"weapon":"","room":"first_tasting_room","enemies":targets.size(),"position":str(hero.position),"sauce_slot":sauce_slot})
		sound("page",-20.,.83)
	elif result == "cleared" and not returned_to_corridor and hero.position.x <= exit_edge():
		returned_to_corridor = true
		log_event("room_exited",{"action":0,"strike":0,"weapon":"","parent":clear_event_id,"remaining_hp":player_hp})
	for target in targets:
		target.advance_tick()
	for i in range(airborne.size()-1,-1,-1):
		if i >= airborne.size():
			continue
		var projectile := airborne[i]
		projectile.age += 1
		var point: Vector3 = projectile.advance()
		var closest := Geometry3D.get_closest_point_to_segment(hero.position, projectile.previous, point)
		if hero.position.distance_to(closest) <= projectile.hit_radius:
			airborne.remove_at(i)
			damage_player(projectile.source,projectile.heading,13,projectile.action_id,int(projectile.get_meta("launch_id")),"fry")
			projectile.queue_free()
		elif projectile.age >= projectile.flight:
			enemy_fact("enemy_miss",projectile.source,{"action":projectile.action_id,"strike":1,"parent":projectile.get_meta("launch_id"),"attack":"fry"})
			projectile.queue_free()
			airborne.remove_at(i)
		else:
			projectile.previous = point

func _physics_process(dt: float) -> void:
	if verifier:
		verifier.before_tick(self)
	passage.advance_visual()
	if result == "failed":
		bag.hide()
		player_invulnerable_until = 0
		mouse_edges.clear()
		pending_attack = false
		pending_dodge = false
		heading_input = Vector3.ZERO
	if result == "gallery":
		world_tick += 1
		after_hero_motion()
	elif result == "failed":
		world_tick += 1
	else:
		super(dt)
	if entry_held:
		entry_held = false
		try_interact()
	update_room_hud()
	if verifier:
		verifier.after_tick(self)

func _unhandled_input(event: InputEvent) -> void:
	if bag.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_R:
				get_tree().reload_current_scene()
			KEY_F:
				entry_held = true
			KEY_F3:
				debug_show = not debug_show
			KEY_SPACE:
				if result in ["approach","battle","cleared"]:
					pending_dodge = true
		return
	if result in ["battle","cleared"] and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		mouse_edges.append({"down":event.pressed,"pixel":event.position})

func _input(event: InputEvent) -> void:
	for action_name: StringName in BAG_KEYS:
		if event.is_action_pressed(action_name):
			match action_name:
				&"room_inventory": toggle_bag()
				&"room_switch_weapon": switch_carried_weapon()
				&"room_drop_weapon": drop_active_weapon()
			get_viewport().set_input_as_handled()
			return

func movement_input() -> Vector2:
	return Vector2.ZERO if bag.visible else super()

func toggle_bag() -> void:
	if result in ["failed","gallery"]:
		return
	bag.visible = not bag.visible
	if bag.visible:
		mouse_edges.clear()
		pending_attack = false
		pending_dodge = false
		clear_input()
		bag.refresh()
		bag.sweep_open()

func in_prep_area() -> bool:
	return result == "approach" and hero.position.x <= PASSAGE.OUTSIDE_EDGE

func weapon_display_name(weapon_id: String) -> String:
	return "法棍 A" if weapon_id == "lab_baguette_1" else "法棍 B"

func base_for_weapon(weapon_id: String) -> float:
	return HP_BASE * (1.5 if weapon_instances[weapon_id].slot >= 0 else 1.)

func seasoned_weapon_id() -> String:
	for weapon_id: String in weapon_instances:
		if weapon_instances[weapon_id].slot >= 0:
			return weapon_id
	return ""

func can_use_seasoning() -> bool:
	var previous := seasoned_weapon_id()
	return inventory.has("sauce") and (previous.is_empty() or carried_weapons.has(previous))

func assign_seasoning(weapon_id: String, slot: int) -> void:
	if not bag.visible or not carried_weapons.has(weapon_id) or slot < -1 or slot > 2:
		return
	if not in_prep_area():
		bag.set_notice("调味料已锁定 · 请在入场前装配")
		log_event("loadout_rejected", {"action":0,"strike":0,"weapon":weapon_id,
			"sauce_slot":weapon_instances[weapon_id].slot,"room_state":result})
		return
	if not can_use_seasoning() or weapon_instances[weapon_id].slot == slot:
		return
	var previous := seasoned_weapon_id()
	if not previous.is_empty() and previous != weapon_id:
		set_weapon_slot(previous,-1)
	set_weapon_slot(weapon_id,slot)
	log_event("loadout_changed", {"action":0,"strike":0,"weapon":weapon_id,"sauce_slot":slot,"room_state":result})
	bag.refresh()
	if slot >= 0:
		bag.sweep_slot(weapon_id,slot)

func equip_slot(slot: int):
	assign_seasoning(active_weapon_id,slot)

func set_weapon_slot(weapon_id: String, slot: int) -> void:
	var weapon: Dictionary = weapon_instances[weapon_id]
	weapon.slot = slot
	weapon.cursor = 0
	weapon.grace = 0
	if weapon_id == active_weapon_id:
		cursor = 0
		grace = 0
		show_loadout(slot)

func switch_weapon_instance(weapon_id: String) -> bool:
	if not weapon_id.is_empty() and not carried_weapons.has(weapon_id):
		return false
	if not super(weapon_id):
		return false
	log_event("weapon_selected",{"action":0,"strike":0,"sauce_slot":sauce_slot,"cursor":cursor,"base":weapon_base_damage()})
	if bag.visible:
		bag.refresh()
	return true

func switch_carried_weapon() -> void:
	if carried_weapons.size() < WEAPON_LIMIT or result in ["failed","gallery"]:
		return
	for weapon_id in carried_weapons:
		if weapon_id != active_weapon_id:
			if not switch_weapon_instance(weapon_id):
				announce("动作结束后可换武")
			return

func drop_active_weapon() -> void:
	if active_weapon_id.is_empty() or result in ["failed","gallery"]:
		return
	if not can_change_weapon():
		announce("动作结束后可丢弃武器")
		return
	var dropped := active_weapon_id
	carried_weapons.erase(dropped)
	switch_weapon_instance("" if carried_weapons.is_empty() else carried_weapons[0])
	var point := hero.position
	for angle in [0.,.95,-.95,PI]:
		var candidate := hero_destination(hero.position + facing.rotated(Vector3.UP,angle) * .54)
		var occupied := pickups.any(func(pickup: Dictionary) -> bool:
			return pickup.anchor.visible and pickup.anchor.position.distance_to(candidate) < .40)
		if not occupied and not blocked_toward(candidate):
			point = candidate
			break
	put_weapon_on_ground(dropped,point)
	log_event("weapon_dropped",{"action":0,"strike":0,"weapon":dropped,"sauce_slot":weapon_instances[dropped].slot,"position":str(point)})
	announce("丢下「%s」" % weapon_display_name(dropped))

func put_weapon_on_ground(weapon_id: String, point: Vector3) -> void:
	var label := weapon_display_name(weapon_id)
	var prop := BAGUETTE.instantiate() as Node3D
	var slot: int = weapon_instances[weapon_id].slot
	if slot >= 0:
		label += " · 番茄酱"
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shared/glaze.gdshader")
		paint.set_shader_parameter("band",[1.03,.70,.40][slot])
		for mesh in prop.find_children("*","MeshInstance3D",true,false):
			mesh.material_overlay = paint
	make_pickup(weapon_id,label,point,prop)
	pickups.back()["weapon"] = true

func announce(message: String) -> void:
	hint_text = message
	hint_until = world_tick + 100

func make_sauce_jar() -> Node3D:
	var root := Node3D.new()
	for i in 2:
		var jar := MeshInstance3D.new()
		var shape := CylinderMesh.new()
		shape.top_radius = [.14,.113][i]
		shape.bottom_radius = [.126,.12][i]
		shape.height = [.27,.084][i]
		shape.radial_segments = 16
		jar.mesh = shape
		jar.position.y = [.135,.304][i]
		var clay := StandardMaterial3D.new()
		clay.albedo_color = Color("954533") if i == 0 else Color("d6b06e")
		clay.roughness = .95
		jar.material_override = clay
		root.add_child(jar)
	return root

func make_pickup(id: String, caption: String, point: Vector3, prop: Node3D, origin_event := 0) -> void:
	var anchor := Node3D.new()
	add_child(anchor)
	anchor.position = point
	anchor.add_child(prop)
	prop.position.y = .18
	prop.scale = Vector3.ONE * (1.32 if origin_event > 0 else .80)
	if origin_event > 0:
		var shadow := MeshInstance3D.new()
		var paper := PlaneMesh.new()
		paper.size = Vector2(.62,.48)
		var ink_shadow := ShaderMaterial.new()
		ink_shadow.shader = preload("res://shared/foot.gdshader")
		shadow.mesh = paper
		shadow.material_override = ink_shadow
		shadow.position.y = .012
		anchor.add_child(shadow)
	var tag := Label3D.new()
	tag.text = caption
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 42
	tag.outline_size = 9
	tag.modulate = Color("fff0d5")
	tag.outline_modulate = Color("52645c")
	tag.pixel_size = .0021
	tag.position.y = .70
	anchor.add_child(tag)
	pickups.append({"id":id,"caption":caption,"anchor":anchor,"prop":prop,"origin_event":origin_event,"spawn_tick":world_tick})

func nearest_pickup() -> Dictionary:
	var closest := PICK_RADIUS
	var selected := {}
	for pickup in pickups:
		if not pickup.anchor.visible:
			continue
		var distance: float = hero.position.distance_to(pickup.anchor.position)
		if distance < closest and segment_wall(hero.position,pickup.anchor.position).is_empty():
			closest = distance
			selected = pickup
	return selected

func try_interact() -> void:
	if result in ["failed","gallery"]:
		return
	var pickup := nearest_pickup()
	if pickup.is_empty():
		return
	var item: String = pickup.id
	if pickup.get("weapon",false):
		if carried_weapons.size() >= WEAPON_LIMIT:
			announce("行囊已有两把武器")
			log_event("pickup_rejected",{"action":0,"strike":0,"item":item,"reason":"weapon_capacity"})
			return
		if carried_weapons.has(item) or (active_weapon_id.is_empty() and not can_change_weapon()):
			return
		carried_weapons.append(item)
		pickups.erase(pickup)
		pickup.anchor.queue_free()
		if active_weapon_id.is_empty():
			switch_weapon_instance(item)
		log_event("weapon_picked_up",{"action":0,"strike":0,"item":item,"weapon":item,"count":carried_weapons.size()})
		announce("拾取了「%s」" % pickup.caption)
		sound("page",-22.,1.32)
		return
	if inventory.has(item):
		announce("已持有「%s」" % pickup.caption)
		log_event("pickup_rejected",{"action":0,"strike":0,"item":item,"reason":"unique"})
		return
	inventory[item] = true
	pickup.anchor.hide()
	food_preset = int(inventory.has("tomato")) + 2*int(inventory.has("egg"))
	update_food()
	log_event("pickup",{"action":0,"strike":0,"item":item,"parent":pickup.origin_event})
	announce("拾取了「%s」%s" % [pickup.caption,"  ·  B 打开行囊装配" if item == "sauce" else ""])
	sound("page",-22.,1.32)

func build_hud() -> void:
	panel.hide()
	var hud := CanvasLayer.new()
	add_child(hud)
	var paper := PanelContainer.new()
	paper.position = Vector2(18,16)
	var texture := StyleBoxFlat.new()
	texture.bg_color = Color("263e35de")
	texture.border_color = Color("ebe1be96")
	texture.set_border_width_all(1)
	texture.set_corner_radius_all(5)
	texture.content_margin_left = 14
	texture.content_margin_right = 14
	texture.content_margin_top = 11
	texture.content_margin_bottom = 10
	paper.add_theme_stylebox_override("panel",texture)
	hud.add_child(paper)
	var stack := VBoxContainer.new()
	paper.add_child(stack)
	stack.add_child(room_state_label)
	room_state_label.add_theme_font_size_override("font_size",18)
	room_state_label.add_theme_color_override("font_color",Color("fff1d1"))
	var track := ColorRect.new()
	track.color = Color("00000063")
	track.custom_minimum_size = Vector2(230,5)
	stack.add_child(track)
	health_fill.color = Color("d4b077")
	track.add_child(health_fill)
	hud.add_child(bag)
	bag.setup(self)
	bag.seasoning_requested.connect(assign_seasoning)
	bag.close_requested.connect(toggle_bag)
	bag.drop_requested.connect(drop_active_weapon)

func update_room_hud() -> void:
	panel.hide()
	health_fill.size = Vector2(230. * player_hp / PLAYER_MAX_HP,5.)
	var subtitle := "击败肉包与薯条   %d / 2" % defeated
	if result == "approach":
		subtitle = "试菜间 · 沿走廊向右入场"
	elif result == "cleared":
		subtitle = "房间完成" if returned_to_corridor else "已清场 · 左侧通道已开放"
	elif result == "failed":
		subtitle = "木叶倒下了 · R  重试"
	var instruction := "WASD 移动   左键 攻击   空格 闪避\nB 行囊   Tab 换武   Q 丢弃   R 重开"
	var pickup := nearest_pickup()
	if not pickup.is_empty() and result in ["approach","battle","cleared"]:
		instruction = "F  拾取「%s」" % pickup.caption
	elif world_tick < hint_until and result in ["approach","battle","cleared"]:
		instruction = hint_text
	var recipe := "手刀" if active_weapon_id.is_empty() else weapon_display_name(active_weapon_id)
	recipe += " · %d%s" % [weapon_base_damage()," · 长按蓄力" if sauce else ""]
	var foods: String = "   "+PANTRY[food_preset] if food_preset else ""
	room_state_label.text = "%s\n木叶  %d / %d    %s%s\n%s" % [subtitle,player_hp,PLAYER_MAX_HP,recipe,foods,instruction]
	if debug_show and not events.is_empty():
		var last: Dictionary = events.back()
		room_state_label.text += "\nEvent %d   Action %d   Strike %d  %s  ← %s" % [last.id,last.action,last.strike,last.kind,last.get("parent","—")]
		if verify_case in ["weapon_source","weapon_source_plain"]:
			for i in range(recent_damage.size() - 1,-1,-1):
				var fact := recent_damage[i]
				if fact.get("source","") == "tomato":
					room_state_label.text += "\n番茄 #%s · %s · 基础 %d · 伤害 %d" % [fact.direct_source,
						weapon_display_name(fact.source_weapon_instance_id),fact.base,fact.amount]
					break
	for item in pickups:
		if item.anchor.visible:
			item.prop.rotation.y = world_tick * .027
			var lift := 0.
			if item.origin_event > 0:
				var t := clampf(float(world_tick - item.spawn_tick) / 21.,0.,1.)
				lift = .25 * (1. - Tween.interpolate_value(0.,1.,t,1.,Tween.TRANS_BOUNCE,Tween.EASE_OUT))
			var height := .27 if item.origin_event > 0 else .17
			item.prop.position.y = height + .038*sin(world_tick*.075) + lift


