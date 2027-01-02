extends Node
## 普通敌人的声音。现在有茶叶蛋、锅盔、甜咸豆花、潜水肉夹馍、旋风春卷、烫嘴糖三角。再加一只：声音文件夹写进 DIRS，抬手、出手、打中人、挨打、倒下往
## TELLS、GO、HIT、HURT、DOWN 里添行就会响；自己独有的事件写进 _happen，持续声和别的状态写进 _watch。
## 玩家自己的声音照旧归 room_props/foley.gd，这里另管一组发声位，不去挤它的。只读规则的事件和状态，不影响玩法。
##
## 谁先响：3 砸地、盾碎、倒下这种大动静；2 抬手的提示；1 出手、撞上、挡下；0 零碎的。位子满了，后来的只能顶掉不比自己重要的。
## 抬手的提示长度正好到出手那一步，招被打断它马上收住。持续的声音每一步都由场上的状态重新点名，
## 没人点就退掉，所以停下、倒下、重开、离场都不会留着；游戏暂停时 _process 会把它们按住。
## 声音由 production/audio/source/morning_foley.py 和 morning_more_foley.py 做，主体是实物录音。

const Battle = preload("res://combat/battle.gd")
const Foe = preload("res://combat/foe.gd")
const Fighter = preload("res://combat/fighter.gd")
const Camera = preload("res://players/party_camera.gd")
const Frame = preload("res://combat/party_frame.gd")
## 肉夹馍搁浅时哪几步落地，和画面是同一份。
const Roujiamo = preload("view/foes/roujiamo.gd")

## 全部文件开场一次读完。文件名是“声音名_序号.wav”，同名的几条轮着放；不同文件夹里别重名。
const DIRS := ["../audio/exports/morning", "../audio/exports/morning_more"]
const VOICES := 12
## 同一种声音隔几步才能再响，同时最多几个。
const GAP := 3
const SAME := 3
const GAP_OF := {"curd_land": 5, "guokui_block": 5, "egg_hurt": 5, "guokui_hurt": 5, "douhua_hurt": 5, "douhua_quarrel_wind": 6, "rou_hurt": 5, "juan_hurt": 5, "tang_hurt": 5, "tang_land": 5}
## 每米小几分贝、最多小多少；整体再加减多少。都按轻重分。
const FAR := [Vector2(1.5, 20.0), Vector2(1.1, 16.0), Vector2(0.7, 10.0), Vector2(0.6, 9.0)]
const LEVEL := [-7.0, -3.5, -1.5, -1.0]
## 提示在响、大动静在响时，各档让多少。两样碰在一起取大的，不叠加。
const YIELD_TELL := [-4.0, -1.0, 0.0, 0.0]
const YIELD_BIG := [-6.0, -3.0, -1.0, 0.0]
## 样子 → 招式 → 抬手时放什么。
const TELLS := {
	&"egg": {&"roll": "egg_wind"},
	&"guokui": {&"charge": "guokui_charge_wind", &"smash": "guokui_smash_wind", &"butt": "guokui_butt_wind"},
	&"sweet_douhua": {&"quarrel": "douhua_quarrel_wind", &"pour": "douhua_pour_wind"},
	&"salty_douhua": {&"quarrel": "douhua_quarrel_wind", &"pour": "douhua_pour_wind"},
	&"roujiamo": {&"leap": "rou_leap_wind", &"bite": "rou_bite_wind"},
	&"chunjuan": {&"whirl": "juan_wind"},
	&"tangsanjiao": {&"pincer": "tang_wind"},
}
## 样子 → 招式 → 第一段打击生效那一刻放什么。由规则事件报出手的（滚撞、冲锋、砸地）写在 _happen，不写这里。
const GO := {&"guokui": {&"butt": "guokui_butt"}}
## 样子 → 招式 → 打中玩家放什么。弹飞出去时招式可能已经换了，所以认不出招式就用 &""。
const HIT := {
	&"egg": {&"": "egg_bump"},
	&"guokui": {&"butt": "guokui_pot"},
	&"sweet_douhua": {&"": "curd_hit"},
	&"salty_douhua": {&"": "curd_hit"},
	&"roujiamo": {&"": "rou_chomp"},
	&"chunjuan": {&"": "juan_lash"},
	&"tangsanjiao": {&"": "tang_hit"},
}
const HURT := {&"egg": "egg_hurt", &"guokui": "guokui_hurt", &"sweet_douhua": "douhua_hurt", &"salty_douhua": "douhua_hurt", &"roujiamo": "rou_hurt", &"chunjuan": "juan_hurt", &"tangsanjiao": "tang_hurt"}
const DOWN := {&"egg": "egg_down", &"guokui": "guokui_down", &"sweet_douhua": "sweet_down", &"salty_douhua": "salty_down", &"roujiamo": "rou_down", &"chunjuan": "juan_down", &"tangsanjiao": "tang_down"}
const LOOPS := ["egg_roll_loop", "guokui_push_loop", "douhua_slosh_loop", "rou_swim_loop", "juan_whirl_loop", "tang_glob_loop"]
const BIG := ["guokui_smash", "guokui_shatter", "guokui_crash", "egg_down", "guokui_down", "sweet_down", "salty_down", "douhua_clash", "rou_breach", "rou_snap", "rou_beach", "rou_down", "juan_down", "tang_down"]
const SMALL := ["curd_land", "egg_dizzy", "guokui_miss", "guokui_up", "egg_hurt", "guokui_hurt", "douhua_hurt", "rou_flop", "rou_hurt", "juan_reel", "juan_hurt", "tang_land", "tang_sag", "tang_hurt"]
## 拔盾的声音从还剩几步时放起，和画面里撬盾是同一刻。
const PULL_FROM := 50

class Voice:
	var player: AudioStreamPlayer2D
	var key := ""
	var rank := 0
	var at := Vector3.ZERO
	var db := 0.0
	var started := -1000
	var until := -1
	var foe: Node3D
	## 还该不该响。空的就是放完为止。
	var still := Callable()
	## 原速的快慢；敌人的时钟现在走多快；照原速还剩几步没放完。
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
	var db := 0.0
	var near := 1000.0

class Seen:
	var run := 0
	var clock := -1.0
	var planted := 0
	var ice := 0
	var turned := 0.0

var bank := {}
var voices: Array[Voice] = []
var loops := {}
## 给检查和试听用：打开以后每响一声记一笔 {tick, key, take, db, speed, side, rank, cut}；持续声每步记 [tick, key, db, speed, side]。
var listening := false
var said: Array[Dictionary] = []
var hums: Array[Array] = []

var _bus: StringName
var _rng := RandomNumberGenerator.new()
var _tick := 0
var _last := {}
var _take := {}
var _later: Array[Array] = []
var _seen := {}
var _middle := Vector3.ZERO
var _right := Frame.right()
var _half_width := 8.0
var _yield: Array[float] = [0.0, 0.0, 0.0, 0.0]
## 上一次走步时是第几个物理步，隔久了就是暂停了。
var _stepped := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 61203
	var home := (get_script() as Script).resource_path.get_base_dir()
	var files: Array[String] = []
	for folder: String in _folders():
		var dir := ProjectSettings.globalize_path(home.path_join(folder))
		for name_of in DirAccess.get_files_at(dir):
			files.append(dir.path_join(name_of))
	for file in files:
		if not file.ends_with(".wav"):
			continue
		var stream := AudioStreamWAV.load_from_file(file)
		if stream == null:
			continue
		var word := file.get_file().get_basename()
		var cut := word.rsplit("_", true, 1)
		var key: String = cut[0] if cut[1].is_valid_int() else word
		if key in _held_notes():
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		if not bank.has(key):
			bank[key] = []
		bank[key].append(stream)
	var real := DisplayServer.get_name() != "headless"
	if real:
		_make_bus()
	for i in VOICES:
		var voice := Voice.new()
		voice.player = _speaker() if real else null
		voices.append(voice)
	for key: String in _held_notes():
		var loop := Loop.new()
		loop.player = _speaker() if real else null
		if real and bank.has(key):
			loop.player.stream = bank[key][0]
		loops[key] = loop


## 和脚步、挥击一样的房间回声，自己封顶。
func _make_bus() -> void:
	_bus = StringName("TurkonFoes_%d" % get_instance_id())
	var index := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(index, _bus)
	AudioServer.set_bus_send(index, &"Master")
	var room := AudioEffectReverb.new()
	room.predelay_msec = 20.0
	room.predelay_feedback = 0.06
	room.room_size = 0.42
	room.damping = 0.72
	room.spread = 0.9
	room.dry = 1.0
	room.wet = 0.15
	AudioServer.add_bus_effect(index, room)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -2.0
	AudioServer.add_bus_effect(index, limiter)


func _exit_tree() -> void:
	var index := AudioServer.get_bus_index(_bus) if _bus != &"" else -1
	if index > 0:
		AudioServer.remove_bus(index)


func _speaker() -> AudioStreamPlayer2D:
	var player := AudioStreamPlayer2D.new()
	player.max_distance = 100000.0
	player.attenuation = 0.0
	player.bus = _bus
	add_child(player)
	return player


## 暂停、过场时没人推进，正在响的都先按住，接着玩再放开。
func _process(_delta: float) -> void:
	var idle := Engine.get_physics_frames() - _stepped > 8
	for voice in voices:
		var stop := idle or voice.pace <= 0.0
		if voice.player != null and voice.player.stream_paused != stop:
			voice.player.stream_paused = stop
	for loop: Loop in loops.values():
		if loop.player != null and loop.player.stream_paused != idle:
			loop.player.stream_paused = idle


# --- 放一声 -------------------------------------------------------------

static func rank_of(key: String) -> int:
	if key.ends_with("_wind"):
		return 2
	return 3 if key in BIG else (0 if key in SMALL else 1)


## item_sound.gd 也用这一套，只换自己的清单。
func _folders() -> Array:
	return DIRS


func _held_notes() -> Array:
	return LOOPS


func _rank(key: String) -> int:
	return rank_of(key)


func _gap(key: String) -> int:
	return GAP_OF.get(key, GAP)


func play(key: String, at: Vector3, db := 0.0, foe: Node3D = null, still := Callable()) -> bool:
	if not bank.has(key) or _tick - _last.get(key, -1000) < _gap(key):
		return false
	var rank := _rank(key)
	var free: Voice
	var weakest: Voice
	var same := 0
	for voice in voices:
		if voice.until <= _tick:
			free = voice if free == null else free
			continue
		same += 1 if voice.key == key else 0
		if voice.rank <= rank and voice.rank < 2 and (weakest == null or voice.rank < weakest.rank or (voice.rank == weakest.rank and voice.started < weakest.started)):
			weakest = voice
	free = weakest if free == null else free
	if free == null or same >= SAME:
		return false
	var takes: Array = bank[key]
	var index := _rng.randi_range(0, takes.size() - 1)
	if takes.size() > 1 and index == _take.get(key, -1):
		index = (index + 1) % takes.size()
	_take[key] = index
	_last[key] = _tick
	# 提示不变调，长度才对得上；别的每次差一点点。
	var pitch := 1.0 if rank == 2 else _rng.randf_range(0.95, 1.05)
	free.key = key
	free.rank = rank
	free.at = at
	free.db = db + LEVEL[rank]
	free.started = _tick
	free.pitch = pitch
	free.pace = _pace_of(foe)
	free.left = takes[index].get_length() / pitch * 60.0
	free.until = _tick + ceili(free.left / maxf(free.pace, 0.1))
	free.foe = foe
	free.still = still
	free.fade = 0.0
	free.closing = false
	if free.player != null:
		free.player.stream = takes[index]
		free.player.pitch_scale = pitch * maxf(free.pace, 0.1)
		_mix(free)
		free.player.play()
	if listening:
		said.append({"tick": _tick, "key": key, "take": index, "db": _loud(free), "speed": pitch * maxf(free.pace, 0.1), "side": _side(at), "rank": rank, "voice": voices.find(free), "cut": -1})
	return true


## 它的时钟现在走多快：冻伤时慢下来，冻住时是 0。
static func _pace_of(foe: Node3D) -> float:
	if foe == null or not is_instance_valid(foe) or not foe is Foe:
		return 1.0
	return 0.0 if foe.frozen > 0 else foe.clock_pace()


## 跟着某只敌人的声音，它放慢就一起放慢，冻住就停在那里等，放完的那一刻仍然正好是出手。
func _keep_pace(voice: Voice) -> void:
	if voice.foe == null or not is_instance_valid(voice.foe):
		return
	if voice.started < _tick:
		voice.left -= voice.pace
	var pace := _pace_of(voice.foe)
	if pace != voice.pace:
		voice.pace = pace
		if voice.player != null and pace > 0.0:
			voice.player.pitch_scale = voice.pitch * pace
	voice.until = _tick + (2 if pace <= 0.0 else maxi(ceili(voice.left / pace), 0))


func later(ticks: int, key: String, at: Vector3, db := 0.0, foe: Node3D = null, still := Callable()) -> void:
	_later.append([_tick + ticks, key, at, db, foe, still])


## 全部马上停。重开时由 room.gd 调用：按键重开的那一步，事件轮不到 frame 来看。
func hush() -> void:
	for voice in voices:
		voice.until = -1
		voice.foe = null
		voice.still = Callable()
		voice.pace = 1.0
		if voice.player != null:
			voice.player.stop()
	for loop: Loop in loops.values():
		loop.gain = 0.0
		loop.goal = 0.0
		if loop.player != null:
			loop.player.stop()
	_later.clear()
	_seen.clear()
	_last.clear()


func _side(at: Vector3) -> float:
	return clampf((at - _middle).dot(_right) / _half_width, -0.92, 0.92)


func _away(at: Vector3) -> float:
	var off := at - _middle
	off.y = 0.0
	return maxf(off.length() - 2.0, 0.0)


func _loud(voice: Voice) -> float:
	var far: Vector2 = FAR[voice.rank]
	return voice.db - minf(_away(voice.at) * far.x, far.y) + _yield[voice.rank] + voice.fade


func _mix(voice: Voice) -> void:
	var middle := voice.player.get_viewport_rect().size * 0.5
	voice.player.position = middle + Vector2.RIGHT * _side(voice.at) * middle.x * 0.85
	voice.player.volume_db = _loud(voice)


# --- 每一步 -------------------------------------------------------------

## 规则走完一步以后调用。单人以自己为中心听，多人以画面中心听。
func frame(battle: Battle, camera: Camera) -> void:
	_tick += 1
	_stepped = Engine.get_physics_frames()
	if camera != null and camera.is_inside_tree():
		_right = camera.global_basis.x
		var view := camera.get_viewport().get_visible_rect().size
		_half_width = camera.size * 0.5 * (view.x / maxf(1.0, view.y) if camera.keep_aspect == Camera3D.KEEP_HEIGHT else 1.0)
		_middle = camera.ground_point(view * 0.5)
	if battle.fighters.size() == 1:
		_middle = battle.fighters[0].global_position
	for loop: Loop in loops.values():
		loop.goal = 0.0
		loop.near = 1000.0
	for e: Dictionary in battle.events:
		_happen(e)
	# 双生花演出时整场停住：敌人的声音不再点名，排着队的也跟着等。
	if battle.held:
		for row: Array in _later:
			row[0] += 1
	else:
		_watch(battle)
	for row: Array in _later.duplicate():
		if _tick >= row[0]:
			_later.erase(row)
			if row[5].is_null() or (is_instance_valid(row[4]) and row[5].call()):
				play(row[1], row[2], row[3], row[4] if is_instance_valid(row[4]) else null, row[5])
	_settle()


static func _look(body: Variant) -> StringName:
	return body.def.look if is_instance_valid(body) and body is Foe else &""


func _happen(e: Dictionary) -> void:
	match e.kind:
		&"roll":
			play("egg_go", e.at)
		&"bounce":
			play("egg_bounce", e.at)
		&"roll_stop":
			play("egg_brake", e.at)
			var egg: Node3D = e.foe
			later(34, "egg_dizzy", e.at, 0.0, egg, func() -> bool: return egg.alive() and egg.dizzy())
		&"charge":
			if _look(e.foe) == &"guokui":
				play("guokui_charge", e.at)
		&"charge_stop":
			if _look(e.foe) == &"guokui":
				play("guokui_crash" if e.crashed else "guokui_miss", e.at)
		&"slam":
			if _look(e.foe) == &"guokui":
				play("guokui_smash", e.at)
		&"plate_up":
			play("guokui_up", e.at)
		&"plate_broken":
			play("guokui_shatter", e.at)
		&"pot_clang":
			# 撞到人的那一声在 hit 里，这里是收住脚。
			play("guokui_miss", e.at)
		&"winded":
			var bread: Node3D = e.foe
			later(8, "guokui_winded", e.at, 0.0, bread, func() -> bool: return bread.alive() and bread.winded > 0)
		&"splash":
			_splash(e)
		&"fire":
			if _look(e.owner) in [&"sweet_douhua", &"salty_douhua"] and e.owner.run != null and e.owner.run.def.id == &"pour":
				play("sweet_pour" if _look(e.owner) == &"sweet_douhua" else "salty_pour", e.at)
			elif _look(e.owner) == &"tangsanjiao":
				play("tang_squirt", e.at)
		&"dive":
			play("rou_dive", e.at)
		&"lurk":
			# 影子张嘴到冲出来是一段新的提示，长度正好。
			var fish: Node3D = e.foe
			play("rou_lurk_wind", e.at, 0.0, fish, func() -> bool: return fish.alive() and fish.lurking)
		&"breach":
			play("rou_breach", e.at)
		&"snap":
			play("rou_snap", e.at)
		&"beach":
			play("rou_beach", e.at)
		&"whirl":
			play("juan_whirl", e.at)
		&"whirl_end":
			play("juan_stop", e.at)
		&"sugar_meet":
			play("tang_meet" if e.both else "tang_land", e.at)
		&"shocked":
			play("douhua_shocked", e.foe.global_position)
		&"shot_end":
			if e.shot.def.look in [&"curd_sweet", &"curd_salty"] and not e.hit:
				play("curd_land", e.at)
			elif e.shot.def.look == &"sugar_glob" and not e.hit and _last.get("tang_meet", -1000) != _tick:
				play("tang_land", e.at)
		&"foe_down":
			if DOWN.has(_look(e.foe)):
				play(DOWN[_look(e.foe)], e.at)
		&"hit":
			if e.dealt:
				_struck(e)


func _splash(e: Dictionary) -> void:
	var foe: Node3D = e.foe
	play("sweet_splash" if _look(foe) == &"sweet_douhua" else "salty_splash", e.at)
	# 两拨在中间撞上，和画面上的双色浪花同一步。
	if foe.pair != null and foe == foe.pair.lead and foe.run != null:
		var mid: Vector3 = foe.global_position.lerp(foe.pair.mate.global_position, 0.5)
		var s: Resource = foe.run.def.strikes[0]
		later(roundi(maxf(foe.global_position.distance_to(mid) - s.reach, 0.1) / s.shot.speed * 60.0), "douhua_clash", mid)


func _struck(e: Dictionary) -> void:
	if e.target is Fighter:
		var from := _look(e.get("owner"))
		var moves: Dictionary = HIT.get(from, {})
		var move: StringName = e.owner.run.def.id if from != &"" and e.owner.run != null else &""
		if moves.has(move) or moves.has(&""):
			play(moves.get(move, moves.get(&"", "")), e.at)
		elif from == &"guokui" and e.owner.charging():
			play("guokui_block", e.at, 3.0)
		return
	# 灼烧这类一跳一跳的伤害不响。
	var look := _look(e.target)
	if e.get("lasting", false) or not HURT.has(look):
		return
	if not e.has("plate"):
		play(HURT[look], e.at)
	elif e.plate > 0.0:
		play("guokui_block", e.at)


## 盯着场上每一只：抬手、拔盾、盾上结冰、滚和冲、游、转。
func _watch(battle: Battle) -> void:
	var here := {}
	for foe: Foe in battle.foes:
		var look := foe.def.look
		if not TELLS.has(look) or not foe.alive():
			continue
		var id := foe.get_instance_id()
		here[id] = true
		if not _seen.has(id):
			_seen[id] = Seen.new()
		var was: Seen = _seen[id]
		var at := foe.global_position
		if foe.run != null and foe.run.id != was.run:
			was.run = foe.run.id
			was.clock = -1.0
			var run: int = foe.run.id
			if foe.run.clock < foe.run.def.first_open():
				play(TELLS[look].get(foe.run.def.id, ""), at, 0.0, foe, func() -> bool: return foe.alive() and foe.run != null and foe.run.id == run)
		if foe.run != null and GO.has(look) and GO[look].has(foe.run.def.id):
			var open := foe.run.def.first_open()
			if was.clock < open and foe.run.clock >= open:
				play(GO[look][foe.run.def.id], at)
		var before := was.clock
		was.clock = foe.run.clock if foe.run != null else -1.0
		match look:
			&"egg":
				if foe.tumbling():
					var fast: float = foe.pace * 60.0 / foe.def.roll_speed
					_hum("egg_roll_loop", at, lerpf(-9.0, 0.0, fast), lerpf(0.6, 1.0, fast))
			&"guokui":
				if foe.charging():
					_hum("guokui_push_loop", at, 0.0, 1.0)
				if foe.planted <= PULL_FROM and was.planted > PULL_FROM:
					play("guokui_pull", at, 0.0, foe, func() -> bool: return foe.alive() and foe.planted > 0)
				if foe.plate_ice > was.ice:
					play("guokui_ice", at)
				was.planted = foe.planted
				was.ice = foe.plate_ice
			&"sweet_douhua", &"salty_douhua":
				if foe.state == foe.State.ROAM and foe.frozen == 0 and foe.last_motion.length() > 0.012:
					_hum("douhua_slosh_loop", at, 0.0, 1.0)
			&"roujiamo":
				if foe.under and not foe.lurking:
					_hum("rou_swim_loop", at, 0.0, 1.0)
				elif foe.stranded():
					for flop: Array in Roujiamo.FLOPS:
						if foe.air_clock() - foe.def.land_tick == flop[1]:
							play("rou_flop", at, -6.0 + 9.0 * flop[2])
				elif foe.run != null and foe.run.def.id == &"bite":
					for s: Resource in foe.run.def.strikes:
						if before < s.open_tick and was.clock >= s.open_tick:
							play("rou_bite", at)
			&"chunjuan":
				if foe.whirling():
					var even: float = TAU * foe.def.turns / (foe.run.def.last_close() - foe.run.def.first_open() + 1)
					_hum("juan_whirl_loop", at, 0.0, clampf((foe.turned - was.turned) / even, 0.6, 1.35))
				elif foe.run != null and before >= 0.0:
					var pull: int = foe.run.def.last_close() + foe.def.limp_ticks
					if before < pull and was.clock >= pull:
						var run: int = foe.run.id
						play("juan_reel", at, 0.0, foe, func() -> bool: return foe.alive() and foe.run != null and foe.run.id == run)
				was.turned = foe.turned
			&"tangsanjiao":
				if foe.run != null and before >= 0.0 and before <= foe.run.def.last_close() and was.clock > foe.run.def.last_close():
					play("tang_sag", at)
	for shot in battle.shots:
		if shot.def.look == &"sugar_glob" and not shot.over:
			_hum("tang_glob_loop", shot.at, 0.0, 1.0)
	for id: int in _seen.keys():
		if not here.has(id):
			_seen.erase(id)


## 点名一条持续声。同时有好几只时跟着最近的那只。
func _hum(key: String, at: Vector3, db: float, speed: float) -> void:
	var loop: Loop = loops[key]
	loop.goal = 1.0
	if _away(at) >= loop.near:
		return
	loop.near = _away(at)
	loop.at = at
	loop.db = db
	loop.speed = speed


func _settle() -> void:
	var tell := false
	var big := false
	for voice in voices:
		if voice.until > _tick:
			_keep_pace(voice)
		if voice.until <= _tick:
			voice.foe = null
			voice.still = Callable()
			voice.pace = 1.0
			continue
		if not voice.still.is_null():
			if not is_instance_valid(voice.foe) or not voice.still.call():
				voice.closing = true
			else:
				voice.at = voice.foe.global_position
		if voice.closing:
			if voice.fade == 0.0 and listening:
				for i in range(said.size() - 1, -1, -1):
					if said[i].voice == voices.find(voice):
						said[i].cut = _tick
						break
			voice.fade -= 8.0
			if voice.fade < -40.0:
				voice.until = -1
				if voice.player != null:
					voice.player.stop()
				continue
		tell = tell or voice.rank == 2
		big = big or (voice.rank == 3 and _tick - voice.started < 22)
	for i in 4:
		var goal := minf(YIELD_TELL[i] if tell else 0.0, YIELD_BIG[i] if big else 0.0)
		_yield[i] = move_toward(_yield[i], goal, 1.6 if goal < _yield[i] else 0.35)
	for voice in voices:
		if voice.player != null and voice.until > _tick:
			_mix(voice)
	for key: String in loops:
		var loop: Loop = loops[key]
		# 起得快，收得也快，约五分之一秒就没了。
		loop.gain = move_toward(loop.gain, loop.goal, 0.16 if loop.goal > loop.gain else 0.09)
		if loop.gain <= 0.0:
			if loop.player != null and loop.player.playing:
				loop.player.stop()
			continue
		var loud := linear_to_db(loop.gain) + loop.db + LEVEL[1] - minf(_away(loop.at) * 1.1, 18.0) + _yield[0] * 0.5
		if listening:
			hums.append([_tick, key, loud, loop.speed, _side(loop.at)])
		if loop.player == null:
			continue
		var middle := loop.player.get_viewport_rect().size * 0.5
		loop.player.position = middle + Vector2.RIGHT * _side(loop.at) * middle.x * 0.8
		loop.player.volume_db = loud
		loop.player.pitch_scale = lerpf(loop.player.pitch_scale, loop.speed, 0.2)
		if not loop.player.playing:
			loop.player.play(_rng.randf() * loop.player.stream.get_length())
