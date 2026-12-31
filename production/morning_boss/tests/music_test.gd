extends SceneTree
## 青团曲换段的无画面测试，不出声。
##   rules：用假唱机，按不同的血量走一遍，看换段的时刻和落点
##   fight：自动玩家真打一场，房间报出来的“战斗到了哪一步”顺序对不对；重来以后回到走近
##   files：四段音频都打得开，循环点在文件里面
## 不带参数全部跑。分段同时跑：-- rules files、-- fight、-- fight2

const Kit = preload("../../whitebox_room/tests/kit.gd")
const Room = preload("../room.gd")
const Score = preload("../music.gd")
const DT := 1.0 / 60.0

var kit := Kit.new(self)


## 只记位置的唱机。
class Fake:
	extends Node
	var piece := &""
	var spot := 0.0
	var ends := {}
	var log := []

	func at() -> float:
		return spot

	func play(name: StringName, from := 0.0, _rise := 0.0, _fall := 0.0) -> void:
		log.append([piece, spot, name, from])
		piece = name
		spot = from

	func leap(from: float, to: float, _fall := 0.0) -> void:
		play(piece, to + spot - from)

	func stop(_fall := 0.0) -> void:
		piece = &""

	func run() -> void:
		spot += DT
		if ends.has(piece) and spot >= ends[piece][0]:
			spot += ends[piece][1] - ends[piece][0]


class Fitted:
	extends "../room.gd"
	var words := PackedStringArray()

	func _init(options: PackedStringArray) -> void:
		words = options
		super._init()

	func _options() -> PackedStringArray:
		return words


func _initialize() -> void:
	await physics_frame
	var parts := OS.get_cmdline_user_args()
	if parts.is_empty():
		parts = PackedStringArray(["rules", "files", "fight", "fight2"])
	if "files" in parts:
		_files()
	if "rules" in parts:
		_rules()
	if "fight" in parts:
		await _fight(["foe=qingtuan", "demo", "seed=5"], [&"near", &"wake", &"wait", &"first", &"change", &"wait", &"second", &"won"])
	if "fight2" in parts:
		await _fight(["foe=qingtuan2", "demo", "seed=5"], [&"near", &"wait", &"second", &"won"])
	kit.finish("青团曲换段")


func _files() -> void:
	for name: StringName in Score.FILES:
		var row: Array = Score.FILES[name]
		var stream := AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(row[0]))
		kit.expect(stream != null, "%s 打得开" % name)
		if stream != null:
			kit.expect(row[1] < stream.get_length() - 5.0, "%s 的循环点在文件里" % name)
			if name in [&"one", &"two"]:
				var bars: float = (stream.get_length() - row[1]) / Score.BAR
				kit.expect(absf(bars - roundf(bars)) < 0.001, "%s 循环的长度是整小节：%.3f" % [name, bars])


## 从阶段开头放起，血按 share(第几秒) 掉，返回每次换段 [从第几小节, 到第几小节]。
func _play(where: StringName, seconds: float, share: Callable) -> Array:
	var deck := Fake.new()
	deck.ends = {&"one": [4.5 + 122 * Score.BAR, 52.5], &"two": [Score.ORIGIN[&"two"] + 132 * Score.BAR, Score.FILES[&"two"][1]]}
	var score := Score.new(deck)
	deck.play(&"one" if where == &"first" else &"two", Score.WAKE if where == &"first" else Score.BURST)
	deck.log.clear()
	var out := []
	for i in roundi(seconds / DT):
		score.step(where, share.call(i * DT))
		for row: Array in deck.log:
			var origin: float = Score.ORIGIN[row[2]]
			out.append([(row[1] - origin) / Score.BAR, (row[3] - origin) / Score.BAR, i * DT])
		deck.log.clear()
		deck.run()
	deck.free()
	return out


func _lands(out: Array, want: Array, words: String) -> void:
	var good := out.size() == want.size()
	for i in mini(out.size(), want.size()):
		var row: Array = out[i]
		# 换过去以后还在同一拍上，而且是从四小节一句的边上走的。
		good = good and absf(row[1] - want[i]) < 0.1 and absf(fposmod(row[0] - row[1] + 2.0, 4.0) - 2.0) < 0.001
	kit.expect(good, "%s：%s" % [words, out])


func _rules() -> void:
	# 期望都从 music.gd 里的数算出来，以后调血量和桥段长度不用改这里。
	var half := Score.FIRST_SHARE - 0.05
	var mid := (Score.BRIDGE_SHARE + Score.LAST_SHARE) * 0.5
	var low := Score.LAST_SHARE - 0.05
	var bridge := Score.BRIDGE_LIFT - Score.BRIDGE_BARS
	_lands(_play(&"first", 60.0, func(t: float) -> float: return 1.0 if t < 30.0 else half), [48], "一阶段掉到定好的血量，推进高潮")
	_lands(_play(&"first", 145.0, func(_t: float) -> float: return 1.0), [16, 16], "血还多就在平缓部分里绕")
	_lands(_play(&"first", 200.0, func(t: float) -> float: return 1.0 if t < 60.0 else half), [48], "掉到时正好快到推进，就顺着放完；绕回来以后再推一次高潮")
	_lands(_play(&"second", 60.0, func(t: float) -> float: return 1.0 if t < 10.0 else mid), [bridge], "二阶段先进桥段，再顺着进高潮")
	_lands(_play(&"second", 60.0, func(t: float) -> float: return 1.0 if t < 20.0 else low), [48, 82], "一下掉得很低，直接推高潮，喘息后再推最后高潮")
	_lands(_play(&"second", 170.0, func(_t: float) -> float: return 1.0), [], "二阶段一直不掉血就按原样放")
	var deck := Fake.new()
	var score := Score.new(deck)
	for i in 100:
		score.step(&"wake", (270 - i) * DT)
		deck.run()
	kit.expect(deck.log.size() == 1 and absf(deck.spot - 100 * DT) < 0.03, "苏醒演出和音乐同时走")
	for i in 40:
		score.step(&"wake", (66 - i) * DT)
		deck.run()
	kit.expect(deck.log.size() == 2 and absf(deck.spot - (4.5 - 26 * DT)) < 0.03, "跳过演出，音乐跟着跳，落地仍踩在点上")
	deck.free()


func _fight(words: Array, want: Array) -> void:
	var room := Fitted.new(PackedStringArray(words))
	room.live = false
	Room.Arena.seen = false
	root.add_child(room)
	room.set_physics_process(false)
	var seen: Array[StringName] = []
	var least := 1.0
	var from := Time.get_ticks_msec()
	for i in 60 * 400:
		room.session.battle.fighters.map(func(f: Node3D) -> void: f.hp = f.def.max_hp)
		room.advance()
		var now := room.moment()
		if seen.is_empty() or seen[-1] != now[0]:
			seen.append(now[0])
		if now[0] in [&"first", &"second"]:
			least = minf(least, now[1])
			if now[1] < 0.0 or now[1] > 1.0:
				kit.expect(false, "血量份额在 0 到 1 之间")
		if now[0] == &"won" or Time.get_ticks_msec() - from > 100000:
			break
		if i % 30 == 0:
			await physics_frame
	kit.expect(seen == want or seen.filter(func(w: StringName) -> bool: return w != &"wait") == want.filter(func(w: StringName) -> bool: return w != &"wait"), "一场打下来的顺序：%s" % [seen])
	room.session.restart()
	kit.expect(room.moment()[0] == &"near", "重来以后回到走近")
	room.queue_free()
	await physics_frame
