extends SceneTree
## 用真唱机把每种换段都走一遍，录成 wav，用来听接头。无画面，按真实时间走，别加 --fixed-fps。
##   -- out=文件.wav first    走近、苏醒、一阶段；second 是换阶段、二阶段、收尾
## 时长是随手编的，只为了把接头都走到，不代表真实战斗。

const Deck = preload("../../music/deck.gd")
const Score = preload("../music.gd")
const DT := 1.0 / 60.0
## [哪一步, 多少秒, 数值从多少, 到多少]
const TAKES := {
	"first": [[&"near", 7.0, 0.0, 0.0], [&"wake", 2.0, 4.5, 2.5], [&"wake", 0.6, 0.6, 0.0], [&"first", 14.0, 1.0, 0.8], [&"first", 14.0, 0.45, 0.4], [&"change", 2.0, 0.0, 2.0]],
	"second": [[&"first", 2.0, 0.3, 0.1], [&"change", 2.5, 0.0, 2.5], [&"second", 10.0, 1.0, 0.7], [&"second", 27.0, 0.5, 0.3], [&"won", 14.0, 0.0, 0.0]],
}

func _initialize() -> void:
	var out := ""
	var fight: Array = TAKES["second" if "second" in OS.get_cmdline_user_args() else "first"]
	for word in OS.get_cmdline_user_args():
		if word.begins_with("out="):
			out = word.trim_prefix("out=")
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
	var spent := 0.0
	for row: Array in fight:
		var last := 0.0
		while true:
			var now := (Time.get_ticks_usec() - began) / 1e6 - spent
			if now >= row[1]:
				break
			score.step(row[0], lerpf(row[2], row[3], now / row[1]))
			deck.advance(now - last)
			last = now
			if score.news != "":
				print("%6.2f  %s（%s）" % [spent + now, score.news, score.label()])
				score.news = ""
			await physics_frame
		spent += row[1]
	tape.set_recording_active(false)
	tape.get_recording().save_to_wav(out)
	print("录好 %.1f 秒" % tape.get_recording().get_length())
	quit()
