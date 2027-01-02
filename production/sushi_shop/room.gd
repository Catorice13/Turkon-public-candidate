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
const Deck = preload("../music/deck.gd")
const Score = preload("music.gd")
const Phase = preload("res://rooms/battle_room.gd").Phase
const SUSHI := BossStage.SUSHI

var place: BossPlace
var opening := Opening.new()
var hint := SkipHint.new()
var mark := EdgeMark.new()
## 玩家的声音，和寿司、店里的声音。
var foley := Foley.new()
var sound := Sound.new()
## 音乐，走自己的总线。不出声或跑检查时是空的。
var deck: Deck
var score: Score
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
	if not silent:
		deck = Deck.new()
		add_child(deck)
		deck.setup(Score.FILES)
		score = Score.new(deck)
		hud.help += "\n音乐：- 小声 · = 大声 · M 关掉或打开"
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
	var sources: Array = [WEAPONS, Items.ALL, EARLY_ITEMS, Items.DUMMY]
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
	_play_music()


# --- 音乐 ---------------------------------------------------------------

## 战斗到了哪一步，给音乐看。写法见 music.gd 的 step。
func moment() -> Dictionary:
	if session.wiped_ticks >= 0:
		return {"where": &"lost"}
	match arena().phase:
		Phase.IDLE:
			return {"where": &"shop"}
		Phase.CLEARED:
			return {"where": &"won"}
	if arena().holding():
		return {"where": &"intro", "clock": arena().clock, "brief": arena().play == arena().Play.BRIEF}
	var party: RefCounted = session.battle.encounter
	# 最后一只已经倒下，不等清场就收尾，最后一击才踩得上。
	if party == null:
		return {"where": &"won" if arena().wave >= arena().waves.size() and session.battle.foes.is_empty() else &"wait"}
	if party.beaten.size() >= party.total:
		return {"where": &"won"}
	if party.stage.size() == 1 and party.stage[0].enraged:
		var last: Node3D = party.stage[0]
		return {"where": &"rage", "who": _player_of(last.def.look), "ultimate": last.run != null and last.state == last.State.ATTACK and (last.run.def == last.def.ultimate or last._finale(last.run.def))}
	return {"where": &"fight", "down": party.beaten.map(_player_of)}


## 谁管哪件乐器：&"mango_sushi" → &"mango"。
func _player_of(look: StringName) -> StringName:
	return StringName(String(look).trim_suffix("_sushi"))


func _play_music() -> void:
	if deck == null:
		return
	score.step(moment(), session.battle.events)
	deck.advance(DT)
	if score.news != "":
		play_log.line("♪ %s（%s）" % [score.news, score.label()])
		score.news = ""


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if deck == null or not (event is InputEventKey and event.pressed):
		return
	match event.physical_keycode:
		KEY_F4:
			if not event.echo:
				play_log.line("♪ %s" % score.label())
		KEY_M:
			if not event.echo:
				deck.muted = not deck.muted
				hud.say("音乐 关" if deck.muted else "音乐 开")
		KEY_MINUS, KEY_EQUAL:
			deck.volume = clampf(deck.volume + (2.0 if event.physical_keycode == KEY_EQUAL else -2.0), -31.0, 3.0)
			hud.say("音乐 %+d 分贝" % roundi(deck.volume))


## 这里不摆木桩。
func _keep_dummy() -> void:
	pass


func _dummy_at() -> Vector3:
	return Vector3(-3.0, 0, -9.0)
