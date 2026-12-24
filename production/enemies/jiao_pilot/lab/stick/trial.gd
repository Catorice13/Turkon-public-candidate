extends "res://room.gd"
const Stick = preload("res://stick/stick.gd")
const Item = preload("res://stick/baoli_zha.gd")
var oil := preload("res://stick/oil_wave.gd").new()
var baoli := Item.new()
var resident: CharacterBody3D
var close_camera := false
var film := ""
var film_step := 0
var item_label := Label.new()
const SPAWN_POSITION := Vector3(1.35,0.,-.72)

func spawn_residents() -> CharacterBody3D:
	resident = Stick.new()
	resident.name = "Stick"
	resident.position = SPAWN_POSITION
	add_child(resident)
	resident.setup(self,false,randi())
	targets.append(resident)
	enemy_hints[resident] = resident
	crusts[resident] = []
	return resident

func _ready() -> void:
	super()
	for pickup in pickups: pickup.anchor.queue_free()
	pickups.clear()
	food_rng.randomize()
	look_rng.randomize()
	hero.position = Vector3(-3.5,0,1.45)
	rig.last_pos = Vector3.INF
	add_child(oil)
	oil.setup(self)
	baoli.room = self
	fact_created.connect(baoli.observe)
	result = "battle"
	passage.seal(false)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(item_label)
	item_label.position = Vector2(1055,22)
	item_label.add_theme_font_size_override("font_size",19)
	item_label.add_theme_color_override("font_color",Color("fff1b9"))
	item_label.add_theme_constant_override("outline_size",5)
	item_label.add_theme_color_override("font_outline_color",Color("384739"))
	make_pickup(Item.ID,"爆力炸",hero.position+Vector3(-.33,0,.66),item_prop())
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--film="): film=arg.trim_prefix("--film=")
		if arg=="--check":
			verifier=load("res://stick/verify.gd").new()
			verifier.setup(self)
	if film!="": prepare_film()
	camera_step()

func item_prop() -> Node3D:
	var mount := Node3D.new()
	var prop := preload("res://stick/Stick.glb").instantiate()
	mount.add_child(prop)
	for mesh in prop.find_children("*","MeshInstance3D",true,false):
		if "Crisp" not in mesh.name: mesh.hide()
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://jiao/wash.gdshader")
		paint.set_shader_parameter("finish",1.)
		mesh.material_override = paint
	prop.scale = Vector3.ONE*.36
	prop.rotation.z = -.32
	return mount

func reach_clear(death: Dictionary) -> void:
	if result != "battle": return
	result = "cleared"
	passage.seal(false)
	var clear := log_event("room_cleared",{"action":0,"strike":0,"weapon":"","parent":death.id,"defeated":defeated})
	clear_event_id = clear.id
	if not inventory.has(Item.ID):
		for pickup in pickups: pickup.anchor.hide()
		make_pickup(Item.ID,"爆力炸",find_reward_ground(resident.position),item_prop(),clear.id)

func after_hero_motion() -> void:
	super()
	oil.advance(Stick.TICK_SECONDS)

func camera_step() -> void:
	var focus := hero.position*.25+Vector3.UP*.38
	var yaw := deg_to_rad(42.)
	var pitch := deg_to_rad(32.)
	camera.size = 9.15
	if close_camera and is_instance_valid(resident):
		focus = resident.position + Vector3.UP*.68
		yaw = deg_to_rad(-43.)
		pitch = deg_to_rad(21.)
		camera.size = 4.24
	if film=="oil" or film=="counter":
		focus=resident.position.lerp(hero.position,.36)+Vector3.UP*.52
		yaw=deg_to_rad(-54.)
		pitch=deg_to_rad(35.)
		camera.size=4.82
	camera.position = focus+Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*22.
	camera.look_at(focus)
	landscape.show()
	floor_card.hide()

func update_room_hud() -> void:
	super()
	if not room_initialized: return
	var title := "爆炸油条" if result=="battle" else ("已清场" if result=="cleared" else "木叶倒下了")
	var prompt := "WASD 移动　左键 攻击　空格 闪避\nV 近景　R 重开"
	if not nearest_pickup().is_empty() and result!="failed": prompt="F 拾取「爆力炸」\n"+prompt
	room_state_label.text = "%s　 木叶 %d / 100\n%s"%[title,player_hp,prompt]
	var held := inventory.has(Item.ID)
	item_label.visible = held and film.is_empty()
	var remaining := maxf(0.,(baoli.ready_tick-world_tick)/60.)
	item_label.text = "爆力炸\n油条就得暴力炸！\n"+("受伤时有机会反击" if remaining<=0. else "%.1f 秒"%remaining)
	if not film.is_empty(): room_state_label.get_parent().get_parent().hide()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_V:
		close_camera = not close_camera
		return
	super(event)

func movement_input() -> Vector2:
	return move_override if not film.is_empty() or verifier!=null else super()

func prepare_film() -> void:
	# Only the review camera and recording seed are fixed. The actor decides when to attack.
	resident.rng.seed = 129
	resident.wait = 1.
	look_rng.seed = 7
	hero.position = Vector3(0.,0.,2.55)
	resident.position = Vector3(0.,0.,-1.35)
	resident.facing = Vector3.BACK
	test_aim = Vector3.FORWARD
	close_camera = film=="bound"
	if film=="combat":
		hero.position=Vector3(-.7,0.,1.82)
		resident.position=Vector3(.7,0.,-1.82)
		resident.facing=resident.position.direction_to(hero.position)
		resident.model.rotation.y=atan2(resident.facing.x,resident.facing.z)
		test_aim=-resident.facing
	if film=="counter" or film=="combat":
		try_interact_at_start()
		for take_seed in 100:
			food_rng.seed = take_seed
			if food_rng.randf() < Item.recipe.chance:
				food_rng.seed = take_seed
				break
	for pickup in pickups: pickup.anchor.hide()
	fact_created.connect(report)

func try_interact_at_start() -> void:
	var from := hero.position
	hero.position = pickups[0].anchor.position
	try_interact()
	hero.position = from

func report(e: Dictionary) -> void:
	if e.kind in ["enemy_windup","oil_wave_spawn","damage","rule","enemy_evaded"]:
		print("TAKE ",film_step," ",e.kind," ",e.get("faction","")," ",e.get("amount",0)," ",resident.position," ",hero.position)

func _physics_process(dt: float) -> void:
	film_step += 1
	if film=="combat" or film=="bound":
		if film_step==156: move_override = Vector2(-1,0) if film=="combat" else Vector2(1,0)
		if film_step==200: move_override = Vector2.ZERO
		if film_step==306:
			move_override=Vector2.DOWN
			pending_dodge=true
		if film_step==307: move_override=Vector2.ZERO
	var was_failed := result=="failed"
	super(dt)
	if was_failed: oil.advance(dt)

