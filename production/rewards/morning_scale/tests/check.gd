extends "../room.gd"
## Test-only driver. Exercise the route from spawn to collection without relocating.
const Layout = Room.Layout
var _number := 0
var _pause := 0
var _path: Array = []
var _output := ""
var _until := 5
var _seen := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_output = arg.trim_prefix("out=")
		if arg.begins_with("only="):
			_number = int(arg.trim_prefix("only="))
			_until = _number
	super()


func _next(_last: int) -> int:
	return _number


func _open(index: int) -> void:
	super(index)
	_pause = 51
	_path.clear()
	var layout := world.layout
	for pair in layout.pads.size()/2:
		_walk(layout.pads[pair*2],73)
		if index == Layout.TEA:
			_walk(Vector2(-1.62,1.18))
		if index == Layout.FERRY:
			_walk(Vector2(-1.72,-0.74))
			_walk(Vector2(1.72,-0.74),0,true)
		_walk(layout.pads[pair*2+1],157,index != Layout.FERRY)
	match index:
		Layout.TEA: _walk(Vector2(1.67,-1.63))
		Layout.FERRY: _walk(Vector2(1.72,-0.74))
		Layout.STEAM: _walk(Vector2(3.26,-1.70))
	_walk(layout.landing,21)
	_path.back().arrival = 1.15


func _walk(p: Vector2, wait := 0, roll := false) -> void:
	_path.append({"p":p,"wait":wait,"roll":roll})


func _physics_process(_delta: float) -> void:
	var f := world.fighters[0]
	var cmd := Room.InputFrame.new()
	if _pause > 0:
		_pause -= 1
	elif not _path.is_empty():
		var goal: Dictionary = _path[0]
		var delta: Vector2 = goal.p-Room.flat(f.global_position)
		if delta.length() < goal.get("arrival",0.18):
			_pause = goal.wait
			_path.pop_front()
		else:
			var angle := snappedf(delta.angle(),PI/4)
			cmd.move = Room.point(Vector2.from_angle(angle))
			cmd.dodge = goal.roll
			goal.roll = false
	elif world.taken < 0:
		cmd.interact_held = world.ticks%10 == 0
	advance([cmd])
	if world.ticks == 42:
		_shot("entry")
	if world.age == 0:
		_shot("action")
	if world.taken == 32:
		_shot("finish")
	if world.ticks >= 1120:
		printerr("Check failed: ",_number," at ",Room.flat(f.global_position)," remaining ",_path.size()," state ",world.locked," ",world.age)
		get_tree().quit(1)
	if world.taken == 98:
		print("Check ",_number," complete: ",world.ticks," ticks")
		_seen += 1
		if _number == _until:
			print("Completed: ",_seen)
			get_tree().quit()
		else:
			_number += 1
			_open(_number)


func _shot(label: String) -> void:
	if live and not _output.is_empty():
		var file := _output.path_join("%d-%s.png"%[_number,label])
		await RenderingServer.frame_post_draw
		if get_viewport().get_texture().get_image().save_png(file) != OK:
			get_tree().quit(1)
