extends SceneTree
## 早市六件的画面：在白盒房里把每一件演一遍，拼成几张图。
## 参数：scene=guard,crit,egg,roll,twin   dry 不出图，只走一遍查报错   out=目录/   close=N 镜头放大

const ROOM := preload("../room.tscn")
const Room = preload("../room.gd")
const InputFrame = preload("res://combat/input_frame.gd")
const Battle = preload("res://combat/battle.gd")
const Moves = preload("res://combat/content/moves/all.gd")
const AT := Vector3(-13.0, 0, -0.4)
const LEAD := 40

class Still:
	extends "../pilot.gd"
	var aim := Vector3.RIGHT
	var press := {}
	var clock := 0
	func drive(_s: Session, _f: Fighter, _t: int) -> InputFrame:
		var frame := InputFrame.new()
		frame.aim = aim
		frame.attack = press.get(clock, "") == "attack"
		frame.dodge = press.get(clock, "") == "dodge"
		clock += 1
		return frame

var options := {}
var room: Node3D
var me: Node3D
var pilot: Still
var shots: Array[Image] = []


func _initialize() -> void:
	create_timer(590.0, true, false, true).timeout.connect(quit)
	for option in OS.get_cmdline_user_args():
		var pair := option.split("=")
		options[pair[0]] = pair[1] if pair.size() > 1 else ""
	await process_frame
	for word in String(options.get("scene", "guard,crit,egg,roll,twin")).split(","):
		await _open(word == "egg")
		await call("_" + word)
		_save(word)
		room.queue_free()
		await process_frame
	quit()


func _open(corn: bool) -> void:
	room = ROOM.instantiate()
	room.live = false
	root.add_child(room)
	room.set_physics_process(false)
	room.hud.help_shown = false
	await physics_frame
	await physics_frame
	var battle: Battle = room.session.battle
	for foe in battle.foes.duplicate():
		battle.foes.erase(foe)
		room._drop(foe)
		foe.queue_free()
	room._dummy_wait = 1 << 30
	me = battle.fighters[0]
	me.relocate(AT, 0)
	me.facing = Vector3.RIGHT
	if corn:
		room._swap_weapon(1)
	pilot = Still.new()
	room.pilots = [pilot] as Array[Room.Pilot]
	room.effects.show_off(AT)
	room.effects.rest()
	room.camera.snap()
	RenderingServer.render_loop_enabled = false
	shots.clear()


func _foe(at: Vector3) -> Node3D:
	return room.session.battle.add_foe(room.PRACTICE, AT + at)


## 走 count 步，第 keep 里的几步留图。
func _run(count: int, keep := []) -> void:
	for i in count:
		if i % 8 == 0:
			await physics_frame
		room.advance()
		if not i in keep or options.has("dry"):
			continue
		if options.has("close"):
			var camera := root.get_camera_3d()
			camera.size /= float(options.close)
			var off: Vector3 = me.global_position + Vector3.UP * 0.9 - camera.global_position
			camera.global_position += camera.global_basis.x * off.dot(camera.global_basis.x) + camera.global_basis.y * off.dot(camera.global_basis.y)
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		shots.append(root.get_texture().get_image())
		RenderingServer.render_loop_enabled = false


## 两列拼一张。
func _save(word: String) -> void:
	print("演完 ", word)
	if shots.is_empty():
		return
	var size := shots[0].get_size()
	var rows := ceili(shots.size() / 2.0)
	var sheet := Image.create_empty(size.x * 2, size.y * rows, false, shots[0].get_format())
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, size), Vector2i(size.x * (i % 2), size.y * floori(i / 2.0)))
	sheet.save_png("%searly_%s.png" % [options.get("out", "C:/Turkon/production/"), word])


## 护罩升起、挨一下、碎掉、扣到血。
func _guard() -> void:
	await _run(LEAD)
	room._toggle_early(4)
	await _run(16, [14])
	await _run(60)
	room._strike(me, 12.0)
	await _run(6, [4])
	await _run(40)
	room._strike(me, 13.0)
	await _run(12, [4, 10])


## 普通数字和暴击数字放在一起看。
func _crit() -> void:
	_foe(Vector3(1.2, 0, 0.0))
	_foe(Vector3(1.3, 0, 1.0))
	me.boons.give(&"film", {&"crit_chance": 0.5, &"crit_damage": 0.5})
	await _run(LEAD)
	room.session.battle._luck = RandomNumberGenerator.new()
	room.session.battle._luck.seed = 5
	pilot.press = {}
	for i in 12:
		pilot.press[pilot.clock + 1 + i * 9] = "attack"
	await _run(75, [20, 40, 56, 70])


## 茶叶蛋就绪、加强过的弹、撞墙折回。
func _egg() -> void:
	_foe(Vector3(3.0, 0, -0.3))
	room._toggle_early(3)
	await _run(LEAD)
	pilot.press = {pilot.clock + 1: "dodge"}
	await _run(50, [45])
	pilot.press = {}
	for i in 6:
		pilot.press[pilot.clock + 1 + i * 6] = "attack"
	await _run(44, [16, 24, 36])


func _roll() -> void:
	_foe(Vector3(1.3, 0, 0.0))
	_foe(Vector3(-1.2, 0, 1.0))
	var rule: Resource = room.EARLY_ITEMS[2].duplicate()
	rule.chance = 1.0
	room.session.battle.triggers.hold(0, rule)
	await _run(LEAD)
	pilot.press = {pilot.clock + 1: "attack"}
	var from := -1
	for i in 40:
		await _run(1)
		if room.session.battle.events.any(func(e: Dictionary) -> bool: return e.kind == &"wheel"):
			from = i
			break
	assert(from >= 0)
	await _run(20, [2, 6, 11, 16])


func _twin() -> void:
	for at: Vector3 in [Vector3(3, 0, 0.6), Vector3(-2.5, 0, -0.8), Vector3(5.5, 0, -0.5)]:
		_foe(at)
	room._toggle_early(5)
	await _run(LEAD)
	room._strike(me, 1e6)
	await _run(46, [34])
	await _run(50, [4, 16, 34])
