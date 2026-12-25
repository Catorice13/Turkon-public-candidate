extends SceneTree
## 录制与截图。先快进到指定步，再逐帧渲染；同一个 seed 的各段可以分开同时录，拼起来是连续的。
## 参数（其余参数原样交给 room.gd）：
##   skip=N          先快进 N 步
##   frames=N        渲染 N 帧后退出（配合 --write-movie 与 --fixed-fps 30）
##   at=300,420      在这些步截图    out=前缀    截图路径前缀
##   list            不出图，只列出每一步发生的战斗事件，用来挑时刻

const ROOM := preload("../room.tscn")
## 截图前正常渲染这么多步，让水滴粒子和布料稳定下来。
const WARM_UP := 24

var room: Node3D


func _initialize() -> void:
	var options := {}
	for option in OS.get_cmdline_user_args():
		var pair := option.split("=")
		options[pair[0]] = pair[1] if pair.size() > 1 else ""
	await process_frame
	room = ROOM.instantiate()
	room.live = false
	root.add_child(room)
	room.set_physics_process(false)
	await physics_frame
	await physics_frame
	if options.has("list"):
		for t in int(options.get("frames", "3600")):
			_step()
			for e in room.session.battle.events:
				if e.kind in [&"room_locked", &"room_cleared", &"weapon_skill", &"reflect", &"cut", &"foe_down", &"pulled", &"down", &"blast", &"gold", &"perfect_dodge"] or (e.kind == &"commit" and e.run.kind == "charge"):
					print(room.ticks, " ", e.kind)
			if t % 60 == 0:
				await physics_frame
		quit()
		return
	if options.has("at"):
		for tick: String in options.at.split(","):
			while room.ticks < int(tick) - WARM_UP:
				_step()
			while room.ticks < int(tick):
				await physics_frame
				_step()
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s%s.png" % [options.out, tick])
			await physics_frame
		quit()
		return
	for t in int(options.get("skip", "0")):
		_step()
	physics_frame.connect(_step)
	for n in int(options.get("frames", "300")):
		await process_frame
	quit()


func _step() -> void:
	room.advance()
