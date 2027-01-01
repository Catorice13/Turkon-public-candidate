extends SceneTree
## 无画面跑一段，把每一声响在第几步、多大、偏哪边记下来，交给 tests/mix.py 离线混成声音文件，次序和轻重与游戏里一致。
## 玩家自己的挥击、打中、闪避、脚步也照 foley.gd 的规矩记一份。
## 音乐换段也照真的规则记下来，mix.py 会一起混。
## 用法：… --script boss_listen.gd -- out=文件.json steps=N [quick] 房间参数…    quick 让它们血掉得快，一分多钟打完一场

const Host = preload("boss_host.gd")
const Kit = preload("../../whitebox_room/tests/sushi_kit.gd")
const Foley = preload("../../room_props/foley.gd")
const Score = preload("../music.gd")

## 没有声卡时 foley.gd 不出声，这里接住它每一次要放的声音。
class Ear extends Foley:
	const FILE := {"ceramic": "glaze", "dodge": "perfect", "perfect": "rise"}
	var heard := []
	var clock: Callable

	func open(root: Node) -> void:
		_rng.seed = 42177
		var voice := Voice.new()
		voice.player = AudioStreamPlayer2D.new()
		root.add_child(voice.player)
		_voices.append(voice)

	func play(label: String, at: Vector3, db: float, speed := 1.0, _sweep := 0.0) -> bool:
		if _tick - _last.get(label, -100) < GAP:
			return false
		_last[label] = _tick
		var index := _rng.randi_range(0, LIBRARY[label] - 1)
		if LIBRARY[label] > 1 and index == _take.get(label, -1):
			index = (index + 1) % LIBRARY[label]
		_take[label] = index
		var off := at - _focus
		off.y = 0.0
		var dry := label in DRY
		var side := 0.0 if dry else clampf(off.dot(_right) / _half_width, -0.92, 0.92)
		var away := 0.0 if dry else maxf(0.0, off.length() - 1.5) * 1.55
		if EMPHASIS.has(label):
			_emphasis_until = maxi(_emphasis_until, _tick + EMPHASIS[label])
		var name: String = FILE.get(label, label)
		var folder := "room_props" if name in SCENE or name in ORIGINAL else "combat"
		heard.append([clock.call(), "%s/%s_%d" % [folder, name, index + 1], db - away, speed * _rng.randf_range(0.97, 1.03), side, dry])
		return true


## 只记不放的唱机。
class Tape extends Node:
	var piece := &""
	var calls := []
	var clock := 0
	var _spot := 0.0
	var _under := 0.0
	var _levels := {}

	func at() -> float:
		return _spot

	func play(name: StringName, from := 0.0, rise := 0.0, fall := 0.0) -> void:
		piece = name
		_spot = from
		calls.append([clock, "play", name, from, rise, fall])

	func leap(from: float, to: float, fall := 0.06) -> void:
		play(piece, to + _spot - from, 0.0, fall)

	func stop(fall := 0.0) -> void:
		piece = &""
		calls.append([clock, "stop", fall])

	func blend(_name: StringName, i: int, db: float, seconds := 0.0) -> void:
		if _levels.get(i, 0.0) != db:
			_levels[i] = db
			calls.append([clock, "blend", i, db, seconds])

	func duck(db: float) -> void:
		if _under != db:
			_under = db
			calls.append([clock, "duck", db])


func _initialize() -> void:
	create_timer(100.0).timeout.connect(quit.bind(1))
	await process_frame
	var out := ""
	var steps := 900
	var asked := ["demo"]
	for option in OS.get_cmdline_user_args():
		if option.begins_with("out="):
			out = option.trim_prefix("out=")
		elif option.begins_with("steps="):
			steps = option.trim_prefix("steps=").to_int()
		else:
			asked.append(option)
	Host.BossArena.seen = false
	var host := Host.new()
	host.asked = PackedStringArray(asked)
	host.crew = 1
	host.kit = Kit.new(self)
	host.play.assign([&"reader"])
	var ear := Ear.new()
	host.foley = ear
	root.add_child(host)
	ear.open(host)
	ear.clock = func() -> int: return host.sound._tick + 1
	host.set_physics_process(false)
	await physics_frame
	await physics_frame
	host.sound.listening = true
	host.enter()
	while host.arena().clock < 0 and not "cut" in asked:
		host.advance()
	var from := host.sound._tick
	var tape := Tape.new()
	var score := Score.new(tape)
	for k in steps:
		host.advance()
		tape.clock = k
		score.step(host.moment(), host.session.battle.events)
		tape._spot += 1.0 / 60.0
		if tape.piece == &"fight" and tape._spot >= 153.6:
			tape._spot -= 51.2
		var party: RefCounted = host.session.battle.encounter
		if "quick" in asked and party != null and k % 60 == 0:
			for one: Node3D in party.stage:
				if one.vulnerable() and one.vitals.hp > 40.0:
					one.vitals.hp -= one.def.max_hp * (0.012 if party.stage.size() > 1 else 0.016)
	var rows := []
	for row in host.sound.said:
		rows.append([row.tick - from, row.key, row.take, row.db, row.speed, row.side, row.get("cut", -1) - from if row.has("cut") else -1])
	var hums := []
	for row in host.sound.hums:
		hums.append([row[0] - from] + row.slice(1))
	var file := FileAccess.open(out, FileAccess.WRITE)
	file.store_string(JSON.stringify({"steps": steps, "music": tape.calls, "said": rows, "hums": hums, "mine": ear.heard.map(func(row: Array) -> Array: return [row[0] - from] + row.slice(1))}))
	file.close()
	print("记了 %d 声" % rows.size())
	quit()
