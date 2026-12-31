extends "../whitebox_room/room.gd"
## 泗寿司的首领房「回转台」：和白盒对练房同一套规则、镜头、界面和特效，换成整间店面，
## 多了进店、开场演出、跟着战斗变的灯和展示柜，以及全套音效。
## 启动参数（写在 -- 之后）：
##   duo、weapon=corn、cold、seed=N、order=mango,roe、last=eel、ult 和白盒房一样；cut 不演开场；mute 不出声

const BossStage = preload("stage.gd")
const BossPlace = preload("view/boss_place.gd")
const BossArena = preload("boss_arena.gd")
const BossLog = preload("boss_log.gd")
const BossPilot = preload("pilot.gd")
const Opening = preload("view/opening.gd")
const SkipHint = preload("view/skip_hint.gd")
const EdgeMark = preload("view/edge_mark.gd")
const Foley = preload("../room_props/foley.gd")
const Sound = preload("sound.gd")
const SUSHI := BossStage.SUSHI

var place: BossPlace
var opening := Opening.new()
var hint := SkipHint.new()
var mark := EdgeMark.new()
## 玩家的声音，和寿司、店里的声音。
var foley := Foley.new()
var sound := Sound.new()
var _stood := {}


func _make_parts() -> void:
	super._make_parts()
	play_log.free()
	play_log = BossLog.new()


func _build_place() -> void:
	var stage := BossStage.new()
	stage.options = _options()
	stage.build(session)
	place = BossPlace.new()
	room_view = place
	add_child(place)
	place.setup(session, stage)


func _make_pilots(count: int) -> Array[Pilot]:
	var out: Array[Pilot] = []
	for i in count:
		out.append(BossPilot.new())
	return out


func _begin(options: PackedStringArray) -> void:
	# “只在倒影里看得见”的顶灯不给玩家的镜头看，挡住人的地方才会变淡。
	camera.cull_mask &= ~BossPlace.BossShop.MIRROR_LAYER
	place.fx = sushi.fx
	opening.setup(place, sushi, SUSHI.roster)
	hud.add_sibling(hint)
	hud.add_sibling(mark)
	var silent := "mute" in options
	if not silent:
		foley.setup(self, false)
		foley.actors = actors
	sound.setup(self, session, place, opening, foley, silent)
	if not live:
		return
	add_child(play_log)
	play_log.open(self, options, session.battle.rng.seed)
	if not "cold" in options:
		set_physics_process(false)
		camera.advance(DT)
		_present_place()
		var crossing := Crossing.new()
		crossing.least_seconds = 0.0
		crossing.curtain = Cover.new()
		add_child(crossing)
		crossing.add_child(crossing.curtain)
		var warm := WarmUp.new(self)
		await crossing.run(warm.jobs(self, session.battle.fighters[0].global_position, exhibits(warm), warm.finish))
		play_log.crossing(crossing.report, warm.times)
		crossing.queue_free()
		set_physics_process(true)
	play_log.begin()


## 开打前要给显卡先看一遍的东西：武器、敌人、飞行物，还有这间店自己的玻璃、水和鱼。
func exhibits(warm: WarmUp) -> Array[Array]:
	var sources: Array = [WEAPONS, Items.ALL, Items.DUMMY]
	for battle_room in session.rooms:
		sources.append(battle_room.waves)
	var out := warm.gather(sources)
	out.append_array(warm.from_scene(place))
	return out


func arena() -> BossArena:
	return session.rooms[0]


## 演出时谁也不能动，只看有没有人按着攻击要跳过。
func _let_through(frames: Array) -> Array:
	return arena().still(frames)


func _after_rules() -> void:
	opening.hand_over(arena())


## 绕场时正要出手、或下一个出手的那只。别的时候是空的。
func rider() -> Node3D:
	var party: RefCounted = session.battle.encounter
	if party == null or party.part != party.Part.RIDE or party._riders.is_empty():
		return null
	if party.turn != null and party.turn.alive():
		return party.turn
	var line: Array = party._riders.keys()
	return line[party._thrower % line.size()]


func _frame() -> void:
	super()
	opening.direct(arena(), camera, hud)
	camera.guests.clear()
	# 有人倒地时镜头要顾着去救的人，不去迁就传送带。
	var who := rider()
	if who != null and session.battle.fighters.all(func(f: Fighter) -> bool: return f.alive()):
		camera.guests.append(_release_spot(who))


## 它出手那一刻会转到哪里。镜头朝那里去，出手时才赶得上；已经出手的就看它现在在哪。
func _release_spot(who: Node3D) -> Vector3:
	var party: RefCounted = session.battle.encounter
	var left := 40
	if party.turn == who and who.run != null:
		left = maxi(who.run.def.first_open() - who.run.clock, 0)
	var at: Vector3 = party.belt_at(party._riders[who][0] + party.def.belt_speed * left / 60.0)
	return Vector3(at.x, 0, at.z)


func _react() -> void:
	super()
	var clock := arena().clock
	if session.battle.events.any(func(e: Dictionary) -> bool: return e.kind == &"restarted"):
		opening.rest(arena())
		foley.reset()
		_stood.clear()
	# 界面淡着的时候说了也看不见，等落地、玩家能动了再说。
	if clock == 0:
		hud.say("")
	elif clock >= 0 and clock == Opening.POSE[arena().play] + 2:
		camera.shake(0.05)
	elif clock >= 0 and clock == arena().landing():
		camera.shake(0.15)
		hud.say("开战")


func _present_place() -> void:
	opening.act(arena(), DT)
	super()
	hint.present(arena(), DT)
	var party: RefCounted = session.battle.encounter
	mark.present(rider() if party != null and party.turn != null else null, camera, DT)
	foley.frame(session.battle)
	for fighter in session.battle.living():
		var here := fighter.global_position
		foley.foot(here, here.distance_to(_stood.get(fighter.slot, here)), fighter.slot, "")
		_stood[fighter.slot] = here
	sound.frame(camera.shot_mix)


## 这里不摆木桩。
func _keep_dummy() -> void:
	pass


func _dummy_at() -> Vector3:
	return Vector3(-3.0, 0, -9.0)
