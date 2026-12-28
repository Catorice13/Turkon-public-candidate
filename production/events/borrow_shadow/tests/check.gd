extends "../room.gd"
const Route = preload("route.gd")
static var seen: Array[int] = []
static var reset_at := -1
var path: Array[Vector2i]
var claims := 0
var _exit := 0
var _series := false
var _faults := 0
var _landing := Transform3D.IDENTITY


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("only="):
			_index = int(arg.trim_prefix("only="))
		if arg == "series":
			_series = true
	super()
	path = Route.find_path(world)
	if _series and (_index in seen or (seen.size() == 1 and reset_at >= 0 and _index != reset_at)):
		printerr("repeat or wrong restart: ",seen," ",_index)
		get_tree().quit(1)


func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.physical_keycode = key
	_unhandled_input(event)


func _physics_process(_delta: float) -> void:
	if _exit > 0:
		_exit -= 1
		if not _exit:
			if _series and seen.size() < 6 and claims == 1:
				_press(KEY_N)
			else:
				print("tested: ",seen)
				get_tree().quit(0 if claims == 1 else 1)
		return
	if _series and seen.size() == 1 and reset_at < 0 and world.phase == Room.PLAY and world.age >= 16:
		reset_at = _index
		_press(KEY_R)
		return
	var cmd := Room.InputFrame.new()
	var at := Room.flat(player.global_position)
	var aim := at
	match world.phase:
		Room.WAIT:
			if world.ticks > 35:
				aim = Room.cell(Room.START)
		Room.PLAY:
			if not path.is_empty() and at.distance_to(Room.cell(path[0])) < 0.126:
				path.pop_front()
			if not path.is_empty():
				aim = Room.cell(path[0])
		Room.READY,Room.TAKEN:
			if _series and _index == 3 and world.phase == Room.TAKEN:
				aim = Vector2(5.5,1.15)
			elif at.distance_to(Room.LAND) > 1.27:
				aim = Room.LAND
			elif world.age > 12:
				cmd.interact_held = world.ticks%10 == 0
	var delta := aim-at
	if delta.length() > 0.05:
		cmd.move = Room.point(Vector2.from_angle(snappedf(delta.angle(),PI/4)))
	var before := world.phase
	advance(cmd)
	if live:
		_check_show()
	if before != world.phase:
		print("case ",_index,": phase ",world.phase," step ",world.ticks)
	for e in world.events:
		if e.kind == &"claimed":
			claims += 1
	if world.phase == Room.TAKEN and world.age == 126:
		print("complete ",_index," claims=",claims," visual faults=",_faults)
		if _faults:
			get_tree().quit(1)
			return
		seen.append(_index)
		_exit = 10
		sound.pool.reset()
	if world.ticks > 1600:
		printerr("timeout ",_index," phase=",world.phase," at=",at," remaining=",path.size())
		get_tree().quit(1)


func _check_show() -> void:
	var tick := world.age
	if world.phase == Room.OPEN and tick == 30:
		var focus := reflection.lens.position-reflection.lens.basis.z*20
		_expect(reflection.sheet.visible and focus.dot(Room.PartyFrame.ahead()) < -0.5,"water leads island")
	if world.phase == Room.PLAY and tick == 0:
		var focus := reflection.lens.position-reflection.lens.basis.z*20
		_expect(focus.distance_to(Vector3.UP*0.70) < 0.001,"mirror settled before input")
		_expect(reflection.ink.visible and reflection.ink._paint.shader == Shore.Reflection.Double.CUTOUT,"ink cutout")
		_expect(sound.pool._bank.pick[0].get_length() > 0.50,"room tail on the strike")
	if world.phase == Room.FOLD and tick == 30:
		var focus := reflection.lens.position-reflection.lens.basis.z*20
		_expect(reflection.sheet.visible and focus.dot(Room.PartyFrame.ahead()) < -0.65,"return current carries bank")
	if world.phase == Room.RISE and tick == 0:
		_expect(not reflection.sheet.visible,"return clears before breach")
	if world.phase != Room.TAKEN:
		return
	if tick == 0:
		_landing = shore.chest.transform
	if tick == 11:
		_expect(absf(shore.chest.rotation.z) > 0.01 and absf(shore.lid.rotation.x) < 0.18,"shudder before release")
	if tick in [28,46,70,126]:
		var fx := shore.treasure
		var lit := fx._lamp.is_visible_in_tree() and fx._lamp.light_energy > 0.0
		if tick == 28:
			_expect(lit and fx._fan.is_visible_in_tree() and shore.lid.rotation.x < -1.6,"burst with open lid")
		if tick == 46:
			var above := 0
			for i in fx._money.instance_count:
				if fx._money.get_instance_transform(i).origin.y > 1.4:
					above += 1
			_expect(above == 9 and fx.is_visible_in_tree(),"reward in motion")
		if tick == 70:
			var p := fx.to_global(fx._money.get_instance_transform(0).origin)
			_expect(p.distance_to(player.global_position+Vector3.UP*0.89) < 0.02,"returns to current position")
			if _series and _index == 3:
				_expect(Room.flat(player.global_position).distance_to(Room.LAND) > 2.5,"moving recipient")
		if tick == 126:
			_expect(not fx.is_visible_in_tree() and not lit and shore.chest.transform.is_equal_approx(_landing)
				and absf(shore.lid.rotation.x+1.99) < 0.001,"quiet open chest")


func _expect(ok: bool, label: String) -> void:
	if not ok:
		printerr("visual fault: ",label)
		_faults += 1
