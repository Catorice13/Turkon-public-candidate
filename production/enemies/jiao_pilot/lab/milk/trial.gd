extends "res://room.gd"
const Milk = preload("res://milk/milk.gd")
const Jiao = preload("res://jiao/jiao.gd")
const Rays = preload("res://milk/rays.gd")
const Item := Rays.Item
var milk_rays := Rays.new()
var corn := preload("res://jiao/corn_fan.gd").new()
var resident: CharacterBody3D
var dumpling: CharacterBody3D
var close_camera := false
var film := ""
var film_tick := 0
var dash_wait := 0.
var milk_ray_ready_tick: int:
	get: return milk_rays.ready_tick
var demo_wall: StaticBody3D

func spawn_residents() -> CharacterBody3D:
	resident = Milk.new()
	resident.name = "Milk"
	resident.position = Vector3(.42,0.,-.65)
	add_child(resident)
	resident.setup(self,829)
	dumpling = Jiao.new()
	dumpling.name = "Jiao"
	dumpling.position = Vector3(-.30,0.,1.63)
	add_child(dumpling)
	dumpling.setup(self,false,130)
	for actor in [resident,dumpling]:
		targets.append(actor)
		enemy_hints[actor] = actor
		crusts[actor] = []
	return resident

func _ready() -> void:
	super()
	for pickup in pickups: pickup.anchor.queue_free()
	pickups.clear()
	add_child(milk_rays)
	milk_rays.room = self
	add_child(corn)
	corn.setup(self)
	hero.position = Vector3(-3.30,0.,1.28)
	rig.last_pos = Vector3.INF
	result = "battle"
	passage.seal(false)
	make_pickup(Item.id,Item.display_name,hero.position+Vector3(-.12,0,.62),item_prop())
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--film="): film = arg.trim_prefix("--film=")
		if arg == "--check":
			verifier = load("res://milk/verify.gd").new()
			verifier.setup(self)
	if not film.is_empty(): prepare_film()
	camera_step()

func item_prop() -> Node3D:
	var prop := Node3D.new()
	var visual := preload("res://milk/visual.gd").new()
	prop.add_child(visual)
	visual.scale = Vector3.ONE*.29
	visual.rotation.z = -.21
	return prop

func begin_dodge() -> void:
	if dash_wait > .00001: return
	var before := dash_ticks
	super()
	if before != 0 or dash_ticks <= 0: return
	dash_wait = .84
	milk_rays.on_dodge(dash_dir)

func after_hero_motion() -> void:
	super()
	dash_wait = maxf(0.,dash_wait-1./60.)
	milk_rays.advance()
	corn.advance(1./60.)

func camera_step() -> void:
	var focus := hero.position*.16+Vector3.UP*.43
	var yaw := deg_to_rad(42.)
	var pitch := deg_to_rad(32.)
	camera.size = 9.15
	if close_camera and is_instance_valid(resident):
		focus = resident.position+Vector3.UP*.81
		yaw = deg_to_rad(34.)
		pitch = deg_to_rad(23.)
		camera.size = 3.2
	if film in ["enemy","impact"]:
		focus = Vector3(-.24,.79,.20)
		yaw = deg_to_rad(-40. if film == "impact" else 27.)
		pitch = deg_to_rad(23.)
		camera.size = 4.6
	if film == "player":
		focus = Vector3(1.2,.6,.20)
		yaw = deg_to_rad(32.)
		pitch = deg_to_rad(31.)
		camera.size = 7.4
	camera.position = focus+Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*22.
	camera.look_at(focus)
	landscape.show()
	floor_card.hide()

func crust_contact(target: CharacterBody3D, axis: Vector3, height := .82) -> Vector3:
	return target.position-axis*.39+Vector3.UP*.69 if target == resident else super(target,axis,height)

func update_room_hud() -> void:
	super()
	var prompt := "WASD 移动　左键 攻击　空格 闪避\nV 近景　R 重开"
	if not nearest_pickup().is_empty(): prompt = "F 拾取「Tur 式鲜奶射线」\n"+prompt
	if inventory.has(Item.id):
		var remaining := maxf(0., (milk_ray_ready_tick-world_tick)*Milk.TICK_SECONDS)
		var item_status := "闪避后 0.3 秒出手" if remaining <= 0. else "冷却 %.1f 秒" % (ceilf(remaining*10.)/10.)
		prompt = "鲜奶射线　%s\n%s" % [item_status,prompt]
	room_state_label.text = "Tur 式鲜奶　 木叶 %d / 100\n%s" % [player_hp,prompt]
	if film != "": room_state_label.get_parent().get_parent().hide()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_V:
		close_camera = not close_camera
		return
	super(event)

func movement_input() -> Vector2:
	return move_override if verifier or not film.is_empty() else super()

func prepare_film() -> void:
	for pickup in pickups: pickup.anchor.hide()
	if film == "player":
		inventory[Item.id] = true
		resident.position = Vector3(-3.85,0.,-2.21)
		resident.cooldown = 90.
		dumpling.position = Vector3(-.38,0.,.12)
		dumpling.cooldown = 999999
		dumpling.hp = 9999
		hero.position = Vector3(-2.37,0.,.12)
	else:
		dumpling.position = Vector3(4.05,0.,-1.75)
		dumpling.cooldown = 999999
		resident.position = Vector3(-1.66,0.,-.61)
		resident.turn(Vector3(1.,0.,.7).normalized(),PI)
		hero.position = Vector3(.60,0.,1.09)
		resident.cooldown = .18
		if film == "impact": add_demo_wall()

func add_demo_wall() -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.position = Vector3(-.20,.73,2.05)
	wall.collision_layer = 2
	wall.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(.32,1.44,2.05)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	wall.add_child(collider)
	var slab := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = shape.size
	slab.mesh = box
	var glaze := StandardMaterial3D.new()
	glaze.albedo_color = Color("697d7c")
	glaze.roughness = .93
	slab.material_override = glaze
	wall.add_child(slab)
	add_child(wall)
	demo_wall = wall
	return wall

func _physics_process(dt: float) -> void:
	film_tick += 1
	if film == "player":
		if film_tick == 22 or film_tick == 107:
			heading_input = Vector3.RIGHT if film_tick == 22 else Vector3.FORWARD
			begin_dodge()
		if film_tick >= 54 and film_tick <= 66: move_override = Vector2.UP
		else: move_override = Vector2.ZERO
	if film == "impact" and film_tick == 60:
		hero.position = Vector3(.57,0.,2.86)
	if film == "enemy" and film_tick in [26,62,96]:
		move_override = {26:Vector2.RIGHT,62:Vector2.ZERO,96:Vector2.LEFT}[film_tick]
	if film == "enemy" and film_tick == 116: move_override = Vector2.ZERO
	var failed := result == "failed"
	super(dt)
	if failed: milk_rays.advance()
