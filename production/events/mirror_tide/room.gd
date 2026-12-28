extends Node3D
const T = preload("tide.gd")
const Pier = preload("pier.gd")
const Weather = Pier.Weather
const Actor = preload("../../whitebox_room/view/actor_view.gd")
const Sound = preload("../water_gates/sound.gd")
const Camera = preload("res://players/party_camera.gd")
const Devices = preload("res://players/device_input.gd")
const Weapon = preload("res://combat/weapon_instance.gd")
const BODY = preload("res://combat/content/fighter_default.tres")
const BREAD = preload("res://combat/content/baguette.tres")
static var variant := -1
static var guests := []
var world := T.new()
var camera := Camera.new()
var devices := Devices.new()
var sound := Sound.new()
var actors: Array[Actor] = []
var weather: Weather
var pier: Pier
var live := DisplayServer.get_name()!="headless"
var _switching := false
var _parts: Array[Array] = []
var route := -1


func _ready() -> void:
	if variant<0:
		var args := OS.get_cmdline_user_args()
		variant = T.CATCH if "catch" in args else (T.DUSK if "dusk" in args else T.SHADE)
	for guest in guests:
		if guest==-1:
			devices.join(Devices.Source.KEYBOARD_ARROWS)
		else:
			devices.join(Devices.Source.PAD,guest)
	add_child(devices)
	add_child(world)
	world.setup(variant,devices.seats.size(),randi_range(0,13) if route<0 else route,
			"challenge" in OS.get_cmdline_user_args())
	for i in world.count:
		var f := T.Fighter.new()
		f.setup(i,BODY,Weapon.new(BREAD))
		world.add_fighter(f,T.point(world.entry(i)))
		f.facing = f.global_position.direction_to(T.point(world.pad))
		f.aim = f.facing
	add_child(camera)
	camera.make_current()
	camera.members = world.fighters
	camera.fighting = true
	camera.mix = 1.0
	if not live:
		return
	get_viewport().msaa_3d = Viewport.MSAA_4X
	if not Weather.noise_ready():
		Weather.keep_noise(Weather.make_noise())
	weather = Weather.new()
	add_child(weather)
	weather.setup()
	pier = Pier.new()
	add_child(pier)
	pier.setup(world,weather)
	for f in world.fighters:
		var actor := Actor.new()
		add_child(actor)
		actor.setup(f,Actor.Look.MUYE)
		actors.append(actor)
		_parts.append(actor.find_children("*","GeometryInstance3D",true,false))
		if variant==T.SHADE:
			for part in _parts.back():
				part.layers = Weather.Mirror.REAL | Pier.SUNKEN
		pier.prompt_keys.append(["F","Enter","X"][devices.seats[f.slot].source])
	sound.pool.actors = actors
	sound.setup(self,true)
	_present()


func _restart(which: int) -> void:
	if _switching:
		return
	_switching = true
	world.stop()
	variant = which
	guests = guests.filter(func(id): return id<0 or id in Input.get_connected_joypads())
	get_tree().reload_current_scene()


func _input(e: InputEvent) -> void:
	if _switching:
		return
	if e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_START:
		get_viewport().set_input_as_handled()
		if world.phase==T.WAIT and not e.device in guests and guests.size()<3:
			guests.append(e.device)
			_restart(variant)
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_1: _restart(T.SHADE)
			KEY_2: _restart(T.DUSK)
			KEY_3: _restart(T.CATCH)
			KEY_R: _restart(variant)
			KEY_ESCAPE:
				world.stop()
				get_tree().quit()
			KEY_F2:
				if world.phase==T.WAIT:
					if -1 in guests:
						guests.erase(-1)
					elif guests.size()<3:
						guests.push_front(-1)
					_restart(variant)
			KEY_ENTER:
				if -1 in guests:
					devices.seats[1].tapped["interact"] = true
			KEY_SHIFT:
				if e.location==KEY_LOCATION_RIGHT and -1 in guests:
					devices.seats[1].tapped["dodge"] = true
			KEY_SLASH:
				if -1 in guests:
					devices.seats[1].tapped["attack"] = true


func _physics_process(_delta: float) -> void:
	var frames := []
	for f in world.fighters:
		var tap := devices.seats[f.slot].tapped.has("interact")
		var cmd := devices.read(f.slot,f.global_position)
		cmd.interact_held = cmd.interact_held or tap
		if variant==T.CATCH and f.slot==0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			cmd.attack_held = true
			cmd.aim = f.global_position.direction_to(camera.ground_point(get_viewport().get_mouse_position()))
			cmd.aim.y = 0
			cmd.aim = cmd.aim.normalized()
			cmd.soft_aim = false
		if f.slot==1 and -1 in guests:
			cmd.interact_held = cmd.interact_held or Input.is_physical_key_pressed(KEY_ENTER)
			cmd.attack_held = cmd.attack_held or Input.is_physical_key_pressed(KEY_SLASH)
		frames.append(cmd)
	advance(frames)


func advance(frames: Array) -> void:
	world.step(frames)
	if live:
		_present()


func _present() -> void:
	camera.advance(T.DT)
	var pitch := deg_to_rad(37 if variant==T.SHADE else 42)
	var back := Vector3.UP*sin(pitch)-T.PartyFrame.ahead()*cos(pitch)
	var up := Vector3.UP*cos(pitch)+T.PartyFrame.ahead()*sin(pitch)
	var aspect := get_viewport().get_visible_rect().size.aspect()
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = maxf(9.92,18.18/maxf(0.01,aspect))
	var focus := Vector3.UP*(0.52 if variant==T.SHADE else 0.12)
	camera.global_transform = Transform3D(Basis(T.PartyFrame.right(),up,back),focus+back*Camera.DISTANCE)
	sound.pool.frame(world)
	for e in world.events:
		match e.kind:
			&"begin",&"reset_pad": sound.play("pick",e.at,-5.0,0.72)
			&"ripple_cut": sound.play("ink",e.other,-3.0,1.34)
			&"save": sound.play("pick",e.at,-4.0,1.29)
			&"burn":
				actors[e.slot].snap()
				sound.play("dough",e.at,-3.0,0.78)
				sound.play("paper",e.at,-5.0,0.67)
			&"dive": sound.play("ink",e.at,-4.0,0.87)
			&"lift": sound.play("wash",e.at,-4.0,0.68)
			&"surface":
				if e.basket==0:
					sound.play("ink",e.center,-3.0,0.65 if e.final else 1.19)
			&"bonk":
				sound.play("wood",e.at,-1.5,0.84)
				sound.play("dough",e.at,-3.0,1.24)
			&"empty_lid": sound.play("clasp",e.at,-3.0,0.7)
			&"knock": sound.play("wood",e.at,-4.0,1.14)
			&"snatch": sound.play("paper",e.at,-4.0,1.27)
			&"surrender": sound.play("bronze",e.at,-4.0,0.93)
			&"lit": sound.play("pick",e.at,-3.0,1.07)
			&"ray": sound.play("wash",e.at,-10.0,0.75 if e.echo else 1.26)
			&"round": sound.play("bronze" if e.perfect else "wood",e.at,-9.0,1.09)
			&"result": sound.play("wash",e.at,-2.0,0.83)
			&"claimed": sound.play("clasp",e.at,-4.0)
	if world.phase==T.REVEAL and world.age==43:
		sound.play("wood",T.point(world.prize),-4.0)
	if world.phase==T.CLAIMED and world.age==Pier.Treasure.RELEASE:
		sound.play("shower",T.point(world.prize),-3.0)
	for actor in actors:
		var f := actor.fighter
		var i := f.slot
		actor.transform = Transform3D.IDENTITY
		actor.present(T.DT,back)
		if variant==T.DUSK:
			var remaining: int = world.turns[i]
			var was_below: bool = world.below[i] != (remaining>0 and remaining<=T.FLIP/2)
			var mix := smoothstep(0,T.FLIP,T.FLIP-remaining) if remaining else 0.0
			var amount := 1.0-mix if was_below else mix
			for part in _parts[i]:
				part.layers = Weather.Mirror.REAL if amount<0.5 else Pier.SUNKEN
			# Rotate this pose through the shared surface. Only the main camera
			# sees the opaque floor, so its depth separates the two halves.
			var turn := Basis(T.PartyFrame.right(),PI*amount)
			var at := f.global_position
			actor.transform = Transform3D(turn,at-turn*at)
		sound.pool.foot(f.global_position,f.last_motion.length(),i,"")
	pier.show_tide(world,camera)
	weather.follow(camera,camera.mix)


func _exit_tree() -> void:
	world.stop()
	if live:
		sound.pool.reset()
		Actor.Models.forget()
