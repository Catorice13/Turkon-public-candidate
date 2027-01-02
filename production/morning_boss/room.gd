extends "../whitebox_room/room.gd"
## 早市的首领房「镜水臼」：和白盒首领战同一套规则、镜头、界面和特效，只换场地、外观和日志。
## 启动参数（写在 -- 之后）：
##   foe=qingtuan   从一阶段打（默认）；foe=qingtuan2 直接二阶段
##   duo、weapon=corn、cold、seed=N 等和白盒房一样

const BossStage = preload("stage.gd")
const Place = preload("view/place.gd")
const BossLog = preload("boss_log.gd")
const BossPilot = preload("pilot.gd")
const Shared = preload("../whitebox_room/view/pond.gd")
const Mirror = preload("../morning_room/view/mirror.gd")
const Terrain = preload("res://combat/terrain.gd")
const Arena = preload("arena.gd")
const Opening = preload("view/opening.gd")
const Ward = preload("ward.gd")
const SkipHint = preload("view/skip_hint.gd")
const Deck = preload("../music/deck.gd")
const Score = preload("music.gd")
const Foley = preload("../room_props/foley.gd")
const FoeState = preload("res://combat/foe.gd").State
const Phase = preload("res://rooms/battle_room.gd").Phase

## 按一下音量键变多少分贝，和能调到的范围。
const LOUDER := 2.0
const LOUDNESS := Vector2(-31.0, 3.0)
const MUSIC_HELP := "\n音乐：- 小声 · = 大声 · M 关掉或打开"

var place: Place
var opening := Opening.new()
var hint := SkipHint.new()
## 近景时飘过玩家身上的晨雾，每人一团。
var _mists: Array[MeshInstance3D] = []
## 每名玩家脚下的石面比水面高多少，走上走下时慢慢变。
var _raised: Array[float] = []
var deck: Deck
var score: Score
## 玩家的挥击、命中、闪避和踩水声，和早市样板房用同一套。
var _foley := Foley.new()
var _stood := {}


func _make_parts() -> void:
	super._make_parts()
	play_log.free()
	play_log = BossLog.new()


func _build_place() -> void:
	var duel := "qingtuan"
	for option in _options():
		if option.begins_with("foe="):
			duel = option.trim_prefix("foe=")
	BossStage.new().build(session, duel)
	place = Place.new()
	add_child(place)
	place.setup()
	if duel == "qingtuan":
		place.seat_boss(BossStage.DUELS[duel], session.battle)
	# 整片场地都是镜面水。离开场景时 pond.gd 自己注销。
	var mere := Shared.Body.new(place.pond)
	# 也是能走的浅水，规则和画面问的是同一份范围。
	mere.covers = Terrain.lay(place.pond, Terrain.SHALLOWS, func(at: Vector3) -> float: return -BossStage.shore(Vector2(at.x, at.z))).covers
	mere.tint = Color("27505c")
	mere.whole = true
	mere.ripple = place.pond.splash
	mere.hush = place.pond.hush
	mere.dress = place.pond.dress
	mere.mirror = place.weather.mirror
	Shared.add(mere)
	for slot in devices.MAX_SLOTS:
		_mists.append(place.puff(slot))


func _make_pilots(count: int) -> Array[Pilot]:
	var out: Array[Pilot] = []
	for i in count:
		out.append(BossPilot.new())
	return out


func _begin(options: PackedStringArray) -> void:
	hud.add_sibling(hint)
	hud.help += MUSIC_HELP
	# 伤害数字是给玩家看的，不进倒影。
	for label: Label3D in effects.find_children("*", "Label3D", true, false):
		label.layers = Mirror.REAL
	if not live:
		return
	deck = Deck.new()
	add_child(deck)
	deck.setup(Score.FILES)
	score = Score.new(deck)
	_foley.setup(self, true)
	_foley.actors = actors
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


## 开打前要给显卡先看一遍的东西：武器、敌人、弹丸，还有这间房自己的水和石头。
func exhibits(warm: WarmUp) -> Array[Array]:
	var sources: Array = [WEAPONS, Items.ALL, EARLY_ITEMS, Items.DUMMY]
	for battle_room in session.rooms:
		sources.append(battle_room.waves)
	var out := warm.gather(sources)
	out.append_array(warm.from_scene(place))
	return out


## 演出时谁也不能动，只看有没有人按着攻击要跳过。
func _let_through(frames: Array) -> Array:
	var before: Array = arena().wards.values()
	arena().guard(session.battle)
	var after: Array = arena().wards.values()
	# 重来以后旧的那几个已经没了，不能写类型。
	for old: Variant in before:
		if is_instance_valid(old) and not old in after:
			_drop(old)
	for ward: Ward in after:
		if not foe_views.has(ward):
			foe_views[ward] = Unseen.new()
			add_child(foe_views[ward])
	return arena().still(frames)


## 护盾有自己的画面，敌人那一份画面留空。
class Unseen:
	extends Node3D
	func present(_delta: float) -> void:
		pass


func _after_rules() -> void:
	for ward: Ward in arena().wards.values():
		ward.clear_out()


func arena() -> Arena:
	return session.rooms[0]


# --- 声音 ---------------------------------------------------------------

## 战斗到了哪一步，给音乐看。写法见 music.gd 的 step。
func moment() -> Array:
	if session.wiped_ticks >= 0:
		return [&"lost", 0.0]
	match arena().phase:
		Phase.IDLE:
			return [&"near", 0.0]
		Phase.CLEARED:
			return [&"won", 0.0]
	if arena().holding():
		return [&"wake", (arena().landing() - arena().clock) * DT]
	for foe in session.battle.foes:
		if foe.def.rank != foe.def.Rank.BOSS or not foe.vitals.leads(foe):
			continue
		if foe.state == FoeState.CHANGING:
			return [&"change", foe.state_ticks * DT]
		if foe.leaving or foe.state == FoeState.ENTER:
			return [&"wait", 0.0]
		return [&"first" if foe.def.next_phase != null else &"second", foe.hp / foe.def.max_hp]
	# 首领已经倒下，不等清场就收尾，最后一击才踩得上。
	return [&"won" if arena().wave >= arena().waves.size() else &"wait", 0.0]


func _present_sound() -> void:
	if deck == null:
		return
	var now := moment()
	score.step(now[0], now[1])
	deck.advance(DT)
	if score.news != "":
		play_log.line("♪ %s（%s）" % [score.news, score.label()])
		score.news = ""
	_foley.frame(session.battle)
	for fighter in session.battle.living():
		var here := fighter.global_position
		_foley.foot(here, here.distance_to(_stood.get(fighter.slot, here)), fighter.slot, "")
		_stood[fighter.slot] = here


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
			deck.volume = clampf(deck.volume + (LOUDER if event.physical_keycode == KEY_EQUAL else -LOUDER), LOUDNESS.x, LOUDNESS.y)
			_say("音乐 %+d 分贝" % roundi(deck.volume))


func _frame() -> void:
	super()
	opening.direct(arena(), camera, hud)


func _react() -> void:
	super()
	if session.battle.events.any(func(e: Dictionary) -> bool: return e.kind == &"restarted"):
		_foley.reset()
		_stood.clear()
	# 界面淡着的时候说了也看不见，等它砸到水面、玩家能动了再说。
	if arena().clock == 0:
		hud.say("")
	elif arena().clock >= 0 and arena().clock == arena().marks().x:
		camera.shake(0.07)
	elif arena().clock >= 0 and arena().clock == arena().landing():
		camera.shake(0.17)
		hud.say("开战")


## 近景里把玩家藏进雾里。只动画面，规则里他们一直站在原地。
func _hide_actors() -> void:
	var gone := opening.hidden(arena())
	var thick := opening.mist(arena())
	for slot in _mists.size():
		var here := thick > 0.0 and slot < actors.size() and Opening.blocks(arena(), session.battle.fighters[slot].global_position)
		_mists[slot].visible = here
		if here:
			_mists[slot].global_transform = Transform3D(camera.global_basis, session.battle.fighters[slot].global_position + Vector3.UP * 0.75 + camera.global_basis.z * 2.0)
			_mists[slot].set_instance_shader_parameter("amount", thick)
	for slot in actors.size():
		actors[slot].visible = not (gone and Opening.blocks(arena(), session.battle.fighters[slot].global_position))


func _present_place() -> void:
	_hide_actors()
	_raised.resize(actors.size())
	for slot in actors.size():
		_raised[slot] = move_toward(_raised[slot], BossStage.footing(session.battle.fighters[slot].global_position), DT * 1.6)
		actors[slot].position.y += _raised[slot]
	place.present(session, foe_views, camera, camera.mix, DT)
	hint.present(arena(), DT)
	_present_sound()


## 这里不摆木桩。
func _keep_dummy() -> void:
	pass


func _dummy_at() -> Vector3:
	return BossStage.EXIT + Vector3(-2.6, 0, 0)
