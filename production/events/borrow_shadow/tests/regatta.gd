extends "../room.gd"
const Route = preload("route.gd")
const PLACES := {
	2: [Vector2(-0.85,0),Vector2(0.85,0)],
	3: [Vector2(-1.0,0.46),Vector2(0,-1.0),Vector2(1.0,0.46)],
	4: [Vector2(-1.22,0.25),Vector2(-0.45,-0.82),Vector2(0.45,0.82),Vector2(1.22,-0.25)]
}
static var completed := {}
var seats := 4
var series := false
var paths := []
var receipts := {}
var went_up := 0
var together := 0
var _closing := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("seats="):
			seats = int(arg.trim_prefix("seats="))
		elif arg == "series":
			series = true
	pairs = true
	guests = [-1,101,102].slice(0,seats-1)
	super()
	for slot in seats:
		var side := int(slot in world.teams[1])
		paths.append(Route.find_path(world,".",world.starts[slot],world.goals[side]))
	if completed.has(_index):
		_fail("repeated board")
	print("board ",_index," seats ",seats," draw ",seat_order)


func _fail(reason: String) -> void:
	printerr(reason," tick ",world.ticks," phase ",world.phase," remaining ",paths)
	get_tree().quit(1)


func _physics_process(_delta: float) -> void:
	if _closing:
		_closing -= 1
		if not _closing:
			if series and completed.size() < 6:
				var next := InputEventKey.new()
				next.pressed = true
				next.physical_keycode = KEY_N
				_unhandled_input(next)
			else:
				print("tested ",seats,"P: ",completed.keys())
				get_tree().quit()
		return
	var frames := []
	for f in world.fighters:
		var slot := f.slot
		var at := Room.flat(f.global_position)
		var dest := at
		var cmd := Room.InputFrame.new()
		var side := int(slot in world.teams[1])
		match world.phase:
			Room.WAIT:
				if world.ticks > (150 if slot == seats-1 else 30):
					dest = world.socket()+PLACES[seats][slot]
			Room.PLAY:
				var path: Array = paths[slot]
				if not path.is_empty() and at.distance_to(world.tile(path[0])) < 0.126:
					path.pop_front()
				if world.age > 52+side*68+world.teams[side].find(slot)*35 and not path.is_empty() and world.winners[side] < 0:
					dest = world.tile(path[0])
			Room.READY:
				if slot == world.winners[side] and world.age > 13+side*18:
					if at.distance_to(world.lands[side]) > 1.22:
						dest = world.lands[side]
					else:
						cmd.interact_held = world.age%10 == 0
		var delta := dest-at
		if delta.length() > 0.05:
			cmd.move = Room.point(Vector2.from_angle(snappedf(delta.angle(),PI/4)))
		frames.append(cmd)
	var before := world.phase
	advance_party(frames)
	if before == Room.WAIT:
		var on_plate := world.fighters.all(func(f): return Room.flat(f.global_position).distance_to(world.socket()) <= 1.5)
		together = together+1 if on_plate else 0
		if together == 1:
			print("all on plate step ",world.ticks)
		if (world.phase == Room.OPEN) != (together == 90):
			_fail("incorrect start after %d steps together" % together)
			return
	if before != world.phase:
		print("phase ",world.phase," step ",world.ticks)
	if live and world.phase == Room.PLAY and world.age == 35:
		if reflection.inks.size() != seats or reflection.prizes.size() != 2 or shore._marks.size() != seats:
			_fail("missing actors or boxes")
		for i in seats:
			var dye: Color = reflection.inks[i]._paint.get_shader_parameter("dye")
			if not dye.is_equal_approx(Room.Twin.PAINT[i]):
				_fail("wrong ink")
	for e in world.events:
		if e.kind == &"breach":
			went_up += 1
			if -1 in world.winners:
				_fail("premature breach")
		if e.kind == &"claimed":
			if receipts.has(e.box) or world.winners[e.box] != e.slot:
				_fail("duplicate or wrong owner")
			receipts[e.box] = e.slot
	if live and world.phase == Room.RISE and world.age == 34:
		for box in shore._chests:
			if not box.visible or box.position.y < 2.4:
				_fail("boxes did not surface together")
	if world.phase == Room.TAKEN and world.age == 125:
		if receipts.size() != 2 or went_up != 1:
			_fail("receipt count")
			return
		print("complete ",_index," owners ",receipts)
		completed[_index] = true
		_closing = 10
		sound.pool.reset()
	if world.ticks > 1700:
		_fail("timeout")
