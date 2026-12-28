extends "../room.gd"
static var stage := 0
const LEVELS := [0,1,1,2,0]
const KEYS := [KEY_2,KEY_R,KEY_3,KEY_1]


func _ready() -> void:
	super()
	set_physics_process(false)
	await get_tree().physics_frame
	if world.scene!=LEVELS[stage] or world.paired() or world.holding or drag!=-1 or world.ticks!=0:
		_fail("room state leaked")
		return
	if ground(Vector2(-10,5)).is_finite():
		_fail("off-screen input accepted")
		return
	if world.scene==W.SUN:
		var surface := W.point(Vector2(2.5,-2.63))+Vector3.UP*0.366
		var at := ground(camera.unproject_position(surface))
		world.cast(0,at)
		world.cast(1,Vector2(-4,3.55))
		advance(W.InputFrame.new())
		if world.beams_2d.size()!=4 or absf(world.beam_drift)>W.MOUTH:
			_fail("direct click on visible sunbeam")
			return
	var e := InputEventMouseButton.new()
	var prior := world.doors.duplicate()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = camera.unproject_position(W.point(world.start))
	e.pressed = true
	_input(e)
	advance(W.InputFrame.new())
	if not world.holding:
		_fail("drag not captured")
		return
	_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	e.pressed = false
	_input(e)
	advance(W.InputFrame.new())
	if world.holding or world.doors!=prior:
		_fail("lost focus fired a shot")
		return
	e.pressed = true
	_input(e)
	stage += 1
	print("Switch stage ",stage," level=",world.scene+1)
	if stage>KEYS.size():
		_stop()
		if world.phase!=W.CLOSED or drag!=-1 or world.doors[0].is_finite() or world.doors[1].is_finite():
			_fail("device left behind")
			return
		print("Water gates switches OK")
		get_tree().quit()
		return
	var key := InputEventKey.new()
	key.physical_keycode = KEYS[stage-1]
	key.pressed = true
	_input(key)


func _fail(msg: String) -> void:
	printerr("stage ",stage,": ",msg)
	get_tree().quit(1)
