extends SceneTree
## 天赋的画面：摆好几个场面，挑几步拼成图；或者一直存成连续的图给 GIF 用。用 one_window.sh 开。
## -- scene=board,seals,long,du,chun,xiu,gold,hen   要哪几张，每个场面存一张 <out><场面>.png
##    out=前缀   dry 不出图，只走一遍查报错
## -- film   走一遍“开面板拿几个天赋，再打几下”，每 4 步存一张 <out>0000.png

const InputFrame = preload("res://combat/input_frame.gd")
const Battle = preload("res://combat/battle.gd")
const CORN = preload("res://combat/content/corn.tres")
const BAGUETTE = preload("res://combat/content/baguette.tres")
const EVERY := 4

class Hand:
	extends "../pilot.gd"
	var attack := false
	var skill := false
	var move := Vector3.ZERO
	var aim := Vector3.RIGHT

	## 按住是蓄力，所以连着点：每几步点一下。
	func drive(_s: Session, _f: Fighter, t: int) -> InputFrame:
		var frame := InputFrame.new()
		frame.aim = aim
		frame.move = move
		frame.attack = attack and t % 5 == 0
		frame.skill = skill
		return frame

var options := {}
var room: Node3D
var battle: Battle
var me: Node3D
var hand: Hand
var cells: Array[Image] = []
var count := 0


func _initialize() -> void:
	create_timer(590.0, true, false, true).timeout.connect(quit)
	for option in OS.get_cmdline_user_args():
		var pair := option.split("=")
		options[pair[0]] = pair[1] if pair.size() > 1 else ""
	await process_frame
	room = load("res://../production/whitebox_room/room.tscn").instantiate()
	room.live = false
	root.add_child(room)
	room.set_physics_process(false)
	room.hud.help_shown = false
	for i in 3:
		await physics_frame
	battle = room.session.battle
	me = battle.fighters[0]
	hand = Hand.new()
	room.pilots = [hand] as Array[Room.Pilot]
	room.effects.show_off(me.global_position)
	await _look()
	room.effects.rest()
	if options.has("film"):
		await _film()
	else:
		for scene: String in String(options.get("scene", "board")).split(","):
			print("场面 ", scene)
			cells.clear()
			await call("_" + scene)
			for def: Resource in battle.talents.held.duplicate():
				battle.talents.lose(def.id)
			_run(60)
	quit()

const Room = preload("../room.gd")


func _look() -> Image:
	if options.has("dry"):
		return Image.create_empty(1152, 648, false, Image.FORMAT_RGB8)
	RenderingServer.render_loop_enabled = true
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	RenderingServer.render_loop_enabled = false
	image.convert(Image.FORMAT_RGB8)
	return image


func _run(steps: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in steps:
		room.advance()


func _take(ids: Array) -> void:
	for id: StringName in ids:
		battle.between_steps(battle.talents.gain.bind(id))


## 以玩家为中心裁一块。
func _cell(wide: int, tall: int, aside := Vector2.ZERO, who: Node3D = me) -> void:
	var image := await _look()
	var at := root.get_camera_3d().unproject_position(who.global_position + Vector3.UP * 0.9) + aside
	var corner := Vector2i(at) - Vector2i(wide, tall) / 2
	corner = corner.clamp(Vector2i.ZERO, image.get_size() - Vector2i(wide, tall))
	cells.append(image.get_region(Rect2i(corner, Vector2i(wide, tall))))


func _sheet(name: String, across: int) -> void:
	if options.has("dry"):
		return
	var size := cells[0].get_size()
	var out := Image.create_empty(size.x * across, size.y * ceili(float(cells.size()) / across), false, Image.FORMAT_RGB8)
	for i in cells.size():
		out.blit_rect(cells[i], Rect2i(Vector2i.ZERO, size), Vector2i(size.x * (i % across), size.y * (i / across)))
	out.save_png(options.get("out", "") + name + ".png")


# --- 场面 ---------------------------------------------------------------

func _board() -> void:
	_take([&"chun", &"xun", &"tian", &"hen", &"dong"])
	battle.between_steps(battle.endow.bind(me, 130))
	_run(30)
	room.board.toggle()
	await process_frame
	await process_frame
	cells.append(await _look())
	room.board.toggle()
	me.gold = 0
	_sheet("board", 1)


## 上面一条是一个人，下面一条是四个人。
func _seals() -> void:
	_take(battle.talents.pool().map(func(def: Resource) -> StringName: return def.id))
	_run(120)
	me.hp = me.max_hp * 0.2
	_run(1)
	var image := await _look()
	cells.append(image.get_region(Rect2i(0, image.get_height() - 170, image.get_width(), 170)))
	room.pilots = [hand, Hand.new(), Hand.new(), Hand.new()] as Array[Room.Pilot]
	while battle.fighters.size() < 4:
		room._join(battle.fighters.size())
	for fighter in battle.fighters:
		fighter.gold = 40 * fighter.slot + 30
	battle.fighters[2].hp = 30.0
	_run(2)
	image = await _look()
	cells.append(image.get_region(Rect2i(0, image.get_height() - 170, image.get_width(), 170)))
	while battle.fighters.size() > 1:
		var extra: Node3D = battle.fighters.pop_back()
		extra.hide()
		room.actors.pop_back().hide()
		room.coats.pop_back()
	me.gold = 0
	me.hp = me.max_hp
	_sheet("seals", 1)


func _swing(weapon: Resource, steps: int) -> void:
	room._swap_weapon(room.WEAPONS.find(weapon))
	_run(40)
	hand.attack = true
	while me.run == null:
		_run(1)
	_run(steps)
	await _cell(560, 320, Vector2(60, 0))
	hand.attack = false
	_run(60)


## 上排没有“长”，下排有：法棍挥到一半、玉米的弹。
func _long() -> void:
	for gifted: bool in [false, true]:
		if gifted:
			_take([&"chang"])
			_run(10)
		for weapon: Resource in [BAGUETTE, CORN]:
			await _swing(weapon, 8 if weapon == BAGUETTE else 14)
	room._swap_weapon(0)
	_sheet("long", 2)


func _hurt(amount: float) -> void:
	me.safe = 0
	battle.deal(me, me.global_position + Vector3(1, 0, 0.35), amount, 0.0, 0.0, {"owner": null, "safe_ticks": 0})


## 青瓷护罩：拼拢、拼好、挨一下、碎掉两步。
func _du() -> void:
	_take([&"du"])
	for wait: int in [18, 20]:
		_run(wait)
		await _cell(300, 300)
	_run(60)
	battle.between_steps(_hurt.bind(5.0))
	_run(5)
	await _cell(300, 300)
	_run(40)
	battle.between_steps(func() -> void: _hurt(me.shield))
	for wait: int in [7, 10, 12]:
		_run(wait)
		await _cell(300, 300)
	_sheet("du", 3)


func _chun() -> void:
	_take([&"du", &"chun"])
	_run(80)
	battle.between_steps(_hurt.bind(60.0))
	for wait: int in [3, 5, 8, 12, 18, 20]:
		_run(wait)
		await _cell(380, 320)
	_sheet("chun", 3)


func _xiu() -> void:
	_take([&"xiu"])
	_run(4)
	me.hp = me.max_hp * 0.08
	me.unhurt = battle.talents.now.rest_ticks
	for wait: int in [70, 45]:
		_run(wait)
		await _cell(300, 300)
	battle.between_steps(_hurt.bind(1.0))
	_run(12)
	await _cell(300, 300)
	me.hp = me.max_hp
	_sheet("xiu", 3)


func _gold() -> void:
	_take([&"cai", &"kai"])
	for wait: int in [16, 22]:
		_run(wait)
		await _cell(300, 300)
	_run(120)
	battle.between_steps(battle.note.bind(&"lucky_coin", {"fighter": me, "amount": 1, "at": me.global_position}))
	_run(14)
	await _cell(300, 300)
	me.gold = 0
	_sheet("gold", 3)


## 左边平常的一跳，右边“恨”让它暴击的一跳。
func _hen() -> void:
	var foe: Node3D = battle.foes[0]
	for crit: bool in [false, true]:
		for pair: Array in [[&"burn", 4], [&"poison", 6], [&"frostbite", 3]]:
			battle.between_steps(battle.note.bind(&"status_bite", {"target": foe, "owner": me, "status": pair[0], "amount": pair[1] * (1.5 if crit else 1.0), "at": foe.global_position, "crit": crit, "soaked": 0.0, "lost": pair[1]}))
		_run(8)
		await _cell(450, 300, Vector2.ZERO, foe)
		_run(60)
	_sheet("hen", 2)


# --- 连续 ---------------------------------------------------------------

func _shoot(steps: int) -> void:
	for i in steps:
		if not room.board.visible:
			room.advance()
		if i % EVERY == 0 and not options.has("dry"):
			var image := await _look()
			image.resize(640, 360, Image.INTERPOLATE_LANCZOS)
			image.save_png("%s%04d.png" % [options.get("out", ""), count])
			count += 1


func _pick(id: StringName) -> void:
	room.board._cards[id][0].pressed.emit()
	await _shoot(20)


func _film() -> void:
	RenderingServer.render_loop_enabled = false
	_run(40)
	hand.attack = true
	await _shoot(110)
	hand.attack = false
	await _shoot(20)
	room.board.toggle()
	await _shoot(28)
	for id: StringName in [&"chang", &"xun", &"du", &"chun", &"kai"]:
		await _pick(id)
	await _shoot(16)
	room.board.toggle()
	await _shoot(84)
	hand.attack = true
	await _shoot(130)
	hand.attack = false
	await _shoot(24)
	battle.between_steps(_hurt.bind(45.0))
	await _shoot(92)
