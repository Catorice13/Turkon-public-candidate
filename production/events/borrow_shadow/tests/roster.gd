extends "../room.gd"
static var run := 0
static var saved: Array = []
const COUNTS := [2,2,3,2,3,4,2]


func _ready() -> void:
	pairs = true
	super()
	set_physics_process(false)
	await get_tree().physics_frame
	if world.fighters.size() != COUNTS[run] or devices.seats.size() != COUNTS[run]:
		_fail("unexpected seats")
		return
	if live and (actors.size() != COUNTS[run] or reflection.inks.size() != COUNTS[run]):
		_fail("unexpected views")
		return
	print("roster ",run," seats ",guests," draw ",seat_order)
	run += 1
	match run:
		1:
			_key(KEY_ENTER)
			_key(KEY_SHIFT)
			if not devices.seats[1].tapped.has_all(["dodge","interact"]) or not devices.seats[0].tapped.is_empty():
				_fail("arrows input leaked")
				return
			saved = seat_order.duplicate()
			_key(KEY_R)
		2:
			if saved != seat_order:
				_fail("restart changed pairing")
				return
			_pad_start(101)
		3:
			_pad_start(101)
			_key(KEY_F2)
		4:
			if devices.seats[1].source != Devices.Source.PAD or devices.seats[1].device != 101:
				_fail("wrong pad")
				return
			_key(KEY_F2)
		5:
			_pad_start(102)
		6:
			_pad_start(103)
			_key(KEY_R)
		7:
			world.phase = Room.PLAY
			_pad_start(101)
			if guests.size() != 1:
				_fail("midgame join")
				return
			print("roster complete")
			get_tree().quit()


func _key(code: Key) -> void:
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = code
	key.location = KEY_LOCATION_RIGHT
	_unhandled_input(key)


func _pad_start(id: int) -> void:
	var event := InputEventJoypadButton.new()
	event.device = id
	event.button_index = JOY_BUTTON_START
	event.pressed = true
	_input(event)


func _fail(message: String) -> void:
	printerr(message," stage=",run)
	get_tree().quit(1)
