extends Node3D
## The standalone room supplies its own cast. Journey lends the active party and camera.
const Room = preload("encounter.gd")
const Quay = preload("quay.gd")
const Balance = preload("balance.gd")
const Imprint = preload("imprint.gd")
const Sound = preload("sound.gd")
const Actor = Imprint.Actor
const Weather = Quay.Weather
const Camera = preload("res://players/party_camera.gd")
const Devices = preload("res://players/device_input.gd")
var live := DisplayServer.get_name() != "headless"
var world: Room
var camera: Camera
var devices: Devices
var weather: Weather
var sound := Sound.new()
var actors: Array[Actor] = []
var prints: Array[Imprint] = []
var quay: Quay
var balance: Balance
var _round: Node3D


func build() -> void:
	_round = self
	_setup_weather()
	for actor in actors:
		_bind_ink(actor)
	_frame()
	_build_quay()


func _setup_weather() -> void:
	weather = Weather.new()
	add_child(weather)
	if not Weather.noise_ready():
		Weather.keep_noise(Weather.make_noise())
	weather.setup()
	sound.setup(self,actors)


func _bind_ink(actor: Actor) -> void:
	var ink := Imprint.new()
	_round.add_child(ink)
	ink.bind(actor)
	prints.append(ink)


func _build_quay() -> void:
	quay = Quay.new()
	_round.add_child(quay)
	quay.build(world.layout,weather)
	_build_scale()
	weather.follow(camera,camera.mix)


func _build_scale() -> void:
	balance = Balance.new()
	_round.add_child(balance)
	balance.build(world.layout,quay.solid)
	balance.present(world)


func _frame() -> void:
	camera.advance(Room.DT)
	# Keep the whole quay within the common camera even at opposite corners.
	var target := camera.to_local(Vector3.UP*0.98)
	camera.h_offset += target.x*0.93
	camera.v_offset += target.y*0.92
	camera.size = 8.08*(Room.PartyFrame.ASPECT if camera.keep_aspect == Camera3D.KEEP_WIDTH else 1.0)


func _present() -> void:
	_frame()
	quay.present(world.ticks*Room.DT)
	balance.present(world)
	for e in world.events:
		if e.kind == &"afterimage":
			actors[e.fighter.slot].afterimage(e.at.direction_to(e.to))
	for f in world.fighters:
		actors[f.slot].present(Room.DT,camera.global_basis.z)
		prints[f.slot].present(world)
	weather.follow(camera,camera.mix)
	sound.present(world)
