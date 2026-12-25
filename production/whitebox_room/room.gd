extends Node3D
## 白盒战斗房入口：把正式工程的规则、镜头和角色表演接到占位场地上。
## 启动参数（写在 -- 之后）：
##   demo        自动玩家操作两名角色
##   duo         开局就让方向键 2P 加入
##   seed=N      固定随机种子
##   weapon=corn 1P 改用玉米
##   items       开局就给 1P 测试道具
##   spar        配合 demo：先打一会儿木桩再进房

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
const ActorView = preload("view/actor_view.gd")
const Models = preload("view/models.gd")
const Foe = preload("res://combat/foe.gd")
const FoeView = preload("view/foe_view.gd")
const EffectsView = preload("view/effects_view.gd")
const RoomView = preload("view/room_view.gd")
const Hud = preload("view/hud.gd")
const DT := 1.0 / 60.0
## 木桩立在走廊里，起点和房门之间。
const DUMMY_AT := Vector3(-9.0, 0, -1.3)
const DUMMY_RETURN := 60

var session := Session.new()
var devices := DeviceInput.new()
var camera := PartyCamera.new()
var room_view := RoomView.new()
var effects := EffectsView.new()
var hud := Hud.new()
var actors: Array[ActorView] = []
var foe_views := {}
var pilots: Array[Pilot] = []
var ticks := 0
var _dummy_wait := 0


func _ready() -> void:
	var options := OS.get_cmdline_user_args()
	session.battle.rng.randomize()
	for option in options:
		if option.begins_with("seed="):
			session.battle.rng.seed = int(option.trim_prefix("seed="))
	add_child(session)
	var stage := Stage.new()
	stage.build(session)
	add_child(room_view)
	room_view.setup(session, stage)
	add_child(effects)
	effects.setup(session.battle)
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
	add_child(devices)
	devices.pointer = func() -> Vector3: return camera.ground_point(get_viewport().get_mouse_position())
	devices.joined.connect(_join)
	_join(0, 1 if "weapon=corn" in options else 0)
	if "duo" in options or "demo" in options:
		devices.join(DeviceInput.Source.KEYBOARD_ARROWS)
	if "items" in options:
		_toggle_items()
	if "demo" in options:
		pilots = [Pilot.new(), Pilot.new()]
		hud.help_shown = false
		if "spar" in options:
			for pilot in pilots:
				pilot.spar_until = 480


func _exit_tree() -> void:
	Models.forget()


func _join(slot: int, weapon_index := -1) -> void:
	var fighter := Fighter.new()
	fighter.setup(slot, BODY, WeaponInstance.new(WEAPONS[weapon_index if weapon_index >= 0 else slot % 2]))
	session.battle.add_fighter(fighter, session.join_spot())
	actors.append(null)
	_dress(slot, slot % 2)
	camera.members = session.battle.fighters
	if slot > 0:
		hud.say("%dP 加入" % (slot + 1))


func _dress(slot: int, look: ActorView.Look) -> void:
	if actors[slot] != null:
		actors[slot].queue_free()
	actors[slot] = ActorView.new()
	add_child(actors[slot])
	actors[slot].setup(session.battle.fighters[slot], look)


func _physics_process(_delta: float) -> void:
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
	_keep_dummy()
	session.step(frames)
	_react()
	for actor in actors:
		actor.present(DT, camera.global_basis.z)
	for foe in session.battle.foes:
		if not foe_views.has(foe):
			var view := FoeView.new()
			add_child(view)
			view.setup(foe)
			foe_views[foe] = view
		foe_views[foe].present(DT)
	camera.fighting = session.fighting()
	camera.advance(DT)
	effects.present(DT)
	room_view.present(DT)
	hud.present(DT)


## 木桩被打掉后过一秒再立起来。
func _keep_dummy() -> void:
	if session.battle.foes.any(func(foe: Foe) -> bool: return foe.def.practice):
		_dummy_wait = DUMMY_RETURN
		return
	_dummy_wait -= 1
	if _dummy_wait <= 0:
		session.battle.add_foe(Items.DUMMY, DUMMY_AT)


## 全套测试道具给 1P，再按一次收回。
func _toggle_items() -> void:
	var hub := session.battle.triggers
	var has: bool = Items.ALL.any(func(rule: Resource) -> bool: return rule != Items.LID and hub.held(0, rule.id) != null)
	for rule: Resource in Items.ALL:
		if has:
			hub.drop(0, rule.id)
		elif hub.held(0, rule.id) == null:
			hub.hold(0, rule)
	hud.say("收回测试道具" if has else "1P 得到测试道具")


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
	hud.say("格挡 关" if all else "格挡 开（全员）")


func _react() -> void:
	for e in session.battle.events:
		match e.kind:
			&"hit":
				if e.dealt and e.target is Fighter:
					actors[e.target.slot].performer.flinch()
					camera.shake(0.10)
				elif e.dealt and e.amount >= 20.0:
					camera.shake(0.07)
			&"reflect":
				camera.shake(0.12)
			&"foe_down":
				_drop(e.foe)
			&"room_locked":
				hud.say("开战")
			&"room_cleared":
				hud.say("清场")
			&"down":
				hud.say("%dP 倒地" % (e.fighter.slot + 1))
			&"pulled":
				actors[e.fighter.slot].snap()
			&"wiped":
				hud.say("全员倒下")
			&"restarted":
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
		KEY_F2:
			devices.join(DeviceInput.Source.KEYBOARD_ARROWS)
		KEY_1, KEY_2:
			_swap_weapon(event.physical_keycode - KEY_1)
		KEY_C:
			for slot in actors.size():
				_dress(slot, 1 - actors[slot].look as ActorView.Look)
		KEY_T:
			_toggle_items()
		KEY_G:
			_toggle_block()
		KEY_R:
			session.restart()
			_react()


func _swap_weapon(index: int) -> void:
	var fighter := session.battle.fighters[0]
	if fighter.state != Fighter.State.FREE or fighter.weapon.def == WEAPONS[index]:
		return
	fighter.weapon = WeaponInstance.new(WEAPONS[index])
	_dress(0, actors[0].look)
