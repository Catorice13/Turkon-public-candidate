extends SubViewport
## A presentation-only actor, not a member of a battle or a second rules clock.
const Room = preload("../whitebox_room/room.gd")
var actor: Room.ActorView
var model: Room.Fighter
var age := 0.0


func _ready() -> void:
	own_world_3d = true
	transparent_bg = true
	size = Vector2i(640, 880)
	msaa_3d = Viewport.MSAA_4X
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.65
	camera.position = Vector3(0, 1.53, 4.8)
	add_child(camera)
	camera.look_at(Vector3(0, .95, 0))
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("fff2de")
	camera.environment.ambient_light_energy = .86
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-43, -30, 0)
	sun.light_energy = 1.3
	add_child(sun)


func show_guest(guest: StringName, weapon: Resource) -> void:
	if actor:
		actor.queue_free()
		model.queue_free()
	actor = Room.ActorView.new()
	model = Room.Fighter.new()
	model.setup(0, Room.BODY, Room.WeaponInstance.new(weapon))
	model.collision_layer = 0
	model.collision_mask = 0
	add_child(model)
	add_child(actor)
	actor.setup(model, Room.ActorView.Look.MUYE if guest == &"muye" else Room.ActorView.Look.WEAVER)
	age = 0.0
	_process(0.01)


func _process(delta: float) -> void:
	if not actor:
		return
	age += delta
	model.facing = Vector3.BACK.rotated(Vector3.UP, lerpf(.83, .34, smoothstep(0., .8, age)) + .06 * sin(age))
	actor.present(delta, Vector3.BACK)
