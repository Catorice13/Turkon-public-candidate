extends SceneTree
## 逐格演示调味料：每一格打几下练习靶，用来出图和录像。
## 参数：
##   weapon=0|1       0 法棍，1 玉米         look=0|1   哪位角色
##   scenes=0,1,2,3   演哪几种酱（番茄、麻酱、可乐、沙茶）；4 是三种酱一起装，打完整连招
##                    5 是攒满层数的可乐光束，6 是装满以后直接打收尾段
##   bare             不画界面
##   shots=前缀       每隔 every=N 步存一张图
##   from=N to=N      只渲染每一幕里的这一段
##   pace=N           每画一帧走 N 步，配合 --fixed-fps 60/N，出图快 N 倍
## 录像：--fixed-fps 30，pace=2 every=2，再用 ffmpeg 把图拼成 30 帧每秒的视频

const ROOM := preload("../room.tscn")
const Sauces = preload("res://combat/content/sauces/all.gd")
const InputFrame = preload("res://combat/input_frame.gd")
const Pilot = preload("../pilot.gd")
const AT := Vector3(-11.2, 0, -0.6)
const LONG := 300
## 正式出图前先画这么多步，让粒子和布料稳定下来。
const LEAD := 10


## 站在原地，朝右边连打。
class Show:
	extends "../pilot.gd"
	var clock := 0
	func drive(_s: Session, f: Fighter, _t: int) -> InputFrame:
		clock += 1
		var frame := InputFrame.new()
		frame.aim = Vector3.RIGHT
		# 靶子落地要 40 步，落地以前打不中。
		frame.attack = clock > 47 and clock % 12 == 0
		var home := AT - f.global_position
		home.y = 0.0
		if home.length() > 0.25:
			frame.move = home.normalized()
		return frame

var room: Node3D
var options := {}


func _initialize() -> void:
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
	var weapon := int(options.get("weapon", "0"))
	room._swap_weapon(weapon)
	room._dress(0, int(options.get("look", "0")))
	var from := int(options.get("from", "0"))
	var to := int(options.get("to", str(LONG)))
	var every := int(options.get("every", "3"))
	var pace := int(options.get("pace", "1"))
	for word: String in options.get("scenes", "0,1,2,3,4").split(","):
		var scene := int(word)
		_stage(scene)
		root.disable_3d = true
		for t in to:
			if t == maxi(from - LEAD, 0):
				root.disable_3d = false
			if t >= from - LEAD:
				if t % pace == 0:
					await process_frame
			elif t % 40 == 0:
				await physics_frame
			if t == 46:
				_prepare(scene)
			room.advance()
			if t >= from and (t - from) % every == 0:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s_%d_%d_%03d.png" % [options.shots, weapon, scene, t])
	quit()


func _stage(scene: int) -> void:
	var battle: Node3D = room.session.battle
	for foe in battle.foes.duplicate():
		battle.foes.erase(foe)
		room._drop(foe)
		foe.queue_free()
	battle.shots.clear()
	var me: Node3D = battle.fighters[0]
	me.relocate(AT, 0)
	me.facing = Vector3.RIGHT
	me.run = null
	me.state = me.State.FREE
	battle.pantry.unique = false
	var list := []
	match scene:
		4, 6:
			list = [Sauces.ALL[0], Sauces.ALL[1], Sauces.ALL[3]]
		5:
			list = [Sauces.ALL[2]]
		_:
			# 只装在第一槽，其余三段是原来的招，正好对照。
			list = [Sauces.ALL[scene]]
	room._season(0, list)
	var far := 1.5 if me.weapon.def.attack_source == "melee" else 2.6
	for at: Vector3 in [Vector3(far, 0, 0), Vector3(far + 1.4, 0, 0.1), Vector3(far + 0.5, 0, -1.2), Vector3(far + 2.9, 0, 0)]:
		battle.add_foe(room.PRACTICE, AT + at)
	room.pilots = [Show.new()] as Array[Pilot]
	room.camera.snap()


## 第一次出手之前，把要演的状态摆好。
func _prepare(scene: int) -> void:
	var battle: Node3D = room.session.battle
	var weapon: RefCounted = battle.fighters[0].weapon
	weapon.combo_index = 3 if scene == 6 else 0
	if scene == 5:
		var run: RefCounted = battle._reporter.hits_of(0, weapon.id)
		run.add(battle.ticks)
		run.landed = 6
