extends SceneTree
## 截图和录像用。把人放到想看的地方，走几步再存图。必须开窗口运行，参数：
##   shots=a,b,c   见 _set_up()；后面加 +N 表示放好以后走 N 步再拍，默认 40；加 @N 表示走完后每隔 N 步连拍 8 张
##   reel          自动玩家从石埠走进积水，逐帧存图，供拼成录像，要配 --fixed-fps 30；frames=N 张
##   out=前缀      存图路径前缀
##   dew           最后一张取景后，另拍一张磨坊布边的检视特写
## 其余参数（to=2、duo、crew=4、floor、seed=N）原样交给 room.gd。加 cold 跳过预热，拍得快。

const ROOM = preload("../room.tscn")
const Shape = preload("../view/shape.gd")
const Plan = preload("res://floors/floor_plan.gd")
const Fighter = preload("res://combat/fighter.gd")
const InputFrame = preload("res://combat/input_frame.gd")
const DRAWN := 5


class Still:
	extends "../../whitebox_room/pilot.gd"
	var walk := Vector3.ZERO

	func drive(_s: Session, _f: Fighter, _t: int) -> InputFrame:
		var frame := InputFrame.new()
		frame.move = walk
		return frame


var place: Node3D
var s: Node3D
var out := ""


func _initialize() -> void:
	var options := {}
	for option in OS.get_cmdline_user_args():
		var pair := option.split("=")
		options[pair[0]] = pair[1] if pair.size() > 1 else ""
	out = options.get("out", "shot_")
	await process_frame
	var began := Time.get_ticks_msec()
	place = ROOM.instantiate()
	place.live = false
	root.add_child(place)
	place.set_physics_process(false)
	s = place.dungeon
	# 加载时不画，省时间；揭幕前再打开。
	RenderingServer.render_loop_enabled = options.has("warm")
	while place.crossing.busy:
		await process_frame
	RenderingServer.render_loop_enabled = true
	print("加载 %.1f 秒" % ((Time.get_ticks_msec() - began) / 1000.0))
	while not place.curtain.opened():
		await process_frame
	place.hud.help_shown = options.has("help")
	for f: Fighter in s.battle.fighters:
		f.def = f.def.duplicate()
		f.def.max_hp = 20000.0
		f.hp = 13000.0
	if options.has("shots"):
		for word: String in options.shots.split(","):
			await _shoot(word)
	if options.has("dew"):
		await _hem()
	if options.has("reel"):
		await _reel(int(options.get("frames", "240")))
	quit()


func _hem() -> void:
	for item in place.scenery._boats:
		var mill := (item[0] as Node3D).get_node_or_null("Mill") as MeshInstance3D
		if mill == null or not mill.is_visible_in_tree():
			continue
		var arrays := mill.mesh.surface_get_arrays(0)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in colors.size():
			if absf(colors[i].a - Shape.DEW) > 0.005:
				continue
			var target := mill.to_global(arrays[Mesh.ARRAY_VERTEX][i]) + Vector3.UP * 0.092
			var cam: Camera3D = place.camera
			cam.size = 0.45
			cam.global_position = target + cam.global_basis.z * 0.92
			place.hud.hide()
			await _draw("dew", DRAWN)
			return
	push_error("找不到磨坊布边，请先拍 shots=mill")


func _shoot(word: String) -> void:
	var burst := word.split("@")
	var parts := burst[0].split("+")
	_see(false)
	place.pilots.assign(s.battle.fighters.map(func(_f: Fighter) -> Still: return Still.new()))
	_set_up(parts[0])
	place.camera.snap()
	await _walk(int(parts[1]) if parts.size() > 1 else 40)
	await _draw(parts[0], DRAWN)
	if burst.size() > 1:
		for k in 8:
			await _walk(int(burst[1]))
			await _draw("%s_%d" % [parts[0], k + 1], 2)


## 走步时不画，省时间。镜像镜头也要一起关。
func _see(on: bool) -> void:
	RenderingServer.render_loop_enabled = on
	root.disable_3d = not on
	place.scenery.weather.mirror.disable_3d = not on


func _walk(steps: int) -> void:
	_see(false)
	# 没有显卡时一帧要大半秒，连走几步再等一帧。
	for t in steps:
		if t % 8 == 0:
			await physics_frame
		place.advance()


func _draw(title: String, frames: int) -> void:
	_see(true)
	for i in frames:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s%s.png" % [out, title])
	print("%.1f 秒 存 %s" % [Time.get_ticks_msec() / 1000.0, title])


func _set_up(what: String) -> void:
	var plan: Plan = s.world.plan
	match what:
		"street", "milk", "mill", "jars", "fryer":
			_clear()
			var spots := {"street": Vector2(1.9,-33.0), "milk": Vector2(7.9,-33.0), "mill": Vector2(-5.4,-33.0),
				"jars": Vector2(-8.1,-19.5), "fryer": Vector2(6.8,-21.5)}
			_stand(spots[what], Vector2.ZERO)
		"start":
			_stand(Vector2(s.start_points[0].x, s.start_points[0].z), Vector2.ZERO)
		"bridge":
			_stand(Vector2(1.0, -10.0), Vector2.ZERO)
		"edge":
			_stand(Vector2(-8.0, -33.0), Vector2.ZERO)
			s.current = null
			for arena in s.world.rooms:
				arena.phase = arena.Phase.CLEARED
		"fight", "duel":
			for arena in s.world.rooms:
				arena.restore()
			_stand(Vector2(-1.0, -26.0), Vector2.ZERO)
			for i in s.battle.fighters.size():
				place.pilots[i] = place.SamplePilot.new(place.FloorPilot.Style.RUSH, place.pilots[0] if i > 0 else null)
		"pier":
			_clear()
			_stand(Vector2(-18.6, -27.0), Vector2.ZERO)
		"pool":
			_clear()
			_stand(Vector2(-20.6, -27.3), Vector2.ZERO)
		"flip":
			_clear()
			_stand(Vector2(-22.6, -27.0), Vector2.ZERO)
		"room":
			# 整层模式：第一间战斗房。
			var room: int = s.world.battle_rooms.keys()[0]
			_stand(s.world.sheet.fittings[room].center, Vector2.ZERO)
		"lane":
			var link: Plan.Link = plan.links[1]
			_stand(link.along(link.length() * 0.45)[0], Vector2.ZERO)
	place._present_place()


func _clear() -> void:
	s.current = null
	s.gate.reset()
	s.battle.clear_foes()
	for arena in s.world.rooms:
		arena.phase = arena.Phase.CLEARED


func _stand(at: Vector2, walk: Vector2) -> void:
	for f: Fighter in s.battle.fighters:
		f.relocate(s.world.solid(at + Vector2(0.9, 0.5) * f.slot), 0)
		place.actors[f.slot].snap()
		place.pilots[f.slot].walk = s.world.solid(walk)


## 从石埠入口走到积水里，翻过去，站稳后再走几步。每张图走两步，所以要配 --fixed-fps 30，水和雾的快慢才对。
func _reel(frames: int) -> void:
	_clear()
	place.pilots.assign(s.battle.fighters.map(func(_f: Fighter) -> Still: return Still.new()))
	_stand(Vector2(-14.6, -27.0), Vector2.ZERO)
	place.camera.snap()
	await _walk(30)
	_see(true)
	var there := 0
	for i in frames:
		for step in 2:
			there += int(s.seen_rooms.has(s.world.plan.one_way().b))
			for f: Fighter in s.battle.fighters:
				var to := Vector2.ZERO
				if there == 0:
					to = Vector2(s.world.pool_at().x, s.world.pool_at().z + 0.5 * f.slot) - Vector2(f.global_position.x, f.global_position.z)
					to = to.normalized() if to.length() > 0.25 else Vector2.ZERO
				elif there > 70 and there < 100:
					to = Vector2.LEFT
				place.pilots[f.slot].walk = s.world.solid(to)
			place.advance()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s%04d.png" % [out, i])
