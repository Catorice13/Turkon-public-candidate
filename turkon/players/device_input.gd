extends Node
## 设备到 InputFrame 的唯一转换处。一套键鼠、若干手柄，各自占一个玩家槽位。
## 逐设备读取，不走 InputMap：同名动作会把所有手柄混在一起。

signal joined(slot: int)

const InputFrame = preload("res://combat/input_frame.gd")
const PartyFrame = preload("res://combat/party_frame.gd")
const MAX_SLOTS := 4
const DEADZONE := 0.22
const TRIGGER := 0.45

enum Source { KEYBOARD_MOUSE, KEYBOARD_ARROWS, PAD }

## 改键只需要改这两张表。
const KEYS := {
	Source.KEYBOARD_MOUSE: {
		"left": KEY_A, "right": KEY_D, "up": KEY_W, "down": KEY_S,
		"dodge": KEY_SPACE, "interact": KEY_F, "attack": KEY_J, "skill": KEY_K},
	Source.KEYBOARD_ARROWS: {
		"left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN,
		"dodge": KEY_KP_3, "interact": KEY_KP_0, "attack": KEY_KP_1, "skill": KEY_KP_2},
}
const PAD := {
	"dodge": JOY_BUTTON_A, "interact": JOY_BUTTON_X, "attack": JOY_BUTTON_RIGHT_SHOULDER, "skill": JOY_BUTTON_LEFT_SHOULDER}

class Seat:
	extends RefCounted
	var source := Source.KEYBOARD_MOUSE
	var device := 0
	## 两个物理步之间按下又松开的键也要算一次。
	var tapped := {}
	var wait_attack := false
	var wait_interact := false

var seats: Array[Seat] = []
var allow_join := true
## 由视图提供：把鼠标位置换成世界水平面上的点。
var pointer: Callable


func _init() -> void:
	var first := Seat.new()
	seats.append(first)


func join(source: Source, device := 0) -> int:
	if not allow_join or seats.size() >= MAX_SLOTS:
		return -1
	for seat in seats:
		if seat.source == source and seat.device == device:
			return -1
	var seat := Seat.new()
	seat.source = source
	seat.device = device
	seats.append(seat)
	joined.emit(seats.size() - 1)
	return seats.size() - 1


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		var seat := _pad_seat(event.device)
		if seat == null:
			if event.button_index == JOY_BUTTON_START:
				join(Source.PAD, event.device)
			return
		for action: String in PAD:
			if PAD[action] == event.button_index:
				seat.tapped[action] = true
	elif event is InputEventJoypadMotion and event.axis_value > TRIGGER:
		var seat := _pad_seat(event.device)
		if seat != null and not seat.tapped.get("trigger%d" % event.axis, false):
			if event.axis == JOY_AXIS_TRIGGER_RIGHT:
				seat.tapped["attack"] = true
			elif event.axis == JOY_AXIS_TRIGGER_LEFT:
				seat.tapped["skill"] = true
			seat.tapped["trigger%d" % event.axis] = true
	elif event is InputEventKey and not event.echo:
		for seat in seats:
			if KEYS.has(seat.source):
				for action: String in KEYS[seat.source]:
					if KEYS[seat.source][action] == event.physical_keycode:
						if event.pressed:
							seat.tapped[action] = true
						elif action == "interact":
							seat.wait_interact = false
						elif action == "attack" and seat.wait_attack:
							seat.wait_attack = seat.source == Source.KEYBOARD_MOUSE and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	elif event is InputEventMouseButton and seats[0].source == Source.KEYBOARD_MOUSE:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				seats[0].tapped["attack"] = true
			elif not Input.is_physical_key_pressed(KEYS[Source.KEYBOARD_MOUSE].attack):
				seats[0].wait_attack = false
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			seats[0].tapped["skill"] = true


func _pad_seat(device: int) -> Seat:
	for seat in seats:
		if seat.source == Source.PAD and seat.device == device:
			return seat
	return null


## On a control handoff, discard menu taps and require already held actions to be released.
func release_actions() -> void:
	for slot in seats.size():
		var seat := seats[slot]
		seat.tapped.clear()
		seat.wait_attack = false
		seat.wait_interact = false
		var frame := read(slot, Vector3.ZERO)
		seat.wait_attack = frame.attack_held
		seat.wait_interact = frame.interact_held


## 每个物理步调用一次。
func read(slot: int, body_at: Vector3) -> InputFrame:
	var seat := seats[slot]
	var frame := InputFrame.new()
	var stick := Vector2.ZERO
	if seat.source == Source.PAD:
		stick = _stick(seat.device, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
		var look := _stick(seat.device, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
		frame.aim = _world(look).normalized()
		frame.soft_aim = look == Vector2.ZERO
		var right_trigger := Input.get_joy_axis(seat.device, JOY_AXIS_TRIGGER_RIGHT)
		frame.attack_held = right_trigger > TRIGGER or Input.is_joy_button_pressed(seat.device, PAD.attack)
		frame.interact_held = Input.is_joy_button_pressed(seat.device, PAD.interact)
		if right_trigger < TRIGGER * 0.6:
			seat.tapped.erase("trigger%d" % JOY_AXIS_TRIGGER_RIGHT)
		if Input.get_joy_axis(seat.device, JOY_AXIS_TRIGGER_LEFT) < TRIGGER * 0.6:
			seat.tapped.erase("trigger%d" % JOY_AXIS_TRIGGER_LEFT)
	else:
		var keys: Dictionary = KEYS[seat.source]
		stick = Vector2(_down(keys.right) - _down(keys.left), _down(keys.down) - _down(keys.up)).limit_length(1.0)
		frame.attack_held = Input.is_physical_key_pressed(keys.attack)
		frame.interact_held = Input.is_physical_key_pressed(keys.interact)
		frame.soft_aim = true
		if seat.source == Source.KEYBOARD_MOUSE and pointer.is_valid():
			frame.attack_held = frame.attack_held or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
			var away: Vector3 = pointer.call() - body_at
			away.y = 0.0
			if away.length() > 0.15:
				frame.aim = away.normalized()
				frame.soft_aim = false
	frame.move = _world(stick)
	for action: String in ["attack", "skill", "dodge"]:
		frame.set(action, seat.tapped.has(action))
		seat.tapped.erase(action)
	seat.tapped.erase("interact")
	if seat.wait_attack:
		seat.wait_attack = frame.attack_held
		frame.attack_held = false
		frame.attack = false
	if seat.wait_interact:
		seat.wait_interact = frame.interact_held
		frame.interact_held = false
	return frame


func _down(key: Key) -> float:
	return float(Input.is_physical_key_pressed(key))


func _stick(device: int, x: JoyAxis, y: JoyAxis) -> Vector2:
	var raw := Vector2(Input.get_joy_axis(device, x), Input.get_joy_axis(device, y))
	var length := raw.length()
	if length < DEADZONE:
		return Vector2.ZERO
	return raw / length * minf(inverse_lerp(DEADZONE, 0.95, length), 1.0)


## 屏幕方向转世界方向：屏幕上方是镜头前方。
func _world(stick: Vector2) -> Vector3:
	return PartyFrame.right() * stick.x - PartyFrame.ahead() * stick.y
