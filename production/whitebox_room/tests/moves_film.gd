extends SceneTree
## 在白盒房里演一招，用战斗镜头存图。
## 参数：move=0|1|2|lift  哪一招    look=0|1  哪位角色    foes=0..4  摆几个练习靶
##   shots=前缀 every=N from=N to=N    每隔几步存一张      dry  不出图，只打印姿势有没有突然跳
##   close=N  镜头放大 N 倍，看细节用   bare  不画界面

const ROOM := preload("../room.tscn")
const Moves = preload("res://combat/content/moves/all.gd")
const Sauces = preload("res://combat/content/sauces/all.gd")
const InputFrame = preload("res://combat/input_frame.gd")
const Pilot = preload("../pilot.gd")
const AT := Vector3(-12.0, 0, -0.4)
## 先站定一会儿，让布料和靶子落稳。
const LEAD := 50

class Still:
	extends "../pilot.gd"
	var aim := Vector3.RIGHT
	func drive(_s: Session, _f: Fighter, _t: int) -> InputFrame:
		var frame := InputFrame.new()
		frame.aim = aim
		return frame

var options := {}
var room: Node3D


func _initialize() -> void:
	create_timer(590.0, true, false, true).timeout.connect(quit)
	for option in OS.get_cmdline_user_args():
		var pair := option.split("=")
		options[pair[0]] = pair[1] if pair.size() > 1 else ""
	await process_frame
	room = ROOM.instantiate()
	room.live = false
	root.add_child(room)
	room.set_physics_process(false)
	room.hud.help_shown = false
	room.hud.visible = not options.has("bare")
	await physics_frame
	await physics_frame
	room._dress(0, int(options.get("look", "0")))
	var battle: Node3D = room.session.battle
	for foe in battle.foes.duplicate():
		battle.foes.erase(foe)
		room._drop(foe)
		foe.queue_free()
	var me: Node3D = battle.fighters[0]
	me.relocate(AT, 0)
	me.facing = Vector3.RIGHT
	var spots := {"0": [Vector3(4.4, 0, 0.1), Vector3(5.2, 0, -0.5)], "1": [Vector3(4.4, 0, -0.3), Vector3(5.2, 0, 0.4), Vector3(4.0, 0, 0.7)], "2": [Vector3(1.9, 0, 0.5), Vector3(3.6, 0, -0.7), Vector3(1.7, 0, -1.1)], "lift": [Vector3(1.4, 0, 0.0), Vector3(1.7, 0, -0.8)]}
	var list: Array = spots[options.get("move", "0")]
	for i in mini(int(options.get("foes", "9")), list.size()):
		battle.add_foe(room.PRACTICE, AT + list[i])
	room.pilots = [Still.new()] as Array[Pilot]
	room.camera.snap()
	if options.get("move") == "lift":
		battle.pantry.unique = false
		room._season(0, [Sauces.ALL[3]])
	var every := int(options.get("every", "2"))
	var from := int(options.get("from", "0"))
	var to := int(options.get("to", "80"))
	var saved := 0
	var began := Time.get_ticks_msec()
	RenderingServer.render_loop_enabled = false
	for t in range(-LEAD, to + 1):
		if t == 1:
			if options.get("move") == "lift":
				me.weapon.combo_index = 0
				me.run = null
				me._begin_combo()
			else:
				me.ask(Moves.ALL[int(options.get("move", "0"))], &"trial")
		if t % 8 == 0:
			await physics_frame
		room.advance()
		if options.has("dry"):
			_watch(t)
			continue
		if t < from or (t - from) % every != 0:
			continue
		if options.has("close"):
			var camera := get_root().get_camera_3d()
			camera.size /= float(options.close)
			# 对准人，不跟着上下跳。
			var off := me.global_position.lerp(AT + Vector3.RIGHT * float(options.get("ahead", "1.5")), float(options.get("fixed", "0.0"))) + Vector3.UP * 0.9 - camera.global_position
			camera.global_position += camera.global_basis.x * off.dot(camera.global_basis.x) + camera.global_basis.y * off.dot(camera.global_basis.y)
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s%03d.png" % [options.shots, t])
		RenderingServer.render_loop_enabled = false
		saved += 1
	print("存 %d 张，%.0f 秒" % [saved, (Time.get_ticks_msec() - began) / 1000.0])
	RenderingServer.render_loop_enabled = true
	quit()


var _past: Array[Dictionary] = []

func _watch(t: int) -> void:
	var p: RefCounted = room.actors[0].performer.pose
	var me: Node3D = room.session.battle.fighters[0]
	var row := {"髋": p.hips.origin, "头": p.chest * Vector3(0, 0.35, 0), "左手": p.wrist[0], "右手": p.wrist[1], "左脚": p.ankle[0], "右脚": p.ankle[1], "武器根": room.actors[0].weapon.hub, "武器尖": room.actors[0].weapon.tip}
	for e in room.session.battle.events:
		if e.kind == &"hit":
			print("  第 %d 步 打中 %.0f" % [t, e.amount])
	_past.append(row)
	if _past.size() < 3:
		return
	for k: String in row:
		var a: Vector3 = _past[-1][k]
		var b: Vector3 = _past[-2][k]
		var c: Vector3 = _past[-3][k]
		var jump := ((a - b) - (b - c)).length()
		if jump > float(options.get("jump", "0.22")):
			print("  第 %d 步 %s 跳 %.2f 米（段 %s）" % [t, k, jump, me.run.segment_index() if me.run != null else -9])
