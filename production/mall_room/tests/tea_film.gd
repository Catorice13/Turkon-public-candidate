extends "film.gd"
## -- shots=tea cold seed=3 out=.../ 拍关键姿态；shots=edges 配 --write-movie 录连续战斗视距。
const TEA = preload("res://combat/content/tea.tres")
const Edge = preload("../../whitebox_room/view/foe_edge.gd")
const FRAMES := [0, 42, 49, 50, 54, 188, 219]


func _shoot(word: String) -> void:
	var pilot := Still.new()
	place.pilots.assign([pilot])
	_empty()
	_stand([Vector2(21.5, -4.6)])
	place.hud.hide()
	var cam: Camera3D = place.camera
	cam.snap()
	for i in 30:
		place.advance()
	var battle = place.dungeon.battle
	var player = battle.fighters[0]
	var forward := -cam.global_basis.z.slide(Vector3.UP).normalized()
	var offset := cam.global_basis.x * 3.0 + forward * 2.8
	var edges := word == "edges"
	if edges:
		offset = offset.normalized() * 1.08
	var foe = battle.add_foe(TEA, player.position + offset)
	foe.facing = -offset.normalized()
	var saved := []
	var states := []
	print("TEA START ", Engine.get_process_frames())
	for frame in 360:
		pilot.aim = player.position.direction_to(foe.position)
		if edges and frame < 55:
			pilot.aim *= -1.0
		elif edges:
			# 奶茶会主动撤到射程外。跟进至起手，验证可达时红边优先。
			if foe.run == null:
				pilot.walk = pilot.aim if player.position.distance_to(foe.position) > 1.4 else Vector3.ZERO
			elif foe.run.clock < 85:
				pilot.walk = -pilot.aim
			else:
				pilot.walk = pilot.aim.cross(Vector3.UP) * (1 if foe.run.clock < 144 else -1)
		place.advance()
		var t: int = foe.run.clock if foe.run != null else -1
		var keyframe := t in FRAMES and t not in saved
		if not edges and not keyframe:
			continue
		var view: Node3D = place.foe_views[foe]
		cam.fighting = true
		cam.mix = 1.0
		cam.snap()
		cam.advance(1.0 / 60.0)
		if edges:
			if states.is_empty() or states.back() != view.edge.current:
				states.append(view.edge.current)
				print("TEA EDGE frame=", frame, " clock=", t, " state=", states.back())
			await RenderingServer.frame_post_draw
			if t == 219:
				break
			continue
		saved.append(t)
		var normal := cam.global_transform
		var size := cam.size
		if t not in [49, 54]:
			var focus := view.global_position + Vector3.UP * .81 - cam.global_basis.x * .26
			cam.size *= .268
			cam.global_position = focus + cam.global_basis.z * cam.global_position.distance_to(focus)
		for i in DRAWN:
			await RenderingServer.frame_post_draw
		var file := out.path_join("tea_%03d.png" % t)
		var result := root.get_texture().get_image().save_png(file)
		print(file, " 边线=", view.edge.current, " 存图=", error_string(result))
		cam.global_transform = normal
		cam.size = size
		if result != OK or view.find_child("Meniscus", true, false) == null:
			push_error("没有拍到 R2")
			quit(1)
			await process_frame
			return
		if t == 219:
			break
	if edges:
		if states.slice(0, 4) != [Edge.NONE, Edge.FAR, Edge.NEAR, Edge.WARNING] or states.back() == Edge.WARNING:
			push_error("未拍到可达、转红和退红：" + str(states))
			quit(1)
			await process_frame
	elif saved != FRAMES:
		push_error("未拍到整轮鞠躬连射：" + str(saved))
		quit(1)
		await process_frame
