extends SceneTree
## 泗寿司曲换段的无画面检查，不出声。
##   files：所有音频都打得开，分轨一样长，循环是整小节，结构和 production/music/sushi 写出来的一致
##   rules：用假唱机按各种战况走一遍，看换段的时刻和落点
##   fight last=谁（或 last=mango,roe,eel,avocado 从头打，按这个顺序上场）：自动玩家真打一场，房间报出来的“战斗到了哪一步”顺序对不对
## 不带参数跑 files 和 rules。分段同时跑：-- files rules、-- fight last=mango、-- fight last=roe …

const Kit = preload("../../whitebox_room/tests/sushi_kit.gd")
const Host = preload("boss_host.gd")
const Score = preload("../music.gd")
const Deck = preload("../../music/deck.gd")
const DT := 1.0 / 60.0

var kit := Kit.new(self)


## 只记位置的唱机。
class Fake:
	extends Node
	var piece := &""
	var spot := 0.0
	var log := []
	var levels := {}
	var under := 0.0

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

	func blend(_name: StringName, i: int, db: float, _seconds := 0.0) -> void:
		levels[i] = db

	func duck(db: float) -> void:
		under = db

	func run() -> void:
		spot += DT
		if piece == &"fight" and spot >= 153.6:
			spot -= 51.2


func _initialize() -> void:
	await physics_frame
	var parts := OS.get_cmdline_user_args()
	if parts.is_empty():
		parts = PackedStringArray(["files", "rules"])
	if "files" in parts:
		_files()
	if "rules" in parts:
		_rules()
	if "fight" in parts:
		for word in parts:
			if word.begins_with("last="):
				await _fight(word.trim_prefix("last="))
	kit.finish("泗寿司曲换段")


func _files() -> void:
	var all := Score.FILES
	for name: StringName in all:
		var row: Array = all[name]
		var long := -1.0
		for file: String in row[0] if row[0] is Array else [row[0]]:
			var stream := AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(file))
			if stream == null:
				kit.expect(false, "%s 打不开" % file)
				continue
			if long >= 0.0 and absf(stream.get_length() - long) > 0.0001:
				kit.expect(false, "%s 的分轨不一样长" % name)
			long = stream.get_length()
		kit.expect(long > row[1] and long > 0.0, "%s 打得开，循环点在文件里（%.1f 秒）" % [name, long])
		if Score.BAR.has(name):
			var bars: float = (long - row[1]) / Score.BAR[name]
			kit.expect(absf(bars - roundf(bars)) < 0.001, "%s 循环的长度是整小节：%.4f" % [name, bars])
			if name == &"fight":
				kit.expect(absf(long - Score.PART * Score.LAYERS * Score.BAR[name]) < 0.001, "混战正好三层")


func _run(score: Score, deck: Fake, now: Dictionary, seconds: float, events := []) -> Array:
	deck.log.clear()
	for i in maxi(roundi(seconds / DT), 1):
		score.step(now, events if i == 0 else [])
		deck.run()
	return deck.log.duplicate()


func _rules() -> void:
	var deck := Fake.new()
	var score := Score.new(deck)
	_run(score, deck, {"where": &"shop"}, 3.0)
	kit.expect(deck.log.size() == 1 and deck.piece == &"shop", "店外放爵士")
	# 开场演出，第 100 步跳过，接到蹲下前
	deck.log.clear()
	for clock: int in range(0, 100) + range(214, 266):
		score.step({"where": &"intro", "clock": clock, "brief": false})
		deck.run()
	kit.expect(deck.log.size() == 2 and deck.log[0][2] == &"intro_full", "开场只对拍一次：%s" % [deck.log])
	# 四只都在，绕满一层
	var out := _run(score, deck, {"where": &"fight", "down": []}, 55.0)
	kit.expect(out.size() == 2 and out[0][2] == &"fight" and out[0][3] == 0.0 and absf(out[1][1] - 51.2) < 0.03 and absf(out[1][3]) < 0.03, "一只没倒就绕第一层：%s" % [out])
	out = _run(score, deck, {"where": &"fight", "down": [&"roe"]}, 10.0)
	kit.expect(out.size() == 1 and absf(fposmod(out[0][1] + 0.1, 3.2) - 0.1) < 0.45 and absf(out[0][3] - 51.2) < 0.45, "倒一只，两小节内进副歌：%s" % [out])
	kit.expect(absf(fposmod(out[0][1] - out[0][3] + 1.6, 3.2) - 1.6) < 0.001, "换过去还在同一拍上")
	kit.expect(deck.levels == {1: 1.0, 2: Deck.SILENT, 3: 1.0, 4: 1.0}, "鱼籽倒了，三味线收掉：%s" % deck.levels)
	out = _run(score, deck, {"where": &"fight", "down": [&"roe", &"eel"]}, 120.0)
	kit.expect(out.size() == 1 and absf(out[0][3] - 102.4) < 0.45, "倒两只进第三层，之后交给文件自己循环：%s" % [out])
	kit.expect(deck.levels[1] > 1.0, "人少了，剩下的乐器加一点")
	for who: StringName in Score.BAND.slice(1):
		_run(score, deck, {"where": &"fight", "down": [&"a", &"b", &"c"]}, 1.0)
		deck.log.clear()
		var boom := 0.0
		for i in 120:
			score.step({"where": &"rage", "who": who, "ultimate": false}, [{"kind": &"enraged", "ticks": 90}] if i == 0 else [])
			if i == 90:
				boom = deck.spot
			deck.run()
		kit.expect(deck.log.size() == 1 and deck.piece == who and absf(boom - Score.PRE) < 0.02, "%s 爆火落在第 0 小节：%.3f" % [who, boom])
		_run(score, deck, {"where": &"rage", "who": who, "ultimate": false}, 8.0)
		out = _run(score, deck, {"where": &"rage", "who": who, "ultimate": true}, 8.0)
		kit.expect(out.is_empty() and deck.under < 0.0, "%s 放绝技，曲子不断，压低一点" % who)
		out = _run(score, deck, {"where": &"rage", "who": who, "ultimate": false}, 1.0)
		kit.expect(out.is_empty() and deck.under == 0.0, "%s 放完放回去" % who)
	_run(score, deck, {"where": &"won"}, 3.0)
	kit.expect(deck.piece == &"end", "打赢放收尾")
	_run(score, deck, {"where": &"shop"}, 0.1)
	kit.expect(deck.piece == &"shop", "重来以后回到店外")
	_run(score, deck, {"where": &"fight", "down": []}, 1.0)
	_run(score, deck, {"where": &"lost"}, 1.0)
	kit.expect(deck.piece == &"", "全员倒下就渐隐")
	# 狂暴等得比引子久：先让混战接着放
	_run(score, deck, {"where": &"fight", "down": []}, 1.0)
	_run(score, deck, {"where": &"rage", "who": &"eel", "ultimate": false}, 1.0, [{"kind": &"enraged", "ticks": 180}])
	kit.expect(deck.piece == &"fight", "离爆火还早就不换")
	_run(score, deck, {"where": &"rage", "who": &"eel", "ultimate": false}, 2.0)
	kit.expect(deck.piece == &"eel" and absf(deck.spot - Score.PRE) < 0.05, "爆火照样踩在点上：%.2f" % deck.spot)
	deck.free()


func _fight(last: String) -> void:
	var room := Host.new()
	room.asked = PackedStringArray(["order=" + last, "seed=5"]) if last.contains(",") else PackedStringArray(["last=" + last, "seed=5"])
	room.play = [&"reader"]
	room.kit = kit
	Host.BossArena.seen = false
	root.add_child(room)
	room.set_physics_process(false)
	room.enter()
	var deck := Fake.new()
	var score := Score.new(deck)
	var seen: Array = []
	var news: Array = []
	var began := Time.get_ticks_msec()
	for i in 60 * 400:
		room.advance()
		# 血掉得快一点，但每只都有机会出招。
		var party: RefCounted = room.session.battle.encounter
		if party != null and i % 60 == 0:
			for one: Node3D in party.stage:
				if one.vulnerable() and one.vitals.hp > 40.0:
					one.vitals.hp -= one.def.max_hp * (0.012 if party.stage.size() > 1 else 0.022)
		var now := room.moment()
		score.step(now, room.session.battle.events)
		deck.run()
		if score.news != "":
			news.append("%.0f秒 %s" % [i / 60.0, score.news])
			score.news = ""
		var words := String(now.where) + (str(now.down.size()) if now.where == &"fight" else "")
		if seen.is_empty() or seen[-1] != words:
			seen.append(words)
		if now.where == &"won" or Time.get_ticks_msec() - began > 85000:
			break
		if i % 30 == 0:
			await physics_frame
	print("  换段：", news)
	var want := ["shop", "intro", "fight0", "fight1", "fight2", "fight3", "rage", "won"] if last.contains(",") else ["shop", "rage", "won"]
	kit.expect(seen.filter(func(w: String) -> bool: return w != "wait" and (w != "fight3" or "fight3" in want)) == want.filter(func(w: String) -> bool: return w in seen or w != "fight3"), "一场打下来的顺序：%s" % [seen])
	kit.expect(seen.slice(-2) == ["rage", "won"], "最后一击和收尾之间不空拍")
	kit.expect(deck.log.map(func(r: Array) -> StringName: return r[2])[-2] in Score.BAND and deck.piece == &"end", "狂暴换成它自己的曲子，打赢收尾")
	deck.free()
	room.queue_free()
	await physics_frame
