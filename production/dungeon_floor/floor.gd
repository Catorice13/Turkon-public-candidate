extends "../whitebox_room/room.gd"
## 整层地牢试玩入口：过场里生成、搭建并预热一层，走到首领，打完进下一层。
## 角色、敌人、镜头和界面沿用白盒房，这里只换场地、界面和日志。
## 启动参数（写在 -- 之后），另外支持白盒房的 duo、weapon=corn、items、cold：
##   seed=N       第一层用这个种子。日志里记着每一层的种子，填进来就是同一张图
##   demo         两名自动玩家直奔首领；demo=tour 走遍全图，demo=secret 还会砸开暗门；crew=N 改人数

const Dungeon = preload("res://floors/dungeon_session.gd")
const World = preload("res://floors/floor_world.gd")
const Blueprint = preload("res://floors/floor_blueprint.gd")
const Plan = preload("res://floors/floor_plan.gd")
const Scenery = preload("res://floors/scenery.gd")
const FloorPilot = preload("pilot.gd")
const FloorHud = preload("view/floor_hud.gd")
const FloorLog = preload("floor_log.gd")
const Curtain = preload("view/curtain.gd")
const Marks = preload("view/marks.gd")
const Gifts = preload("gifts.gd")
const RULES = preload("res://floors/rules_default.tres")
const FloorTheme = preload("res://floors/data/floor_theme.gd")
const THEME = preload("theme/morning.tres")

## 换主题的入口在 _make_parts 里换掉它，再按需要覆盖“换层”一节开头的几个小函数。
var theme: FloorTheme = THEME
var dungeon: Dungeon
var world: World
var scenery: Scenery
var crossing := Crossing.new()
var curtain := Curtain.new()
var warm: WarmUp
var floor_seed := 0


func _make_parts() -> void:
	dungeon = Dungeon.new()
	session = dungeon
	hud = FloorHud.new()
	hud.dungeon = dungeon
	hud.map.session = dungeon
	play_log = FloorLog.new()


func _build_place() -> void:
	curtain.shut()
	add_child(curtain)
	crossing.curtain = curtain
	add_child(crossing)
	warm = WarmUp.new(self)


func _demo(options: PackedStringArray) -> bool:
	return Array(options).any(func(word: String) -> bool: return word.begins_with("demo"))


func _crew(options: PackedStringArray) -> int:
	for option in options:
		if option.begins_with("crew="):
			return clampi(int(option.trim_prefix("crew=")), 1, 4)
	return super._crew(options)


func _make_pilots(count: int) -> Array[Pilot]:
	var style := FloorPilot.Style.RUSH
	for option in _options():
		if option == "demo=tour":
			style = FloorPilot.Style.TOUR
		elif option == "demo=secret":
			style = FloorPilot.Style.SECRET
	var out: Array[Pilot] = []
	for i in count:
		out.append(FloorPilot.new(style, out[0] if i > 0 else null))
	return out


func _begin(options: PackedStringArray) -> void:
	var first := randi()
	for option in options:
		if option.begins_with("seed="):
			first = int(option.trim_prefix("seed="))
	if live:
		add_child(play_log)
		play_log.open(self, options, first)
	change_floor(first)


# --- 换层 ---------------------------------------------------------------

func _title() -> String:
	return "第 %d 层" % (dungeon.depth + 1)


## 画图纸的办法，在别的线程里执行。
func _draft(seed_value: int) -> Callable:
	return Blueprint.draft.bind(RULES, theme, seed_value)


func _make_world() -> World:
	return World.new()


func _make_scenery() -> Scenery:
	return theme.scenery.new()


## 碰撞和外观搭好以后、人进场以前还要做的事。
func _fit_jobs() -> Array[Array]:
	return []


## 预热的架子摆在哪里。
func _warm_spot() -> Vector3:
	return dungeon.start_points[0]


## 预热之后、揭幕之前还要做的事，跳过预热时也做。
func _last_jobs() -> Array[Array]:
	return []


## 播过场，期间放掉旧的一层，生成、搭好并预热新的一层，全部备好才揭开。用 await 可以等到能玩。
func change_floor(seed_value: int) -> void:
	floor_seed = seed_value
	curtain.title = _title()
	play_log.pause()
	var jobs: Array[Array] = [["收起旧的一层", _put_away]]
	if scenery != null:
		jobs.append(Crossing.release("拆外观", scenery))
	if world != null:
		jobs.append(Crossing.release("拆碰撞", world))
	jobs.append(Crossing.in_background("画图纸", _draft(seed_value), _build))
	await crossing.run(jobs, _unveil)
	if live:
		play_log.crossing(crossing.report, warm.times)
		play_log.floor_ready(dungeon.depth, world.plan)
		play_log.begin()


func _put_away() -> void:
	# 幕布后面没有东西可看，先不画三维画面，把时间让给动画和准备工作。
	get_viewport().disable_3d = true
	dungeon.leave()
	for foe: Variant in foe_views.keys():
		_drop(foe)
	effects.present(DT)
	effects.rest()
	scenery = null
	world = null


func _build(sheet: Blueprint) -> Array[Array]:
	world = _make_world()
	dungeon.add_child(world)
	scenery = _make_scenery()
	add_child(scenery)
	var jobs := world.jobs(sheet)
	jobs.append_array(scenery.jobs(world))
	jobs.append_array(_fit_jobs())
	jobs.append(["进场", _enter])
	jobs.append(["收集预热清单", _warm_jobs])
	return jobs


func _enter() -> void:
	dungeon.enter(world)
	_dummy_wait = 0
	for actor in actors:
		actor.snap()
	camera.snap()
	camera.advance(DT)
	scenery.cull(camera, camera.height)


func _warm_sources() -> Array:
	return [WEAPONS, Items.ALL, EARLY_ITEMS, theme]


## 主题、武器、道具的数据里提到的一切，加上刚搭好的场景里每种材质，都先画一遍。以前画过的不再重复。
func _warm_jobs() -> Array[Array]:
	get_viewport().disable_3d = false
	var jobs: Array[Array] = []
	if not "cold" in _options():
		# 场景先全部藏起来，光线、角色、敌人、墙地一样一样出现，免得第一帧要编译所有东西。
		for piece in scenery.pieces:
			piece.visible = false
		var exhibits := warm.gather(_warm_sources())
		exhibits.append_array(warm.from_scene(scenery))
		for exhibit in scenery.exhibits():
			if warm.once(exhibit[0]):
				exhibits.append(exhibit)
		jobs.append(["光线和天空", func() -> int: return Crossing.NEXT_FRAME])
		jobs.append_array(warm.jobs(self, _warm_spot(), exhibits, warm.finish))
	jobs.append_array(_last_jobs())
	if jobs.is_empty():
		return jobs
	jobs.append(["开场画面", func() -> int:
		scenery.cull(camera, camera.height)
		return Crossing.NEXT_FRAME])
	return jobs


## 揭开之前的最后一步：把画面摆成刚进来的样子。
func _unveil() -> void:
	for seat in devices.seats:
		seat.tapped.clear()
	camera.fighting = false
	camera.mix = 0.0
	camera.snap()
	camera.advance(DT)
	for actor in actors:
		actor.snap()
		actor.present(DT, camera.global_basis.z)
	_present_place()
	hud.floor_line = "第 %d 层 · 种子 %d" % [dungeon.depth, floor_seed]
	hud.say("第 %d 层" % dungeon.depth)
	hud.present(DT)


# --- 每步 ---------------------------------------------------------------

func advance() -> void:
	if crossing.busy:
		return
	super.advance()
	if dungeon.left:
		change_floor(Blueprint.next_seed(floor_seed))


func _after_rules() -> void:
	var used: Array[Dictionary] = dungeon.battle.events.filter(func(e: Dictionary) -> bool: return e.kind == &"spot_used")
	for e in used:
		_say(Gifts.give(dungeon, e.spot))


func _present_place() -> void:
	scenery.present(dungeon, DT)
	scenery.cull(camera, camera.height)


func _dummy_at() -> Vector3:
	return world.dummy_at


func _react() -> void:
	super._react()
	for e in dungeon.battle.events:
		match e.kind:
			&"room_entered":
				var kind := world.plan.rooms[e.room].kind
				if kind != Plan.Kind.FIGHT:
					hud.say(Marks.NAMES[kind])
			&"secret_found":
				hud.say("墙后面有路！")
				camera.shake(0.10)
			&"one_way_passed":
				hud.say("过了单向门")
			&"exit_open":
				hud.say("下一层的入口打开了")


func _unhandled_input(event: InputEvent) -> void:
	if crossing.busy:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_M:
				hud.map.large = not hud.map.large
			KEY_N:
				_say("跳到下一层")
				change_floor(Blueprint.next_seed(floor_seed))
				return
	super._unhandled_input(event)
