extends "../../morning_room/tests/film.gd"
## 潜水肉夹馍在有镜面水的早市房里。开窗口运行，单跑：do=招式 at=钟点,钟点 size=取景高 out=文件前缀 foe=名字 x= z= 站位。

const Pen = preload("pen.gd")
const Footing = preload("res://combat/foes/footing.gd")


func _shoot(_word: String) -> void:
	var o := {"foe": "roujiamo", "do": "leap", "at": "40", "size": "5.2", "x": "-1", "z": "-26", "gap": "3.4", "up": "0.9"}
	for option in OS.get_cmdline_user_args():
		var pair := option.split("=")
		if pair.size() > 1:
			o[pair[0]] = pair[1]
	_see(false)
	place.pilots.assign(s.battle.fighters.map(func(_f: Fighter) -> Still: return Still.new()))
	_clear()
	_stand(Vector2(float(o.x), float(o.z)), Vector2.ZERO)
	place._present_place()
	place.camera.snap()
	await _walk(30)
	var man: Node3D = s.battle.fighters[0]
	var def: Resource = load("res://combat/content/%s.tres" % o.foe)
	var foe: Node3D = Pen.ready_foe(s.battle, def, Footing.nearest(s.battle, man.global_position + Vector3(-0.75, 0, -0.66).normalized() * float(o.gap), def.radius, 3.0, man.global_position))
	foe.facing = (man.global_position - foe.global_position).normalized()
	foe.rest = 9999
	await _walk(12)
	Pen.launch(foe, StringName(o.do))
	var shots: Array[Image] = []
	for word: String in o.at.split(","):
		var steps := 0
		while foe.run != null and foe.run.clock < int(word.trim_prefix("c")) and steps < 400:
			await _walk(1)
			steps += 1
		for i in (int(word.trim_prefix("c")) if not word.begins_with("c") else 0):
			await _walk(1)
		var cam: Camera3D = place.camera
		var keep := cam.global_transform
		var tall := cam.size
		_see(true)
		if o.size != "0":
			cam.size = float(o.size)
			cam.global_position = foe.global_position + Vector3.UP * float(o.up) + cam.global_basis.z * 30.0
		for i in DRAWN:
			await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		_see(false)
		cam.size = tall
		cam.global_transform = keep
		if o.size != "0":
			var side := mini(480, shot.get_height())
			shot = shot.get_region(Rect2i((shot.get_width() - side) / 2, (shot.get_height() - side) / 2, side, side))
		shot.convert(Image.FORMAT_RGB8)
		shots.append(shot)
	var cell := shots[0].get_size()
	var cols := mini(4 if o.size != "0" else 2, shots.size())
	var sheet := Image.create(cell.x * cols, cell.y * ceili(float(shots.size()) / cols), false, Image.FORMAT_RGB8)
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, cell), Vector2i(i % cols * cell.x, i / cols * cell.y))
	sheet.save_png(out + "sheet.png")
