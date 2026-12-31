extends SceneTree
## 泗寿司的画面：带着整间白盒房无画面跑，查画的东西和规则对得上、预警出手就收、收场收得干净。
## 参数写段名只跑那几段：whole crowd ults place menu log

const Host = preload("sushi_host.gd")
const Kit = preload("sushi_kit.gd")
const Stage = preload("../stage.gd")
const PlayLog = preload("../play_log.gd")
const Edge = preload("../view/foe_edge.gd")
const Morsel = preload("res://combat/foes/morsel.gd")
const Sushi = preload("res://combat/foes/sushi.gd")
const PIECES: Array[StringName] = [&"mango_slice", &"small_roe", &"big_roe", &"juice_bomb", &"bowl_pit", &"duel_pit"]

var kit := Kit.new(self)


func _initialize() -> void:
	await physics_frame
	var asked := Array(OS.get_cmdline_user_args())
	for part: String in ["menu", "place", "whole", "crowd", "ults", "log"]:
		if asked.is_empty() or part in asked:
			await call("_" + part)
	kit.finish("泗寿司的画面")


func _host(options: Array) -> Host:
	var host := Host.new()
	host.asked = PackedStringArray(["foe=sushi"] + options)
	host.kit = kit
	root.add_child(host)
	host.set_physics_process(false)
	await physics_frame
	await physics_frame
	host.enter()
	return host


func _menu() -> void:
	var full := Stage.party(PackedStringArray(["foe=sushi"]))
	kit.expect(full.order.is_empty() and not full.only_last and not full.ultimate_first, "什么都不写就是正式那一场")
	var picked := Stage.party(PackedStringArray(["foe=sushi", "order=eel,roe,mango"]))
	kit.expect(picked.order == Array([&"eel_sushi", &"roe_sushi", &"mango_sushi"], TYPE_STRING_NAME, &"", null) and not picked.only_last, "指定出场顺序")
	var last := Stage.party(PackedStringArray(["foe=sushi", "last=avocado", "ult"]))
	kit.expect(last.order == Array([&"avocado_sushi"], TYPE_STRING_NAME, &"", null) and last.only_last and last.ultimate_first, "只上一只、先放绝技")
	kit.expect(Stage.SUSHI.order.is_empty() and not Stage.SUSHI.only_last, "改的是抄件，正式那份没动")


## 圆角场地：四边四角都走不出去，活板跟着锁门升降，画面的带子和规则的是同一条。
func _place() -> void:
	var host: Host = await _host(["seed=3", "duo"])
	var room: Node3D = host.session.rooms[0]
	var place: Node3D = host.room_view
	for i in 200:
		host.advance()
		if host.session.battle.encounter != null and place._door_open == 0.0:
			break
	var counter: RefCounted = host.session.battle.encounter
	kit.expect(counter != null and room.locked() and room._flap.collision_layer == 1, "走进台桌里侧就开战，活板跟着升起来挡人")
	kit.expect(place._door_open == 0.0 and place.table.sunk == 0.0, "画面里的活板也升到顶")
	var worst := 0.0
	for i in 40:
		var s: float = counter.belt_long * i / 40.0
		var a: Vector3 = counter.belt_at(s)
		var b: Vector3 = place.table.at(s).origin
		worst = maxf(worst, Vector2(a.x - b.x, a.z - b.z).length())
	kit.expect(worst < 0.02 and absf(counter.belt_long - place.table.long) < 0.02, "画面和规则的带子对得上，最多差 %.3f 米" % worst)
	counter.pause = 99999
	var fighter: CharacterBody3D = host.session.battle.fighters[0]
	var least := INF
	var most := -INF
	for i in 16:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
		fighter.global_position = counter.centre()
		await physics_frame
		for k in 60:
			fighter.velocity = way * 24.0
			fighter.move_and_slide()
		var at := fighter.global_position
		var inside := Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), counter.shape)
		var gap := INF
		for j in counter.shape.size():
			gap = minf(gap, Vector2(at.x, at.z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), counter.shape[j], counter.shape[(j + 1) % counter.shape.size()])))
		least = minf(least, gap if inside else -gap)
		most = maxf(most, gap)
	kit.expect(least > 0.1 and most < 0.8, "朝十六个方向硬走，都停在圆角台桌里侧，离边 %.2f 到 %.2f 米" % [least, most])
	host.free()


## 每一步：身子、飞行物、红色提示和规则对账。返回打没打完。
func _run(host: Host, most: int, seen: Dictionary) -> bool:
	var battle := host.session.battle
	var late := {}
	# 安可会压暗商场共用的环境光，记下原来多亮。
	var air: Environment = host.find_children("*", "WorldEnvironment", true, false)[0].environment
	var was: float = air.ambient_light_energy
	for i in most:
		host.advance()
		if i % 120 == 0:
			await physics_frame
		var pieces := 0
		var shades := 0
		for foe in battle.foes:
			if foe is Morsel:
				if foe.def.look in PIECES:
					pieces += 1
				else:
					shades += 1
				seen[foe.def.look] = true
				continue
			if not host.foe_views.has(foe):
				seen["bad_view"] = true
				continue
			var view: Node3D = host.foe_views[foe]
			if not view.body.transform.is_finite():
				seen["bad_pose"] = foe.def.id
			if not foe is Sushi:
				continue
			if foe.riding and foe.counter.ride_hop(foe) >= 1.0:
				seen["rode"] = seen.get("rode", 0) + 1
				if not view._actor._dome.visible:
					seen["bare_ride"] = true
			# 料掉了头顶还粘着一点，料在头上时没有。
			if view._actor._scraps.visible == view._actor._topping.visible and not (foe.has_method("split") and foe.split()):
				seen["bald"] = foe.def.id
			if foe.bare:
				seen["shed"] = true
			var run: RefCounted = foe.run
			var before: bool = foe.state == Sushi.State.ATTACK and run.clock < run.def.last_close()
			# 一招里反复出手的，下一次出手前又该亮。
			if foe.acting(&"shades"):
				before = foe.thrower != null or foe.grudge != null
			elif foe.acting(&"duel"):
				before = foe.wind > 0 and (not is_instance_valid(foe.pit) or foe.pit.leaving)
			var lit: bool = view._actor.marks.lanes.any(func(n: Node3D) -> bool: return n.visible) or view._actor.marks.spot.visible or view._actor.marks.fans.any(func(n: Node3D) -> bool: return n.visible)
			if lit:
				seen["lit_" + String(run.def.id if run != null else &"none")] = true
			# 出手完还亮着的红色提示，最多再留五步收掉。
			late[foe] = late.get(foe, 0) + 1 if lit and not before else 0
			if late[foe] > 6:
				seen["late"] = foe.def.id
			# 怒涛的提示要铺满整场，两层共用的缺口空出来。
			if foe.acting(&"surge") and host.sushi._surge_warn.visible and not foe.planned.is_empty():
				var sheet: Basis = host.sushi._surge_warn.global_basis
				var first: RefCounted = foe.planned[0]
				seen["surge_warned"] = true
				if absf(sheet.x.length() - (first.span.y - first.span.x)) > 0.05 or absf(sheet.z.length() - (first.stop - first.front)) > 0.05 or sheet.x.length() < 8.0:
					seen["small_warning"] = [sheet.x.length(), sheet.z.length()]
			if foe.has_method("split") and foe.split():
				seen["split"] = true
				if view.edge.current != Edge.NONE:
					seen["told"] = true
		if pieces != host.sushi._bits.size() or shades != host.sushi._faking.size():
			seen["bad_bits"] = [pieces, host.sushi._bits.size(), shades, host.sushi._faking.size()]
		for bit: Variant in host.sushi._bits:
			# 刚出来那几步从小长大，之后该有多大就多大。
			if bit.state_ticks > 12 and not (bit.has_method("on_head") and bit.on_head()) and host.sushi._bits[bit][0].basis.get_scale().length() < 0.7:
				seen["tiny"] = [bit.def.look, host.sushi._bits[bit][0].basis.get_scale()]
		if battle.pools.size() != host.sushi._pools.size():
			seen["bad_pools"] = true
		for surge in battle.surges:
			if surge.out():
				seen["wave_out"] = true
				if not host.sushi._surges.has(surge.id):
					seen["bad_surge"] = true
		if host.sushi._tile_node.visible:
			seen["ring"] = true
		if host.sushi.fx._next > 0:
			seen["arc"] = true
		if air != null:
			seen["darkest"] = minf(seen.get("darkest", 9.0), air.ambient_light_energy / was)
		for e in battle.events:
			seen[e.kind] = seen.get(e.kind, 0) + 1
		if seen.has(&"encounter_won"):
			for k in 90:
				host.advance()
				for e in battle.events:
					seen[e.kind] = seen.get(e.kind, 0) + 1
			return true
	return false


func _tidy(host: Host, seen: Dictionary, name: String) -> void:
	for bad: String in ["bad_view", "bad_pose", "bad_bits", "bad_pools", "bad_surge", "late", "told", "bald", "tiny"]:
		kit.expect(not seen.has(bad), "%s：%s %s" % [name, {"bad_view": "每只都有身子", "bad_pose": "姿势有效", "bad_bits": "飞行物和规则一一对应", "bad_pools": "果汁和规则一一对应", "bad_surge": "浪和规则一一对应", "late": "红色提示出手就收", "told": "影分身时真身不露馅", "bald": "掉料后头顶留着一点料", "tiny": "飞行物看得见"}[bad], seen.get(bad, "")])
	kit.expect(host.sushi.fx._live.is_empty() and host.sushi.fx._riding.is_empty() and not host.sushi.fx._pool.visible, name + "：特效都收掉了")
	kit.expect(seen.has("arc"), name + "：飞行物身后拖出了光弧")
	kit.expect(host.sushi.fx._lamps.is_empty() and is_equal_approx(host.find_children("*", "WorldEnvironment", true, false)[0].environment.ambient_light_energy, 0.30), name + "：店里的灯还原了")
	kit.expect(host.sushi._bits.is_empty() and host.sushi._faking.is_empty() and host.sushi._surges.is_empty(), name + "：打完收干净")


func _whole() -> void:
	var host := await _host(["seed=3"])
	var seen := {}
	kit.expect(await _run(host, 60 * 300, seen), "单人带画面打完整场")
	_tidy(host, seen, "单人整场")
	kit.expect(seen.get("rode", 0) > 200 and not seen.has("bare_ride"), "传送带上一直罩着餐罩（%d 步）" % seen.get("rode", 0))
	kit.expect(["lit_ride_slices", "lit_ride_waves", "lit_ride_spray", "lit_ride_pit"].any(func(key: String) -> bool: return seen.has(key)), "传送带上出手前有红色提示")
	kit.expect(seen.get(&"sushi_down", 0) == 4 and seen.get(&"room_cleared", 0) == 1, "四只都倒下才清场，只清一次（倒下 %d，清场 %d）" % [seen.get(&"sushi_down", 0), seen.get(&"room_cleared", 0)])
	host.session.restart()
	host._react()
	kit.expect(host.foe_views.is_empty(), "重来以后身子全收走")
	host.enter()
	for i in 200:
		host.advance()
	kit.expect(host.session.battle.encounter != null and host.sushi._party == host.session.battle.encounter, "重来以后能再打一场")
	host.free()


func _crowd() -> void:
	var host := await _host(["duo", "seed=5"])
	var seen := {}
	kit.expect(await _run(host, 60 * 300, seen), "双人带画面打完整场")
	_tidy(host, seen, "双人整场")
	host.free()


func _ults() -> void:
	for id: String in ["mango", "roe", "eel", "avocado"]:
		var host := await _host(["last=" + id, "ult", "seed=2"])
		host.play = [&"still"]
		var seen := {}
		await _run(host, 60 * 22, seen)
		for bad: String in ["bad_view", "bad_pose", "bad_bits", "bad_pools", "bad_surge", "late", "told", "bald", "tiny"]:
			kit.expect(not seen.has(bad), "%s 绝技：%s %s" % [id, bad, seen.get(bad, "")])
		var sign: Variant = {"mango": "ring", "roe": "split", "eel": "wave_out", "avocado": &"duel_pit"}[id]
		kit.expect(seen.has(sign) and seen.has(&"enraged"), id + " 直接从狂暴的绝技开始，画得出来")
		if id == "mango":
			kit.expect(seen.get("darkest", 9.0) < 0.5, "安可时店里暗下去（%.2f）" % seen.get("darkest", 9.0))
		if id == "eel":
			kit.expect(seen.has("surge_warned") and not seen.has("small_warning"), "怒涛的红色提示铺满整场 %s" % [seen.get("small_warning", "")])
		kit.expect(seen.has(&"spent"), id + " 放完绝技转晕")
		host.free()
		var fresh := await _host([])
		kit.expect(is_equal_approx(fresh.find_children("*", "WorldEnvironment", true, false)[0].environment.ambient_light_energy, 0.30), id + "：中途离开，店里的灯也还原")
		fresh.free()


## 日志：每招出手、命中、被躲、打掉，和三种窗口。
func _log() -> void:
	var host := await _host(["seed=6"])
	var log := PlayLog.new()
	log.room = host
	host.play = [&"hugger"]
	var lines: Array[String] = []
	var landed := 0
	var windows := 0
	for i in 60 * 60:
		host.advance()
		log.step(host.session.battle.events, 0.1)
		for e in host.session.battle.events:
			if e.kind == &"hit" and e.target is Host.Fighter and e.dealt:
				landed += 1
			if e.kind in [&"broken", &"topping_off", &"spent"]:
				windows += 1
	var sum := 0
	for row: Dictionary in log._bouts.values():
		sum += row.get("landed", 0)
	kit.expect(landed > 0 and sum == landed, "日志里的命中次数对得上（%d / %d）" % [sum, landed])
	var counted := 0
	for many: int in log._windows.values():
		counted += many
	kit.expect(windows > 0 and counted == windows, "日志里的窗口次数对得上（%d / %d）" % [counted, windows])
	kit.expect(log._bouts.values().any(func(r: Dictionary) -> bool: return r.has("thrown")), "日志记了出手次数")
	print(log._bouts, log._windows)
	log.free()
	host.free()
