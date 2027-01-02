extends SceneTree
## 在真实对练房里拍三只的动作，拼成一张。参数：foe=名字 do=招式 at=步,步,… out=存到哪（不带扩展名） size=取景高度（米） wide=每格边长 up=镜头抬高
## do=enter 是登场，不写 do 就是走来走去；foe=all 是早市全员合影，只能放在最后一组。
const Duel = preload("duel.gd")
const View = preload("../view/foe_view.gd")
const Pen = preload("pen.gd")
const Models = preload("../view/models.gd")
const DEFS := {"roujiamo": preload("res://combat/content/roujiamo.tres"), "chunjuan": preload("res://combat/content/chunjuan.tres"), "tangsanjiao": preload("res://combat/content/tangsanjiao.tres")}


func _initialize() -> void:
	# 一次可以拍几组，用 + 隔开。
	var jobs: Array[Dictionary] = [{}]
	for a in OS.get_cmdline_user_args():
		if a == "+":
			jobs.append({})
			continue
		var p := a.split("=")
		jobs[-1][p[0]] = p[1]
	await process_frame
	var room: Node3D = Duel.new()
	room.wants = PackedStringArray(["foe=bun"])
	room.live = false
	root.add_child(room)
	room.set_physics_process(false)
	await physics_frame
	await physics_frame
	room.log_book.room = room
	room.session.battle.fighters[0].global_position = Duel.SPOT
	room.hud.hide()
	RenderingServer.render_loop_enabled = false
	var battle: Node3D = room.session.battle
	while battle.foes.is_empty():
		room.tick()
	for old in battle.foes.duplicate():
		battle.foes.erase(old)
		room._drop(old)
		old.queue_free()
	var fx: Node3D = room.effects.more
	for job in jobs:
		if job.get("foe", "") == "all":
			await _group(room, job)
		else:
			await _film(room, fx, job)
	quit()


## 早市全部普通敌人的合影，用战斗镜头，不放大。
func _group(room: Node3D, o: Dictionary) -> void:
	var battle: Node3D = room.session.battle
	room.actors[0].visible = false
	battle.fighters[0].global_position = Vector3(0, 0, -5.0)
	for t in 90:
		room.camera.mix = 1.0
		room.tick()
	var right: Vector3 = room.camera.global_basis.x
	var near := Vector3(room.camera.global_basis.z.x, 0, room.camera.global_basis.z.z).normalized()
	var middle := Vector3(-0.8, 0, -12.5)
	var line: Array[Node3D] = []
	var spots: Array[Vector3] = []
	for row: Array in [["stick", "milk", "soy", "guokui"], ["bun", "egg", "douhua", ""], ["jiao", "roujiamo", "chunjuan", "tangsanjiao"]]:
		for i in row.size():
			spots.append(middle + right * (i - 1.5 + 0.25 * (-1 if line.size() / 4 == 1 else 1)) * 1.9 + near * (line.size() / 4 - 1) * 2.5)
			if row[i] != "":
				line.append(Pen.ready_foe(battle, load("res://combat/content/%s.tres" % row[i]), spots[-1]))
			else:
				# 咸豆花是甜的带来的。
				line.append(battle.foes.filter(func(foe: Node3D) -> bool: return foe.def.id == &"salty_douhua")[0])
			line[-1].state = line[-1].State.ROAM
			line[-1].rest = 9999
	for t in 24:
		for i in line.size():
			line[i].global_position = spots[i]
			line[i].facing = near.rotated(Vector3.UP, 0.25)
		room.camera.mix = 1.0
		room.tick()
	# 房间自己刷出来的不入镜。
	for foe: Node3D in room.foe_views:
		room.foe_views[foe].visible = foe in line
	RenderingServer.render_loop_enabled = true
	var cam: Camera3D = room.camera
	cam.global_position = middle + Vector3.UP * 0.7 + cam.global_basis.z * 30.0
	print("镜头俯角 %.1f，取景高 %.1f" % [rad_to_deg(asin(cam.global_basis.z.y)), cam.size])
	cam.size = float(o.get("size", cam.size))
	for i in 2:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(o.out + ".png")


func _film(room: Node3D, fx: Node3D, given: Dictionary) -> void:
	var o := {"foe": "roujiamo", "do": "", "at": "1", "out": "look", "size": "5", "wide": "400", "up": "0.9", "gap": "3.4", "cols": "4", "man": "on"}
	o.merge(given, true)
	var battle: Node3D = room.session.battle
	var man: Node3D = battle.fighters[0]
	man.global_position = Vector3(0.5, 0, -8.2)
	var def: Resource = DEFS[o.foe]
	var foe: Node3D = Pen.ready_foe(battle, def, man.global_position + Vector3(-0.75, 0, -0.66).normalized() * float(o.gap))
	foe.facing = (man.global_position - foe.global_position).normalized()
	foe.rest = 9999
	var view := View.new()
	room.add_child(view)
	view.setup(foe)
	room.foe_views[foe] = view
	# 让开一点，看得清身子。
	room.actors[0].visible = o.man == "on"
	if o.do == "enter":
		foe.state = foe.State.ENTER
		foe.state_ticks = 0
	else:
		for i in 12:
			_step(room)
	if o.do not in ["", "enter"]:
		Pen.launch(foe, StringName(o.do))
	var shots: Array[Image] = []
	var t := 0
	for word: String in o.at.split(","):
		# 直接写步数是从出招数起；c 开头的是招式自己的钟走到第几步；x 开头是走到这一步再挨一下，后面可以写 :999 或 :ice。
		if word.begins_with("x"):
			var when := word.substr(1).split(":")
			while t < int(when[0]):
				_step(room)
				t += 1
			if when.size() > 1 and when[1] == "ice":
				foe.freeze()
			else:
				Pen.slap(battle, foe, man, float(when[1]) if when.size() > 1 else 6.0, 0.4, 99.0)
			continue
		while (foe.run != null and foe.run.clock < int(word.substr(1)) and t < 900) if word.begins_with("c") else t < int(word):
			_step(room)
			t += 1
			if t % 8 == 0:
				await physics_frame
		if DisplayServer.get_name() == "headless":
			continue
		for other: Node3D in room.foe_views:
			room.foe_views[other].visible = other == foe
		var cam: Camera3D = room.camera
		var keep := cam.global_transform
		var tall := cam.size
		if o.size != "0":
			cam.size = float(o.size)
			cam.global_position = (foe.global_position if is_instance_valid(foe) else man.global_position) + Vector3.UP * float(o.up) + cam.global_basis.z * 30.0
		RenderingServer.render_loop_enabled = true
		for i in 2:
			await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		RenderingServer.render_loop_enabled = false
		if o.size != "0":
			var wide := int(o.wide)
			shot = shot.get_region(Rect2i((shot.get_width() - wide) / 2, maxi((shot.get_height() - wide) / 2, 0), wide, mini(wide, shot.get_height())))
			cam.size = tall
			cam.global_transform = keep
		shot.convert(Image.FORMAT_RGB8)
		shots.append(shot)
	room._drop(foe)
	if is_instance_valid(foe):
		battle.foes.erase(foe)
		foe.queue_free()
	for shot in battle.shots:
		shot.over = true
	fx.rest()
	if shots.is_empty():
		return
	var cols := mini(int(o.cols), shots.size())
	var cell := shots[0].get_size()
	var sheet := Image.create(cell.x * cols, cell.y * ceili(float(shots.size()) / cols), false, Image.FORMAT_RGB8)
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, cell), Vector2i(i % cols * cell.x, i / cols * cell.y))
	sheet.save_png(o.out + ".png")


func _step(room: Node3D) -> void:
	room.tick()
