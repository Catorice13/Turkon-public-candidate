extends SceneTree
## 无画面跑一段，把每一声响在第几步、多大、偏哪边记下来，交给 tests/mix.py 离线混成声音文件，听到的和游戏里一致。
## 用法：… --script boss_listen.gd -- out=文件.json steps=N [first=第几步开始记] 房间参数…

const Host = preload("boss_host.gd")
const Kit = preload("../../whitebox_room/tests/sushi_kit.gd")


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
	root.add_child(host)
	host.set_physics_process(false)
	await physics_frame
	await physics_frame
	host.sound.listening = true
	host.enter()
	while host.arena().clock < 0 and not "cut" in asked:
		host.advance()
	var from := host.sound._tick
	for k in steps:
		host.advance()
	var rows := []
	for row in host.sound.said:
		rows.append([row.tick - from, row.key, row.take, row.db, row.speed, row.side, row.get("cut", -1) - from if row.has("cut") else -1])
	var hums := []
	for row in host.sound.hums:
		hums.append([row[0] - from] + row.slice(1))
	var file := FileAccess.open(out, FileAccess.WRITE)
	file.store_string(JSON.stringify({"steps": steps, "said": rows, "hums": hums}))
	file.close()
	print("记了 %d 声" % rows.size())
	quit()
