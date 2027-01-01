extends SceneTree
## 用真唱机把每种换段都走一遍，录成 wav，用来听接头。无画面，按真实时间走，别加 --fixed-fps。
##   -- out=文件.wav open     店外、开场、四只都在、倒一只、倒两只
##   -- out=文件.wav last=谁  从混战第三层进它的狂暴，放一次绝技，打赢
## 时长是随手编的，只为了把接头都走到，不代表真实战斗。

const Deck = preload("../../music/deck.gd")
const Score = preload("../music.gd")
const DT := 1.0 / 60.0


func _initialize() -> void:
	var out := ""
	var last := &""
	for word in OS.get_cmdline_user_args():
		if word.begins_with("out="):
			out = word.trim_prefix("out=")
		elif word.begins_with("last="):
			last = StringName(word.trim_prefix("last="))
	# [多少秒, 战况, 这一段开头的事件]；intro 的 clock 从 from 走起
	var rows := [
		[5.0, {"where": &"shop"}], [1.6, {"where": &"intro", "from": 0, "brief": false}], [0.87, {"where": &"intro", "from": 214, "brief": false}],
		[9.0, {"where": &"fight", "down": []}], [11.0, {"where": &"fight", "down": [&"roe"]}], [11.0, {"where": &"fight", "down": [&"roe", &"eel"]}],
	]
	if last != &"":
		var gone: Array = Score.BAND.slice(1).filter(func(w: StringName) -> bool: return w != last)
		rows = [[1.0, {"where": &"fight", "down": gone.slice(0, 2)}], [6.0, {"where": &"fight", "down": gone}], [22.0, {"where": &"rage", "who": last, "ultimate": false}, {"kind": &"enraged", "ticks": 90}],
			[6.0, {"where": &"rage", "who": last, "ultimate": true}], [5.0, {"where": &"rage", "who": last, "ultimate": false}], [9.0, {"where": &"won"}]]
	var deck := Deck.new()
	root.add_child(deck)
	deck.setup(Score.FILES)
	deck.volume = 0.0
	var score := Score.new(deck)
	var tape := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, tape)
	await physics_frame
	tape.set_recording_active(true)
	var began := Time.get_ticks_usec()
	var steps := 0
	var spent := 0.0
	for row: Array in rows:
		var done := 0
		var total := roundi(row[0] / DT)
		while done < total:
			# 规则按每秒六十步走，机器慢了就一次补几步。
			while steps < (Time.get_ticks_usec() - began) / 1e6 / DT and done < total:
				var now: Dictionary = row[1]
				if now.has("from"):
					now.clock = now.from + done
				score.step(now, [row[2]] if row.size() > 2 and done == 0 else [])
				deck.advance(DT)
				if score.news != "":
					print("%6.2f  %s（%s）" % [steps * DT, score.news, score.label()])
					score.news = ""
				steps += 1
				done += 1
			await physics_frame
		spent += row[0]
	tape.set_recording_active(false)
	tape.get_recording().save_to_wav(out)
	print("录好 %.1f 秒" % tape.get_recording().get_length())
	quit()
