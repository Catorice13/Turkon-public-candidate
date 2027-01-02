extends RefCounted
## 泗寿司首领房的声音：四只的招式、餐罩、传送带、开场、店里的环境声。玩家自己的声音照旧归 room_props/foley.gd，
## 这里只借它的总线（同一间屋子的回声、同一个限幅），自己另管一组发声位，不去挤玩家的。
##
## 谁先响：3 破韧、掉料、爆火、打飞、对攻；2 抬手的提示；1 出手和落地；0 小颗粒。位子满了，后来的只能顶掉不比自己重要的。
## 抬手的提示在响时，零碎的声音和环境声自动让一让。提示的长度正好到出手那一步，招被打断它也立刻收住。
## 所有判断都按步数算，不看播放器，所以没有声卡时也照样能检查。声音本身由 production/audio/source/sushi_foley_r2.py 做，
## 主体都是实物录音。同一招连着响几声时只差一点点快慢，不拿音高排队，不然又成了一串提示音。

const Foley = preload("../room_props/foley.gd")
const Session = preload("res://rooms/floor_session.gd")
const Place = preload("view/boss_place.gd")
const Opening = preload("view/opening.gd")
const Actor = preload("../whitebox_room/view/foes/sushi.gd")
const View = preload("../whitebox_room/view/sushi_view.gd")
const BossStage = preload("stage.gd")
const Tile = preload("res://combat/foes/mango_slice.gd")
const Bomb = preload("res://combat/foes/juice_bomb.gd")
const BigRoe = preload("res://combat/foes/big_roe.gd")

const DIR := "../audio/exports/sushi"
const DT := 1.0 / 60.0
const VOICES := 10
## 同一种声音隔几步才能再响，同时最多几个。
const GAP := 3
const SAME := 2
## 开场那几下是排着来的，一声也不能少。
const SAME_OF := {"dome_open": 4, "lamp": 5, "roe_shot": 3}
const CATCH_GAP := 14
## 每米小几分贝、最多小多少，按轻重分。提示隔着整间店也要听得见。
const FAR := [Vector2(1.10, 20.0), Vector2(0.70, 13.0), Vector2(0.30, 6.0), Vector2(0.30, 6.0)]
## 整体再加减多少，按轻重分。
## 提示要压过战斗音乐的失真吉他，所以比别的高一截。
const LEVEL := [-5.0, -2.5, 3.5, 0.0]
## 提示在响、大动静在响时，各档让多少。
const YIELD_TELL := [-5.0, -1.0, 0.0, 0.0]
const YIELD_BIG := [-7.0, -4.0, -2.0, 0.0]
## 每一招抬手时放什么、从第几步放起。放完正好出手。
const TELLS := {
	&"slices": [["mango_slices_wind", 0]], &"ride_slices": [["mango_row_wind", 0]],
	&"guard": [["mango_guard_wind", 0]], &"encore": [["mango_encore_wind", 0]],
	&"string": [["roe_string_wind", 0]], &"ride_spray": [["roe_spray_wind", 0]],
	&"big_roe": [["roe_big_wind", 0]], &"shades": [["roe_shades_wind", 0]],
	&"charge": [["eel_charge_wind", 0]], &"charge_again": [["eel_again_wind", 0]],
	&"slam": [["eel_rise", 27], ["eel_fall_wind", 102]], &"dive": [["eel_fall_wind", 24]], &"ride_waves": [["eel_wave_wind", 0]],
	&"bombs": [["avocado_bombs_wind", 0]], &"bowl": [["avocado_bowl_wind", 0], ["avocado_ride_wind", 44]],
	&"duel": [["avocado_duel_wind", 45]], &"ride_pit": [["avocado_ride_wind", 0]],
}
const CASTS := {
	&"slices": "mango_slices", &"ride_slices": "mango_row", &"string": "roe_shot", &"big_roe": "roe_big", &"shades": "roe_star",
	&"charge": "eel_charge", &"ride_waves": "eel_wave", &"bombs": "avocado_lob", &"bowl": "avocado_bowl", &"ride_pit": "avocado_bowl",
}
## 打在身上时，每只多一层自己的材质，压得很低。
const FLESH := {&"mango_sushi": "mango_pop", &"roe_sushi": "roe_pop", &"eel_sushi": "eel_dab", &"avocado_sushi": "avocado_lob"}
const HELLO := {&"mango_sushi": "hello_mango", &"roe_sushi": "hello_roe", &"eel_sushi": "hello_eel", &"avocado_sushi": "hello_avocado"}
const BIG := ["broken", "topping", "rage", "thrown", "pose", "won", "avocado_duel", "avocado_core", "avocado_return", "avocado_parry", "roe_burst", "eel_surge", "eel_slam", "eel_crash"]
const SMALL := ["mango_pop", "mango_catch", "mango_turn", "roe_pop", "avocado_knock", "dome_hit", "twinkle", "hop", "land", "eel_brake", "eel_dab", "lamp", "crouch", "flap", "case"]
## 上餐铃：亮相前几步先轻轻摇起来，亮相那步重重一下接着摇，跃下之前余音已经退下去。
## 短开场和跳过时摇不完，跃下前几步一把捂住。
const BELL_LEAD := 20
const BELL_HUSH := 10
## 一直响着的底声。
const LOOPS := ["room_air_loop", "belt_loop", "tank_loop", "ride_loop", "roe_chase_loop", "eel_surf_loop", "fire_loop"]

class Voice:
	var player: AudioStreamPlayer2D
	var key := ""
	var rank := 0
	var at := Vector3.ZERO
	var db := 0.0
	var started := -1000
	var until := -1
	var foe: Node3D
	var run := 0
	## 原速的快慢；寿司的时钟现在走多快，冻伤时会慢一些；照原速还剩几步没放完。
	var pitch := 1.0
	var pace := 1.0
	var left := 0.0
	var fade := 0.0
	var closing := false

class Loop:
	var player: AudioStreamPlayer2D
	var goal := 0.0
	var gain := 0.0
	var speed := 1.0
	var at := Vector3.ZERO
	var level := 0.0
	## 现在实际多大，一点点挪到 level，进出战斗时不会一下子掉下去。
	var shown := 0.0

class Seen:
	var state := -1
	var covered := false
	var guarding := false
	var perched := false
	var run := 0
	var clock := -1.0

var bank := {}
var voices: Array[Voice] = []
var loops := {}
## 给检查和试听用：打开以后每响一声记一笔 {tick, key, take, db, speed, side, rank, at}。
var listening := false
var said: Array[Dictionary] = []
## 同样给试听用：每步每条底声 [tick, key, db, speed, side]。
var hums: Array[Array] = []

var _foley: Foley
var _session: Session
var _place: Place
var _opening: Opening
var _rng := RandomNumberGenerator.new()
var _tick := 0
var _last := {}
var _take := {}
var _later: Array[Array] = []
var _seen := {}
var _middle := Vector3.ZERO
var _yield: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _clock := -1


func setup(root: Node, session: Session, place: Place, opening: Opening, foley: Foley, silent := false) -> void:
	_session = session
	_place = place
	_opening = opening
	_foley = foley
	_rng.seed = 90417
	var dir := ProjectSettings.globalize_path((get_script() as Script).resource_path.get_base_dir().path_join(DIR))
	for file in DirAccess.get_files_at(dir):
		if not file.ends_with(".wav"):
			continue
		var stream := AudioStreamWAV.load_from_file(dir.path_join(file))
		if stream == null:
			continue
		var word := file.get_basename()
		var cut := word.rsplit("_", true, 1)
		var key: String = cut[0] if cut[1].is_valid_int() else word
		if key in LOOPS:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		if not bank.has(key):
			bank[key] = []
		bank[key].append(stream)
	var real := DisplayServer.get_name() != "headless" and not silent
	for i in VOICES:
		var voice := Voice.new()
		voice.player = _speaker(root) if real else null
		voices.append(voice)
	for key: String in LOOPS:
		var loop := Loop.new()
		loop.player = _speaker(root) if real else null
		if real and bank.has(key):
			loop.player.stream = bank[key][0]
		loops[key] = loop


func _speaker(root: Node) -> AudioStreamPlayer2D:
	var player := AudioStreamPlayer2D.new()
	player.max_distance = 100000.0
	player.attenuation = 0.0
	player.bus = _foley._bus
	root.add_child(player)
	return player


# --- 放一声 -------------------------------------------------------------

static func rank_of(key: String) -> int:
	if key.ends_with("_wind") or key == "eel_rise":
		return 3 if key == "rage_wind" else (1 if key == "avocado_fuse_wind" else 2)
	return 3 if key in BIG else (0 if key in SMALL else 1)


func play(key: String, at: Vector3, db := 0.0, speed := 1.0, foe: Node3D = null) -> bool:
	if not bank.has(key) or _tick - _last.get(key, -1000) < (CATCH_GAP if key in ["mango_catch", "mango_turn", "eel_brake"] else GAP):
		return false
	var rank := rank_of(key)
	var free: Voice
	var weakest: Voice
	var same := 0
	for voice in voices:
		if voice.until <= _tick:
			free = voice if free == null else free
			continue
		same += 1 if voice.key == key else 0
		if voice.rank <= rank and voice.rank < 3 and (weakest == null or voice.rank < weakest.rank or (voice.rank == weakest.rank and voice.started < weakest.started)):
			weakest = voice
	# 提示不互相顶：两只同时抬手，两个都要听得见。
	if free == null and weakest != null and not (weakest.rank == 2 and rank == 2):
		free = weakest
	if free == null or same >= SAME_OF.get(key, SAME):
		return false
	var takes: Array = bank[key]
	var index := _rng.randi_range(0, takes.size() - 1)
	if takes.size() > 1 and index == _take.get(key, -1):
		index = (index + 1) % takes.size()
	_take[key] = index
	_last[key] = _tick
	# 提示一点也不变调，长度才对得上；别的每次差一点点。
	var pitch := speed * (1.0 if rank == 2 else _rng.randf_range(0.97, 1.03))
	free.key = key
	free.rank = rank
	free.at = at
	free.db = db + LEVEL[rank]
	free.started = _tick
	free.pitch = pitch
	free.pace = foe.clock_pace() if rank == 2 and foe != null else 1.0
	free.left = takes[index].get_length() / pitch * 60.0
	free.until = _tick + ceili(free.left / free.pace)
	free.foe = foe
	free.run = foe.run.id if foe != null and foe.get("run") != null else 0
	free.fade = 0.0
	free.closing = false
	var side := _side(at)
	if free.player != null:
		free.player.stream = takes[index]
		free.player.pitch_scale = pitch * free.pace
		_mix(free)
		free.player.play()
	if rank == 3:
		_foley._emphasis_until = maxi(_foley._emphasis_until, _foley._tick + 6)
	if listening:
		said.append({"tick": _tick, "key": key, "take": index, "db": _loud(free), "speed": pitch * free.pace, "side": side, "rank": rank, "at": at, "voice": voices.find(free)})
	return true


func _side(at: Vector3) -> float:
	var off := at - _middle
	return clampf(off.dot(_foley._right) / _foley._half_width, -0.92, 0.92)


func _loud(voice: Voice) -> float:
	var off := voice.at - _middle
	off.y = 0.0
	var far: Vector2 = FAR[voice.rank]
	return voice.db - minf(maxf(off.length() - 2.0, 0.0) * far.x, far.y) + _yield[voice.rank] + voice.fade


func _mix(voice: Voice) -> void:
	var middle := voice.player.get_viewport_rect().size * 0.5
	voice.player.position = middle + Vector2.RIGHT * _side(voice.at) * middle.x * 0.85
	voice.player.volume_db = _loud(voice)


## 提示跟着寿司的时钟一起放慢，放完的那一刻仍然正好是出手。
func _keep_pace(voice: Voice) -> void:
	if voice.started < _tick:
		voice.left -= voice.pace
	var pace: float = voice.foe.clock_pace()
	if pace == voice.pace:
		return
	voice.pace = pace
	voice.until = _tick + maxi(ceili(voice.left / pace), 1)
	if voice.player != null:
		voice.player.pitch_scale = voice.pitch * pace


func later(ticks: int, key: String, at: Vector3, db := 0.0, speed := 1.0) -> void:
	_later.append([_tick + ticks, key, at, db, speed])


func hush() -> void:
	for voice in voices:
		voice.until = -1
		voice.foe = null
		if voice.player != null:
			voice.player.stop()
	for key: String in loops:
		loops[key].gain = 0.0
		loops[key].goal = 0.0
	_later.clear()
	_seen.clear()
	_last.clear()
	_clock = -1


# --- 每一步 -------------------------------------------------------------

## mix 是镜头借给开场演出几成，听的位置跟着它走。
func frame(mix: float) -> void:
	_tick += 1
	var battle := _session.battle
	var living := battle.living()
	var here := Vector3.ZERO
	for fighter in living if not living.is_empty() else battle.fighters:
		here += fighter.global_position / (living.size() if not living.is_empty() else battle.fighters.size())
	_middle = here.lerp(_opening._middle, mix)
	for e: Dictionary in battle.events:
		_happen(e)
	for loop: Loop in loops.values():
		loop.goal = 0.0
	_perform()
	_watch(battle)
	_ambience(battle)
	for row: Array in _later.duplicate():
		if _tick >= row[0]:
			_later.erase(row)
			play(row[1], row[2], row[3], row[4])
	_settle()


func _happen(e: Dictionary) -> void:
	match e.kind:
		&"restarted":
			hush()
		&"room_locked":
			play("shutter_down", Place.BossShop.DOOR)
			later(8, "flap", Vector3(-3.0, 0, -4.6))
		&"room_cleared":
			later(24, "shutter_up", Place.BossShop.DOOR)
			later(20, "flap", Vector3(-3.0, 0, -4.6))
		&"encounter_won":
			later(10, "won", _middle)
		&"cast":
			if CASTS.has(e.move):
				# 一串里一颗比一颗重一点。
				var nth := roundi((e.foe.run.clock - e.foe.run.def.first_open()) / 10.0) if e.move == &"string" and e.foe.run != null else 0
				play(CASTS[e.move], e.at, 0.5 * nth, 1.0 + 0.02 * nth)
			elif e.move == &"duel":
				play("avocado_duel", e.at)
		&"slam":
			if e.foe.def.get("look") == &"eel_sushi":
				play("eel_slam", e.at)
				later(10, "eel_crescent", e.at)
			else:
				# 芒果护驾：扑过去张开护罩。
				play("mango_guard", e.at, 2.0)
				play("land", e.at, 6.0)
		&"encore_beat":
			play("mango_beat", e.foe.global_position, 1.0 + 0.4 * int(e.beat), 1.0 + 0.015 * int(e.beat))
		&"slice_down":
			play("mango_pop", e.at, 4.0)
		&"roe_pop":
			play("roe_burst" if e.big else "roe_pop", e.at)
		&"roe_burst":
			play("roe_burst", e.at, 1.0)
		&"smoke":
			play("roe_smoke", e.at)
		&"fooled":
			play("roe_pop", e.at, 3.0, 0.7)
		&"juice_burst":
			play("avocado_burst", e.at)
		&"pit_burst":
			play("avocado_core", e.at)
		&"pit_bounce":
			play("avocado_knock", e.at, 3.0 + 2.0 * float(e.heat), 1.0 + 0.12 * float(e.heat))
		&"pit_break":
			play("avocado_break", e.at)
		&"pit_back":
			play("avocado_return", e.at, minf(0.4 * int(e.get("returns", 0)), 2.0), minf(1.0 + 0.025 * int(e.get("returns", 0)), 1.12))
		&"parry":
			play("avocado_parry", e.at, minf(0.4 * int(e.returns), 2.0), minf(1.0 + 0.025 * int(e.returns), 1.12))
		&"crash":
			play("eel_crash", e.at)
		&"slick":
			play("eel_brake", e.at, 2.0)
		&"surge_warn":
			play("eel_surge_wind", e.foe.global_position, 0.0, 1.0, e.foe)
		&"surge":
			play("eel_surge", e.foe.global_position)
		&"ride":
			play("ride", _middle)
		&"ride_over":
			play("ride_over", _middle)
		&"topping_off":
			play("topping", e.at)
		&"broken":
			if e.foe.get("counter") != null:
				play("broken", e.foe.global_position)
				later(16, "dizzy", e.foe.global_position)
		&"spent":
			later(16, "dizzy", e.foe.global_position)
		&"enraged":
			later(maxi(int(e.ticks) - 84, 0), "rage_wind", e.foe.global_position)
			later(int(e.ticks), "rage", e.foe.global_position)
		&"sushi_down":
			play("thrown", e.at)
			later(View.PAUSE + View.FLIGHT, "twinkle", e.at, 4.0)
			later(14, "case", Place.BossShop.CASE_AT, 6.0)
			for voice in voices:
				if voice.foe == e.foe:
					voice.closing = true
		&"hit":
			if e.target is Node3D and e.target.get("counter") != null and FLESH.has(e.target.def.get("look")):
				if e.dealt:
					play(FLESH[e.target.def.look], e.at, -3.0, 0.9)
				elif e.target.covered() or e.target.state == e.target.State.ENTER:
					play("dome_hit", e.at, 5.0)


## 开场演出：每一声都对着画面上的那一步。跳过时不把漏掉的一股脑放出来，只留铃响。
func _perform() -> void:
	var arena := _place.arena
	var now := arena.clock
	var before := _clock
	_clock = now
	if now < 0 or now == before:
		return
	var corner := _opening._middle
	var marks := arena.marks()
	if now - before > 3 and before >= 0:
		for voice in voices:
			if voice.key in ["slide_in", "pose_lead"]:
				voice.closing = true
		play("pose", corner)
		return
	var full := arena.play == Opening.Arena.Play.FULL
	var each := Place.EACH_ON if full else 4
	for i in Place.BossShop.GROUPS:
		if now == Place.FIRST_ON + each * i:
			play("lamp", _place.global_position.lerp(corner, float(i) / (Place.BossShop.GROUPS - 1)), 3.0, 0.97 + 0.015 * i)
	if now == Opening.SLIDE[arena.play].x:
		play("slide_in", corner, 2.0, 1.0 if full else 1.7)
	for k in Opening.LINE.size():
		if now == Opening.LIDS[arena.play][k]:
			play("dome_open", corner, 0.0, 0.96 + 0.025 * k)
			play(HELLO[Opening.LINE[k]], corner, 3.0)
	if now == marks.y - BELL_HUSH:
		for voice in voices:
			if voice.key == "pose" and _tick - voice.started < 40:
				voice.closing = true
	if full and now == Opening.POSE[arena.play] - BELL_LEAD:
		play("pose_lead", corner)
	elif now == Opening.POSE[arena.play]:
		play("pose", corner)
	elif now == marks.x:
		play("crouch", corner, 4.0)
	elif arena.wave > 0 and _session.battle.encounter != null:
		for nth in _session.battle.encounter.waiting.size():
			if now == marks.y + Opening.COVER + 4 * nth + int(Opening.DOWN):
				play("dome_shut", corner, -4.0, 1.0 + 0.05 * nth)


## 盯着场上每一只：抬手、上下带子、罩子开合、护驾。
func _watch(battle: Node) -> void:
	var party: RefCounted = battle.encounter
	if party == null:
		return
	var alive := {}
	for one: Node3D in party.stage:
		var id := one.get_instance_id()
		alive[id] = true
		var fresh := not _seen.has(id)
		if fresh:
			_seen[id] = Seen.new()
		var was: Seen = _seen[id]
		var at := one.global_position
		if fresh:
			play("hop", at, 5.0)
		if one.state == one.State.ENTER and one.state_ticks == Actor.LANDED:
			play("land", at, 5.0)
			if Actor.bare_entry:
				play("dome_shut", at)
		# 罩子：骑带的要等坐稳了才扣上。
		var covered: bool = one.covered() and (not one.riding or party.ride_hop(one) >= 1.0)
		if covered and not was.covered and one.riding:
			play("seat", at)
			later(4, "dome_shut", at, -2.0)
		elif was.covered and not covered:
			play("dome_open", at)
		was.covered = covered
		if one.riding and not was.perched:
			play("hop", at, 4.0)
		if was.perched and not one.perched() and one.state != one.State.ENTER:
			play("land", at, 5.0)
		was.perched = one.perched()
		# 芒果的料长回来，全场又有了减伤，轻轻应一声。
		if one.guarding() and not was.guarding and one.state != one.State.OPENING:
			play("mango_guard", at, -7.0, 1.06)
		was.guarding = one.guarding()
		_follow(one, was)
		if one.has_method("rushing") and (one.rushing() or one.cresting()):
			_hum("eel_surf_loop", at, 0.0 if one.rushing() else 3.0, 1.15 if one.rushing() else 0.95)
		if one.enraged and one.state != one.State.OPENING:
			_hum("fire_loop", at, 2.0, 1.0)
	for id: int in _seen.keys():
		if not alive.has(id):
			_seen.erase(id)
	for foe: Node3D in battle.foes:
		if foe is Tile and not foe.leaving and foe.boss != null:
			if foe.state_ticks == (foe.boss.def.row_out_ticks if foe.row else foe.boss.def.slice_out_ticks):
				play("mango_turn", foe.global_position, 4.0)
			elif foe.returning and not foe.row and foe.untouchable():
				play("mango_catch", foe.global_position, 2.0)
		elif foe is Bomb and foe.state_ticks == foe.boss.def.bomb_fly_ticks:
			play("avocado_fuse_wind", foe.global_position)
		elif foe is BigRoe and foe.alive() and not foe.on_head() and not foe.leaving:
			# 越追越快，滚得也越急越响。
			var fast := inverse_lerp(foe.boss.def.big_from, foe.boss.def.big_top, foe.speed())
			_hum("roe_chase_loop", foe.global_position, 1.0 + 5.0 * fast, 0.85 + 0.6 * fast)


func _follow(one: Node3D, was: Seen) -> void:
	if one.state != one.State.ATTACK or one.run == null:
		was.run = 0
		return
	var run: RefCounted = one.run
	if run.id != was.run:
		was.run = run.id
		was.clock = -1.0
	for row: Array in TELLS.get(run.def.id, []):
		if was.clock < row[1] and run.clock >= row[1]:
			play(row[0], one.global_position, 0.0, one.tempo, one)
	if run.def.id == &"ride_spray":
		for k in one.def.spray_volleys:
			var when: int = run.def.first_open() + one.def.spray_every * k
			if was.clock < when and run.clock >= when:
				play("roe_spray", one.global_position, 0.7 * k, 1.0 + 0.02 * k)
	elif run.def.id == &"charge_again" and was.clock < run.def.first_open() and run.clock >= run.def.first_open():
		play("eel_charge", one.global_position, 0.0, 1.1)
	was.clock = run.clock


func _hum(key: String, at: Vector3, db: float, speed: float) -> void:
	var loop: Loop = loops[key]
	loop.goal = 1.0
	loop.at = at
	loop.level = db
	loop.speed = speed


func _ambience(battle: Node) -> void:
	var party: RefCounted = battle.encounter
	var fighting: bool = party != null and _place.arena.clock < 0
	# 抽风、冷柜、几桌人说话。打起来退到后面，打完再慢慢回来。
	_hum("room_air_loop", _middle, -5.0 if fighting else 4.0, 1.0)
	if _place.pace > 0.02:
		_hum("belt_loop", _middle, -4.0 if fighting else 4.0, lerpf(0.55, 1.0, _place.pace))
		loops["belt_loop"].goal = _place.pace
	_hum("tank_loop", BossStage.TANK, 0.0 if fighting else 4.0, 1.0)
	if party != null and party.part == party.Part.RIDE:
		_hum("ride_loop", _middle, 0.0, 1.0)


func _settle() -> void:
	var tell := false
	var big := false
	for voice in voices:
		if voice.until <= _tick:
			voice.foe = null
			continue
		# 招没放完就被打断、打倒，提示马上收住。
		if voice.rank == 2 and voice.foe != null and (not is_instance_valid(voice.foe) or voice.foe.state != voice.foe.State.ATTACK or voice.foe.run == null or voice.foe.run.id != voice.run):
			voice.closing = true
		elif voice.foe != null and is_instance_valid(voice.foe):
			voice.at = voice.foe.global_position
			if voice.rank == 2:
				_keep_pace(voice)
		if voice.closing:
			voice.fade -= 8.0
			if listening and voice.fade == -8.0:
				for i in range(said.size() - 1, -1, -1):
					if said[i].voice == voices.find(voice):
						said[i].cut = _tick
						break
			if voice.fade < -40.0:
				voice.until = -1
				voice.foe = null
				if voice.player != null:
					voice.player.stop()
				continue
		tell = tell or voice.rank == 2
		big = big or (voice.rank == 3 and _tick - voice.started < 26)
	for i in 4:
		var goal := minf(YIELD_TELL[i] if tell else 0.0, YIELD_BIG[i] if big else 0.0)
		_yield[i] = move_toward(_yield[i], goal, 1.6 if goal < _yield[i] else 0.35)
	for voice in voices:
		if voice.player != null and voice.until > _tick:
			_mix(voice)
	for key: String in loops:
		var loop: Loop = loops[key]
		loop.shown = move_toward(loop.shown, loop.level, 0.25 if loop.shown > loop.level else 0.08) if loop.gain > 0.0 else loop.level
		loop.gain = move_toward(loop.gain, loop.goal, 0.06)
		if listening and loop.gain > 0.0:
			var away := loop.at - _middle
			away.y = 0.0
			hums.append([_tick, key, linear_to_db(loop.gain) + loop.shown - minf(maxf(away.length() - 2.0, 0.0) * 0.9, 24.0) + _yield[0] * 0.6, loop.speed, _side(loop.at)])
		if loop.player == null:
			continue
		if loop.gain <= 0.0:
			loop.player.stop()
			continue
		var off := loop.at - _middle
		off.y = 0.0
		var middle := loop.player.get_viewport_rect().size * 0.5
		loop.player.position = middle + Vector2.RIGHT * _side(loop.at) * middle.x * 0.8
		loop.player.volume_db = linear_to_db(loop.gain) + loop.shown - minf(maxf(off.length() - 2.0, 0.0) * 0.9, 24.0) + _yield[0] * 0.6
		loop.player.pitch_scale = lerpf(loop.player.pitch_scale, loop.speed, 0.15)
		if not loop.player.playing:
			loop.player.play()
