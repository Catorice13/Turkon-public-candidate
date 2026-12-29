extends Node3D
const W = preload("service.gd")
const Counter = preload("counter.gd")
const PassView = preload("pass.gd")
const Sound = preload("sound.gd")
const SeatMark = preload("../seat_mark.gd")
const Actor = preload("../../whitebox_room/view/actor_view.gd")
const Effects = preload("../../whitebox_room/view/effects_view.gd")
const Devices = preload("res://players/device_input.gd")
const Camera = preload("res://players/party_camera.gd")
var live := DisplayServer.get_name() != "headless"
var world: W
var devices: Devices
var camera: Camera
var actors: Array[Actor] = []
var marks: Array[MeshInstance3D] = []
var counter: Counter
var pass_view: PassView
var effects: Effects
var sound := Sound.new()


func build() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_4X
	counter = Counter.new()
	add_child(counter)
	counter.build(world.card)
	pass_view = PassView.new()
	add_child(pass_view)
	pass_view.build(world)
	effects = Effects.new()
	add_child(effects)
	effects.setup(world.battle)
	sound.setup(self,actors)
	_present()


func _present() -> void:
	camera.advance(W.DT)
	var angle := deg_to_rad(34.0)
	var back := Vector3.UP*sin(angle)-W.PartyFrame.ahead()*cos(angle)
	var up := Vector3.UP*cos(angle)+W.PartyFrame.ahead()*sin(angle)
	var viewport := get_viewport().get_visible_rect().size
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = maxf(9.24,15.94*viewport.y/maxf(1.0,viewport.x))
	var center := W.point(0,0.71)+Vector3.UP*1.0
	camera.global_transform = Transform3D(Basis(W.PartyFrame.right(),up,back),center+back*Camera.DISTANCE)
	counter.present(world)
	pass_view.present(world)
	for e in world.events:
		if e.kind == &"afterimage":
			actors[e.fighter.slot].afterimage(e.at.direction_to(e.to))
		elif e.kind == &"reject":
			camera.shake(0.046)
	sound.present(world)
	for f in world.fighters:
		actors[f.slot].present(W.DT,camera.global_basis.z)
		if not marks.is_empty():
			# Keep coincident brush strokes off the same depth plane.
			marks[f.slot].position = f.global_position+Vector3.UP*(0.078+0.002*f.slot)
		sound.pool.foot(f.global_position,f.last_motion.length(),f.slot,"")
	effects.present(W.DT)
