extends "../room.gd"
static var step_index := 0


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	if code==KEY_SHIFT:
		e.location = KEY_LOCATION_RIGHT
	_input(e)


func _ready() -> void:
	super()
	set_physics_process(false)
	await get_tree().physics_frame
	if world.count!=[1,2,2,2,2,2,1][step_index] or variant!=[0,0,1,1,2,0,0][step_index] or world.phase!=T.WAIT:
		printerr("unexpected roster or state ",step_index)
		get_tree().quit(1)
		return
	step_index += 1
	match step_index:
		1,6: _key(KEY_F2)
		2:
			_key(KEY_ENTER)
			_key(KEY_SHIFT)
			if not devices.seats[0].tapped.is_empty() or not devices.seats[1].tapped.has("interact") or not devices.seats[1].tapped.has("dodge"):
				printerr("shared keyboard leak")
				get_tree().quit(1)
				return
			_key(KEY_2)
		3: _key(KEY_R)
		4: _key(KEY_3)
		5:
			_key(KEY_SLASH)
			if not devices.seats[1].tapped.has("attack") or devices.seats[0].tapped.has("attack"):
				get_tree().quit(1)
				return
			_key(KEY_1)
		7:
			print("Mirror tide: seven keyboard stages OK")
			get_tree().quit()
