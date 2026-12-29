extends Node
## Host assembly. One live world at a time; never start another Godot process to change rooms.
enum Phase { LOADING, HALL, PACK, PLAY, PAUSE, CONFIRM }
const Hall = preload("res://hall/hall.gd")
const HALL_SCENE = preload("res://hall/hall.tscn")
const PEARL := "res://_journey_local/pearl/pearl.tscn"
const Bento = preload("res://journey/departure.gd")
const Display = preload("res://journey/display.gd")
const Crossing = preload("res://crossing/crossing.gd")
const Curtain = preload("../dungeon_floor/view/curtain.gd")
const Floor = preload("floor.gd")
const Menu = preload("menu.gd")

var phase := Phase.LOADING
var hall: Hall
var floor_scene: Floor
var bento: Bento
var memory_path := "user://journey_bento.cfg"
var display: Display
var display_path := "user://journey_display.cfg"
var seed_override := -1
var _cover := Curtain.new()
var _transition := Crossing.new()
var _menu := Menu.new()
var _avatar: PackedScene


func _ready() -> void:
	display = Display.new(display_path)
	display.apply()
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		get_viewport().msaa_3d = Viewport.MSAA_4X
	bento = Bento.new(Floor.WEAPONS, Floor.MALL_ITEMS, Floor.Sauces.ALL, memory_path)
	var overlay := CanvasLayer.new()
	overlay.layer = 30
	add_child(overlay)
	overlay.add_child(_menu)
	_menu.chosen.connect(_choose)
	_menu.close_requested.connect(_dismiss)
	add_child(_cover)
	add_child(_transition)
	_transition.curtain = _cover
	_cover.shut()
	if not ResourceLoader.exists(PEARL) or not ResourceLoader.exists(Floor.SILVER):
		push_error("缺少本机角色组件，请先运行 production/journey/prepare.ps1")
		get_tree().quit(2)
		return
	_home()


func _home() -> void:
	phase = Phase.LOADING
	_cover.title = "灶间大厅"
	_cover.words = ""
	var jobs: Array[Array] = [["收卷", _release_floor], ["展开画厅", _build_hall]]
	await _transition.run(jobs)
	while not _cover.opened():
		await get_tree().process_frame
	hall.process_mode = PROCESS_MODE_INHERIT
	phase = Phase.HALL


func _release_floor() -> void:
	_menu.dismiss()
	if floor_scene:
		floor_scene.free()
		floor_scene = null


func _build_hall() -> void:
	if not _avatar:
		_avatar = load(PEARL)
	hall = HALL_SCENE.instantiate()
	hall.avatar = _avatar
	hall.prepare_requested.connect(_invite)
	hall.process_mode = PROCESS_MODE_DISABLED
	add_child(hall)


func _invite() -> void:
	if phase != Phase.HALL:
		return
	phase = Phase.PACK
	hall.process_mode = PROCESS_MODE_DISABLED
	hall.prompt.hide()
	hall.caption.hide()
	bento.begin()
	_menu.invite(bento)


func _depart() -> void:
	if not bento.valid():
		return
	phase = Phase.LOADING
	_cover.title = "第 1 层"
	_cover.words = "共同入画"
	_cover.close()
	while not _cover.closed():
		await get_tree().process_frame
	var pick := bento.submit()
	_menu.dismiss()
	hall.free()
	hall = null
	floor_scene = Floor.new()
	floor_scene.configure(pick, bento.pools, seed_override if seed_override >= 0 else randi())
	floor_scene.session.on_wipe = _return_home
	floor_scene.curtain.words = _cover.words
	add_child(floor_scene)
	if not floor_scene.escort:
		bento.cancel()
		_home()
		return
	# The floor's own curtain is already closed. It owns draft, warm-up and reveal.
	_cover.open()
	while floor_scene.crossing.busy or not floor_scene.curtain.opened():
		await get_tree().process_frame
	floor_scene.curtain.words = "下一屉还在蒸…"
	bento.arrived()
	phase = Phase.PLAY


func _return_home() -> void:
	if phase not in [Phase.PLAY, Phase.CONFIRM]:
		return
	floor_scene.process_mode = PROCESS_MODE_DISABLED
	_home()


func _pause() -> void:
	if phase != Phase.PLAY or floor_scene.movie or floor_scene.crossing.busy \
			or not floor_scene.curtain.opened() or floor_scene.stops.outward.turning:
		return
	phase = Phase.PAUSE
	floor_scene.process_mode = PROCESS_MODE_DISABLED
	_menu.pause_menu(display, floor_scene.activity != null and floor_scene.activity.can_leave())


func _dismiss() -> void:
	_menu.dismiss()
	match phase:
		Phase.PACK:
			bento.cancel()
			hall.process_mode = PROCESS_MODE_INHERIT
			phase = Phase.HALL
		Phase.PAUSE, Phase.CONFIRM:
			floor_scene.devices.release_actions()
			floor_scene.process_mode = PROCESS_MODE_INHERIT
			phase = Phase.PLAY


func _choose(index: int) -> void:
	match phase:
		Phase.PACK:
			_depart()
		Phase.PAUSE:
			if index == 0:
				_dismiss()
			elif index == 3 and _menu.buttons.size() == 5:
				_dismiss()
				floor_scene.leave_event()
			else:
				phase = Phase.CONFIRM
				_menu.confirm_abandon()
		Phase.CONFIRM:
			if index == 0:
				_dismiss()
			else:
				_return_home()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and phase == Phase.PLAY:
		_pause()


func _input(event: InputEvent) -> void:
	if phase == Phase.LOADING:
		get_viewport().set_input_as_handled()
	elif phase in [Phase.PACK, Phase.PAUSE, Phase.CONFIRM]:
		get_viewport().set_input_as_handled()
		_menu.handle(event)
	elif phase == Phase.PLAY and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_pause()
