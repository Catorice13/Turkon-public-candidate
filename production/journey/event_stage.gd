extends CanvasLayer
## A room has its own lighting and collision space, not its own player or clock.
const Rooms = preload("event_world.gd")
const Host = Rooms.Activity.Host
const HostCamera = preload("res://players/party_camera.gd")
var stop: Rooms.Invitation
var host: Host
var view: Node3D
var stage := SubViewport.new()
var _page := TextureRect.new()
var _back := Button.new()
var _receipt := Label.new()
var _notice := 0
var _origin: Vector3
var _facing: Vector3
var _floor_patches: Array[Host.Patch]
var _mask: int
var _camera_mask: int
var _shared: bool


func open(place: Node, invitation: Rooms.Invitation) -> void:
	layer = 12
	stop = invitation
	host = place.session.battle
	place.add_child(self)
	add_child(_page)
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.own_world_3d = true
	stage.size = Vector2i(get_viewport().get_visible_rect().size)
	stage.msaa_3d = get_viewport().msaa_3d
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_page.add_child(stage)
	_page.texture = stage.get_texture()
	get_viewport().disable_3d = true
	place.scenery.market.weather.mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	place.scenery.process_mode = Node.PROCESS_MODE_DISABLED
	place.hud.hide()
	place.hud.map.large = false
	place.hud.map.set_process(false)
	place.escort.wind.clear()
	place.escort.hide()
	var hero := host.fighters[0]
	_origin = hero.position
	_facing = hero.facing
	_shared = host.shared_view
	_mask = hero.collision_mask
	_camera_mask = place.camera.cull_mask
	_floor_patches = host.patches
	host.patches = []
	for foe in host.foes:
		place._drop(foe)
	host.clear_foes()
	host.events.clear()
	place.effects.present(Host.DT)
	place.effects.rest()
	host.shared_view = false
	host.reparent(stage, false)
	hero.collision_mask = Host.WALL
	stop.start(host, stage)
	_relocate(place, stop.resume_at, -stop.resume_at.normalized() if stop.rules is Rooms.Bun else Host.PartyFrame.ahead(), stage)
	view = Rooms.VIEWS[stop.id].new()
	stage.add_child(view)
	view.world = stop.rules
	view.camera = place.camera
	view.devices = place.devices
	view.actors = place.actors
	if view.live or stop.rules is Rooms.Bun or stop.rules is Rooms.Slots:
		view.build()
	if view.live and stop.rules is Rooms.Slots:
		view._present()
	if stop.rules is Rooms.Bun:
		view._present()
	_make_overlay(place)


func _make_overlay(place: Node) -> void:
	add_child(_back)
	_back.focus_mode = Control.FOCUS_NONE
	_back.text = "返回地牢"
	_back.add_theme_font_size_override("font_size", 19)
	_back.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_back.offset_left = -152
	_back.offset_right = -22
	_back.offset_top = 18
	_back.offset_bottom = 62
	_back.pressed.connect(place.leave_event)
	_back.hide()
	add_child(_receipt)
	_receipt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_receipt.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_receipt.offset_left = -230
	_receipt.offset_right = 230
	_receipt.offset_top = 26
	_receipt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_receipt.add_theme_font_size_override("font_size", 22)
	_receipt.add_theme_constant_override("outline_size", 7)
	_receipt.add_theme_color_override("font_outline_color", Color("1c3838"))
	_receipt.add_theme_color_override("font_color", Color("fff1b8"))


func _relocate(place: Node, to: Vector3, facing: Vector3, parent: Node) -> void:
	var hero := host.fighters[0]
	hero.relocate(to, 0)
	hero.facing = facing
	hero.aim = facing
	hero.trail.clear()
	hero.last_motion = Vector3.ZERO
	hero.reset_physics_interpolation()
	var camera: HostCamera = place.camera
	camera.reparent(parent, false)
	camera.make_current()
	camera.near = .1
	camera.fighting = parent == stage and not (stop.rules is Rooms.Bun or stop.rules is Rooms.Slots)
	camera.mix = float(camera.fighting)
	camera.snap()
	camera.advance(Host.DT)
	for actor in place.actors:
		actor.reparent(parent, false)
		actor.transform = Transform3D.IDENTITY
		actor.snap()
		actor.present(Host.DT, camera.global_basis.z)


func advance(place: Node) -> void:
	stage.size = Vector2i(get_viewport().get_visible_rect().size)
	var devices: Node = place.devices
	var seat = devices.seats[0]
	var tap: bool = not seat.wait_interact and seat.tapped.has("interact")
	var cmd: Host.InputFrame = devices.read(0, host.fighters[0].global_position)
	cmd.interact_held = cmd.interact_held or tap
	if stop.rules is Rooms.Bun:
		view.step([cmd])
	else:
		stop.rules.step([cmd])
		if view.live:
			view._present()
	place.coats[0].present(Host.DT, host)
	for event in host.events:
		if stop.record(event):
			_notice = 104
			_receipt.text = "本次奖励已记下" if not event.has("tier") else "第 %d 档 · 奖励已记下" % event.tier
		elif event.kind == &"result" and event.tier == 0:
			_notice = 104
			_receipt.text = "这次未达档"
	_notice = maxi(0, _notice - 1)
	_receipt.modulate.a = smoothstep(0, 18, _notice)
	_back.visible = can_leave()
	place.session.check_wipe()


func can_leave() -> bool:
	return stop.can_leave() and host.fighters[0].state == Host.Fighter.State.FREE


func close(place: Node) -> void:
	view.sound.pool.reset()
	stop.store(place.world)
	host.clear_foes()
	host.events.clear()
	host.patches = _floor_patches
	host.shared_view = _shared
	host.reparent(place.session, false)
	host.fighters[0].collision_mask = _mask
	place.camera.cull_mask = _camera_mask
	_relocate(place, _origin, _facing, place)
	place.scenery.process_mode = Node.PROCESS_MODE_INHERIT
	get_viewport().disable_3d = false
	place.devices.set_process_unhandled_input(true)
	place.stops.release_inputs()
	place.hud.show()
	place.hud.map.set_process(true)
	place._present_place()
	place.hud.say("已记下 %d 份奖励" % stop.receipts.size() if not stop.receipts.is_empty() else Rooms.TITLES[stop.id])
	place.hud.present(Host.DT)
	hide()
	queue_free()
