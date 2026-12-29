extends SceneTree
## 过场、预热和换层。分段参数：
##   order    过场机制本身：盖住才动工，备齐才放行，准备慢就继续播
##   race     仅宿主机显式运行：连续交接 4 万个立即返回的后台任务
##   floors   连续换十多层，节点数和内存不涨，旧的一层在幕布后面才拆
##   warm     自动玩家从起点打到下一层，途中出现的每种材质都预热过
const FLOOR = preload("../floor.tscn")
const Kit = preload("kit.gd")
const Crossing = preload("res://crossing/crossing.gd")
const WarmUp = preload("res://crossing/warm_up.gd")
## 连续换这么多层。
const FLOORS := 41

var kit: Kit


## 不画东西的幕布，合上和揭开各要五帧。
class Blind:
	extends Node
	var cover := 0
	var way := 0
	var ratios := PackedFloat32Array()

	func _process(_delta: float) -> void:
		cover = clampi(cover + way, 0, 5)

	func close() -> void:
		way = 1

	func open() -> void:
		way = -1

	func closed() -> bool:
		return cover == 5

	func opened() -> bool:
		return cover == 0

	func show_progress(ratio: float) -> void:
		ratios.append(ratio)


func _initialize() -> void:
	var parts := OS.get_cmdline_user_args()
	if "race" in parts and not preload("../../pressure_host.gd").allowed(false):
		quit(2)
		return
	kit = Kit.new(self)
	await process_frame
	if "race" in parts:
		_race()
	if parts.is_empty() or "order" in parts:
		await _order()
	if parts.is_empty() or "floors" in parts:
		await _floors()
	if parts.is_empty() or "warm" in parts:
		await _warm()
	kit.finish("过场与换层")


func _race() -> void:
	# 计算足够快时，后台可能在 add_task 返回任务号之前就交付结果。
	var received := []
	var deadline := Time.get_ticks_msec() + 30000
	for i in 40000:
		var job := Crossing.in_background("快速交接", func() -> int: return i,
			func(value: int) -> Array:
				received.append(value)
				return [["后续", Callable()]])
		var result: Variant = job[1].call()
		while result is int and result == Crossing.AGAIN and Time.get_ticks_msec() < deadline:
			result = job[1].call()
		if received.size() != i + 1 or received[i] != i or not result is Array or result.size() != 1:
			kit.expect(false, "后台任务 %d 丢失、错序、超时或没有交回后续工作" % i)
			return
	kit.expect(true, "40000 个快速后台任务逐一交接，每个结果仅接收一次并返回后续工作")


func _order() -> void:
	print("过场机制")
	var crossing := Crossing.new()
	var blind := Blind.new()
	crossing.curtain = blind
	crossing.least_seconds = 0.5
	root.add_child(crossing)
	crossing.add_child(blind)
	var log: Array[Array] = []
	var mark := func(name: String) -> void: log.append([name, Engine.get_process_frames(), blind.cover])
	var left := [120]
	var jobs: Array[Array] = [
		["甲", func() -> void: mark.call("甲")],
		["乙", func() -> Array:
			mark.call("乙")
			return [["乙一", func() -> int:
				mark.call("乙一")
				return Crossing.NEXT_FRAME], ["乙二", func() -> void: mark.call("乙二")]]],
		Crossing.in_background("后台", func() -> int:
			OS.delay_msec(60)
			return 42, func(got: int) -> void: mark.call("后台 %d" % got)),
		["慢活", func() -> int:
			left[0] -= 1
			if left[0] > 0:
				return Crossing.AGAIN
			mark.call("慢活")
			return Crossing.DONE],
		["费时的活", func() -> void:
			OS.delay_msec(20)
			mark.call("费时")],
		["末尾", func() -> void: mark.call("末尾")]]
	var began := Time.get_ticks_msec()
	await crossing.run(jobs, func() -> void: mark.call("就绪"))
	var names := log.map(func(row: Array) -> String: return row[0])
	kit.expect(names == ["甲", "乙", "乙一", "乙二", "后台 42", "慢活", "费时", "末尾", "就绪"], "准备工作按顺序做完，途中加进来的排在正确位置，最后才放行")
	kit.expect(log.all(func(row: Array) -> bool: return row[2] == 5), "从第一件准备工作到放行，画面一直完全盖住")
	kit.expect(log[3][1] > log[2][1] and log[5][1] - log[4][1] >= 118, "慢的工作分到很多帧里，动画一直在走（等了 %d 帧）" % (log[5][1] - log[4][1]))
	kit.expect(log[7][1] > log[6][1], "一帧的时间用完就让给动画，剩下的下一帧再做")
	kit.expect(Time.get_ticks_msec() - began >= 500, "准备得再快，动画也至少播够时间")
	kit.expect(not crossing.busy and not blind.closed() or blind.way == -1, "放行后幕布揭开")
	crossing.free()


func _open(seed_value: int) -> Node3D:
	var place: Node3D = FLOOR.instantiate()
	place.live = false
	place.crossing.least_seconds = 0.0
	root.add_child(place)
	place.set_physics_process(false)
	await _wait(place)
	await _change(place, seed_value)
	return place


func _wait(place: Node3D) -> void:
	while place.crossing.busy or not place.curtain.opened():
		await process_frame


func _change(place: Node3D, seed_value: int) -> void:
	place.change_floor(seed_value)
	await _wait(place)


func _floors() -> void:
	print("连续换层")
	var place := await _open(1)
	var early := 0
	var torn := 0
	var counts := []
	var worst := 0.0
	# 每隔几层回到同一张图，数量才能直接比。
	for i in range(1, FLOORS + 1):
		var again := i % 4 == 1
		var old: Node = place.world
		var oldest: Node = place.scenery
		place.change_floor(7 if again else 100 + i)
		while place.crossing.busy:
			var gone := not is_instance_valid(old) or not is_instance_valid(oldest) or old.get_child_count() == 0
			torn += int(gone and not place.curtain.closed())
			await process_frame
		var built: bool = place.scenery.pieces.size() == place.world.sheet.walls.size() and place.scenery._spots.size() == place.world.spots.size() and place.scenery._plugs.size() == 2
		early += int(place.world.battle_rooms.is_empty() or place.world.spots.size() < 4 or not built)
		worst = maxf(worst, place.crossing.report.worst_ms)
		while not place.curtain.opened():
			await process_frame
		for t in 20:
			await physics_frame
			place.advance()
		if again:
			counts.append([Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.01), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
	print("    同一张图每隔 4 层记一次 [节点, 对象, 内存 MB, 游离节点]：", counts)
	kit.expect(early == 0 and torn == 0, "连续换 %d 层，旧的一层都在画面完全盖住以后才拆，揭开时新的一层已经搭完" % FLOORS)
	kit.expect(counts.all(func(row: Array) -> bool: return row[0] == counts[0][0] and row[3] == counts[0][3]), "回到同一张图，节点数一个不多（%d）" % counts[0][0])
	# 引擎把排好的字缓存起来，存满 128 句才不再增加，所以前 20 层会多出一点点。之后必须完全持平。
	var late := counts.slice(5)
	# 引擎偶尔会一次多要 0.2 MB 左右，之后就持平，出现在第几层不一定。泄漏则是次次都涨，所以只放过最大的一次。
	var rises: Array[float] = []
	for i in range(1, late.size()):
		rises.append(late[i][2] - late[i - 1][2])
	rises.sort()
	var jump: float = rises.pop_back()
	var more := 0.0
	for rise in rises:
		more += maxf(rise, 0.0)
	kit.expect(late.all(func(row: Array) -> bool: return row[1] == late[0][1]) and more < 0.05 and jump < 0.5, "第 21 层到第 %d 层，对象数完全不变，内存没有逐层上涨（%.2f MB，另有一次 %.2f MB）" % [FLOORS, more, jump])
	print("    无画面时准备工作最长一帧 %.0f 毫秒" % worst)
	place.queue_free()
	await process_frame


## 场景里现有的每种材质和模型格式。
func _signatures(into: Dictionary) -> void:
	for node: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if node.is_visible_in_tree() or into.has("all"):
			into[WarmUp.signature(node)] = String(node.get_path())
		var over := node.material_overlay
		if over != null:
			into[["overlay", WarmUp.look_of(over)]] = String(node.get_path())


func _warm() -> void:
	print("预热清单")
	var place: Node3D = FLOOR.instantiate()
	place.live = false
	place.crossing.least_seconds = 0.0
	root.add_child(place)
	place.set_physics_process(false)
	var ready := {}
	while place.crossing.busy:
		await process_frame
		if place.curtain.closed():
			_signatures(ready)
	var pilots: Array = place._make_pilots(2)
	pilots[0].style = Kit.FloorPilot.Style.SECRET
	place.devices.join(place.DeviceInput.Source.KEYBOARD_ARROWS)
	for f in place.dungeon.battle.fighters:
		f.def = f.def.duplicate()
		f.def.max_hp = 100000.0
		f.hp = 90000.0
	place.pilots.assign(pilots)
	place._toggle_items()
	var fresh := {}
	var first: int = place.floor_seed
	var t := 0
	while place.dungeon.depth == 1 and not place.dungeon.left and t < 60 * 60 * 10:
		t += 1
		await physics_frame
		place.advance()
		if t % 6 == 0:
			var now := {}
			_signatures(now)
			for key: Array in now:
				if not ready.has(key):
					fresh[key] = now[key]
	kit.expect(place.dungeon.left and place.world.secret_open, "两名自动玩家带着全套测试道具走遍一层，砸开暗门，打完首领（%.0f 秒）" % (t / 60.0))
	kit.expect(ready.size() > 15 and fresh.is_empty(), "一路上出现的材质都在预热时画过（共 %d 种）%s" % [ready.size(), "" if fresh.is_empty() else "，漏了 %s" % [fresh]])
	await _wait(place)
	kit.expect(place.dungeon.depth == 2 and place.floor_seed == Kit.Blueprint.next_seed(first), "走进出口后自动换到第二层，种子由上一层推出")
	kit.expect(place.warm.times.size() <= 3, "第二层只补没画过的材质（%d 件）" % place.warm.times.size())
	var lost := {}
	for node: GeometryInstance3D in place.scenery.find_children("*", "GeometryInstance3D", true, false):
		for paint in WarmUp.paints(node):
			if not place.warm.kept.has(WarmUp.look_of(paint)):
				lost[WarmUp.look_of(paint)] = String(node.get_path())
	kit.expect(lost.is_empty(), "第二层用到的每种材质都留着样品，换层时不会重新编译（留了 %d 种）%s" % [place.warm.kept.size(), "" if lost.is_empty() else "，缺 %s" % [lost]])
	place.queue_free()
	await process_frame
