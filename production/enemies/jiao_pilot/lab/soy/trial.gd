extends "res://soy/footing.gd"
const Item = SoySkin
var resident: CharacterBody3D
var close_camera := false
var film := ""
var film_tick := 0
var item_label := Label.new()

func spawn_residents() -> CharacterBody3D:
	resident = Soy.new()
	resident.name = "Soy"
	resident.position = Vector3(1.65,0.,-.9)
	add_child(resident)
	resident.setup(self,randi())
	targets.append(resident)
	enemy_hints[resident] = resident
	crusts[resident] = []
	return resident

func _ready() -> void:
	super()
	for pickup in pickups: pickup.anchor.queue_free()
	pickups.clear()
	food_rng.randomize()
	hero.position = Vector3(-3.3,0,1.43)
	rig.last_pos = Vector3.INF
	result = "battle"
	passage.seal(false)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(item_label)
	item_label.position = Vector2(1014,22)
	item_label.add_theme_font_size_override("font_size",18)
	item_label.add_theme_color_override("font_color",Color("f5efd9"))
	item_label.add_theme_constant_override("outline_size",4)
	item_label.add_theme_color_override("font_outline_color",Color("384739"))
	make_pickup(Item.ID,"豆浆豆奶豆皮",hero.position+Vector3(-.26,0,.61),item_prop())
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--film="): film = arg.trim_prefix("--film=")
		if arg == "--check":
			verifier = load("res://soy/verify.gd").new()
			verifier.setup(self)
	if film != "": prepare_film()
	camera_step()

func item_prop() -> Node3D:
	var prop := MeshInstance3D.new()
	prop.mesh = soy_fx.mesh
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://soy/sheet.gdshader")
	paint.set_shader_parameter("friendly",true)
	prop.material_override = paint
	var holder := Node3D.new()
	holder.add_child(prop)
	prop.position = -prop.mesh.get_aabb().get_center()
	return holder

func reach_clear(death: Dictionary) -> void:
	if result != "battle": return
	result = "cleared"
	passage.seal(false)
	var clear := log_event("room_cleared",{"action":0,"strike":0,"weapon":"","parent":death.id,"defeated":defeated})
	clear_event_id = clear.id
	if not inventory.has(Item.ID):
		for pickup in pickups: pickup.anchor.hide()
		make_pickup(Item.ID,"豆浆豆奶豆皮",find_reward_ground(resident.position),item_prop(),clear.id)

func crust_contact(target: CharacterBody3D, axis: Vector3, height: float=.82) -> Vector3:
	if target == resident: return target.position-axis*.52+Vector3.UP*.46
	return super(target,axis,height)

func camera_step() -> void:
	var focus := hero.position*.19 + Vector3.UP*.37
	var yaw := deg_to_rad(42.)
	var pitch := deg_to_rad(32.)
	camera.size = 9.15
	if close_camera and is_instance_valid(resident):
		focus = resident.position + Vector3.UP*.52
		yaw = deg_to_rad(-30.)
		pitch = deg_to_rad(44.)
		camera.size = 2.75
	if film == "pour" and is_instance_valid(resident):
		focus = resident.position.lerp(hero.position,.45) + Vector3.UP*.3
		yaw = deg_to_rad(-50.)
		pitch = deg_to_rad(38.)
		camera.size = 4.4
	camera.position = focus+Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*22.
	camera.look_at(focus)
	landscape.show()
	floor_card.hide()

func update_room_hud() -> void:
	super()
	if not is_instance_valid(resident): return
	var title := "无糖普通豆浆" if result == "battle" else ("已清场" if result == "cleared" else "木叶倒下了")
	var prompt := "WASD 移动　左键 攻击　空格 闪避\nV 近景　R 重开"
	if not nearest_pickup().is_empty() and result != "failed": prompt = "F 拾取「豆浆豆奶豆皮」\n"+prompt
	var dash_label := "闪避可用" if dash_recharge <= .00001 else "闪避 %.1f 秒" % dash_recharge
	room_state_label.text = "%s　 木叶 %d / 100\n%s\n%s" % [title,player_hp,dash_label,prompt]
	item_label.visible = inventory.has(Item.ID) and film.is_empty()
	item_label.text = "豆浆豆奶豆皮\n原汤化原食！\n成功闪避时有机会反击"
	if film != "": room_state_label.get_parent().get_parent().hide()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_V:
		close_camera = not close_camera
		return
	super(event)

func movement_input() -> Vector2:
	return move_override if not film.is_empty() or verifier != null else super()

func prepare_film() -> void:
	for pickup in pickups: pickup.anchor.hide()
	resident.rng.seed = 129
	resident.position = Vector3.ZERO
	resident.stroll_left = 90.
	resident.model.rotation.y = 0.
	resident.facing = Vector3.BACK
	if film == "slosh":
		result = "approach"
		close_camera = true
		hero.position = Vector3(-5.3,0.,2.)
		resident.stroll = Vector3(.54,0,.83).normalized()
	else:
		hero.position = Vector3(.04,0.,2.77 if film == "pour" else 2.67)
		if film == "counter":
			inventory[Item.ID] = true
			for seed_value in 100:
				food_rng.seed = seed_value
				if food_rng.randf() < Item.recipe.chance:
					food_rng.seed = seed_value
					break
	fact_created.connect(report)

func report(event: Dictionary) -> void:
	if event.kind in ["enemy_windup","soy_skin_spawn","enemy_evaded","damage","rule"]:
		print("SOY TAKE ",film_tick," ",event.kind," ",event.get("faction")," ",event.get("range_m")," ",event.get("amount"))

func _physics_process(dt: float) -> void:
	film_tick += 1
	if film == "slosh":
		if film_tick == 47: resident.stroll = Vector3(-.88,0.,.48).normalized()
		if film_tick == 81: resident.stroll = Vector3.ZERO
		if film_tick == 121: resident.stroll = Vector3(.53,0.,-.85).normalized()
		if film_tick == 162: resident.stroll = Vector3.ZERO
	if film == "pour" and film_tick == 7: move_override = Vector2.RIGHT
	if film == "pour" and film_tick == 25: move_override = Vector2.LEFT
	if film == "pour" and film_tick == 48: move_override = Vector2.ZERO
	if film == "counter" and film_tick == 55:
		move_override = Vector2.UP
		pending_dodge = true
	if film == "counter" and film_tick == 57: move_override = Vector2.ZERO
	var failed := result == "failed"
	super(dt)
	if failed: soy_fx.advance(dt)
