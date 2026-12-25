extends SceneTree
## 截图。直接把人放到想看的地方，走几步再存图。必须开窗口运行，参数：
##   shots=start,fight,boss   要哪些地方，见 _set_up()；后面加 +N 表示放好以后走 N 步再拍，默认 40
##   overview                 整层俯视图
##   crossing                 过场动画中间的几帧
##   out=前缀                 截图路径前缀
## 其余参数（seed=N、duo 等）原样交给 floor.gd。加 cold 跳过预热，拍得快。

const FLOOR = preload("../floor.tscn")
const Dungeon = preload("res://floors/dungeon_session.gd")
const Plan = preload("res://floors/floor_plan.gd")
const Fighter = preload("res://combat/fighter.gd")
const InputFrame = preload("res://combat/input_frame.gd")
## 存图前正常画这么多帧，让水滴和雾稳定下来。
const DRAWN := 6


## 站着不动，也可以朝一个方向走。
class Still:
	extends "../../whitebox_room/pilot.gd"
	var walk := Vector3.ZERO

	func drive(_s: Session, _f: Fighter, _t: int) -> InputFrame:
		var frame := InputFrame.new()
		frame.move = walk
		return frame


var place: Node3D
var s: Dungeon
var out := ""


func _initialize() -> void:
	var options := {}
	for option in OS.get_cmdline_user_args():
		var pair := option.split("=")
		options[pair[0]] = pair[1] if pair.size() > 1 else ""
	out = options.get("out", "shot_")
	await process_frame
	place = FLOOR.instantiate()
	place.live = false
	root.add_child(place)
	place.set_physics_process(false)
	s = place.dungeon
	if options.has("crossing"):
		var n := 0
		while place.crossing.busy:
			await RenderingServer.frame_post_draw
			n += 1
			if n % 25 == 0:
				_save("crossing_%d" % n)
	else:
		while place.crossing.busy:
			await process_frame
	while not place.curtain.opened():
		await process_frame
	if options.has("shots"):
		await _shoot(options.shots.split(","))
	if options.has("overview"):
		await _overview()
	quit()


func _shoot(words: PackedStringArray) -> void:
	for f in s.battle.fighters:
		f.def = f.def.duplicate()
		f.def.max_hp = 20000.0
		f.hp = 13000.0
	for word in words:
		var parts := word.split("+")
		RenderingServer.render_loop_enabled = false
		place.pilots.assign(s.battle.fighters.map(func(_f: Fighter) -> Still: return Still.new()))
		_set_up(parts[0])
		place.camera.snap()
		for t in (int(parts[1]) if parts.size() > 1 else 40):
			await physics_frame
			place.advance()
		RenderingServer.render_loop_enabled = true
		for i in DRAWN:
			await RenderingServer.frame_post_draw
		_save(parts[0])


func _set_up(what: String) -> void:
	var plan := s.world.plan
	var one_way := plan.one_way()
	var secret := plan.secret()
	match what:
		"start":
			_stand(Dungeon.flat(s.start_points[0]), Vector2.ZERO)
		"lane":
			var link: Plan.Link = plan.links[plan.rooms[plan.start].links[0]]
			var spot := link.along(link.length() * 0.45)
			_stand(spot[0], spot[1])
		"fight":
			var room: int = s.world.battle_rooms.keys()[0]
			_stand(s.world.sheet.fittings[room].center, Vector2.ZERO)
			for pilot in range(s.battle.fighters.size()):
				place.pilots[pilot] = place.FloorPilot.new(place.FloorPilot.Style.RUSH, place.pilots[0] if pilot > 0 else null)
		"reward", "event":
			for room in plan.rooms:
				if room.kind == (Plan.Kind.REWARD if what == "reward" else Plan.Kind.EVENT):
					_stand(s.world.sheet.fittings[room.index].center + Vector2(1.5, 0.8), Vector2.ZERO)
					break
		"oneway":
			var spot := one_way.along(s.world.one_way_line() - 3.2)
			_stand(spot[0], Vector2.ZERO)
		"wall":
			var door := secret.door(secret.a)
			_stand(door[0] + door[1] * 2.4 + door[1].orthogonal() * 1.8, Vector2.ZERO)
		"wall2":
			var door := secret.door(secret.b)
			_stand(door[0] + door[1] * 2.4 + door[1].orthogonal() * 1.8, Vector2.ZERO)
		"secret":
			s.world.open_secret()
			var spot := secret.along(1.2)
			_stand(spot[0], Vector2.ZERO)
		"boss", "exit":
			_stand(Dungeon.flat(s.world.exit_at) + Vector2(3.0, 2.0), Vector2.ZERO)
			while s.world.boss_room().wave < 2 or (what == "exit" and not s.exit_open):
				place.advance()
				if s.world.boss_room().wave < 2 or what == "exit":
					for foe in s.battle.foes:
						foe.hurt(9999.0, Vector3.FORWARD, 0.0, 0.0, {})
	place._present_place()


func _stand(at: Vector2, walk: Vector2) -> void:
	for f in s.battle.fighters:
		f.relocate(s.world.solid(at + Vector2(0.9, 0.5) * f.slot), 0)
		place.actors[f.slot].snap()
		place.pilots[f.slot].walk = s.world.solid(walk)


func _overview() -> void:
	place.hud.hide()
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.far = 400.0
	root.add_child(camera)
	# 从战斗镜头的方向斜着看下去，比正上方更容易看清墙。
	var pitch := deg_to_rad(58.0)
	var ahead := place.camera.PartyFrame.ahead() as Vector3
	var up := Vector3.UP * cos(pitch) + ahead * sin(pitch)
	var back := Vector3.UP * sin(pitch) - ahead * cos(pitch)
	var turn := Basis(up.cross(back), up, back)
	var view := Rect2(Vector2.INF, Vector2.ZERO)
	for room in s.world.plan.rooms:
		for p in room.outline:
			var q := turn.inverse() * (s.world.solid(p) as Vector3)
			view = Rect2(Vector2(q.x, q.y), Vector2.ZERO) if view.position == Vector2.INF else view.expand(Vector2(q.x, q.y))
	var middle := turn * Vector3(view.get_center().x, view.get_center().y, 0.0)
	camera.global_transform = Transform3D(turn, middle + back * 200.0)
	camera.size = maxf(view.size.y, view.size.x / root.get_visible_rect().size.aspect()) + 10.0
	camera.make_current()
	for piece in place.scenery.pieces:
		piece.visible = true
	place.scenery._outside.position = middle - back * middle.y / back.y
	place.scenery._outside.scale = Vector3(4, 1, 4)
	place.scenery._air.mist.hide()
	for sun in place.scenery.find_children("*", "DirectionalLight3D", true, false):
		sun.directional_shadow_max_distance = 400.0
	for i in 4:
		await RenderingServer.frame_post_draw
	_save("overview")


func _save(title: String) -> void:
	root.get_texture().get_image().save_png("%s%s.png" % [out, title])
	print("存 ", title)
