extends SceneTree
## 五种状态的画面：把几只敌人（和玩家）排成一排，各挂上指定的状态，挑几步拼成一张图，或者一直存成连续的图给 GIF 用。
## 参数：who=bun,jiao,guokui   敌人，写资料的文件名
##       ails=burn,poison+nausea,all   依次给每只挂什么，不够就从头轮；all 是四种一起，none 不挂
##       me=burn 或 me=all   玩家挂什么，me=turn 跟着 turn 一起轮   aside=N front=N 玩家站在右边、前面几米
##       keep=40,70   存哪几步；every=4 每几步存一张，配 steps=300   close=N 镜头放大   gap=1.7 相隔几米
##       turn=300   每隔多少步全体换成下一种，照 ails 的顺序；walk 让它们自己走动和出手
##       stroll=1.6   一排里隔一只斜着走出来再走回去，走多少米，到头停一停，看雾怎么拖在后面、怎么聚回来
##       in=mall_room   换一间房拍   press=3   先按几次 B，看左下角那行字
##       out=前缀   dry 不出图，只走一遍查报错

const Room = preload("../room.gd")
const InputFrame = preload("res://combat/input_frame.gd")
const Battle = preload("res://combat/battle.gd")
const ALL := ["frostbite", "burn", "poison", "nausea"]

class Still:
	extends "../pilot.gd"
	func drive(_s: Session, _f: Fighter, _t: int) -> InputFrame:
		var frame := InputFrame.new()
		frame.aim = Vector3.RIGHT
		return frame

## 一排的正中。别的房间就站在玩家出生的地方。
var middle := Vector3(-13.0, 0, -0.4)
var options := {}
var room: Node3D
var me: Node3D
var row: Array[Node3D] = []
var spots: Array[Vector3] = []
var shots: Array[Image] = []
var count := 0


func _initialize() -> void:
	create_timer(590.0, true, false, true).timeout.connect(quit)
	for option in OS.get_cmdline_user_args():
		var pair := option.split("=")
		options[pair[0]] = pair[1] if pair.size() > 1 else ""
	await process_frame
	await _open()
	await _play()
	_save()
	quit()


func _open() -> void:
	room = load("res://../production/%s/room.tscn" % options.get("in", "whitebox_room")).instantiate()
	room.live = false
	root.add_child(room)
	room.set_physics_process(false)
	room.hud.help_shown = false
	await physics_frame
	await physics_frame
	while "crossing" in room and (room.crossing.busy or not room.curtain.opened()):
		await physics_frame
	if options.has("in"):
		for i in 30:
			room.advance()
		middle = room.session.battle.fighters[0].global_position
	for i in int(options.get("press", 0)):
		room._next_ail()
	var battle: Battle = room.session.battle
	for foe in battle.foes.duplicate():
		battle.foes.erase(foe)
		room._drop(foe)
		foe.queue_free()
	room._dummy_wait = 1 << 30
	me = battle.fighters[0]
	me.facing = Vector3.RIGHT
	room.pilots = [Still.new()] as Array[Room.Pilot]
	var who := String(options.get("who", "")).split(",", false)
	var gap := float(options.get("gap", 1.7))
	for i in who.size():
		var def: Resource = load("res://combat/content/%s.tres" % who[i])
		if def == null:
			def = load("res://combat/content/sushi/%s.tres" % who[i])
		# 一排站不下就分成前后两排。
		var half := ceili(who.size() / 2.0) if who.size() > 6 else who.size()
		var at := middle + Vector3((i % half - (half - 1) * 0.5) * gap, 0, 0.0 if i < half else -2.1)
		row.append(battle.add_foe(def, at))
		spots.append(at)
	me.relocate(middle + Vector3(float(options.get("aside", 0.0)), 0, float(options.get("front", 1.3 if not who.is_empty() else 0.0))), 0)
	room.effects.show_off(middle)
	room.effects.rest()
	room.camera.fighting = true
	room.camera.snap()
	RenderingServer.render_loop_enabled = false


func _play() -> void:
	var battle: Battle = room.session.battle
	var keep := Array(String(options.get("keep", "")).split(",", false)).map(func(s: String) -> int: return int(s))
	var every := int(options.get("every", 0))
	var steps := int(options.get("steps", (keep.max() if not keep.is_empty() else 60)))
	var turn := int(options.get("turn", 0))
	var ails := String(options.get("ails", "none")).split(",")
	for foe in row:
		foe.state = foe.State.ROAM
	for i in steps + 1:
		if i % 8 == 0:
			await physics_frame
		var round_now := i / turn if turn > 0 else 0
		for k in row.size():
			if is_instance_valid(row[k]) and row[k].alive():
				_keep(battle, row[k], ails[(k + round_now) % ails.size()] if turn == 0 else ails[round_now % ails.size()], i, turn)
		var mine := String(options.get("me", "none"))
		_keep(battle, me, ails[round_now % ails.size()] if mine == "turn" else mine, i, turn)
		if not options.has("fight"):
			# 只是摆拍，不让它们抬手，地上才不会一直亮着红圈。
			for foe in row:
				if is_instance_valid(foe):
					foe.rest = 999
		room.advance()
		if not options.has("walk"):
			for k in row.size():
				if is_instance_valid(row[k]):
					row[k].global_position = spots[k] + Vector3(0.55, 0, 0.84) * _stroll(i) * (1.0 - k % 2)
					if row[k].state == row[k].State.ATTACK and not options.has("fight"):
						row[k].run = null
						row[k].state = row[k].State.ROAM
		if options.has("dry") or not (i in keep or (every > 0 and i % every == 0)):
			continue
		if options.has("close"):
			var camera := root.get_camera_3d()
			camera.size /= float(options.close)
			var off: Vector3 = middle + Vector3.UP * 0.7 + Vector3.BACK * 0.3 - camera.global_position
			camera.global_position += camera.global_basis.x * off.dot(camera.global_basis.x) + camera.global_basis.y * off.dot(camera.global_basis.y)
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		RenderingServer.render_loop_enabled = false
		if every > 0:
			image.convert(Image.FORMAT_RGB8)
			image.save_png("%s%04d.png" % [options.get("out", ""), count])
			count += 1
		else:
			shots.append(image)


## 走到哪了：一秒走过去，停大半秒，再走回来。
func _stroll(i: int) -> float:
	var at := fposmod(i / 100.0, 2.0)
	return float(options.get("stroll", 0.0)) * (smoothstep(0.0, 0.55, at) - smoothstep(1.0, 1.55, at))


## 隔一阵就重新挂一次，让它一直在身上；换下一种以前提早清掉，留一小段退干净。
func _keep(battle: Battle, body: Node3D, what: String, i: int, turn: int) -> void:
	var at := i % turn if turn > 0 else i
	if turn > 0 and at == roundi(turn * 0.8):
		body.statuses.clear()
		if body != me:
			body.frozen = 0
	if what == "none" or at % 45 != 1 or (turn > 0 and at > turn * 0.45):
		return
	for id: String in ALL if what == "all" else what.split("+"):
		battle.afflict(body, StringName(id))


func _save() -> void:
	if shots.is_empty():
		return
	var across := int(options.get("across", 1))
	var size := shots[0].get_size()
	var sheet := Image.create_empty(size.x * across, size.y * ceili(float(shots.size()) / across), false, shots[0].get_format())
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, size), Vector2i(size.x * (i % across), size.y * floori(float(i) / across)))
	sheet.save_png(options.get("out", "") + "status.png")
