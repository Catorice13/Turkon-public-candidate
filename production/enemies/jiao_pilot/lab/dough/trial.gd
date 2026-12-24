extends "res://room.gd"

const Dough = preload("res://dough/drop.gd")
const Item := Dough.Item
const YAW := deg_to_rad(42.)
const PITCH := deg_to_rad(32.)

var dough := Dough.new()
var resident: CharacterBody3D
var close_camera := false
var film := ""
var film_tick := 0
var dough_shake_age := 1.

func spawn_residents() -> CharacterBody3D:
	resident = spawn_enemy("Bao", true, Vector3(.4, 0., .08), 103)
	spawn_enemy("SecondBao", true, Vector3(1.22, 0., -.72), 147)
	return resident

func _ready() -> void:
	super()
	for pickup in pickups:
		pickup.anchor.queue_free()
	pickups.clear()
	hero.position = Vector3(-2.50, 0., .55)
	rig.last_pos = Vector3.INF
	result = "battle"
	passage.seal(false)
	dough.room = self
	add_child(dough)
	fact_created.connect(dough.observe)
	fact_created.connect(dough_impact_shake)
	food_rng.randomize()
	look_rng.randomize()
	make_pickup(Item.id, Item.display_name, hero.position + Vector3(-.14, 0., .66), item_prop())
	for arg in OS.get_cmdline_user_args():
		if arg == "--showcase":
			dough.guaranteed_preview = true
		if arg.begins_with("--film="):
			film = arg.trim_prefix("--film=")
		if arg == "--check":
			verifier = load("res://dough/verify.gd").new()
			verifier.setup(self)
	if not film.is_empty():
		prepare_film()
	camera_step()

func item_prop() -> Node3D:
	var mount := Node3D.new()
	var bao := preload("res://dough/CR_Bao.glb").instantiate() as Node3D
	mount.add_child(bao)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://dough/bun.gdshader")
	paint.set_shader_parameter("opacity", .95)
	for part: MeshInstance3D in bao.find_children("*", "MeshInstance3D"):
		part.visible = "PleatedDough" in part.name
		part.material_override = paint
	bao.scale = Vector3.ONE * .51
	bao.rotation.y = YAW
	return mount

func reach_clear(death: Dictionary) -> void:
	result = "cleared"
	passage.seal(false)
	var clear := log_event("room_cleared", {"action":0, "strike":0, "weapon":"", "parent":death.id, "defeated":defeated})
	clear_event_id = clear.id

func after_hero_motion() -> void:
	super()
	dough.advance(ENEMY.TICK_SECONDS)

func dough_impact_shake(fact: Dictionary) -> void:
	if fact.kind == "dough_landed" and shake_enabled:
		dough_shake_age = 0.

func camera_step() -> void:
	super()
	var focus := hero.position * .23 + Vector3.UP * .48
	var pitch := PITCH
	var yaw := YAW
	camera.size = 9.15
	if close_camera:
		camera.size = 5.35
		focus = hero.position.lerp(resident.position, .60) + Vector3.UP * .92
	if not film.is_empty():
		focus = Vector3(-.33, .84, .18)
		if film == "close":
			camera.size = 5.60
			pitch = deg_to_rad(31.)
			yaw = deg_to_rad(26.)
	camera.position = focus + Vector3(sin(yaw)*cos(pitch), sin(pitch), cos(yaw)*cos(pitch))*22.
	camera.look_at(focus)
	var age := dough_shake_age
	if age < .22:
		var damp := .039 * exp(-age * 22.)
		camera.h_offset += damp * sin(age * 69.) * .33
		camera.v_offset -= damp * cos(age * 72.)
		dough_shake_age += ENEMY.TICK_SECONDS

func update_room_hud() -> void:
	super()
	if not room_initialized:
		return
	if not film.is_empty():
		room_state_label.get_parent().get_parent().hide()
		return
	var prompt := "WASD 移动　左键 攻击　空格 闪避\nV 近景　R 重开"
	if inventory.has(Item.id):
		prompt = "「%s」　%s\n%s" % [Item.display_name, Item.description, prompt]
	elif not nearest_pickup().is_empty():
		prompt = "F 拾取「%s」\n%s" % [Item.display_name, prompt]
	var title := "肉包试菜间"
	if result == "cleared":
		title = "已清场"
	elif result == "failed":
		title = "木叶倒下了"
	if dough.guaranteed_preview:
		title += " · 必触发预览"
	room_state_label.text = "%s　木叶 %d / 100\n%s" % [title, player_hp, prompt]

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_V:
		close_camera = not close_camera
		return
	super(event)

func prepare_film() -> void:
	hero.position = pickups[0].anchor.position
	try_interact()
	hero.position = Vector3(-1.42, 0., .31)
	test_aim = Vector3.RIGHT
	dough.guaranteed_preview = true
	look_rng.seed = 17
	# These positions and delays are for repeatable recording of the weapon and the after-effect.
	for i in targets.size():
		var target: CharacterBody3D = targets[i]
		target.position = [Vector3(.13, 0., .34), Vector3(.87, 0., -.38)][i]
		target.turn(Vector3(.43, 0., .90), PI)
		target.cooldown = 900
		target.hp = 900
		target.state = target.Mode.RECOVERY
	fact_created.connect(func(fact: Dictionary) -> void:
		if fact.kind in ["dough_spawn", "dough_landed"]:
			print("DOUGH TAKE ", film_tick, " ", fact.kind, " ", fact.origin))

func movement_input() -> Vector2:
	return Vector2.ZERO if not film.is_empty() or verifier != null else super()

func _physics_process(dt: float) -> void:
	if not film.is_empty():
		film_tick += 1
		if film_tick == 15:
			pending_attack = true
	var failed := result == "failed"
	super(dt)
	if failed:
		dough.advance(dt)
