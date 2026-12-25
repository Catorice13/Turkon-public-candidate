extends SceneTree
## 批量生成地图，逐张检查，并统计分布。默认一万张，用全部核心同时算：
##   -- count=10000 from=0
const Maker = preload("res://floors/floor_maker.gd")
const Plan = preload("res://floors/floor_plan.gd")
const Rules = preload("res://floors/floor_rules.gd")
const Check = preload("plan_check.gd")
const RULES = preload("res://floors/rules_default.tres")
const BLOCK := 50
var _from := 0
var _notes: Array = []


func _initialize() -> void:
	var count := 10000
	for option in OS.get_cmdline_user_args():
		if option.begins_with("count="):
			count = int(option.trim_prefix("count="))
		elif option.begins_with("from="):
			_from = int(option.trim_prefix("from="))
	_speed()
	var missed := _spoiled()
	var blocks := ceili(count / float(BLOCK))
	_notes.resize(blocks)
	var began := Time.get_ticks_msec()
	var task := WorkerThreadPool.add_group_task(_block, blocks, maxi(1, OS.get_processor_count() - 2), true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var failed := _report(blocks * BLOCK, (Time.get_ticks_msec() - began) / 1000.0)
	quit(1 if failed + missed > 0 else 0)


## 耗时单独测，不和别的线程抢。
func _speed() -> void:
	var times := PackedFloat32Array()
	for i in 400:
		var began := Time.get_ticks_usec()
		Maker.make(RULES, 900000 + i)
		times.append((Time.get_ticks_usec() - began) / 1000.0)
	times.sort()
	var sum := 0.0
	for ms in times:
		sum += ms
	print("生成一张图：平均 %.1f 毫秒，99%% 在 %.1f 毫秒内，最慢 %.1f 毫秒（单线程 400 张）" % [sum / times.size(), times[395], times[-1]])


## 故意弄坏地图，检查必须报出来，否则“全部通过”没有意义。
func _spoiled() -> int:
	var spoils := {
		"把一间房挪到另一间上面": func(p: Plan) -> void:
			p.rooms[2].outline = p.rooms[1].outline.duplicate(),
		"单向门反过来": func(p: Plan) -> void:
			var link := p.one_way()
			var a := link.a
			link.a = link.b
			link.b = a
			link.points.reverse(),
		"两个地块之间多一条路": func(p: Plan) -> void:
			p.secret().way = Plan.Way.OPEN,
		"切断通往首领的路": func(p: Plan) -> void:
			p.links[p.rooms[p.boss].links[0]].a = p.boss,
		"门开到墙角": func(p: Plan) -> void:
			var room := p.rooms[p.links[0].b]
			p.links[0].points[-1] = room.outline[0],
		"走廊伸进别的房间": func(p: Plan) -> void:
			p.links[0].points[-1] = p.rooms[p.boss].center(),
		"起点直通首领": func(p: Plan) -> void:
			p.links[0].b = p.boss,
		"战斗房太小": func(p: Plan) -> void:
			for room in p.rooms:
				if room.kind == Plan.Kind.FIGHT:
					var middle := room.center()
					for i in room.outline.size():
						room.outline[i] = middle + (room.outline[i] - middle) * 0.5}
	var missed := 0
	for what: String in spoils:
		var caught := 0
		for i in 20:
			var plan := Maker.make(RULES, 5000 + i)
			spoils[what].call(plan)
			caught += int(not Check.problems(plan).is_empty())
		print("  %s 检查器能发现“%s”：20 张里报出 %d 张" % ["通过" if caught == 20 else "失败", what, caught])
		missed += int(caught < 20)
	return missed


func _block(index: int) -> void:
	var notes := []
	for i in BLOCK:
		var seed_value := _from + index * BLOCK + i
		var plan := Maker.make(RULES, seed_value)
		var wrong := Check.problems(plan)
		if i % 5 == 0 and wrong.is_empty() and Maker.make(RULES, seed_value).fingerprint() != plan.fingerprint():
			wrong.append("同一种子两次结果不同")
		var note := {"seed": seed_value, "wrong": wrong}
		if plan != null:
			note.merge(_measure(plan))
		notes.append(note)
	_notes[index] = notes


func _measure(plan: Plan) -> Dictionary:
	var order := plan.boss_order()
	# 按走廊长度和房间中心估算步行距离，看首领是不是最远的一间。
	var far := PackedFloat32Array()
	far.resize(plan.rooms.size())
	far.fill(INF)
	far[plan.start] = 0.0
	for turn in plan.rooms.size():
		for link in plan.links:
			if link.way == Plan.Way.SECRET:
				continue
			var a := plan.rooms[link.a].center().distance_to(link.points[0])
			var b := plan.rooms[link.b].center().distance_to(link.points[-1])
			var step := a + link.length() + b
			far[link.b] = minf(far[link.b], far[link.a] + step)
			if link.way != Plan.Way.ONE_WAY:
				far[link.a] = minf(far[link.a], far[link.b] + step)
	var further := 0
	for d in far:
		further += int(d > far[plan.boss] + 0.1)
	var box := Rect2(plan.rooms[0].bounds)
	for room in plan.rooms:
		box = box.merge(Rect2(room.bounds))
	var loops := plan.links.size() - 2 - (plan.rooms.size() - 2)
	return {"战斗房": plan.count(Plan.Kind.FIGHT), "奖励房": plan.count(Plan.Kind.REWARD), "事件房": plan.count(Plan.Kind.EVENT),
		"总房间": plan.rooms.size(), "首领是第几间": order, "不用去的房间": plan.rooms.size() - order, "环路": loops,
		"比首领更远的房间": further, "第一地块房间": plan.rooms.filter(func(r: Plan.Room) -> bool: return r.plot == 0).size(),
		"重试次数": mini(plan.retries, 10), "print": plan.fingerprint(), "walk": far[plan.boss], "long": maxf(box.size.x, box.size.y), "short": minf(box.size.x, box.size.y),
		"secret": plan.secret().length(), "one_way": plan.one_way().length(), "near": plan.boss_order(true)}


func _report(count: int, seconds: float) -> int:
	var tables := {}
	var kinds := {}
	var failed := 0
	var prints := {}
	var sums := {}
	var straight := 0
	var whole := 0
	var corner := 0
	for block: Array in _notes:
		for note: Dictionary in block:
			if not note.wrong.is_empty():
				failed += 1
				for words: String in note.wrong:
					var kind := RegEx.create_from_string("\\d+").sub(words, "N", true)
					kinds.get_or_add(kind, []).append(note.seed)
			if not note.has("print"):
				continue
			prints[note.print] = true
			for key: String in note:
				if key in ["seed", "wrong", "print"]:
					continue
				if key in ["walk", "long", "short", "secret", "one_way", "near"]:
					var row: Array = sums.get_or_add(key, [0.0, INF, -INF])
					row[0] += note[key] / count
					row[1] = minf(row[1], note[key])
					row[2] = maxf(row[2], note[key])
				else:
					var table: Dictionary = tables.get_or_add(key, {})
					table[note[key]] = table.get(note[key], 0) + 1
			straight += int(note["首领是第几间"] == 4 and note["不用去的房间"] >= 2)
			whole += int(note["不用去的房间"] <= 2)
			corner += int(note["比首领更远的房间"] == 0)
	print("检查 %d 张图，用时 %.1f 秒" % [count, seconds])
	for key: String in tables:
		var table: Dictionary = tables[key]
		table.sort()
		var parts := PackedStringArray()
		for n: int in table:
			parts.append("%d：%.1f%%" % [n, table[n] * 100.0 / count])
		print("  %s  %s" % [key, "  ".join(parts)])
	print("  直奔首领型（首领第 4 间，另有两间以上支路）%.1f%%；几乎走满型（最多两间不用去）%.1f%%；首领是离起点最远的一间 %.1f%%" % [straight * 100.0 / count, whole * 100.0 / count, corner * 100.0 / count])
	for row: Array in [["walk", "起点走到首领"], ["long", "整层长边"], ["short", "整层短边"], ["one_way", "单向门走廊"], ["secret", "暗门走廊"]]:
		print("  %s：平均 %.0f 米，%.0f–%.0f 米" % [row[1], sums[row[0]][0], sums[row[0]][1], sums[row[0]][2]])
	print("  %s %d 张里有 %d 张不同" % ["通过" if prints.size() == count else "失败", count, prints.size()])
	print("  %s 逐张检查：%d 张有问题" % ["通过" if failed == 0 else "失败", failed])
	for kind: String in kinds:
		print("    失败 %s：%d 张，例如种子 %s" % [kind, kinds[kind].size(), kinds[kind].slice(0, 5)])
	return failed + int(prints.size() != count)
