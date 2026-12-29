extends RefCounted
## 实体声音共用房间反射。闪避掠风与成功反馈绕过房间效果，只共用输出限幅。
const Battle = preload("res://combat/battle.gd")
const Camera = preload("res://players/party_camera.gd")
const Frame = preload("res://combat/party_frame.gd")
const Actor = preload("../whitebox_room/view/actor_view.gd")
const LIBRARY := {
	"ceramic": 2, "wood": 2, "furniture": 2, "shards": 2, "board": 2,
	"swing": 2, "pop": 2, "hit": 2, "step": 3, "wet": 3, "skill": 1,
	"crust": 3, "thrust": 2, "smash": 2, "kernel": 3, "wound": 2,
	"gust": 2, "whirl": 1, "launch": 2, "cannon": 1, "dodge": 1, "perfect": 1, "cut": 1, "reflect": 1,
}
const SCENE := ["ceramic", "wood", "furniture", "shards", "board", "step", "wet"]
const ORIGINAL := ["swing", "pop", "hit", "skill"]
const DRY := ["dodge", "perfect", "cut", "reflect"]
const DODGE_DB := -7.0
const PERFECT_DB := -2.0
const LIMIT := 4
const GAP := 3
const STEP_DB := -18.0
const DUCK_DB := -3.5
const HIT_DB := {"crust": -2.0, "thrust": -2.0, "smash": -0.5, "kernel": -3.0, "hit": -4.0}
# 只在重点起音时压低背景，不能让整段余韵压住下一次出手。
const EMPHASIS := {"crust": 5, "thrust": 4, "smash": 8, "kernel": 3, "hit": 4,
	"wound": 11, "skill": 9, "whirl": 9, "cannon": 8, "perfect": 10, "cut": 6, "reflect": 10}

class Voice:
	var player: AudioStreamPlayer2D
	var key: String
	var at: Vector3
	var db: float
	var important: bool
	var sweep: float
	var started: int

class Stride:
	var travel := 0.0
	var surface := ""
	var touched := -100

var _bank := {}
var _voices: Array[Voice] = []
var _rng := RandomNumberGenerator.new()
var _last := {}
var _take := {}
var _steps := {}
var _tick := -1
var _wet := false
var _focus := Vector3.ZERO
var _right := Frame.right()
var _half_width := 8.0
var _duck := 0.0
var _bus: StringName
var _combat_bus: StringName
var _output_bus: StringName
var _shared := false
var _emphasis_until := -1
var _contacts := {}
var actors: Array = []
var _weight := 0.0
var _landing: String
var _where: Vector3
var _land_tick := -100


func setup(root: Node, wet: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_wet = wet
	_rng.seed = 42177
	var dir := ProjectSettings.globalize_path(get_script().resource_path.get_base_dir().path_join("../audio/exports"))
	var args := OS.get_cmdline_user_args()
	for label: String in LIBRARY:
		var name := label
		if label == "ceramic" and not "soft_jar" in args:
			name = "glaze"
		elif label == "dodge":
			name = "perfect" # 沿用上版车辆掠风原件，文件名不改。
		elif label == "perfect":
			name = "rise"
			for option in ["lift", "catch"]:
				if "confirm=" + option in args:
					name = option
		var folder := "room_props" if name in SCENE or name in ORIGINAL else "combat"
		var takes: Array[AudioStreamWAV] = []
		for i in LIBRARY[label]:
			var file := "%s/%s_%d.wav" % [folder, name, i+1]
			var stream := AudioStreamWAV.load_from_file(dir.path_join(file))
			if stream != null:
				takes.append(stream)
		_bank[label] = takes
	_output_bus = StringName("TurkonOutput_%d" % root.get_instance_id())
	var index := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(index, _output_bus)
	AudioServer.set_bus_send(index, &"Master")
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.5
	AudioServer.add_bus_effect(index, limiter)
	_bus = StringName("TurkonFoley_%d" % root.get_instance_id())
	index = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(index, _bus)
	AudioServer.set_bus_send(index, _output_bus)
	var room := AudioEffectReverb.new()
	room.predelay_msec = 18.0 if wet else 26.0
	room.predelay_feedback = 0.06
	room.room_size = 0.38 if wet else 0.54
	room.damping = 0.76 if wet else 0.62
	room.spread = 0.90
	room.dry = 1.0
	room.wet = 0.13 if wet else 0.21
	AudioServer.add_bus_effect(index, room)
	_combat_bus = StringName("TurkonCombat_%d" % root.get_instance_id())
	AudioServer.add_bus()
	AudioServer.set_bus_name(index+1, _combat_bus)
	AudioServer.set_bus_send(index+1, _bus)
	root.tree_exited.connect(_remove_bus, CONNECT_ONE_SHOT)
	for i in 20:
		var voice := Voice.new()
		voice.player = AudioStreamPlayer2D.new()
		voice.player.max_distance = 100000.0
		voice.player.attenuation = 0.0
		voice.player.bus = _bus
		root.add_child(voice.player)
		_voices.append(voice)


func _remove_bus() -> void:
	for bus in [_combat_bus, _bus, _output_bus]:
		var index := AudioServer.get_bus_index(bus)
		if index > 0:
			AudioServer.remove_bus(index)


func _mix(voice: Voice) -> void:
	var delta := voice.at - _focus
	delta.y = 0.0
	var center := voice.player.get_viewport_rect().size * 0.5
	var side := delta.dot(_right) / _half_width
	var distance_db := maxf(0.0, delta.length() - 1.5) * 1.55
	if voice.key in DRY:
		# 不让远端队友的成功反馈消失。单人掠过双耳，多人保留事件所在侧。
		distance_db = 0.0
		side = 0.72 * side if _shared else 0.0
		var pass_phase := smoothstep(0.0, 10.0, float(_tick - voice.started))
		side += voice.sweep * (0.32 if _shared else 0.87) * (2.0 * pass_phase - 1.0)
	voice.player.position = center + Vector2.RIGHT * clampf(side, -0.92, 0.92) * center.x
	voice.player.volume_db = voice.db - distance_db + (0.0 if voice.important else _duck)


func play(label: String, at: Vector3, db: float, speed := 1.0, sweep := 0.0) -> bool:
	if _voices.is_empty() or not _bank.has(label) or _bank[label].is_empty():
		return false
	if _tick - _last.get(label, -100) < GAP:
		return false
	var available: Voice
	var quietest: Voice
	var count := 0
	var important := EMPHASIS.has(label)
	for voice in _voices:
		if voice.player.playing:
			if voice.key == label:
				count += 1
			if important and not voice.important and (quietest == null or voice.player.volume_db < quietest.player.volume_db):
				quietest = voice
		elif available == null:
			available = voice
	if available == null:
		available = quietest
	if count >= LIMIT or available == null:
		return false
	var takes: Array = _bank[label]
	var index := _rng.randi_range(0, takes.size()-1)
	if takes.size() > 1 and index == _take.get(label, -1):
		index = (index + 1) % takes.size()
	_take[label] = index
	_last[label] = _tick
	available.key = label
	available.at = at
	available.db = db
	available.important = important
	available.started = _tick
	available.sweep = sweep
	if label in DRY:
		available.player.bus = _output_bus
	else:
		available.player.bus = _bus if label in SCENE else _combat_bus
	available.player.stream = takes[index]
	var spread := 0.012 if label in DRY else 0.032
	available.player.pitch_scale = speed * _rng.randf_range(1.0-spread, 1.0+spread)
	_mix(available)
	if important and available.player.volume_db > -18.0:
		_emphasis_until = maxi(_emphasis_until, _tick + EMPHASIS[label])
	available.player.play()
	return true


func reset() -> void:
	_tick = -1
	_steps.clear()
	_last.clear()
	_take.clear()
	_contacts.clear()
	_emphasis_until = -1
	_weight = 0.0
	_duck = 0.0
	_land_tick = -100
	for voice in _voices:
		voice.player.stop()


func frame(battle: Battle) -> void:
	if _voices.is_empty() or _tick == battle.ticks:
		return
	_tick = battle.ticks
	var camera := battle.get_viewport().get_camera_3d() as Camera
	if camera != null:
		_right = camera.global_basis.x
		var viewport := camera.get_viewport().get_visible_rect().size
		_half_width = camera.size * 0.5
		if camera.keep_aspect == Camera3D.KEEP_HEIGHT:
			_half_width *= viewport.x / maxf(1.0, viewport.y)
		_focus = camera.ground_point(viewport * 0.5)
	_shared = battle.fighters.size() > 1
	if battle.fighters.size() == 1:
		_focus = battle.fighters[0].global_position
	for e in battle.events:
		match e.kind:
			&"commit":
				if e.run.owner is Battle.Fighter:
					_commit(e.run)
			&"fire":
				if e.owner is Battle.Fighter:
					play("launch" if e.owner.weapon.base.id == &"corn" else "pop", e.at, -10.0)
			&"hit":
				if e.dealt:
					if e.target is Battle.Fighter:
						if e.lost > 0.0:
							play("wound", e.at, -0.5)
						else:
							play("hit", e.at, -6.0)
					elif e.source == &"food":
						play("pop", e.at, -12.0)
					else:
						var fallback := "kernel" if e.source == &"ranged" else "hit"
						var key: String = _contacts.get(e.action, fallback)
						play(key, e.at, HIT_DB[key])
			&"dodge":
				play("dodge", e.fighter.global_position, DODGE_DB, 1.0, e.fighter.dodge_dir.dot(_right))
			&"perfect_dodge":
				play("perfect", e.at, PERFECT_DB)
			&"cut":
				play("cut", e.at, -3.5)
			&"reflect":
				play("reflect", e.at, -1.5)
	var priority := _tick < _emphasis_until
	_duck = move_toward(_duck, DUCK_DB if priority else 0.0, 1.75 if priority else 0.25)
	for voice in _voices:
		if voice.player.playing:
			_mix(voice)


func _commit(run: Battle.AttackRun) -> void:
	var fighter: Battle.Fighter = run.owner
	var muye: bool = fighter.slot < actors.size() and actors[fighter.slot].look == Actor.Look.MUYE
	var corn := fighter.weapon.base.id == &"corn"
	var heavy := run.kind == &"charge" or run.deed.peak
	var gesture := run.gesture()
	var thrust := gesture == "thrust"
	# 飞行中换武器也沿用原出手。仅保留最近一批动作的值，不持有角色或事件。
	if _contacts.size() >= 128:
		_contacts.erase(_contacts.keys()[0])
	var contact := "hit"
	match fighter.weapon.base.id:
		&"corn":
			contact = "kernel"
		&"baguette":
			contact = "smash" if heavy else ("thrust" if thrust else "crust")
	_contacts[run.id] = contact
	var at := fighter.global_position
	if corn and run.kind == &"charge":
		play("cannon", at, -6.0, 0.86)
	elif run.kind == &"skill":
		play("cannon" if corn else ("whirl" if muye else "skill"), at, -5.0)
	elif gesture not in ["fire", "lob"]:
		var speed := 0.81 if heavy else (1.30 if thrust else 1.0)
		play("gust" if muye else "swing", at, -9.0 if muye else -12.0, speed)


func land(surface: String, at: Vector3, speed: float, mass: float) -> void:
	if _tick - _land_tick < 11 or speed < 2.0:
		return
	var weight := speed * sqrt(mass)
	if weight > _weight:
		_weight = weight
		_landing = "shards" if surface == "ceramic" else "board"
		_where = at


func finish_landings() -> void:
	if _weight > 0.0:
		play(_landing, _where, clampf(-22.0 + _weight, -21.0, -16.0))
		_land_tick = _tick
		_weight = 0.0


func foot(at: Vector3, travel: float, slot: int, surface: String) -> void:
	if _voices.is_empty():
		return
	if not _steps.has(slot):
		_steps[slot] = Stride.new()
	var stride: Stride = _steps[slot]
	stride.travel += travel
	if not surface.is_empty():
		stride.surface = surface
		stride.touched = _tick
	# 同一步只换鞋底接触的质感，绝不再加一声踢击或碎片铃声。
	var debris := _tick - stride.touched <= 10
	if stride.travel < 0.92:
		return
	var speed := 1.0
	if debris:
		speed = 1.055 if stride.surface == "ceramic" else 0.83
	var on_wood := debris and stride.surface != "ceramic"
	play("wet" if _wet and not on_wood else "step", at, STEP_DB + (1.0 if debris else 0.0), speed)
	stride.travel = 0.0
	stride.touched = -100
