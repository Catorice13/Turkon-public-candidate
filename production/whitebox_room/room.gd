extends Node3D
## 白盒战斗房入口：把正式工程的规则、镜头和角色表演接到占位场地上。
## 整层地牢的入口 production/dungeon_floor/floor.gd 继承它，只换场地、界面和日志。
## 启动参数（写在 -- 之后）：
##   demo        自动玩家操作两名角色
##   duo         开局就让方向键 2P 加入
##   seed=N      固定随机种子
##   weapon=corn 1P 改用玉米
##   items       开局就给 1P 测试道具
##   mall_items  开局就给 1P 商场四件道具
##   early_items 开局就给 1P 早市六件
##   sauces=tomato,,cola  开局就给 1P 的武器装酱，依次是头、中、尾
##   spar        配合 demo：先打一会儿木桩再进房
##   cold        跳过开场预热，用来对比卡顿
##   foe=sushi   北房换成泗寿司。order=mango,roe 指定出场顺序；last=eel 只上这一只、直接从狂暴开始；last=eel ult 第一招就是绝技

const Session = preload("res://rooms/floor_session.gd")
const Fighter = preload("res://combat/fighter.gd")
const WeaponInstance = preload("res://combat/weapon_instance.gd")
const DeviceInput = preload("res://players/device_input.gd")
const PartyCamera = preload("res://players/party_camera.gd")
const BODY = preload("res://combat/content/fighter_default.tres")
const WEAPONS := [preload("res://combat/content/baguette.tres"), preload("res://combat/content/corn.tres")]
const Stage = preload("stage.gd")
const Pilot = preload("pilot.gd")
const Items = preload("items/all.gd")
const MALL_ITEMS := [preload("res://combat/content/items/layers.tres"), preload("res://combat/content/items/snow.tres"),
	preload("res://combat/content/items/chocolate.tres"), preload("res://combat/content/items/pearl.tres")]
## 按 F5–F10 的顺序。
const EARLY_ITEMS := [preload("res://combat/content/items/jaws.tres"), preload("res://combat/content/items/crown.tres"),
	preload("res://combat/content/items/spring_roll.tres"), preload("res://combat/content/items/tea_egg.tres"),
	preload("res://combat/content/items/pot_helmet.tres"), preload("res://combat/content/items/twin_bloom.tres")]
const ActorView = preload("view/actor_view.gd")
const Models = preload("view/models.gd")
const Foe = preload("res://combat/foe.gd")
const FoeView = preload("view/foe_view.gd")
const EffectsView = preload("view/effects_view.gd")
const FoeSound = preload("foe_sound.gd")
const ItemSound = preload("item_sound.gd")
const StatusSound = preload("status_sound.gd")
const SauceView = preload("view/sauce_view.gd")
const Sauces = preload("res://combat/content/sauces/all.gd")
const SeasoningDef = preload("res://combat/data/seasoning_def.gd")
const PRACTICE = preload("items/practice.tres")
const Moves = preload("res://combat/content/moves/all.gd")
const RoomView = preload("view/room_view.gd")
const SushiPlace = preload("../sushi_shop/view/place.gd")
const Hud = preload("view/hud.gd")
const TalentBoard = preload("view/talent_board.gd")
const PlayLog = preload("play_log.gd")
const WarmUp = preload("warm_up.gd")
const Cover = preload("view/cover.gd")
const SushiView = preload("view/sushi_view.gd")
const SushiPartyDef = preload("res://combat/data/sushi_party_def.gd")
const Crossing = preload("res://crossing/crossing.gd")
const Statuses = preload("res://combat/statuses.gd")
const DT := 1.0 / 60.0
## 木桩立在走廊里，起点和房门之间。
const DUMMY_AT := Vector3(-9.0, 0, -1.3)
const DUMMY_RETURN := 60
## 打碎屏障的震屏至少隔几步。
const CHIP_GAP := 10
const SLOT_NAMES := ["头", "中", "尾"]
## 按 H 摆出来的一排练习靶，相对木桩的位置。
const ROW := [Vector3(1.6, 0, 0), Vector3(2.7, 0, 0), Vector3(3.8, 0, 0), Vector3(1.6, 0, 1.3)]

## 试状态：武器打中时附带哪一种，按 B 照这个顺序转一圈。空的就是不带。
const AILS: Array[StringName] = [&"", Statuses.FROSTBITE, Statuses.FREEZE, Statuses.BURN, Statuses.POISON, Statuses.NAUSEA]
const AILS_HELP := "\n试状态：B 武器命中附带 无 → 冻伤 → 冻结 → 燃烧 → 中毒 → 反胃（全员）· Shift+B 给 1P 自己挂上这一种"
const TALENTS_HELP := "\n试天赋：P 打开天赋面板，游戏会暂停，用鼠标点选；再按 P 关掉"
const MOVES_HELP := "\n试招（1P 要装法棍）：6 撑法棍跃起劈下 · 7 次元斩，瞄准处一片斩痕 · 8 影分身冲刺，连穿四次"

var session: Session
var devices := DeviceInput.new()
var camera := PartyCamera.new()
var room_view: RoomView
var effects := EffectsView.new()
## 普通敌人自己的声音。角色的声音归各个房间的 room_props/foley.gd。
var foe_sound := FoeSound.new()
var item_sound := ItemSound.new()
var status_sound := StatusSound.new()
var hud: Hud
## 试天赋的面板。开着的时候整间房停住。
var board := TalentBoard.new()
var actors: Array[ActorView] = []
var coats: Array[SauceView] = []
var foe_views := {}
## 泗寿司那一场的传送带、浪和飞行物。这一局里没有它就不建。
var sushi: SushiView
var pilots: Array[Pilot] = []
var ticks := 0
## 有人在玩：开场预热、显示帧率、写日志。自动测试和录制时关闭。
var live := DisplayServer.get_name() != "headless"
var play_log: PlayLog
var show_speed := true
var _dummy_wait := 0
## 按键让人挨的那几下，[谁, 多重]。
var _strikes: Array[Array] = []
## 现在附带 AILS 里的第几种；按键让自己挂上的那几次。
var _ail := 0
var _own_ails: Array[StringName] = []
## 上一次因为一下打中两个身体而震屏的是哪次出手。
var _shook := 0
## 上一次因为打碎屏障震屏是第几步。
var _chipped := -1000


func _init() -> void:
	_make_parts()


func _make_parts() -> void:
	session = Session.new()
	hud = Hud.new()
	play_log = PlayLog.new()


func _options() -> PackedStringArray:
	return OS.get_cmdline_user_args()


func _ready() -> void:
	var options := _options()
	session.battle.rng.seed = randi()
	for option in options:
		if option.begins_with("seed="):
			session.battle.rng.seed = int(option.trim_prefix("seed="))
	add_child(session)
	_build_place()
	add_child(effects)
	effects.setup(session.battle)
	effects.rebirth.actors = actors
	effects.items.actors = actors
	add_child(foe_sound)
	add_child(item_sound)
	add_child(status_sound)
	effects.rebirth.heard = item_sound.call_out
	effects.rebirth.muffle.spare = item_sound._bus
	effects.lilies.heard = item_sound.call_out
	if not WarmUp.find(session.rooms.map(func(r: Node3D) -> Array: return r.waves), SushiPartyDef).is_empty():
		sushi = SushiView.new()
		add_child(sushi)
		sushi.setup(session.battle, effects)
		sushi.place = room_view as SushiPlace
		effects.lift = sushi.lift
	add_child(camera)
	camera.make_current()
	# 项目已禁止自动退到 OpenGL；只有用参数强制走 OpenGL 时才关抗锯齿，Forward+ 画面不变。
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		get_viewport().msaa_3d = Viewport.MSAA_4X
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	hud.session = session
	hud.camera = camera
	hud.help = hud.help.replace("C 换角色", "C 换角色 · V 换新旧木叶")
	hud.help += AILS_HELP + TALENTS_HELP
	layer.add_child(board)
	board.setup(session.battle)
	board.told.connect(func(line: String) -> void: play_log.line(line))
	board.closed.connect(devices.release_actions)
	if _tries_moves():
		hud.help += MOVES_HELP
	add_child(devices)
	devices.pointer = func() -> Vector3: return camera.ground_point(get_viewport().get_mouse_position())
	devices.joined.connect(_join)
	_join(0, 1 if "weapon=corn" in options else 0)
	for slot in range(1, _crew(options)):
		# 方向键只有一套，再多的人占用不存在的手柄，只供自动玩家使用。
		devices.join(DeviceInput.Source.KEYBOARD_ARROWS if slot == 1 else DeviceInput.Source.PAD, 0 if slot == 1 else 100 + slot)
	if "items" in options:
		_toggle_items()
	if "mall_items" in options:
		for rule in MALL_ITEMS:
			session.battle.triggers.hold(0, rule)
	if "early_items" in options:
		_toggle_early()
	for option in options:
		if option.begins_with("sauces="):
			_season(0, _named(option.trim_prefix("sauces=")))
	if _demo(options):
		pilots = _make_pilots(session.battle.fighters.size())
		hud.help_shown = false
		if "spar" in options:
			for pilot in pilots:
				pilot.spar_until = 480
	_begin(options)


func _demo(options: PackedStringArray) -> bool:
	return "demo" in options


## 开局几个人。
func _crew(options: PackedStringArray) -> int:
	return 2 if "duo" in options or _demo(options) else 1


func _build_place() -> void:
	var stage := Stage.new()
	var duel := ""
	for option in _options():
		if option.begins_with("foe="):
			duel = option.trim_prefix("foe=")
	stage.options = _options()
	stage.build(session, duel)
	room_view = SushiPlace.new() if duel == "sushi" else RoomView.new()
	add_child(room_view)
	room_view.setup(session, stage)


func _make_pilots(count: int) -> Array[Pilot]:
	var out: Array[Pilot] = []
	for i in count:
		out.append(Pilot.new())
	return out


func _exit_tree() -> void:
	Models.forget()
	if play_log.get_parent() == null:
		play_log.free()


func _begin(options: PackedStringArray) -> void:
	if not live:
		return
	add_child(play_log)
	play_log.open(self, options, session.battle.rng.seed)
	if not "cold" in options:
		set_physics_process(false)
		camera.advance(DT)
		var crossing := Crossing.new()
		crossing.least_seconds = 0.0
		crossing.curtain = Cover.new()
		add_child(crossing)
		crossing.add_child(crossing.curtain)
		var warm := WarmUp.new(self)
		var sources: Array = [WEAPONS, Items.ALL, EARLY_ITEMS, Items.DUMMY]
		for battle_room in session.rooms:
			sources.append(battle_room.waves)
		await crossing.run(warm.jobs(self, session.battle.fighters[0].global_position, warm.gather(sources), warm.finish))
		play_log.crossing(crossing.report, warm.times)
		crossing.queue_free()
		set_physics_process(true)
	play_log.begin()


## 屏幕提示，同时写进日志。
func _say(text: String) -> void:
	hud.say(text)
	play_log.line(text)


func _join(slot: int, weapon_index := -1) -> void:
	var fighter := Fighter.new()
	fighter.setup(slot, BODY, WeaponInstance.new(WEAPONS[weapon_index if weapon_index >= 0 else slot % 2]))
	session.battle.add_fighter(fighter, session.join_spot())
	actors.append(null)
	coats.append(null)
	_dress(slot, slot % 2)
	camera.members = session.battle.fighters
	if slot > 0:
		_say("%dP 加入" % (slot + 1))


func _dress(slot: int, look: ActorView.Look) -> void:
	if actors[slot] != null:
		actors[slot].queue_free()
	actors[slot] = ActorView.new()
	add_child(actors[slot])
	actors[slot].setup(session.battle.fighters[slot], look)
	# 挂在角色画面下面，换角色时跟着一起换掉。
	coats[slot] = SauceView.new()
	actors[slot].add_child(coats[slot])
	coats[slot].setup(session.battle.fighters[slot], actors[slot].weapon)


func _physics_process(_delta: float) -> void:
	if not board.visible:
		advance()


## 推进一步：输入 → 规则 → 镜头 → 画面。录制脚本也从这里快进。
func advance() -> void:
	ticks += 1
	var frames := []
	for fighter in session.battle.fighters:
		if fighter.slot < pilots.size():
			frames.append(pilots[fighter.slot].drive(session, fighter, ticks))
		else:
			frames.append(devices.read(fighter.slot, fighter.global_position))
	# 等人站起来的那一段，整场战斗定住，只有复活演出在走。
	var held := session.battle.held
	if not held:
		_keep_dummy()
	_arm_ail()
	var from := Time.get_ticks_usec()
	session.step(_let_through(frames))
	_land_strikes()
	_after_rules()
	if live:
		play_log.step(session.battle.events, (Time.get_ticks_usec() - from) / 1000.0)
		hud.speed = play_log.text if show_speed else ""
	_react()
	for slot in actors.size():
		actors[slot].present(DT, camera.global_basis.z)
		coats[slot].present(DT, session.battle)
	for foe in session.battle.foes:
		if held or foe is SushiView.Morsel:
			continue
		if not foe_views.has(foe):
			var view := FoeView.new()
			add_child(view)
			view.setup(foe)
			foe_views[foe] = view
		foe_views[foe].present(DT)
	_frame()
	effects.rebirth.direct(camera)
	camera.advance(DT)
	effects.present(DT)
	foe_sound.frame(session.battle, camera)
	item_sound.frame(session.battle, camera)
	status_sound.frame(session.battle, camera)
	if sushi != null and not held:
		sushi.present(DT)
	_present_place()
	_show_ailments()
	hud.present(DT)


## 状态的样子跟着身体走，要等身体都摆到最后的位置。玩家排在前面，画不下时先保玩家。
func _show_ailments() -> void:
	var bodies: Array[Array] = []
	for actor in actors:
		bodies.append([actor.fighter, actor.marks])
	for foe: Variant in foe_views:
		# 小青团这种由别处统一画的，没有自己的身子可贴。
		if "marks" in foe_views[foe]:
			bodies.append([foe, foe_views[foe].marks])
	effects.ailments.present(DT, bodies)


## 演出时玩家不能动，由那间房把输入换成空的。平时原样交给规则。
func _let_through(frames: Array) -> Array:
	return frames


## 镜头这一步该看哪里。场上有首领时往它们那边偏一点。
func _frame() -> void:
	camera.fighting = session.fighting()
	camera.lures.clear()
	for foe in session.battle.foes:
		if foe.def.rank == foe.def.Rank.BOSS and foe.alive():
			camera.lures.append(foe.global_position)


## 规则走完一步、画面还没动时调用。
func _after_rules() -> void:
	pass


func _present_place() -> void:
	room_view.present(DT)


func _dummy_at() -> Vector3:
	return DUMMY_AT


## 木桩被打掉后过一秒再立起来。
func _keep_dummy() -> void:
	if session.battle.foes.any(func(foe: Foe) -> bool: return foe.def == Items.DUMMY):
		_dummy_wait = DUMMY_RETURN
		return
	_dummy_wait -= 1
	if _dummy_wait <= 0:
		session.battle.add_foe(Items.DUMMY, _dummy_at())


# --- 试招 ---------------------------------------------------------------

## 试招只开在白盒房本身；继承它的地牢、早市和商场都没有这几个键。
func _tries_moves() -> bool:
	return (get_script() as Script).get_base_script() == null


func _try_move(index: int) -> void:
	var fighter := session.battle.fighters[0]
	if fighter.weapon.def.attack_source != "melee":
		_say("试招要装法棍，先按 1")
		return
	var move: Resource = Moves.ALL[index]
	fighter.ask(move, &"trial")
	_say(move.label)


# --- 试酱 ---------------------------------------------------------------

## 给某名玩家的武器装上一组酱，依次是头、中、尾。
func _season(slot: int, list: Array) -> void:
	var fighter := session.battle.fighters[slot]
	var wrong := session.battle.pantry.fit(fighter, list)
	if wrong != "":
		_say(wrong)
		return
	coats[slot].dress()
	var names := PackedStringArray()
	for i in fighter.weapon.sauces.size():
		var sauce := fighter.weapon.sauces[i]
		names.append("%s %s" % [SLOT_NAMES[i], sauce.label if sauce != null else "空"])
	hud.say("%dP %s：%s" % [slot + 1, fighter.weapon.base.label, "　".join(names)])
	play_log.seasoned(fighter)


## 把某个槽换成下一种还能装的酱，转一圈会经过空槽。
func _next_sauce(slot: int, place: int) -> void:
	if slot >= session.battle.fighters.size():
		return
	var fighter := session.battle.fighters[slot]
	var list: Array = fighter.weapon.sauces.duplicate()
	var row: Array = [null] + Sauces.ALL
	var from := row.find(list[place])
	for i in range(1, row.size()):
		list[place] = row[(from + i) % row.size()]
		if session.battle.pantry.problem(fighter, list) == "":
			_season(slot, list)
			return


func _named(words: String) -> Array:
	return Array(words.split(",")).map(func(id: String) -> SeasoningDef:
		for sauce: SeasoningDef in Sauces.ALL:
			if sauce.id == StringName(id):
				return sauce
		return null)


func _toggle_unique() -> void:
	var pantry := session.battle.pantry
	pantry.unique = not pantry.unique
	_say("同一种酱：%s" % ("全队只有一份" if pantry.unique else "不限份数"))


## 一排能被推动的练习靶，不还手，也不给奖励。场上还有就收走，没有就摆出来。
func _toggle_row() -> void:
	var out := session.battle.foes.filter(func(foe: Foe) -> bool: return foe.def == PRACTICE)
	for foe: Foe in out:
		session.battle.foes.erase(foe)
		_drop(foe)
		foe.queue_free()
	if out.is_empty():
		for at: Vector3 in ROW:
			session.battle.add_foe(PRACTICE, _dummy_at() + at)
	_say("练习靶 摆好" if out.is_empty() else "练习靶 收走")


## 全套测试道具给 1P，再按一次收回。
func _toggle_items() -> void:
	var hub := session.battle.triggers
	var has: bool = Items.ALL.any(func(rule: Resource) -> bool: return rule != Items.LID and hub.held(0, rule.id) != null)
	for rule: Resource in Items.ALL:
		if has:
			hub.drop(0, rule.id)
		elif hub.held(0, rule.id) == null:
			hub.hold(0, rule)
	_say("收回测试道具" if has else "1P 得到测试道具")


## 早市六件全给 1P，已经全有了就全收回。index 有值时只开关那一件。
func _toggle_early(index := -1) -> void:
	var hub := session.battle.triggers
	var some: Array = EARLY_ITEMS if index < 0 else [EARLY_ITEMS[index]]
	var has := some.all(func(rule: Resource) -> bool: return hub.held(0, rule.id) != null)
	for rule: Resource in some:
		if has:
			hub.drop(0, rule.id)
		elif hub.held(0, rule.id) == null:
			hub.hold(0, rule)
	_say("%s%s" % ["收回" if has else "1P 得到", "早市六件" if index < 0 else some[0].label])


## 试道具用：1P 的血量在六成、三成和满之间换。
func _next_hp() -> void:
	var fighter := session.battle.fighters[0]
	if not fighter.alive():
		return
	var part := fighter.hp / fighter.max_hp
	var to := 0.6 if part > 0.61 else (0.3 if part > 0.31 else 1.0)
	fighter.hp = fighter.max_hp * to
	_say("1P 血量 %d%%" % roundi(to * 100.0))


## 试道具用：让人挨一下，不管是不是刚受过伤。排到下一步规则走完时才打，画面和日志才接得到。
func _strike(fighter: Fighter, amount: float) -> void:
	_strikes.append([fighter, amount])


func _land_strikes() -> void:
	for pair in _strikes:
		if pair[0].alive():
			pair[0].safe = 0
			session.battle.deal(pair[0], pair[0].global_position + pair[0].facing, pair[1], 0.3, 0.0, {"owner": null})
	_strikes.clear()
	for id in _own_ails:
		session.battle.afflict(session.battle.fighters[0], id)
	_own_ails.clear()


# --- 试状态 -------------------------------------------------------------

## 换成下一种。走的就是天赋以后要用的那个接口，几率写成必中。
func _next_ail() -> void:
	_ail = (_ail + 1) % AILS.size()
	if AILS[_ail] == &"":
		for fighter in session.battle.fighters:
			fighter.boons.take_status(&"tryout")
		hud.ail = ""
		_say("武器命中不再附带状态")
		return
	var def := Statuses.of(AILS[_ail])
	hud.ail = "命中附带　%s" % def.label
	_say("武器命中附带%s" % def.label)


## 每步都对一遍，中途加入的人也有。
func _arm_ail() -> void:
	if AILS[_ail] == &"":
		return
	for fighter in session.battle.fighters:
		fighter.boons.give_status(&"tryout", {&"chance": {AILS[_ail]: 1.0}})


## 给 1P 自己挂上。排到下一步规则走完时才挂，画面、声音和日志才接得到。
func _ail_self() -> void:
	if AILS[_ail] == &"":
		_say("先按 B 选一种状态")
		return
	_own_ails.append(AILS[_ail])
	_say("1P 中了%s" % Statuses.of(AILS[_ail]).label)


## 只开关格挡，对场上所有玩家生效。
func _toggle_block() -> void:
	var hub := session.battle.triggers
	var fighters := session.battle.fighters
	var all := fighters.all(func(f: Fighter) -> bool: return hub.held(f.slot, Items.LID.id) != null)
	for fighter in fighters:
		if all:
			hub.drop(fighter.slot, Items.LID.id)
		elif hub.held(fighter.slot, Items.LID.id) == null:
			hub.hold(fighter.slot, Items.LID)
	_say("格挡 关" if all else "格挡 开（全员）")


func _react() -> void:
	for e in session.battle.events:
		match e.kind:
			&"afterimage":
				actors[e.fighter.slot].afterimage(e.at.direction_to(e.to))
			&"hit":
				if e.dealt and e.target is Fighter:
					# 护盾整个挡下的不算受伤，身子不缩。
					if e.lost > 0.0:
						actors[e.target.slot].performer.flinch()
						camera.shake(0.10)
				elif e.dealt and e.amount >= 20.0:
					camera.shake(0.07)
				elif e.dealt and e.get("chipped", false) and (e.shield == 0 or session.battle.ticks - _chipped >= CHIP_GAP):
					# 打碎一层屏障：比打出血的那下轻一点，最后一层重一点。连着碎时隔一阵才再震。
					_chipped = session.battle.ticks
					camera.shake(0.09 if e.shield == 0 else 0.055)
			&"reflect":
				camera.shake(0.12)
			&"wheel":
				camera.shake(0.05)
			&"guard_hit":
				camera.shake(0.12 if e.broken else 0.05)
			&"revived":
				camera.shake(0.12)
			&"wave":
				if e.wave.def.through:
					camera.shake(0.20 if e.wave.wait == 0 else 0.12)
			&"slam":
				camera.shake(0.09 if e.strike.reach < 1.5 else 0.15)
			&"splat":
				camera.shake(0.07)
			&"broken":
				camera.shake(0.12)
			&"changing":
				camera.shake(0.16)
			&"cracked":
				camera.shake(0.12)
			&"seed_burst":
				camera.shake(0.06)
			&"both_hit":
				# 一下打中两个身体：比平时重一点，一次出手只震一次。
				if e.action != _shook:
					_shook = e.action
					camera.shake(0.12)
			&"foe_down":
				_drop(e.foe)
			&"foe_left":
				# 换了形态，或跟着主人散掉：画面照样收走，不算打倒。
				_drop(e.foe)
				if e.foe.leaving and not e.foe is SushiView.Morsel:
					camera.shake(0.18)
			&"sushi_down", &"crash":
				camera.shake(0.16)
			&"bounce":
				camera.shake(0.045)
			&"plate_broken":
				camera.shake(0.14)
			&"charge_stop":
				if e.crashed:
					camera.shake(0.10)
			&"breach":
				camera.shake(0.15)
			&"snap":
				camera.shake(0.07)
			&"beach":
				camera.shake(0.12)
			&"sugar_meet":
				camera.shake(0.04)
			&"topping_off", &"enraged", &"roe_burst":
				camera.shake(0.12)
			&"juice_burst", &"pit_back", &"parry":
				camera.shake(0.05)
			&"surge", &"pit_burst":
				camera.shake(0.09)
			&"room_locked":
				hud.say("开战")
			&"room_cleared":
				hud.say("清场")
			&"down":
				hud.say("%dP 倒地" % (e.fighter.slot + 1))
			&"pulled":
				actors[e.fighter.slot].snap()
			&"second_wind", &"revive":
				# 他要站起来了，“倒地”两个字马上收掉。
				hud.say("")
			&"wiped":
				hud.say("全员倒下")
			&"restarted":
				foe_sound.hush()
				item_sound.hush()
				status_sound.hush()
				for foe: Variant in foe_views.keys():
					_drop(foe)
				for actor in actors:
					actor.snap()
				camera.snap()
				_dummy_wait = 0


func _drop(foe: Variant) -> void:
	if foe_views.has(foe):
		foe_views[foe].queue_free()
		foe_views.erase(foe)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.physical_keycode:
		KEY_F1:
			hud.help_shown = not hud.help_shown
		KEY_F3:
			show_speed = not show_speed
		KEY_F4:
			play_log.mark()
			hud.say("已记进日志")
		KEY_F2:
			devices.join(DeviceInput.Source.KEYBOARD_ARROWS)
		KEY_1, KEY_2:
			_swap_weapon(event.physical_keycode - KEY_1)
		KEY_3, KEY_4, KEY_5:
			_next_sauce(1 if event.shift_pressed else 0, event.physical_keycode - KEY_3)
		KEY_6, KEY_7, KEY_8:
			if _tries_moves():
				_try_move(event.physical_keycode - KEY_6)
		KEY_0:
			_season(1 if event.shift_pressed and session.battle.fighters.size() > 1 else 0, [])
		KEY_U:
			_toggle_unique()
		KEY_H:
			_toggle_row()
		KEY_C:
			for slot in actors.size():
				_dress(slot, 1 - actors[slot].look as ActorView.Look)
		KEY_V:
			_say(ActorView.Wear.flip())
			for slot in actors.size():
				_dress(slot, actors[slot].look)
		KEY_T:
			_toggle_items()
		KEY_G:
			_toggle_block()
		KEY_Y:
			_toggle_early()
		KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F9, KEY_F10:
			_toggle_early(event.physical_keycode - KEY_F5)
		KEY_B:
			if event.shift_pressed:
				_ail_self()
			else:
				_next_ail()
		KEY_P:
			board.toggle()
		KEY_J:
			_next_hp()
		KEY_L:
			_strike(session.battle.fighters[0], 12.0)
		KEY_K:
			for fighter in session.battle.fighters:
				if fighter.slot == 0 or event.shift_pressed:
					_strike(fighter, 1e6)
		KEY_R:
			session.restart()
			_react()


func _swap_weapon(index: int) -> void:
	var fighter := session.battle.fighters[0]
	if fighter.state != Fighter.State.FREE or fighter.weapon.base == WEAPONS[index]:
		return
	# 试酱方便起见，酱跟着换到新武器上。
	var sauces := session.battle.pantry.arm(fighter, WeaponInstance.new(WEAPONS[index])).sauces
	play_log.line("1P 换成%s" % fighter.weapon.def.label)
	if sauces.any(func(s: SeasoningDef) -> bool: return s != null):
		_season(0, sauces)
	_dress(0, actors[0].look)
