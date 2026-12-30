extends SceneTree
## 截图用。必须开窗口、走 Forward+ 软件渲染，经 one_window.sh 运行，配 --fixed-fps 60。参数：
##   list=步:名字,步:名字   从开局算起走到第几步拍一张；名字随意，存成 out+名字.png。名字后加 *3 表示连拍 3 张，每张隔 6 步
##   from=x,z   1P 站在哪里开始    walk=x,z   1P 一直往哪边走    pilot   改用自动玩家
##   calm       不开打，只看场地    tilt   镜头固定在战斗俯角
##   set=名字/x,z/走向x,z/步数/calm+tilt;…   一次拍好几个地方，省得每张都重新编译着色器；最后一段可省
##   catch=事/等几步*张数+隔几步,…   一直打到那件事出现，再等几步开始拍。事有 wave（冲击波）、goo、sesame、seed（水镜花生）、
##            boss（青团出场）、bowl（二阶段）、heart（花生之心出来）
##   out=前缀   duo、foe=…、weapon=corn、seed=N 原样交给 room.gd

const ROOM = preload("../room.tscn")
const InputFrame = preload("res://combat/input_frame.gd")


class Still:
	extends "../../whitebox_room/pilot.gd"
	var walk := Vector3.ZERO

	func drive(_s: Session, _f: Fighter, _t: int) -> InputFrame:
		var frame := InputFrame.new()
		frame.move = walk
		return frame


var room: Node3D
var steps := 0
var tilted := false


func _initialize() -> void:
	var options := {}
	for word in OS.get_cmdline_user_args():
		var pair := word.split("=")
		options[pair[0]] = pair[1] if pair.size() > 1 else ""
	await process_frame
	room = ROOM.instantiate()
	room.live = false
	root.add_child(room)
	room.set_physics_process(false)
	room.hud.help_shown = false
	if options.has("bare"):
		room.hud.hide()
	print("%.1f 秒 场地搭好" % (Time.get_ticks_msec() / 1000.0))
	var battle: Object = room.session.battle
	for f: Node3D in battle.fighters:
		f.def = f.def.duplicate()
		f.def.max_hp = 90000.0
		f.hp = 90000.0
		if not options.has("pilot"):
			room.pilots.append(Still.new())
		else:
			room.pilots.append(room.BossPilot.new())
	if options.has("from"):
		for f: Node3D in battle.fighters:
			f.relocate(_spot(options.from) + Vector3(1.3, 0, 0.4) * f.slot, 0)
			room.actors[f.slot].snap()
	if options.has("walk"):
		for pilot in room.pilots:
			pilot.walk = _spot(options.walk)
	tilted = options.has("tilt")
	if options.has("calm"):
		for arena: Node3D in room.session.rooms:
			arena.phase = arena.Phase.CLEARED
	room.camera.snap()
	if options.has("set"):
		for word: String in options.set.split(";"):
			await _place(word.split("/"), options.get("out", "shot_"))
	for word: String in options.get("list", "" if options.has("set") else "30:start").split(",", false):
		var parts := word.split(":")
		await _go(int(parts[0]))
		var burst := parts[1].split("*")
		await _draw(options.get("out", "shot_") + burst[0], 3)
		if burst.size() > 1:
			for i in range(1, int(burst[1])):
				await _go(steps + 6)
				await _draw("%s%s_%d" % [options.get("out", "shot_"), burst[0], i], 1)
	for word: String in options.get("catch", "").split(",", false):
		await _catch(word.split("/"), options.get("out", "shot_"))
	quit()


func _catch(parts: PackedStringArray, out: String) -> void:
	var limit := steps + 6000
	while not _happens(parts[0]) and steps < limit:
		await _go(steps + 1)
	if steps >= limit:
		print("等了 6000 步也没有 %s" % parts[0])
		return
	var how := parts[1] if parts.size() > 1 else "0"
	var gap := int(how.get_slice("+", 1)) if "+" in how else 6
	how = how.get_slice("+", 0)
	var count := int(how.get_slice("*", 1)) if "*" in how else 1
	await _go(steps + int(how))
	for i in count:
		if i > 0:
			await _go(steps + gap)
		await _draw("%s%s_%d" % [out, parts[0], i], 2)


func _happens(what: String) -> bool:
	var battle: Object = room.session.battle
	match what:
		"wave":
			return not battle.waves.is_empty()
		"goo":
			return battle.goos.any(func(goo: RefCounted) -> bool: return goo.landed())
		"sesame":
			return battle.shots.any(func(shot: RefCounted) -> bool: return shot.def.look == &"sesame")
		"seed":
			return battle.foes.any(func(foe: Node3D) -> bool: return "seeds" in foe and not foe.seeds.is_empty())
		"boss":
			return not battle.foes.is_empty()
		"bowl":
			return battle.foes.any(func(foe: Node3D) -> bool: return foe.def.look == &"qingtuan_bowl")
		"heart":
			return battle.foes.any(func(foe: Node3D) -> bool: return foe.def.look == &"peanut_heart" and not foe.get("nested"))
	return false


func _place(parts: PackedStringArray, out: String) -> void:
	var how := parts[4] if parts.size() > 4 else "calm"
	tilted = "tilt" in how
	for arena: Node3D in room.session.rooms:
		arena.phase = arena.Phase.CLEARED if "calm" in how else arena.Phase.IDLE
	for f: Node3D in room.session.battle.fighters:
		f.relocate(_spot(parts[1]) + Vector3(1.3, 0, 0.4) * f.slot, 0)
		room.actors[f.slot].snap()
		if "walk" in room.pilots[f.slot]:
			room.pilots[f.slot].walk = _spot(parts[2])
	room.camera.mix = 1.0 if tilted else 0.0
	room.camera.snap()
	await _go(steps + int(parts[3]))
	await _draw(out + parts[0], 2)


func _spot(words: String) -> Vector3:
	var pair := words.split_floats(",")
	return Vector3(pair[0], 0, pair[1])


func _see(on: bool) -> void:
	RenderingServer.render_loop_enabled = on
	root.disable_3d = not on
	room.place.weather.mirror.disable_3d = not on


func _go(to: int) -> void:
	_see(false)
	while steps < to:
		if steps % 8 == 0:
			await physics_frame
		if tilted:
			room.camera.mix = 1.0
		room.advance()
		steps += 1


func _draw(path: String, frames: int) -> void:
	_see(true)
	for i in frames:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path + ".png")
	print("%.1f 秒 第 %d 步 存 %s" % [Time.get_ticks_msec() / 1000.0, steps, path.get_file()])
