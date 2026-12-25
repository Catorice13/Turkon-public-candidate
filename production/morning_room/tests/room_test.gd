extends SceneTree
## 早市样板房的无画面测试。分段参数：
##   play crew=N to=N  自动玩家从休息处走到战斗房、打完、踩进积水、翻到目的地
##   flip              翻转本身：倒挂的位置、落地时画面不跳、换一块完全无关的地也成立、倒地的人一起走、重来
##   warm              一路上出现的材质都预热过
##   whole             新外观铺到随机生成的整层：搭得完、换层不漏内存、船不压在地面上（启动时要同时给 floor）
const Kit = preload("../../whitebox_room/tests/kit.gd")
const WarmUp = preload("res://crossing/warm_up.gd")
const Plan = preload("res://floors/floor_plan.gd")
const Flip = preload("../view/flip.gd")
const InputFrame = preload("res://combat/input_frame.gd")
const SampleWorld = preload("res://../production/morning_room/sample_world.gd")
const SampleHud = preload("res://../production/morning_room/view/hud.gd")


class Still:
	extends "../../whitebox_room/pilot.gd"
	var walk := Vector3.ZERO

	func drive(_s: Session, _f: Fighter, _t: int) -> InputFrame:
		var frame := InputFrame.new()
		frame.move = walk
		return frame


## 代替试玩日志，只数它听到了什么，不写文件。
class Listener:
	extends "../sample_log.gd"
	var heard := {}

	func step(events: Array, _logic_ms: float) -> void:
		for e: Dictionary in events:
			heard[e.kind] = heard.get(e.kind, 0) + 1


var kit: Kit
## Play.cmd 打开场景时引擎用的是绝对路径，这里照做，免得同一份脚本按两条路径载入、类型对不上的问题漏过去。
var entry: PackedScene


func _initialize() -> void:
	kit = Kit.new(self)
	entry = load(ProjectSettings.globalize_path("res://").path_join("../production/morning_room/room.tscn").simplify_path())
	await process_frame
	var parts := OS.get_cmdline_user_args()
	if "play" in parts:
		await _play()
	if "flip" in parts:
		await _flip()
	if "warm" in parts:
		await _warm()
	if "whole" in parts:
		await _whole()
	kit.finish("早市样板房（%s）" % "，".join(parts))


func _open(ready := {}) -> Node3D:
	var place: Node3D = entry.instantiate()
	place.live = false
	place.crossing.least_seconds = 0.0
	root.add_child(place)
	place.set_physics_process(false)
	while place.crossing.busy or not place.curtain.opened():
		await process_frame
		if place.crossing.busy and place.curtain.closed():
			_signatures(ready)
	return place


func _close(place: Node3D) -> void:
	place.queue_free()
	await process_frame
	await process_frame


func _toughen(place: Node3D) -> void:
	for f in place.dungeon.battle.fighters:
		f.def = f.def.duplicate()
		f.def.max_hp = 100000.0
		f.hp = 90000.0


# --- 走完全程 -----------------------------------------------------------

## 返回走完用了多少步，走不到为 -1。each 每步调用一次。
func _walk_through(place: Node3D, each := Callable()) -> int:
	var s: Node3D = place.dungeon
	place.pilots.assign(place._make_pilots(s.battle.fighters.size()))
	for t in 60 * 60 * 4:
		await physics_frame
		place.advance()
		if each.is_valid():
			each.call()
		if not s.turning and s.seen_rooms.has(s.world.plan.one_way().b):
			return t
	return -1


func _play() -> void:
	print("走完全程")
	var place := await _open()
	var s: Node3D = place.dungeon
	_toughen(place)
	var seen := {"locked": 0, "cleared": 0, "flip": 0, "off": 0, "through": 0}
	var plan: Plan = s.world.plan
	var listener := Listener.new()
	place.play_log.free()
	place.play_log = listener
	place.live = true
	var ticks := await _walk_through(place, func() -> void:
		for e in s.battle.events:
			match e.kind:
				&"room_locked": seen.locked += 1
				&"room_cleared": seen.cleared += 1
				&"flip": seen.flip += 1
		if s.turning:
			return
		for f in s.battle.fighters:
			var at: Vector2 = s.flat(f.global_position)
			seen.off += int(plan.room_at(at) < 0 and plan.link_at(at) < 0))
	var numbers: Array = place.effects.find_children("*", "Label3D", true, false)
	kit.expect(not numbers.is_empty() and numbers.all(func(l: Label3D) -> bool: return l.layers == 2), "伤害数字不会倒映在积水里")
	kit.expect(ticks > 0, "%d 人从休息处走到目的地（%.0f 秒）" % [s.battle.fighters.size(), ticks / 60.0])
	kit.expect(seen.locked == 1 and seen.cleared == 1, "途中打完一间战斗房")
	kit.expect(seen.flip == 1 and seen.off == 0, "翻转一次，途中没有人离开地面")
	place.live = false
	kit.expect(listener.heard.get(&"flip", 0) == 1 and listener.heard.get(&"one_way_passed", 0) == 1, "日志记下了翻转和到达")
	var there: int = plan.one_way().b
	kit.expect(s.battle.fighters.all(func(f: Node3D) -> bool: return plan.room_at(s.flat(f.global_position)) == there and absf(f.global_position.y) < 0.01), "全队都站在 %d 号目的地的地面上" % (place.place + 1))
	await _close(place)


# --- 翻转 ---------------------------------------------------------------

func _clear(place: Node3D) -> void:
	var s: Node3D = place.dungeon
	for arena in s.world.rooms:
		arena.phase = arena.Phase.CLEARED
	place.pilots.assign(s.battle.fighters.map(func(_f: Node3D) -> Still: return Still.new()))


func _put(place: Node3D, i: int, at: Vector3) -> void:
	place.dungeon.battle.fighters[i].relocate(at, 0)


func _steps(place: Node3D, count: int) -> void:
	for t in count:
		await physics_frame
		place.advance()


func _seen(place: Node3D, at: Vector3) -> Vector2:
	return place.camera.unproject_position(at)


## 翻转途中按手柄 Start 不加入，落地后再按才加入。
func _late_join(place: Node3D, pool: Vector3) -> void:
	var s: Node3D = place.dungeon
	var start := InputEventJoypadButton.new()
	start.button_index = JOY_BUTTON_START
	start.device = 7
	start.pressed = true
	_clear(place)
	_put(place, 0, pool)
	while not s.turning:
		await _steps(place, 1)
	await _steps(place, 5)
	root.push_input(start)
	var during: int = s.battle.fighters.size()
	while s.turning:
		await _steps(place, 1)
	await _steps(place, 5)
	root.push_input(start)
	kit.expect(during == 1 and s.battle.fighters.size() == 2, "翻转途中按 Start 不加入，落地后再按才加入")
	s.restart()
	place._react()
	await _steps(place, 5)


func _flip() -> void:
	print("倒影翻转")
	var place := await _open()
	var s: Node3D = place.dungeon
	var pool: Vector3 = s.world.pool_at()
	await _late_join(place, pool)
	for i in 2:
		place.devices.join(place.DeviceInput.Source.PAD, 100 + i)
	_clear(place)
	kit.expect(place.dungeon.world is SampleWorld and place.hud is SampleHud, "从 Play.cmd 的路径打开，各处脚本认得彼此的类型")
	var goal: Node3D = place.scenery.pieces[s.world.plan.one_way().b]
	var down: Vector3 = s.world.landing()

	_put(place, 0, pool + Vector3(12, 0, 0))
	for i in range(1, 4):
		_put(place, i, pool + Vector3(12.0 + i * 0.6, 0, 0.5 * i - 1.0))
	place.camera.snap()
	await _steps(place, 120)
	kit.expect(place.flip.reveal < 0.2 and not s.turning, "离得远时，天上的地块还藏在雾里")
	_put(place, 0, pool + Vector3(3.0, 0, 0))
	await _steps(place, 150)
	var over: Vector3 = goal.transform * down
	kit.expect(goal.visible and goal.transform.basis.y.y < -0.999 and over.distance_to(pool + Vector3.UP * Flip.HIGH) < 0.01, "走近后，目的地倒挂在正上方 %.1f 米，落脚点正对着积水" % Flip.HIGH)

	# 二号倒在远处，也要一起带走。
	var lying: Node3D = s.battle.fighters[1]
	lying.hurt(1e9, Vector3.FORWARD, 0.0, 0.0, {})
	await _steps(place, 2)
	_put(place, 0, pool + Vector3(0.3, 0, 0))
	var began := -1
	var ended := -1
	var jump := 0.0
	var close := INF
	var last := []
	for t in 200:
		var before: bool = s.turning
		await physics_frame
		place.advance()
		var now: Array = s.battle.fighters.map(func(f: Node3D) -> Vector2: return _seen(place, f.global_position))
		if s.turning and began < 0:
			began = t
		if before and not s.turning:
			ended = t
			# 真实位置搬了几十米，画面上的位置不该动。
			for i in now.size():
				jump = maxf(jump, now[i].distance_to(last[i]))
		if s.turning and place.flip.stage == Flip.Stage.TURN:
			for i in 4:
				for j in i:
					close = minf(close, s.battle.fighters[i].global_position.distance_to(s.battle.fighters[j].global_position))
		last = now
	kit.expect(began >= 0 and ended > began, "站进积水就开始翻，全程 %.2f 秒，其中世界转动 %.2f 秒" % [(ended - began) / 60.0, Flip.TURN_SECONDS])
	kit.expect(jump < 14.0, "落地那一步，人在画面上只动了 %.1f 像素" % jump)
	kit.expect(close > 0.7, "翻转时四个人不重叠，最近隔 %.2f 米" % close)
	kit.expect(not lying.alive() and s.battle.fighters.all(func(f: Node3D) -> bool: return f.global_position.distance_to(down) < 1.0), "四个人都到了，倒地的人也一起过来")
	kit.expect(goal.transform.is_equal_approx(Transform3D.IDENTITY) and place.scenery.pieces.all(func(p: Node3D) -> bool: return p.transform.is_equal_approx(Transform3D.IDENTITY)), "翻完以后所有地块回到真实位置")
	var weather: Node3D = place.scenery.weather
	kit.expect(weather.level == 1.0 and weather.veil == 0.0 and weather.surge == 0.0 and weather.roll == Transform3D.IDENTITY, "水面、天和雾恢复平常")

	s.restart()
	place._react()
	await _steps(place, 5)
	kit.expect(s.battle.fighters.all(func(f: Node3D) -> bool: return f.alive()) and s.world.plan.room_at(s.flat(s.battle.fighters[0].global_position)) == 0 and weather.shift == Vector2.ZERO, "按 R 重来，全员回到起点")
	_clear(place)
	_put(place, 0, pool)
	await _steps(place, 160)
	kit.expect(s.battle.fighters[0].global_position.distance_to(down) < 1.0, "重来以后还能再翻一次")

	# 目的地不认主题：换成一组随手摆的方块，放在另一个地方。
	s.restart()
	place._react()
	var stranger := Node3D.new()
	root.add_child(stranger)
	var there := Vector3(40.0, 0, 55.0)
	var here: Array[Node3D] = []
	here.assign(place.flip.leaving)
	place.flip.aim(here, [stranger] as Array[Node3D], pool, there)
	_clear(place)
	_put(place, 0, pool)
	await _steps(place, 40)
	kit.expect(s.turning and stranger.transform.basis.y.y < 0.99, "换成一块毫不相干的地，也照样倒挂着转下来")
	await _steps(place, 120)
	kit.expect(s.battle.fighters[0].global_position.distance_to(there) < 1.0 and stranger.transform.is_equal_approx(Transform3D.IDENTITY), "人落在它指定的位置")
	stranger.queue_free()
	await _close(place)


# --- 预热 ---------------------------------------------------------------

func _signatures(into: Dictionary) -> void:
	for node: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if node.is_visible_in_tree():
			into[WarmUp.signature(node)] = String(node.get_path())
		var over := node.material_overlay
		if over != null:
			into[["overlay", WarmUp.look_of(over)]] = String(node.get_path())


func _warm() -> void:
	print("预热清单")
	var ready := {}
	var place := await _open(ready)
	place.devices.join(place.DeviceInput.Source.KEYBOARD_ARROWS)
	_toughen(place)
	place._toggle_items()
	var fresh := {}
	var count := [0]
	var ticks := await _walk_through(place, func() -> void:
		count[0] += 1
		if count[0] % 4 == 0 or place.dungeon.turning:
			var now := {}
			_signatures(now)
			for key: Array in now:
				if not ready.has(key):
					fresh[key] = now[key])
	kit.expect(ticks > 0, "两名自动玩家带着全套测试道具走完全程")
	kit.expect(ready.size() > 25 and fresh.is_empty(), "打斗和翻转途中出现的材质都在幕布后面画过（共 %d 种）%s" % [ready.size(), "" if fresh.is_empty() else "，漏了 %s" % [fresh]])
	await _close(place)


# --- 铺到整层 -----------------------------------------------------------

func _whole() -> void:
	print("铺到整层")
	var place := await _open()
	kit.expect(place.whole, "整层模式")
	var built := true
	var dry := 0
	var boats := 0
	var tall := 0
	var counts := []
	for i in 13:
		var again := i % 4 == 0
		place.change_floor(7 if again else 300 + i)
		while place.crossing.busy or not place.curtain.opened():
			await process_frame
		var view: Node3D = place.scenery
		var plan: Plan = place.world.plan
		built = built and view.pieces.size() == place.world.sheet.walls.size() and view._spots.size() == place.world.spots.size() and view._plugs.size() == 2
		boats += view._boats.size()
		for item: Array in view._boats:
			var at: Transform3D = item[1]
			for corner: Vector2 in [Vector2(-2.2, -0.7), Vector2(2.2, -0.7), Vector2(2.2, 0.7), Vector2(-2.2, 0.7), Vector2.ZERO]:
				var p := at * Vector3(corner.x, 0, corner.y)
				dry += int(plan.room_at(Vector2(p.x, p.z)) >= 0 or plan.link_at(Vector2(p.x, p.z)) >= 0)
		tall += _blocking(place)
		if again:
			await _steps(place, 10)
			counts.append([Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1)])
	kit.expect(built, "13 层都搭得完，地面、互动点、暗门一个不少")
	kit.expect(boats > 40 and dry == 0, "停在栏外的 %d 条船，没有一条压在地面上" % boats)
	kit.expect(tall == 0, "后面站得了人的地方只用矮栏杆")
	kit.expect(counts.all(func(row: Array) -> bool: return row[0] == counts[0][0] and row[1] == counts[0][1]), "回到同一张图，节点数不变：%s" % [counts])
	await _close(place)


## 要立高栏杆、后面不到 1.2 米却有地面的有几处。
func _blocking(place: Node3D) -> int:
	var ahead := Vector2(Kit.PartyFrame.ahead().x, Kit.PartyFrame.ahead().z)
	var plan: Plan = place.world.plan
	var out := 0
	for group: Array in place.world.sheet.walls:
		for wall in group:
			for i in wall.behind.size():
				var ends: Array[Vector2] = wall.piece(i)
				var at := (ends[0] + ends[1]) * 0.5 + ahead * 1.2
				out += int(wall.behind[i] >= place.scenery.CLEAR and (plan.room_at(at) >= 0 or plan.link_at(at) >= 0))
	return out
