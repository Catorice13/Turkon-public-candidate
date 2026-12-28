extends "../room.gd"
const COUNTS := [1,1,1,1,1,2,2,3,4,2,1]
static var stage := 0
static var prior: W.Card


func _ready() -> void:
	super()
	set_physics_process(false)
	await get_tree().physics_frame
	var count: int = COUNTS[stage]
	if card.seats != count or world.fighters.size() != count or devices.seats.size() != count:
		_fail("wrong seats")
		return
	if count > 1 and card.mode == W.Card.STANDARD:
		_fail("ordinary card in party")
		return
	if live and (counter.flaps.size() != card.ports or marks.size() != (count if count > 1 else 0)):
		_fail("stale counter or marks")
		return
	print("stage ",stage," seats=",count," variant=",card.variant)
	stage += 1
	match stage:
		1:
			prior = card
			_key(KEY_R)
		2:
			if prior != card:
				_fail("retry changed card")
				return
			_key(KEY_2)
		3:
			if prior != card or not ranged:
				_fail("weapon changed card")
				return
			_key(KEY_N)
		4:
			if prior.variant == card.variant:
				_fail("immediate repeat")
				return
			prior = card
			_key(KEY_F3)
		5:
			if card.variant != (prior.variant+1)%6:
				_fail("wrong cycle")
				return
			_key(KEY_F2)
		6:
			card = W.Card.new(2,7,0,3)
			_key(KEY_F3)
		7:
			if card.variant != 2:
				_fail("party cycle must skip both ordinary directions")
				return
			_key(KEY_SLASH)
			if not devices.seats[1].tapped.has("attack") or not devices.seats[0].tapped.is_empty():
				_fail("seat input leaked")
				return
			_pad(101)
		8:
			_pad(101)
			_pad(102)
		9:
			_pad(103)
			_key(KEY_R)
		10:
			_key(KEY_F2)
		11:
			world.phase = W.RUN
			prior = card
			_pad(101)
			_key(KEY_N)
			_key(KEY_F3)
			if card != prior or not guests.is_empty():
				_fail("mid-run change")
				return
			print("Pickup roster complete")
			get_tree().quit()


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.physical_keycode = code
	_unhandled_input(event)


func _pad(id: int) -> void:
	var event := InputEventJoypadButton.new()
	event.pressed = true
	event.device = id
	event.button_index = JOY_BUTTON_START
	_input(event)


func _fail(message: String) -> void:
	printerr(message," stage=",stage)
	get_tree().quit(1)
