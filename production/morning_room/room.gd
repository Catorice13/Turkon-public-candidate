extends "../dungeon_floor/floor.gd"
## 早市样板房入口：休息处、石桥、战斗房、石埠尽头的倒影翻转。
## 规则、角色、镜头、界面、过场和预热都沿用整层地牢，这里只换图纸、外观和单向门的做法。
## 启动参数（写在 -- 之后），另外支持 duo、demo、crew=N、weapon=corn、items、cold、seed=N：
##   to=2         翻到第二块目的地
##   floor        不玩样板房，改玩一整层随机地牢，只是换成早市的新外观

const SamplePlan = preload("sample_plan.gd")
const SampleWorld = preload("sample_world.gd")
const SampleSession = preload("session.gd")
const SampleQuay = preload("view/sample_quay.gd")
const SamplePilot = preload("pilot.gd")
const SampleHud = preload("view/hud.gd")
const SampleLog = preload("sample_log.gd")
const Flip = preload("view/flip.gd")
const Mirror = preload("view/mirror.gd")
const MORNING = preload("theme/morning.tres")

## 整层模式，见上面的 floor。
var whole := false
## 目的地是第几块，从 0 数。
var place := 0
var flip: Flip


func _make_parts() -> void:
	theme = MORNING
	whole = "floor" in OS.get_cmdline_user_args()
	for option in OS.get_cmdline_user_args():
		if option.begins_with("to="):
			place = clampi(int(option.trim_prefix("to=")) - 1, 0, SamplePlan.PLACES.size() - 1)
	dungeon = Dungeon.new() if whole else SampleSession.new()
	session = dungeon
	hud = SampleHud.new()
	hud.dungeon = dungeon
	hud.map.session = dungeon
	play_log = SampleLog.new()


func _make_pilots(count: int) -> Array[Pilot]:
	if whole:
		return super._make_pilots(count)
	var out: Array[Pilot] = []
	for i in count:
		out.append(SamplePilot.new(FloorPilot.Style.RUSH, out[0] if i > 0 else null))
	return out


# --- 换场地 -------------------------------------------------------------

func _title() -> String:
	return theme.label


func _draft(seed_value: int) -> Callable:
	return super._draft(seed_value) if whole else SamplePlan.draft.bind(theme, SamplePlan.PLACES[place], seed_value)


func _make_world() -> World:
	if whole:
		return super._make_world()
	var made := SampleWorld.new()
	made.melee_contact.connect(SampleQuay.BreakView.contact.bind(effects,camera))
	return made


func _make_scenery() -> Scenery:
	if whole:
		return super._make_scenery()
	var made := SampleQuay.new()
	made._breaks._foley.actors = actors
	return made


func _fit_jobs() -> Array[Array]:
	var jobs: Array[Array] = [["伤害数字不进倒影", func() -> void:
		for label: Label3D in effects.find_children("*", "Label3D", true, false):
			label.layers = Mirror.REAL]]
	if not whole:
		jobs.append(["倒影翻转", _prepare_flip])
	return jobs


func _put_away() -> void:
	super._put_away()
	flip = null


func _prepare_flip() -> void:
	flip = Flip.new()
	flip.name = "Flip"
	scenery.add_child(flip)
	flip.setup(scenery.weather)
	flip.landed = _arrive
	_aim_flip()


func _arrive(spots: Array[Vector3]) -> void:
	dungeon.arrive(spots)
	for actor in actors:
		actor.snap()
		actor.present(DT, camera.global_basis.z)


## 目的地就是一组节点加一个落脚点，换成别的主题也一样接。
func _aim_flip() -> void:
	var plan := world.plan
	var from: Array[Node3D] = []
	var to: Array[Node3D] = [scenery.pieces[plan.one_way().b]]
	for i in scenery.pieces.size():
		if i >= plan.rooms.size() or plan.rooms[i].plot == 0:
			from.append(scenery.pieces[i])
	flip.aim(from, to, world.pool_at(), world.landing())


func _unveil() -> void:
	super._unveil()
	hud.floor_line = "第 %d 层 · 种子 %d" % [dungeon.depth, floor_seed] if whole else "目的地 %d / %d" % [place + 1, SamplePlan.PLACES.size()]
	hud.say(theme.label)
	hud.present(DT)


# --- 每步 ---------------------------------------------------------------

func _present_place() -> void:
	# 翻转途中不收按键：人数不能变，按下的招式也不该攒到落地才放。
	devices.set_process_unhandled_input(whole or not dungeon.turning)
	scenery.present(dungeon, DT)
	if flip != null:
		flip.advance(DT, dungeon.battle.fighters, camera)
		flip.widen(camera)
	scenery.cull(camera, camera.size)
	if flip != null:
		flip.pose()


func _react() -> void:
	super._react()
	if whole:
		return
	for e in dungeon.battle.events:
		match e.kind:
			&"flip":
				flip.start(dungeon.battle.fighters)
				camera.shake(0.08)
			&"one_way_passed":
				# 翻转本身已经说明过了门，标题留给到了哪里。
				hud.say(Marks.NAMES[world.plan.rooms[world.plan.one_way().b].kind])
			&"restarted":
				_aim_flip()


func _unhandled_input(event: InputEvent) -> void:
	if not whole and not crossing.busy and event is InputEventKey and event.pressed and not event.echo:
		if dungeon.turning and event.physical_keycode in [KEY_R, KEY_N, KEY_F2]:
			return
		if event.physical_keycode == KEY_N:
			place = (place + 1) % SamplePlan.PLACES.size()
			_say("换一个目的地")
			change_floor(floor_seed)
			return
	super._unhandled_input(event)
