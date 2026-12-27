extends SceneTree
## 截图和录像。必须开窗口运行（用 one_window.sh 排队），参数：
##   shots=名字,名字   要哪些画面，见 _set_up()；后面加 +N 表示放好以后走 N 步再拍，默认 40
##   ride=从-到        坐扶梯的录像，单位秒；每秒存 30 张图，再用 ride.sh 拼成视频。同样的参数每次走得一样，可以分几段拍
##   out=前缀          截图路径前缀
##   hold=N            拍照后原地录 N 秒，配 --write-movie 和 --fixed-fps 30
##   order             每张截图再存一张 名字_order：人前面会虚化的东西全部只淡 1%。叠放顺序没错时它和正常画面一样，
##                     凭空多出来的形状就是画的先后错了，真正虚化时会成为硬边
## 其余参数（crew=N、duo、seed=N）原样交给 room.gd。加 cold 跳过预热，拍得快。

const ROOM = preload("../room.tscn")
const Riser = preload("../rules/riser.gd")
const Fighter = preload("res://combat/fighter.gd")
const InputFrame = preload("res://combat/input_frame.gd")
const MallPilot = preload("../pilot.gd")
## 存图前正常画这么多帧，让水滴、倒影和环境遮蔽稳定下来。
const DRAWN := 8


class Still:
	extends "../../whitebox_room/pilot.gd"
	var walk := Vector3.ZERO
	var aim := Vector3.ZERO

	func drive(_s: Session, _f: Fighter, _t: int) -> InputFrame:
		var frame := InputFrame.new()
		frame.move = walk
		frame.aim = aim
		return frame


var place: Node3D
var out := ""
var order := false


func _initialize() -> void:
	var options := {}
	for option in OS.get_cmdline_user_args():
		var pair := option.split("=")
		options[pair[0]] = pair[1] if pair.size() > 1 else ""
	out = options.get("out", "shot_")
	order = options.has("order")
	await process_frame
	place = ROOM.instantiate()
	place.live = false
	place.crossing.least_seconds = 0.0
	root.add_child(place)
	place.set_physics_process(false)
	while place.crossing.busy or not place.curtain.opened():
		await process_frame
	print("场景备好")
	place.hud.help_shown = options.has("help")
	if options.has("shots"):
		for word: String in options.shots.split(","):
			await _shoot(word)
			for frame in int(options.get("hold", "0")) * 30:
				place.advance()
				place.advance()
				await RenderingServer.frame_post_draw
	if options.has("ride"):
		await _ride(options.ride.split("-"))
	quit()


## 几个人从连廊走上扶梯，坐到楼下，再走进战斗房门口。
func _ride(span: PackedStringArray) -> void:
	var riser: Riser = place.ground.risers[0]
	var lane := riser.lane()
	var across := (lane.x + lane.y) * 0.5
	place.pilots.assign(place.dungeon.battle.fighters.map(func(_f: Fighter) -> Still: return Still.new()))
	_stand([riser.place(-2.6, across - 0.2), riser.place(-3.8, across + 0.2), riser.place(-5.0, across - 0.2), riser.place(-6.2, across + 0.2)])
	for i in place.pilots.size():
		place.pilots[i] = MallPilot.new()
	place.camera.snap()
	place.hud.say("")
	root.disable_3d = true
	var start := Time.get_ticks_msec()
	for t in int(float(span[1]) * 60.0):
		await physics_frame
		place.advance()
		if DisplayServer.get_name() == "headless" and t % 30 == 0:
			# 无画面时只报走位，录之前先核对一遍。
			print("%.1f 秒：" % (t / 60.0), "，".join(place.dungeon.battle.fighters.map(func(f: Fighter) -> String: return "%.1f" % riser.local(Vector2(f.global_position.x, f.global_position.z)).x)))
		if t < int(float(span[0]) * 60.0) or t % 2 == 1 or DisplayServer.get_name() == "headless":
			continue
		root.disable_3d = false
		await RenderingServer.frame_post_draw
		root.disable_3d = true
		root.get_texture().get_image().save_png("%s%04d.png" % [out, t / 2])
	print("录完 %s 到 %s 秒，用时 %.0f 秒" % [span[0], span[1], (Time.get_ticks_msec() - start) / 1000.0])


func _shoot(word: String) -> void:
	var parts := word.split("+")
	root.disable_3d = true
	for f in place.dungeon.battle.fighters:
		f.def = f.def.duplicate()
		f.def.max_hp = 20000.0
		f.hp = 13000.0
	place.pilots.assign(place.dungeon.battle.fighters.map(func(_f: Fighter) -> Still: return Still.new()))
	_set_up(parts[0])
	place.camera.snap()
	var clock := Time.get_ticks_msec()
	for t in (int(parts[1]) if parts.size() > 1 else 40):
		await physics_frame
		place.advance()
	place.hud.say("")
	var walked := Time.get_ticks_msec()
	root.disable_3d = false
	for i in DRAWN:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s%s.png" % [out, parts[0]])
	print("存 %s（俯角 %.0f°，走 %.0f 秒，画 %.0f 秒）" % [parts[0], rad_to_deg(place.camera.pitch()), (walked - clock) / 1000.0, (Time.get_ticks_msec() - walked) / 1000.0])
	if order:
		_barely()
		for i in DRAWN:
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s%s_order.png" % [out, parts[0]])


## 把每个人的那一块撑到整个画面，同时只淡 1%。下一步 present() 会写回正常的数值。
func _barely() -> void:
	for paint: ShaderMaterial in place.scenery.see._paints:
		var at: PackedVector4Array = paint.get_shader_parameter("see_spots")
		var reach: PackedVector4Array = paint.get_shader_parameter("see_reach")
		for i in at.size():
			at[i].w = 0.012
			reach[i].x = 1000.0
			reach[i].y = 1000.0
		paint.set_shader_parameter("see_spots", at)
		paint.set_shader_parameter("see_reach", reach)


func _set_up(what: String) -> void:
	var riser: Riser = place.ground.risers[0]
	var lane := riser.lane()
	var middle := (lane.x + lane.y) * 0.5
	match what:
		"west", "east", "seats", "court", "kiln", "tea", "family", "cart":
			var shots := {"west": Vector2(21.3,-2.65), "east": Vector2(30.4,-2.65), "seats": Vector2(28.2,-3.2), "court": Vector2(25.8,-1.1),
				"kiln": Vector2(19.7,-9.2), "tea": Vector2(29.3,-9.25), "family": Vector2(30.0,6.7), "cart": Vector2(18.0,5.4)}
			var at: Vector2 = shots[what]
			_stand([at,at+Vector2.RIGHT,at+Vector2.DOWN,at+Vector2.ONE])
			_empty()
		"start":
			_stand([Vector2(-17.0, 0.4), Vector2(-17.9, 1.3), Vector2(-18.8, 0.6), Vector2(-19.4, 1.6)])
		"lane":
			_stand([Vector2(-8.0, 0.4), Vector2(-9.0, -0.6), Vector2(-9.6, 0.9), Vector2(-10.4, -0.2)], Vector2.RIGHT)
		"ride":
			_stand([riser.place(3.2, middle), riser.place(2.0, middle + 0.2), riser.place(5.5, -middle), riser.place(0.8, middle)], Vector2.RIGHT)
		"ride_all":
			_stand([riser.place(5.0, middle), riser.place(3.6, middle - 0.2), riser.place(2.4, -middle), riser.place(0.9, middle)], Vector2.RIGHT)
		"foot":
			_stand([Vector2(9.6, 0.6), Vector2(10.4, -0.4), Vector2(9.0, -0.9), Vector2(10.8, 0.9)], Vector2.RIGHT)
		"arena":
			_stand([Vector2(22.0, -5.0), Vector2(23.4, -5.8), Vector2(20.8, -6.0), Vector2(22.6, -6.8)])
			_empty()
		"fight", "fight_wall", "fight_door":
			# 先进房站定，等敌人都落地再拍，配合 +N 使用。
			place.dungeon.restart()
			place._react()
			var at: Vector2 = {"fight": Vector2(21.5, -3.6), "fight_wall": Vector2(24.0, -7.6), "fight_door": Vector2(15.6, -1.0)}[what]
			_stand([at, at + Vector2(1.4, 0.8), at + Vector2(-1.2, 1.0), at + Vector2(0.4, 1.8)])
			for i in place.pilots.size():
				place.pilots[i] = MallPilot.new()


## 让战斗房当作已经打完，13° 也能看清里面。
func _empty() -> void:
	for room in place.dungeon.rooms:
		room.phase = room.Phase.CLEARED


func _stand(spots: Array, aim := Vector2.RIGHT) -> void:
	for f in place.dungeon.battle.fighters:
		f.relocate(place.world.solid(spots[f.slot]), 0)
		place.actors[f.slot].snap()
		place.pilots[f.slot].aim = place.world.solid(aim)
