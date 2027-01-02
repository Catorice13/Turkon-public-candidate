extends SceneTree
## “彼岸双生”和双生冲击波的画面：让人倒下，按步数拍几张拼成一张；也能连着拍，留给 GIF。
## 必须开窗口、走 Forward+ 软件渲染，经 one_window.sh 运行，配 --fixed-fps 60。参数（写在 -- 之后）：
##   in=boss|morning|white   在哪间房，默认首领房
##   at=10,50,64   倒下以后第几步拍，一行 cols 张（默认 3）   from=x,z   站在哪里   duo   两个人一起倒下
##   every=4,0,270   每几步存一张，从第几步到第几步，给 GIF 用   out=前缀   calm   镜头用非战斗的低俯角   cold   跳过开场预热
##   tall=1.35   1P 换成占位角色，身高是木叶的几倍   crop=560,620   只留画面正中这么大一块

const InputFrame = preload("res://combat/input_frame.gd")
const ROOMS := {"boss": "res://../production/morning_boss/room.tscn", "morning": "res://../production/morning_room/room.tscn", "white": "res://../production/whitebox_room/room.tscn"}
const SPOTS := {"boss": Vector3(-1.0, 0, 2.6), "morning": Vector3.INF, "white": Vector3(-13.0, 0, -0.4)}

class Still:
	extends "../pilot.gd"
	func drive(_s: Session, f: Fighter, _t: int) -> InputFrame:
		var frame := InputFrame.new()
		frame.aim = f.facing
		return frame

var room: Node3D
var options := {}
var tiles: Array[Image] = []


func _initialize() -> void:
	create_timer(590.0, true, false, true).timeout.connect(quit)
	for word in OS.get_cmdline_user_args():
		var pair := word.split("=")
		options[pair[0]] = pair[1] if pair.size() > 1 else ""
	var place: String = options.get("in", "boss")
	await process_frame
	room = load(ROOMS[place]).instantiate()
	room.live = false
	root.add_child(room)
	room.set_physics_process(false)
	# 大房间开场先走一遍过场；加 cold 跳过预热，快得多。
	await physics_frame
	while "crossing" in room and room.crossing.busy:
		await physics_frame
	room.hud.help_shown = false
	var battle: Object = room.session.battle
	for battle_room: Node3D in room.session.rooms:
		battle_room.phase = battle_room.Phase.CLEARED
	var at: Vector3 = SPOTS[place]
	if options.has("from"):
		var pair: PackedFloat64Array = options.from.split_floats(",")
		at = Vector3(pair[0], 0, pair[1])
	if at == Vector3.INF:
		at = battle.fighters[0].global_position
	room.pilots.clear()
	for f: Node3D in battle.fighters:
		f.relocate(at + Vector3(3.2, 0, 1.0) * f.slot, 0)
		f.facing = Vector3(0.6, 0, 0.8).normalized()
		room.actors[f.slot].snap()
		room.pilots.append(Still.new())
		if f.slot < (2 if options.has("duo") else 1):
			battle.triggers.hold(f.slot, room.EARLY_ITEMS[5])
	for spot: Vector3 in [Vector3(3.4, 0, -1.2), Vector3(-3.2, 0, -2.0), Vector3(1.0, 0, 4.0)]:
		battle.add_foe(room.PRACTICE, at + spot)
	if options.has("tall"):
		room._dress(0, 1)
		var build: RefCounted = room.actors[0].performer.build
		for key: String in ["hip_height", "hip_half", "stance_half", "thigh", "shin", "ankle", "chest_height", "shoulder", "upper_arm", "forearm"]:
			build.set(key, build.get(key) * float(options.tall))
	room.camera.mix = 0.0 if options.has("calm") else 1.0
	room.camera.snap()
	room.effects.show_off(at)
	room.effects.rest()
	print("%.1f 秒 场地搭好，人在 %s" % [Time.get_ticks_msec() / 1000.0, at])
	_see(false)
	await _go(50)
	for f: Node3D in battle.fighters:
		room._strike(f, 1e6)
	var want: Array = Array(options.get("at", "").split(",", false)).map(func(word: String) -> int: return int(word))
	var every: PackedFloat64Array = options.get("every", "0,0,0").split_floats(",")
	var last: int = maxi(want.max() if not want.is_empty() else 0, int(every[2]))
	for step in last + 1:
		await _go(1)
		if step in want:
			tiles.append(await _draw())
		if every[0] > 0.0 and step >= every[1] and step <= every[2] and int(step - every[1]) % int(every[0]) == 0:
			(await _draw()).save_png("%s%04d.png" % [options.out, step])
	if not tiles.is_empty():
		var size := tiles[0].get_size()
		var cols := int(options.get("cols", "3"))
		var sheet := Image.create_empty(size.x * cols, size.y * ceili(tiles.size() / float(cols)), false, tiles[0].get_format())
		for i in tiles.size():
			sheet.blit_rect(tiles[i], Rect2i(Vector2i.ZERO, size), Vector2i(size.x * (i % cols), size.y * floori(i / float(cols))))
		sheet.save_png(options.get("out", "twin_") + "sheet.png")
	print("%.1f 秒 拍完" % (Time.get_ticks_msec() / 1000.0))
	quit()


func _see(on: bool) -> void:
	RenderingServer.render_loop_enabled = on
	root.disable_3d = not on


func _go(count: int) -> void:
	for i in count:
		await physics_frame
		if not options.has("calm"):
			room.camera.mix = 1.0
		room.advance()


func _draw() -> Image:
	_see(true)
	await RenderingServer.frame_post_draw
	var out := root.get_texture().get_image()
	_see(false)
	if options.has("crop"):
		var want: PackedFloat64Array = options.crop.split_floats(",")
		var part := Vector2i(int(want[0]), int(want[1])).min(out.get_size())
		return out.get_region(Rect2i((out.get_size() - part) / 2, part))
	return out
