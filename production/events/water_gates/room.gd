extends Node3D
const W = preload("encounter.gd")
const Harbour = preload("harbour.gd")
const Weather = Harbour.Weather
const Actor = preload("../../whitebox_room/view/actor_view.gd")
const Sound = preload("sound.gd")
const Camera = preload("res://players/party_camera.gd")
const Devices = preload("res://players/device_input.gd")
const Weapon = preload("res://combat/weapon_instance.gd")
const BODY = preload("res://combat/content/fighter_default.tres")
const CORN = preload("res://combat/content/corn.tres")
static var sample := 0
var world := W.new()
var player := W.Fighter.new()
var camera := Camera.new()
var devices := Devices.new()
var live := DisplayServer.get_name() != "headless"
var weather: Weather
var harbour: Harbour
var actor: Actor
var gun: MeshInstance3D
var sound := Sound.new()
var cursor := Vector2.INF
var drag := -1
var anchor := Vector2.INF
var _queue: Array[Dictionary] = []
var _kick := 0.0


func _ready() -> void:
	add_child(world)
	world.setup(sample)
	player.setup(0,BODY,Weapon.new(CORN))
	world.add_fighter(player,W.point(world.start))
	player.facing = W.PartyFrame.ahead()
	player.aim = player.facing
	add_child(devices)
	add_child(camera)
	camera.make_current()
	camera.members = world.fighters
	camera.fighting = true
	camera.mix = 1.0
	_frame()
	devices.pointer = func(): return W.point(cursor) if cursor.is_finite() else player.global_position
	if not live:
		return
	get_viewport().msaa_3d = Viewport.MSAA_4X
	weather = Weather.new()
	add_child(weather)
	if not Weather.noise_ready():
		Weather.keep_noise(Weather.make_noise())
	weather.setup()
	actor = Actor.new()
	add_child(actor)
	actor.setup(player,Actor.Look.MUYE)
	harbour = Harbour.new()
	add_child(harbour)
	harbour.dress(world,weather)
	gun = Harbour.Models.part(Harbour.Craft.gun(),harbour.solid)
	actor.weapon.add_child(gun)
	sound.pool.actors = [actor]
	sound.setup(self,true)
	_present()


func _frame() -> void:
	camera.advance(W.DT)
	var pitch := deg_to_rad(39.0)
	var back := Vector3.UP*sin(pitch)-W.PartyFrame.ahead()*cos(pitch)
	var up := Vector3.UP*cos(pitch)+W.PartyFrame.ahead()*sin(pitch)
	var aspect := get_viewport().get_visible_rect().size.aspect()
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = maxf(10.05,18.2/maxf(0.01,aspect))
	camera.global_transform = Transform3D(Basis(W.PartyFrame.right(),up,back),Vector3.UP*0.55+back*Camera.DISTANCE)


func ground(screen: Vector2) -> Vector2:
	if not get_viewport().get_visible_rect().has_point(screen):
		return Vector2.INF
	var hit = Plane(Vector3.UP,0.0).intersects_ray(camera.project_ray_origin(screen),camera.project_ray_normal(screen))
	return W.flat(hit) if hit != null else Vector2.INF


func heading() -> Vector2:
	if drag == -1 or not cursor.is_finite() or anchor.distance_to(cursor) < 0.35:
		return Vector2.ZERO
	return anchor.direction_to(cursor)


func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		cursor = ground(e.position)
	if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		get_viewport().set_input_as_handled()
		if world.phase != W.ACTIVE:
			return
		var id := int(e.button_index == MOUSE_BUTTON_RIGHT)
		cursor = ground(e.position)
		if e.pressed and drag == -1 and cursor.is_finite():
			drag = id
			anchor = cursor
		elif not e.pressed and drag == id:
			if cursor.is_finite():
				_queue.append({"id":id,"p":anchor,"aim":heading()})
			drag = -1
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_R: _restart(sample)
			KEY_1,KEY_2,KEY_3: _restart(e.physical_keycode-KEY_1)
			KEY_N:
				if world.phase == W.CLAIMED:
					_restart((sample+1)%3)
			KEY_ESCAPE:
				_stop()
				get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_MOUSE_EXIT:
		_cancel()


func _cancel() -> void:
	drag = -1
	cursor = Vector2.INF
	anchor = Vector2.INF
	_queue.clear()
	world.holding = false


func _restart(index: int) -> void:
	_stop()
	sample = index
	get_tree().reload_current_scene()


func _stop() -> void:
	_cancel()
	world.dismiss()


func _physics_process(_delta: float) -> void:
	var tap := devices.seats[0].tapped.has("interact")
	var cmd := devices.read(0,player.global_position)
	cmd.interact_held = cmd.interact_held or tap
	advance(cmd)


func advance(cmd: W.InputFrame) -> void:
	for shot in _queue:
		if not world.cast(shot.id,shot.p,shot.aim) and live:
			sound.play("wood",player.global_position,-11.0,0.71)
	_queue.clear()
	world.holding = drag != -1 and world.allowed(drag,anchor)
	world.step([cmd])
	if world.phase != W.ACTIVE:
		_cancel()
	if live:
		_frame()
		_present()


func _present() -> void:
	sound.pool.frame(world)
	sound.pool.foot(player.global_position,player.last_motion.length(),0,"")
	for e in world.events:
		match e.kind:
			&"cast":
				_kick = 1.0
				sound.play("drop",e.at,-4.0,0.84+0.5*e.door)
				sound.play("wash",e.at,-10.0,1.5)
			&"cross",&"skip":
				if e.kind == &"cross":
					actor.snap()
				sound.play("ink",e.at,-5.0,1.38)
			&"bloom": sound.play("pick",e.at,-6.0,0.8+0.14*e.index)
			&"ember": sound.play("paper",e.at,-7.0,0.86)
			&"hiss": sound.play("wash",e.at,-6.0,1.72)
			&"flip": sound.play("dough",e.at,-3.0)
			&"gong": sound.play("bronze",e.at,-4.0,0.91+0.23*e.index)
			&"complete": sound.play("wash",e.at,-3.0,0.8)
			&"claimed": sound.play("clasp",e.at,-5.0)
	if world.ticks-harbour.dropped==19:
		sound.play("drop",W.point(harbour.fall_origin),-4.0,0.75)
	if world.phase == W.REVEAL and world.age == 43:
		sound.play("wood",W.point(world.prize),-4.0)
		camera.shake(0.057)
	if world.phase == W.CLAIMED and world.age == Harbour.Treasure.RELEASE:
		sound.play("shower",W.point(world.prize),-3.0)
	actor.present(W.DT,camera.global_basis.z)
	gun.visible = world.phase == W.ACTIVE
	actor.weapon.model.visible = not gun.visible
	gun.transform = actor.weapon.model.transform.translated_local(Vector3.FORWARD*0.15*_kick)
	_kick = maxf(0,_kick-0.11)
	harbour.nozzle = harbour.to_local(gun.to_global(Vector3.BACK*0.79))
	harbour.draw_room(world,camera,cursor if drag == -1 else anchor,drag,heading())
	weather.follow(camera,camera.mix)


func _exit_tree() -> void:
	_stop()
	if live:
		sound.pool.reset()
		Actor.Models.forget()
