extends SceneTree
## 早市六件里手绘那五件的画面：在白盒房里把每一件演一遍，一行五张拼成一张图。双生花看 twin_film.gd。
## 参数：scene=guard,crit,crown,egg,roll   dry 不出图，只走一遍查报错   out=前缀   close=N 镜头放大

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
## 放大时对准哪里，空着就对准人。
var look_at := Vector3.INF


func _initialize() -> void:
	create_timer(590.0, true, false, true).timeout.connect(quit)
	for option in OS.get_cmdline_user_args():
		var pair := option.split("=")
		options[pair[0]] = pair[1] if pair.size() > 1 else ""
	await process_frame
	for word in String(options.get("scene", "guard,crit,crown,egg,roll")).split(","):
		await _open(word == "egg")
		await call("_" + word)
		print("演完 ", word)
		room.queue_free()
		await process_frame
	_save()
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
			camera.size /= float(options.close) * (1.0 if look_at == Vector3.INF else 1.6)
			var off: Vector3 = (me.global_position + Vector3.UP * 0.9 if look_at == Vector3.INF else look_at) - camera.global_position
			camera.global_position += camera.global_basis.x * off.dot(camera.global_basis.x) + camera.global_basis.y * off.dot(camera.global_basis.y)
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		shots.append(root.get_texture().get_image())
		RenderingServer.render_loop_enabled = false


func _save() -> void:
	if shots.is_empty():
		return
	var size := shots[0].get_size()
	var rows := ceili(shots.size() / 5.0)
	var sheet := Image.create_empty(size.x * 5, size.y * rows, false, shots[0].get_format())
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, size), Vector2i(size.x * (i % 5), size.y * floori(i / 5.0)))
	sheet.save_png(options.get("out", "") + "early.png")


## 护罩升起、挨一下、碎掉、扣到血。
func _guard() -> void:
	await _run(LEAD)
	room._toggle_early(4)
	await _run(36, [14, 32])
	await _run(40)
	room._strike(me, 12.0)
	await _run(8, [6])
	await _run(40)
	room._strike(me, 13.0)
	await _run(26, [7, 20])


## 普通数字和暴击数字放在一起看。
func _crit() -> void:
	_foe(Vector3(1.2, 0, 0.0))
	_foe(Vector3(1.3, 0, 1.0))
	me.boons.give(&"film", {&"crit_chance": 1.0, &"crit_damage": 0.5})
	room._toggle_early(0)
	await _run(LEAD)
	pilot.press = {pilot.clock + 1: "attack"}
	for i in 40:
		await _run(1)
		if room.effects.items._bites.size() > 0:
			break
	await _run(13, [2, 6, 11])


## 血量低的两档冠。
func _crown() -> void:
	room._toggle_early(1)
	await _run(LEAD)
	room._next_hp()
	room.hud.say("")
	await _run(50, [48])
	room._next_hp()
	room.hud.say("")
	await _run(90, [88])


## 茶叶蛋就绪、加强过的弹、撞墙折回。
func _egg() -> void:
	room._toggle_early(3)
	await _run(LEAD)
	pilot.press = {pilot.clock + 1: "dodge"}
	await _run(50, [45])
	pilot.press = {}
	# 斜着往近处那堵墙打，路上摆一个靶。
	pilot.aim = Vector3(0.75, 0, -0.66).normalized()
	room.session.battle.add_foe(room.PRACTICE, me.global_position + pilot.aim * 1.9)
	for i in 6:
		pilot.press[pilot.clock + 1 + i * 6] = "attack"
	# 盯着裹成茶叶蛋的那一颗：刚出手、穿过木桩、撞墙折回，各一张。
	var items: Node3D = room.effects.items
	for worn in 3:
		for i in 60:
			await _run(1)
			var mine: Array = room.session.battle.shots.filter(func(s: RefCounted) -> bool: return s.gift != Vector2i.ZERO and items._worn.get(s.id, 0) >= [0, 1, 2][worn] and not s.over)
			if not mine.is_empty():
				for k in 2:
					await _run(1)
				look_at = mine[0].at + Vector3.UP * 0.75
				await _run(1, [0])
				look_at = Vector3.INF
				break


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
	await _run(26, [6, 13, 20])
