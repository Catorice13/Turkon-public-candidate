extends Node
## 放战斗音乐的唱机：一首曲子分成几段文件，在段与段、小节与小节之间接着放。
## 音乐走自己的总线，直接送主输出，不经过房间音效的混响；水面回响已经烘在音乐文件里。
## 接的时候放两份：旧的几十毫秒里收掉，新的从对应的拍点接上，所以拍子不会断。

const BUS := &"TurkonMusic"
## 同时最多几份：正在放的、正在收的，再留一份余量。
const VOICES := 3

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


## files：段名 → [文件, 从第几秒开始循环（负数是不循环）, 这一段额外加几分贝]。
func setup(files: Dictionary) -> void:
	for name: StringName in files:
		var stream := AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(files[name][0]))
		if stream == null:
			push_error("音乐文件打不开：%s" % files[name][0])
			continue
		stream.loop = files[name][1] >= 0.0
		stream.loop_offset = maxf(files[name][1], 0.0)
		_bank[name] = stream
		_lift[name] = files[name][2]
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
		AudioServer.set_bus_volume_db(index, volume)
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
