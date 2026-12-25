extends SceneTree
## 外观。分段参数：
##   floors=3,7,11  把商场外观直接套在随机生成的整层平面地图上，检查没有东西伸进走道
##   warm    自动玩家坐扶梯下去、打完、再上来，途中出现的每种材质都预热过
##   again   连续换场，节点不变多

const Kit = preload("kit.gd")
const WarmUp = preload("res://crossing/warm_up.gd")
const Plan = Kit.Plan
## 走道上方这么高以内不能有伸进来的东西；离墙这么近的不算。
const CLEAR := Vector2(0.12, 2.0)
const BY_WALL := 0.42

var kit: Kit


func _initialize() -> void:
	kit = Kit.new(self)
	await process_frame
	var parts := OS.get_cmdline_user_args()
	for part in parts:
		if part.begins_with("floors="):
			_floors(part.trim_prefix("floors=").split(","))
	if parts.is_empty():
		_floors(["3", "7", "11"])
	if parts.is_empty() or "warm" in parts:
		await _warm()
	if parts.is_empty() or "again" in parts:
		await _again()
	kit.finish("商场外观 " + " ".join(parts))


func _floors(seeds: PackedStringArray) -> void:
	print("套在整层地图上")
	var bad := 0
	var shops := 0
	var wrong := 0
	for word in seeds:
		var seed_value := int(word)
		var world := Kit.World.new()
		root.add_child(world)
		for job in world.jobs(Kit.Blueprint.draft(Kit.RULES, Kit.MALL, seed_value)):
			job[1].call()
		var scenery: Node3D = Kit.MALL.scenery.new()
		root.add_child(scenery)
		for job in scenery.jobs(world):
			job[1].call()
		wrong += int(scenery.pieces.size() != world.sheet.walls.size() or scenery._spots.size() != world.spots.size() or scenery._plugs.size() != 2)
		wrong += int(scenery._shutters.size() != world.battle_rooms.keys().map(func(i: int) -> int: return world.plan.rooms[i].links.size()).reduce(func(a: int, b: int) -> int: return a + b, 0))
		for node: MeshInstance3D in scenery.find_children("*", "MeshInstance3D", true, false):
			shops += int(Kit.MALL.scenery.Shops._made.values().has(node.mesh))
			if node.mesh is ArrayMesh and node.name != "Shutter" and node.name != "Barrier" and not String(node.get_parent().name).begins_with("Plug") and node.layers != 1 << 10:
				bad += _poking(world, node, seed_value)
		scenery.free()
		world.free()
	kit.expect(wrong == 0, "%d 张随机地图都能直接换成商场外观，门、互动点、暗门一个不少" % seeds.size())
	kit.expect(shops > seeds.size() * 6, "每层平均 %.0f 间店面" % (float(shops) / seeds.size()))
	kit.expect(bad == 0, "没有店面、墙和灯箱伸进走道（%d 处）" % bad)


func _poking(world: Kit.World, node: MeshInstance3D, seed_value: int) -> int:
	var place := node.global_transform
	var points: PackedVector3Array = node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var around := place * node.get_aabb()
	var reach := Rect2(around.position.x, around.position.z, around.size.x, around.size.z)
	# 只看这件东西够得到的走道。
	var ways: Array[Rect2] = []
	for room in world.plan.rooms:
		for rect in Plan.rects_of(room.bounds, room.cuts):
			ways.append(Rect2(rect).grow(-BY_WALL))
	for link in world.plan.links:
		for k in link.points.size() - 1:
			ways.append(Rect2(Plan.lane_rect(link, k)).grow(-BY_WALL))
	ways = ways.filter(func(way: Rect2) -> bool: return way.has_area() and way.intersects(reach))
	if ways.is_empty():
		return 0
	var seen := {}
	for point in points:
		var p := place * point
		if p.y < CLEAR.x or p.y > CLEAR.y:
			continue
		var at := Vector2(p.x, p.z).snappedf(0.05)
		if seen.has(at):
			continue
		seen[at] = true
		if ways.any(func(way: Rect2) -> bool: return way.has_point(at)) and not _known(world, at):
			print("    种子 %d：%s 伸进走道 %s" % [seed_value, node.get_path(), p])
			return 1
	return 0


## 本来就该立在那里的：互动点、摆设、门柱、闸机。
func _known(world: Kit.World, at: Vector2) -> bool:
	for spot in world.spots:
		if at.distance_to(Vector2(spot.at.x, spot.at.z)) < 1.3:
			return true
	for fitting in world.sheet.fittings:
		for prop in fitting.props:
			if at.distance_to(prop.at) < Vector2(prop.def.size.x, prop.def.size.z).length() * 0.5 + 0.1:
				return true
	# 门洞比走廊窄，门柱立在两边的墙上。
	for group in world.sheet.walls:
		for wall in group:
			if Geometry2D.get_closest_point_to_segment(at, wall.from, wall.to).distance_to(at) < 0.36:
				return true
	return at.distance_to(world.plan.one_way().along(world.one_way_line())[0]) < 2.6


func _signatures(into: Dictionary) -> void:
	for node: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if node.is_visible_in_tree():
			into[WarmUp.signature(node)] = String(node.get_path())
		if node.material_overlay != null:
			into[["overlay", WarmUp.look_of(node.material_overlay)]] = String(node.get_path())


func _warm() -> void:
	print("从入口走一遍，对照预热清单")
	# Play.cmd 用绝对路径打开场景，和测试里的写法不同；同一份脚本要是按两种路径各载入一次，类型就对不上。
	var place: Node3D = load(ProjectSettings.globalize_path("res://").path_join("../production/mall_room/room.tscn").simplify_path()).instantiate()
	kit.expect(place.get_script() == preload("../room.gd"), "从 Play.cmd 的路径打开，用的是同一份脚本")
	place.live = false
	place.crossing.least_seconds = 0.0
	root.add_child(place)
	place.set_physics_process(false)
	var ready := {}
	while place.crossing.busy:
		await process_frame
		if place.curtain.closed():
			_signatures(ready)
	place.devices.join(place.DeviceInput.Source.KEYBOARD_ARROWS)
	for f in place.dungeon.battle.fighters:
		f.def = f.def.duplicate()
		f.def.max_hp = 100000.0
		f.hp = 90000.0
	place.pilots.assign(place._make_pilots(2))
	place._toggle_items()
	var fresh := {}
	var t := 0
	var back := false
	while not back and t < 60 * 90:
		t += 1
		await physics_frame
		place.advance()
		if t % 6 == 0:
			var now := {}
			_signatures(now)
			for key: Array in now:
				if not ready.has(key):
					fresh[key] = now[key]
		back = place.dungeon.rooms[0].phase != place.dungeon.rooms[0].Phase.IDLE and not place.dungeon.fighting() and place.dungeon.battle.fighters.all(func(f: Node3D) -> bool: return Kit.on(place.dungeon, f.slot).x < -1.0)
	kit.expect(back, "两名自动玩家带着测试道具坐扶梯下楼、打完、再坐回楼上（%.0f 秒，种子 %d）" % [t / 60.0, place.floor_seed])
	kit.expect(ready.size() > 15 and fresh.is_empty(), "一路上出现的材质都在预热时画过（共 %d 种）%s" % [ready.size(), "" if fresh.is_empty() else "，漏了 %s" % [fresh]])
	place.queue_free()
	await process_frame


func _again() -> void:
	print("连续换场")
	var place := await kit.room(2)
	var counts := []
	for i in 6:
		place.change_floor(100 + i)
		while place.crossing.busy or not place.curtain.opened():
			await process_frame
		for t in 20:
			await physics_frame
			place.advance()
		counts.append([Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
	kit.expect(counts.all(func(row: Array) -> bool: return row == counts[0]), "连续重开 6 次，节点数不变 %s" % [counts])
	place.queue_free()
	await process_frame
