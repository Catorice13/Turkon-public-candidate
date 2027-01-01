extends Node
## 放战斗音乐的唱机：一首曲子分成几段文件，在段与段、小节与小节之间接着放。
## 音乐走自己的总线，直接送主输出，不经过房间音效的混响；水面回响已经烘在音乐文件里。
## 接的时候放两份：旧的几十毫秒里收掉，新的从对应的拍点接上，所以拍子不会断。
## 一段可以由几条等长的分轨叠成（第 0 条是底子），放的时候能单独把某一条调大调小。

const BUS := &"TurkonMusic"
## 同时最多几份：正在放的、正在收的，再留一份余量。
const VOICES := 3
## 分轨调到这么小就等于没有。
const SILENT := -60.0

class Voice:
	var player: AudioStreamPlayer
	var level := 0.0
	var goal := 0.0
	## 每秒变多少。
	var pace := 0.0


## 现在放的是哪一段，没有就是空的。
var piece := &""
## 整体音量，分贝。打击声大约在 -18 分贝，音乐高潮放在它下面一点。
var volume := -7.0:
	set(value):
		volume = value
		_apply()
var muted := false:
	set(value):
		muted = value
		_apply()

var _bank := {}
var _lift := {}
var _voices: Array[Voice] = []
var _now: Voice
var _limiter: AudioEffectHardLimiter
## 每条分轨现在多大、要到多大、每秒变多少，都是分贝：段名 → [[现在, 目标, 快慢], …]
var _layers := {}
## 暂时压低多少分贝，和要压到多少。
var _under := 0.0
var _under_goal := 0.0


## files：段名 → [文件或一串分轨文件, 从第几秒开始循环（负数是不循环）, 这一段额外加几分贝]。
func setup(files: Dictionary) -> void:
	for name: StringName in files:
		var row: Array = files[name]
		var stream: AudioStream
		if row[0] is Array:
			var sheaf := AudioStreamSynchronized.new()
			sheaf.stream_count = row[0].size()
			_layers[name] = []
			for i: int in row[0].size():
				sheaf.set_sync_stream(i, _open(row[0][i], row[1]))
				_layers[name].append([0.0, 0.0, 0.0])
			stream = sheaf
		else:
			stream = _open(row[0], row[1])
		if stream == null:
			continue
		_bank[name] = stream
		_lift[name] = row[2]
	if AudioServer.get_bus_index(BUS) < 0:
		var index := AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(index, BUS)
		AudioServer.set_bus_send(index, &"Master")
	# 音乐和打击声加在一起可能顶破，在主输出上兜一道。离开房间时拆掉。
	_limiter = AudioEffectHardLimiter.new()
	_limiter.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, _limiter)
	for i in VOICES:
		var voice := Voice.new()
		voice.player = AudioStreamPlayer.new()
		voice.player.bus = BUS
		add_child(voice.player)
		_voices.append(voice)
	_apply()


func _open(file: String, loop: float) -> AudioStreamOggVorbis:
	var stream := AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(file))
	if stream == null:
		push_error("音乐文件打不开：%s" % file)
		return null
	stream.loop = loop >= 0.0
	stream.loop_offset = maxf(loop, 0.0)
	return stream


func _exit_tree() -> void:
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) == _limiter:
			AudioServer.remove_bus_effect(0, i)
			break
	var index := AudioServer.get_bus_index(BUS)
	if index > 0:
		AudioServer.remove_bus(index)


func _apply() -> void:
	var index := AudioServer.get_bus_index(BUS)
	if index >= 0:
		AudioServer.set_bus_volume_db(index, volume + _under)
		AudioServer.set_bus_mute(index, muted)


## 放到第几秒。和下一次出声的位置对齐，用它接拍子最准。
func at() -> float:
	return _now.player.get_playback_position() if _now != null else 0.0


## 从 from 秒开始放某一段，同时把正在放的收掉。
func play(name: StringName, from := 0.0, rise := 0.0, fall := 0.06) -> void:
	stop(fall)
	if not _bank.has(name):
		return
	piece = name
	_now = _spare()
	_now.player.stream = _bank[name]
	_now.goal = 1.0
	_now.level = 0.0 if rise > 0.0 else 1.0
	_now.pace = 1.0 / rise if rise > 0.0 else 0.0
	_set_level(_now)
	_now.player.play(maxf(from, 0.0))


## 把某一段的第 i 条分轨在 seconds 秒里调到 db 分贝，SILENT 就是收掉。正在放、正在收的那几份一起变。
func blend(name: StringName, i: int, db: float, seconds := 0.0) -> void:
	if not _layers.has(name):
		return
	var row: Array = _layers[name][i]
	if row[1] == db:
		return
	row[1] = db
	row[2] = absf(db - row[0]) / maxf(seconds, 0.001)


## 整首暂时压低几分贝，让要紧的提示音透出来；0 是放回去。大约四分之一秒到位。
func duck(db: float) -> void:
	_under_goal = db


## 同一段里换个地方接着放。放过了 from 才来接，过头多少，新的那份也往后挪多少。
func leap(from: float, to: float, fall := 0.06) -> void:
	play(piece, to + at() - from, 0.0, fall)


func stop(fall := 0.06) -> void:
	piece = &""
	if _now == null:
		return
	_now.goal = 0.0
	_now.pace = 1.0 / maxf(fall, 0.001)
	_now = null


func advance(delta: float) -> void:
	if _under != _under_goal:
		_under = move_toward(_under, _under_goal, 12.0 * delta)
		_apply()
	for name: StringName in _layers:
		for i: int in _layers[name].size():
			var row: Array = _layers[name][i]
			if row[0] != row[1]:
				row[0] = move_toward(row[0], row[1], row[2] * delta)
				_bank[name].set_sync_stream_volume(i, row[0])
	for voice in _voices:
		if voice.level == voice.goal:
			continue
		voice.level = move_toward(voice.level, voice.goal, voice.pace * delta)
		_set_level(voice)
		if voice.level == 0.0 and voice.goal == 0.0:
			voice.player.stop()


func _set_level(voice: Voice) -> void:
	var name: Variant = _bank.find_key(voice.player.stream)
	var lift: float = _lift.get(name, 0.0)
	voice.player.volume_db = linear_to_db(maxf(sin(voice.level * PI * 0.5), 0.0001)) + lift


func _spare() -> Voice:
	var quietest := _voices[0]
	for voice in _voices:
		if not voice.player.playing:
			voice.level = 0.0
			return voice
		if voice.goal == 0.0 and (quietest.goal > 0.0 or voice.level < quietest.level):
			quietest = voice
	return quietest
