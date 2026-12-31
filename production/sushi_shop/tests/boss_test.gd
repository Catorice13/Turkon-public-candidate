extends SceneTree
## 首领房的检查，无画面跑，分几段，每段一分钟以内，可以同时开：
##   godot --headless --path turkon --script ../production/sushi_shop/tests/boss_test.gd -- 段名
## door   从店外走进来、锁门、完整开场、短版、按住跳过、演出时谁也不会受伤
## fight  从头打到赢，两种最后一只：声音、灯、展示柜、开门（可加 last=mango,roe 只跑这几只）
## duo    两个人从店外一路走到打赢
## ward   罩着时打不动，光纹从受击处荡开
## ult    四套绝技的声音
## view   转盘合击时镜头里看不看得见正在出手的那只，单人双人各一遍

const Host = preload("boss_host.gd")
const Kit = preload("../../whitebox_room/tests/sushi_kit.gd")
const Sound = preload("../sound.gd")
const Opening = preload("../view/opening.gd")
const InputFrame = preload("res://combat/input_frame.gd")
const Play = Opening.Arena.Play

var kit := Kit.new(self)
var bad := 0
var good := 0


func check(ok: bool, text: String) -> void:
	good += 1 if ok else 0
	bad += 0 if ok else 1
	if not ok:
		print("  ✗ ", text)


func _initialize() -> void:
	create_timer(170.0).timeout.connect(func() -> void:
		print("超时")
		quit(1))
	await process_frame
	var options := OS.get_cmdline_user_args()
	if "door" in options:
		await _door()
	if "fight" in options:
		var lasts := ["mango", "eel"]
		for option in options:
			if option.begins_with("last="):
				lasts = option.trim_prefix("last=").split(",")
		for last: String in lasts:
			await _fight(last)
	if "duo" in options:
		await _duo()
	if "ward" in options:
		await _ward()
	if "ult" in options:
		for last: String in ["mango", "roe", "eel", "avocado"]:
			await _ultimate(last)
	if "view" in options:
		await _view(1)
		await _view(2)
	print("%s：通过 %d，不通过 %d，%.0f 秒" % [" ".join(options), good, bad, Time.get_ticks_msec() / 1000.0])
	quit(1 if bad > 0 else 0)


func _host(asked: Array, play: Array[StringName], crew := 1) -> Host:
	var host := Host.new()
	host.asked = PackedStringArray(asked + ["demo"])
	host.crew = crew
	host.kit = kit
	host.play = play
	root.add_child(host)
	host.set_physics_process(false)
	await physics_frame
	await physics_frame
	host.sound.listening = true
	return host


func _keys(host: Host, key: String) -> Array:
	return host.sound.said.filter(func(row: Dictionary) -> bool: return row.key == key)


# --- 进店和开场 ---------------------------------------------------------

func _door() -> void:
	Host.BossArena.seen = false
	var host := await _host(["seed=5"], [&"still"])
	var arena := host.arena()
	var me: Node3D = host.session.battle.fighters[0]
	check(me.global_position.z > -1.0 and me.global_position.x > 6.0, "从店外走道东头开始")
	var before := 0
	while arena.clock < 0 and before < 1500:
		host.advance()
		before += 1
		check(host.place.shutter_down == 0.0, "没锁门之前卷帘是开着的") if arena.clock < 0 and before % 60 == 0 else null
	check(arena.clock >= 0, "自己走得进来，走进台桌里侧就开演")
	check(me.global_position.z < -5.4, "锁门时人已经在台桌里侧（z=%.1f）" % me.global_position.z)
	check(host.session.battle.encounter == null, "开演时规则还没开场")
	await _opening(host, Play.FULL)
	# 全倒下重来：演短的那版，声音和灯从头来过。
	host.immortal = false
	host.sound.said.clear()
	var again := false
	for k in 900:
		if not again:
			me.hurt(9999.0, Vector3.BACK, 0.0, 0.0, {})
		host.advance()
		again = again or host.session.battle.events.any(func(e: Dictionary) -> bool: return e.kind == &"restarted")
		if again and arena.clock < 0 and arena.wave == 0:
			break
	check(again, "倒下以后会重来")
	host.immortal = true
	host.enter()
	host.sound.said.clear()
	check(_until_opening(host), "重来以后还会锁门开演")
	await _opening(host, Play.BRIEF)
	host.free()
	await process_frame
	await _skip()


func _until_opening(host: Host) -> bool:
	for k in 200:
		if host.arena().clock >= 0:
			return true
		host.advance()
	return false


func _opening(host: Host, play: Arena_.Play) -> void:
	var arena := host.arena()
	var marks: Vector2i = Host.BossArena.MARKS[play]
	check(arena.play == play, "演的是该演的那一版")
	var me: Node3D = host.session.battle.fighters[0]
	var stood := me.global_position
	var spots := {}
	var worst := 0.0
	var where := ""
	var enemy := 0
	while arena.clock >= 0 and enemy < 600:
		enemy += 1
		host.advance()
		if arena.clock < 0:
			break
		if arena.holding():
			check(me.global_position.distance_to(stood) < 1.0, "演出时玩家站着不动，挪了 %.2f" % me.global_position.distance_to(stood)) if arena.clock % 40 == 0 else null
		var at := arena.clock
		if at == Opening.SLIDE[play].y + 2:
			for k in 4:
				var stand: Node3D = host.sushi._queue[Opening.LINE[k]][0]
				check(stand.visible and stand.get_node("Dome").visible, "滑到位时四只都罩着")
		if at == Opening.POSE[play] + 12:
			for k in 4:
				var stand: Node3D = host.sushi._queue[Opening.LINE[k]][0]
				check(not stand.get_node("Dome").visible, "亮相时盖子都掀了")
				check(host.camera.is_position_in_frustum(stand.global_position + Vector3.UP * 0.8), "亮相时四只都在画面里")
		if at < marks.y:
			check(host.session.battle.encounter == null, "跃下来之前规则没开场") if at % 30 == 0 else null
		# 交接前后，没轮到的那几只位置不许跳。
		var party: RefCounted = host.session.battle.encounter
		if party != null:
			for def: Resource in party.waiting:
				var here: Vector3 = host.sushi._queue[def.id][0].global_position
				if spots.has(def.id) and spots[def.id].distance_to(here) > worst:
					worst = spots[def.id].distance_to(here)
					where = "%s 第 %d 步" % [def.id, at]
				spots[def.id] = here
		else:
			for id: StringName in Opening.LINE:
				spots[id] = host.sushi._queue[id][0].global_position
	check(worst < 0.16, "绕场的几只接得上，最大一步挪了 %.2f 米（%s）" % [worst, where])
	# 声音对着画面上的那几步。
	var from: int = host.sound._tick - arena.landing() - arena.RETURN
	var base: int = _keys(host, "crouch")[0].tick - marks.x if not _keys(host, "crouch").is_empty() else 0
	check(base != 0, "蹲下那一声响了")
	for row: Array in [["slide_in", Opening.SLIDE[play].x], ["pose", Opening.POSE[play]], ["land", marks.y + 28]]:
		var heard := _keys(host, row[0])
		check(not heard.is_empty() and absi(heard[0].tick - base - row[1]) <= 1, "%s 对着第 %d 步，实际 %s" % [row[0], row[1], str(heard[0].tick - base) if not heard.is_empty() else "没响"])
	check(_keys(host, "dome_open").size() >= 4, "掀了四次盖（%d）" % _keys(host, "dome_open").size())
	check(_keys(host, "shutter_down").size() == 1 and _keys(host, "lamp").size() == 5, "卷帘一声、灯五声")
	check(from > 0 and host.place.shutter_down == 1.0, "演完卷帘已经落到底")
	check(host.place.levels.all(func(l: float) -> bool: return l > 0.98), "演完灯全亮了")


func _skip() -> void:
	var host := await _host(["seed=7"], [&"still"])
	host.enter()
	Host.BossArena.seen = false
	_until_opening(host)
	check(host.arena().play == Play.FULL, "没看过时演完整版")
	host.forced = func() -> InputFrame:
		var frame := InputFrame.new()
		frame.attack_held = true
		return frame
	var steps := 0
	# 进门就按着的不算，先松开一下。
	host.advance()
	host.forced = func() -> InputFrame: return InputFrame.new()
	host.advance()
	host.forced = func() -> InputFrame:
		var frame := InputFrame.new()
		frame.attack_held = true
		return frame
	while host.arena().clock < host.arena().marks().x - 10 and steps < 200:
		host.advance()
		steps += 1
	check(steps >= 29 and steps <= 34, "按住半秒跳过，按了 %d 步" % steps)
	host.forced = func() -> InputFrame: return InputFrame.new()
	for k in 80:
		host.advance()
	check(host.session.battle.encounter != null and not host.arena().holding(), "跳过以后照常开战")
	host.free()
	await process_frame


# --- 从头打到赢 ---------------------------------------------------------

func _fight(last: String) -> void:
	Host.BossArena.seen = true
	var order := ["roe", "avocado", "eel", "mango"].filter(func(word: String) -> bool: return word != last) + [last]
	var host := await _host(["cut", "seed=11", "order=" + ",".join(order)], [&"reader"])
	host.enter()
	var arena := host.arena()
	var party: RefCounted
	var most := 0
	var tells := {}
	var late := []
	var left := 4
	var raged := false
	for k in 60 * 420:
		host.advance()
		var battle := host.session.battle
		if battle.encounter != null:
			party = battle.encounter
		# 打得快一点，但每只都有机会把招放全。
		if party != null and k % 60 == 0:
			for one: Node3D in party.stage:
				if one.vulnerable() and one.vitals.hp > 40.0:
					one.vitals.hp -= one.def.max_hp * (0.012 if party.stage.size() > 1 else 0.022)
		var live := host.sound.voices.filter(func(v: Sound.Voice) -> bool: return v.until > host.sound._tick)
		most = maxi(most, live.size())
		if host.place.last != null and not raged and host.place._rage >= 1.0:
			raged = true
			check(host.place.pace < 0.5 and host.place._beams[0].visible, "狂暴时带子停下、射灯追着它")
			check(host.place.levels.all(func(l: float) -> bool: return l < 0.6), "狂暴时别的灯压暗")
		if party != null and party.beaten.size() > 4 - left:
			left = 4 - party.beaten.size()
			for i in 20:
				host.advance()
			for kind: StringName in host.place.shop.niches:
				check(host.place.shop.niches[kind][2].visible == (kind in party.beaten), "展示柜 %s 那一格对得上" % kind)
		if arena.phase == arena.Phase.CLEARED:
			break
	check(raged, "最后一只进了狂暴")
	check(arena.phase == arena.Phase.CLEARED, "打得赢（第 %d 步）" % host.ticks)
	for k in 150:
		host.advance()
	check(host.place.shutter_down == 0.0 and not arena.locked(), "打赢以后门打开")
	check(host.place.levels.all(func(l: float) -> bool: return l > 1.1), "打赢以后灯全亮")
	check(_keys(host, "won").size() == 1 and _keys(host, "shutter_up").size() == 1, "获胜一声、卷帘升起一声")
	check(_keys(host, "thrown").size() == 4 and _keys(host, "case").size() == 4, "打飞四声、展示柜四声（%d、%d）" % [_keys(host, "thrown").size(), _keys(host, "case").size()])
	check(_keys(host, "rage").size() == 1 and _keys(host, "rage_wind").size() == 1, "爆火只响一次")
	check(most <= Sound.VOICES, "同时最多 %d 声" % most)
	var heard := {}
	for row: Dictionary in host.sound.said:
		heard[row.key] = heard.get(row.key, 0) + 1
	print("  最后一只 %s：%d 步，最多同时 %d 声，响过 %d 种。没响过：%s" % [last, host.ticks, most, heard.size(), " ".join(host.sound.bank.keys().filter(func(key: String) -> bool: return not heard.has(key) and not key.ends_with("_loop")))])
	_aligned(host)
	host.free()
	await process_frame


## 两个人从店外一路走进来，看完开场，打赢，门打开。
func _duo() -> void:
	Host.BossArena.seen = false
	var host := await _host(["seed=9", "duo"], [&"reader"], 2)
	var arena := host.arena()
	for k in 60 * 300:
		host.advance()
		if arena.clock == 0:
			check(host.session.battle.fighters.all(func(f: Node3D) -> bool: return f.global_position.z < -5.0), "锁门时两个人都进来了")
		elif arena.clock == Opening.POSE[Play.FULL] + 12:
			check(Opening.LINE.all(func(id: StringName) -> bool: return host.camera.is_position_in_frustum(host.sushi._queue[id][0].global_position + Vector3.UP * 0.8)), "双人时合照也全在画面里")
		var party: RefCounted = host.session.battle.encounter
		if party != null and k % 60 == 0:
			for one: Node3D in party.stage:
				if one.vulnerable() and one.vitals.hp > 40.0:
					one.vitals.hp -= one.def.max_hp * 0.03
		if arena.phase == arena.Phase.CLEARED and host.place.shutter_down == 0.0:
			break
	check(arena.phase == arena.Phase.CLEARED and host.place.shutter_down == 0.0, "双人打得赢，门打开（第 %d 步）" % host.ticks)
	host.free()
	await process_frame


## 罩着的时候打它：不掉血，光纹从受击处荡开，听得见敲在罩子上。
func _ward() -> void:
	Host.BossArena.seen = true
	var host := await _host(["cut", "seed=3"], [])
	host.enter()
	var battle := host.session.battle
	host.forced = func() -> InputFrame:
		var frame := InputFrame.new()
		frame.attack_held = host.ticks % 24 < 3
		frame.attack = host.ticks % 24 == 0
		if battle.encounter != null:
			for one: Node3D in battle.encounter.stage:
				if one.state == one.State.OPENING:
					battle.fighters[0].global_position = one.global_position + Vector3(0, 0, 1.7)
					frame.aim = Vector3(0, 0, -1)
		return frame
	var ringed := false
	var full := true
	for k in 260:
		host.advance()
		if battle.encounter == null:
			continue
		for one: Node3D in battle.encounter.stage:
			if one.state == one.State.OPENING:
				full = full and one.vitals.hp == one.def.max_hp
				if host.foe_views.has(one) and host.foe_views[one]._actor._spot != Vector3.ZERO:
					ringed = true
					check(host.foe_views[one]._actor._spot.z > 0.0 or host.foe_views[one]._actor._spot.length() < 1.4, "光纹从罩面上起") if k % 30 == 0 else null
	check(full, "罩着时一点血不掉")
	check(ringed, "罩子挨打，光纹从受击处荡开")
	check(not _keys(host, "dome_hit").is_empty(), "听得见敲在罩子上（%d 声）" % _keys(host, "dome_hit").size())
	host.free()
	await process_frame


## 四套绝技各放一遍：蓄力、每一轮、每一拍都有声音。
func _ultimate(last: String) -> void:
	Host.BossArena.seen = true
	var host := await _host(["cut", "seed=3", "last=" + last, "ult"], [&"reader"])
	host.enter()
	for k in 1700:
		host.advance()
		if host.session.battle.encounter != null:
			for one: Node3D in host.session.battle.encounter.stage:
				one.vitals.hp = one.def.max_hp
	var need: Dictionary = {"mango": {"mango_encore_wind": 1, "mango_beat": 3}, "roe": {"roe_shades_wind": 1, "roe_smoke": 1, "roe_star": 4},
		"eel": {"eel_surge_wind": 3, "eel_surge": 3}, "avocado": {"avocado_duel_wind": 1, "avocado_duel": 1}}[last]
	for key: String in need:
		check(_keys(host, key).size() >= need[key], "%s 绝技里 %s 响了 %d 次" % [last, key, _keys(host, key).size()])
	_aligned(host)
	var heard := {}
	for row: Dictionary in host.sound.said:
		heard[row.key] = heard.get(row.key, 0) + 1
	print("  ", last, "：", heard)
	host.free()
	await process_frame


## 每一声提示放完的那一步，正好是出手那一步。
func _aligned(host: Host) -> void:
	var pairs := {"mango_slices_wind": "mango_slices", "mango_row_wind": "mango_row", "roe_string_wind": "roe_shot", "roe_big_wind": "roe_big", "roe_spray_wind": "roe_spray",
		"eel_charge_wind": "eel_charge", "eel_again_wind": "eel_charge", "eel_wave_wind": "eel_wave", "eel_surge_wind": "eel_surge", "avocado_bombs_wind": "avocado_lob", "avocado_bowl_wind": "avocado_bowl", "avocado_duel_wind": "avocado_duel"}
	for wind: String in pairs:
		var off := []
		var count := 0
		for row in _keys(host, wind):
			var ends: float = row.tick + host.sound.bank[wind][0].get_length() / row.speed * 60.0
			var after := _keys(host, pairs[wind]).filter(func(one: Dictionary) -> bool: return absf(one.tick - ends) < 40.0)
			if after.is_empty():
				continue
			count += 1
			var gap: float = INF
			for one: Dictionary in after:
				gap = one.tick - ends if absf(one.tick - ends) < absf(gap) else gap
			off.append(gap)
		if count > 0:
			off.sort()
			var middle: float = off[off.size() / 2]
			check(absf(middle) <= 2.0, "%s 放完和出手差 %.1f 步" % [wind, middle])


# --- 转盘合击的镜头 -----------------------------------------------------

func _view(crew: int) -> void:
	var seen := 0
	var all := 0
	var edge := 0
	var shut := 0
	var marked := 0
	var near := 0
	var near_all := 0
	for at: Vector3 in [Vector3(0, 0, -15.5), Vector3(-9.0, 0, -9.0), Vector3(9.0, 0, -22.0)]:
		var host := await _host(["cut", "seed=%d" % (20 + int(at.x)), "duo" if crew == 2 else "solo"], [&"still"], crew)
		host.enter()
		var party: RefCounted
		for k in 60 * 60:
			var fighters := host.session.battle.fighters
			for i in fighters.size():
				if host.session.battle.encounter != null:
					fighters[i].global_position = at + Vector3(2.4 * i, 0, 0)
			host.advance()
			party = host.session.battle.encounter
			if party == null:
				continue
			var who := host.rider()
			if who == null or party.turn == null or who.run == null:
				if all > 0 and party.part == party.Part.TURNS and k > 400 and party._throws > 0:
					break
				continue
			if who.run.clock == who.run.def.first_open():
				all += 1
				var size := host.camera.get_viewport().get_visible_rect().size
				var spot := host.camera.unproject_position(who.global_position + Vector3.UP * 0.9) / size
				var inside := spot.x > 0.0 and spot.x < 1.0 and spot.y > 0.11 and spot.y < 1.0
				seen += 1 if inside else 0
				if fighters.all(func(f: Node3D) -> bool: return f.global_position.distance_to(who.global_position) < 15.0):
					near_all += 1
					near += 1 if inside else 0
				marked += 1 if not inside and host.mark.visible else 0
				if not inside:
					print("    看不见：人在 %s，寿司在 %s，画面 %s，画高 %.1f" % [at, who.global_position, spot, host.camera.size])
				for fighter in fighters:
					var me := host.camera.unproject_position(fighter.global_position + Vector3.UP * 0.6) / size
					shut += 1
					edge += 1 if minf(minf(me.x, 1.0 - me.x), minf(me.y, 1.0 - me.y)) < 0.05 else 0
		host.free()
		await process_frame
	print("  %d 人：出手 %d 次，画面里 %d 次，其余有边上小标记的 %d 次；玩家贴边 %d/%d" % [crew, all, seen, marked, edge, shut])
	check(all >= 6, "转盘出手的次数够看")
	check(near == near_all and near_all > 0, "离得不远时，转台上出手的一定在画面里（%d/%d）" % [near, near_all])
	check(seen + marked == all, "太远够不着的，画面边上有小标记")
	check(edge == 0, "照顾寿司时没把玩家挤到边上")


const Arena_ = preload("../boss_arena.gd")
