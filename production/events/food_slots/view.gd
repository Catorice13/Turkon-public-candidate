extends Node3D
const Room = preload("encounter.gd")
const Cabinet = preload("cabinet.gd")
const Court = preload("court.gd")
const Delivery = preload("delivery.gd")
const Receipt = preload("receipt.gd")
const Sound = preload("sound.gd")
const Theatre = preload("theatre.gd")
const Devices = preload("res://players/device_input.gd")
const Camera = preload("res://players/party_camera.gd")
const Actor = preload("../../whitebox_room/view/actor_view.gd")
const FoeView = preload("../../whitebox_room/view/foe_view.gd")
const Effects = preload("../../whitebox_room/view/effects_view.gd")
const DT := 1.0/60
var live := DisplayServer.get_name() != "headless"
var world: Room
var camera: Camera
var devices: Devices
var actors: Array[Actor] = []
var views := {}
var sound := Sound.new()
var cabinet: Cabinet
var delivery: Delivery
var theatre: Theatre
var effects: Effects
var receipt: Receipt
var _zoom := 0.0


func build() -> void:
	var court := Court.new()
	add_child(court)
	court.build(live)
	camera.members = world.fighters
	camera.advance(DT)
	if live:
		get_viewport().msaa_3d = Viewport.MSAA_4X
		cabinet = Cabinet.new()
		add_child(cabinet)
		cabinet.rotation.y = Room.PartyFrame.YAW
		cabinet.build(world.trial)
		delivery = Delivery.new()
		add_child(delivery)
		delivery.build()
		theatre = Theatre.new()
		add_child(theatre)
		theatre.build(court)
		effects = Effects.new()
		add_child(effects)
		effects.setup(world.battle)
		var overlay := CanvasLayer.new()
		add_child(overlay)
		receipt = Receipt.new()
		overlay.add_child(receipt)
		receipt.world = world
		receipt.camera = camera
		receipt.devices = devices
		sound.setup(self,actors)
		cabinet.present(world)
		delivery.present(world)


func _present() -> void:
	camera.fighting = not world.foes.is_empty() or not world.shots.is_empty() or world.phase == Room.FUSE
	camera.advance(DT)
	var near := 1.0
	for f in world.fighters:
		near = minf(near,1.0-smoothstep(2.8,5.7,f.global_position.length()))
	var focus := near*(1.0-camera.mix)
	_zoom = move_toward(_zoom,1.0 if world.phase == Room.SPIN else 0.0,0.031)
	var aim := camera.to_local(Vector3.UP*(1.78+_zoom*0.15))
	camera.h_offset += aim.x*focus
	camera.v_offset += aim.y*focus
	camera.size *= 1.0-(0.074+0.108*smoothstep(0,1,_zoom))*focus
	if world.phase == Room.CHUTE:
		var frame := smoothstep(0,33,world.age)*(1.0-smoothstep(88,120,world.age))*focus
		camera.h_offset += world.mark.dot(Room.PartyFrame.right())*0.46*frame
		camera.v_offset -= 0.28*frame
		camera.size *= 1.0-0.145*frame
	cabinet.present(world)
	delivery.present(world)
	theatre.present(world,camera,delivery.good)
	sound.present(world)
	for e in world.events:
		match e.kind:
			&"afterimage": actors[e.fighter.slot].afterimage(e.at.direction_to(e.to))
			&"hit":
				if e.dealt and e.target is Room.Fighter:
					actors[e.target.slot].performer.flinch()
			&"detonate": camera.shake(0.16)
			&"puff": camera.shake(0.056)
			&"foe_down":
				if views.has(e.foe):
					views[e.foe].queue_free()
					views.erase(e.foe)
	for f in world.fighters:
		actors[f.slot].present(DT,camera.global_basis.z)
		sound.pool.foot(f.global_position,f.last_motion.length(),f.slot,"")
	for enemy in world.foes:
		if not views.has(enemy):
			var view := FoeView.new()
			add_child(view)
			view.setup(enemy)
			views[enemy] = view
		views[enemy].present(DT)
	effects.present(DT)
	receipt.queue_redraw()
