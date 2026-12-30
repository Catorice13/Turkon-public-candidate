extends SceneTree
## 首领房「镜水臼」的无画面测试，一分钟内跑完。只查规则和参数，画面好不好看要另外渲图看。
##   自动玩家从石台走进门、一个人和两个人都能把两个阶段打完
##   站在斜切角里挨打，首领、小青团、落点、地毯、花生、召唤都不会跑到水外面
##   倒影专用的东西真的只在倒影里，取用镜面图的材质都不会被镜子自己拍到
##   打斗里出现的材质开场都预热过；离开房间后白盒特效恢复原样
## 不带参数全部跑。想快就分段同时跑：-- layout duel、-- corners truth、-- warm

const Kit = preload("../../whitebox_room/tests/kit.gd")
const WarmUp = preload("../../whitebox_room/warm_up.gd")
const Room = preload("../room.gd")
const Stage = preload("../stage.gd")
const Mirror = preload("../../morning_room/view/mirror.gd")
const Shared = preload("../../whitebox_room/view/pond.gd")
const InputFrame = preload("res://combat/input_frame.gd")
const BattleRoom = preload("res://rooms/battle_room.gd")
const Arena = preload("../arena.gd")
const RIPPLE = preload("../../whitebox_room/view/ripple.gdshader")


## 带着指定的启动参数开房。
class Fitted:
	extends "../room.gd"
	var words := PackedStringArray()

	func _init(options: PackedStringArray) -> void:
		words = options
		super._init()

	func _options() -> PackedStringArray:
		return words


class Still:
	extends "../../whitebox_room/pilot.gd"
	var home := Vector3.ZERO

	## 被推开就走回原处。
	func drive(_s: Session, f: Fighter, _t: int) -> InputFrame:
		var frame := InputFrame.new()
		var back := home - f.global_position
		frame.move = back.limit_length(1.0) if back.length() > 0.3 else Vector3.ZERO
		return frame


var kit := Kit.new(self)
## 出界的记在这里：[什么东西, 在哪, 出去多少]
var strays: Array = []
var most := {}


func _initialize() -> void:
	await physics_frame
	var parts := OS.get_cmdline_user_args()
	if parts.is_empty():
		parts = PackedStringArray(["layout", "duel", "corners", "truth", "warm"])
	if "layout" in parts:
		_shaders()
		await _layout()
	if "duel" in parts:
		await _duel(["foe=qingtuan", "seed=5"], 1)
		await _duel(["foe=qingtuan", "seed=9", "duo", "weapon=corn"], 2)
	if "corners" in parts:
		await _corners()
	if "truth" in parts:
		await _truth()
	if "warm" in parts:
		await _water()
		await _warm()
	kit.finish("首领房「镜水臼」（%s）" % "，".join(parts))


func _open(words: Array) -> Fitted:
	var room := Fitted.new(PackedStringArray(words))
	room.live = false
	root.add_child(room)
	room.set_physics_process(false)
	return room


func _close(room: Node3D) -> void:
	room.free()
	await process_frame


## 离水边还有多远，水里是正数。
func _inside(at: Vector3) -> float:
	return -maxf(maxf(absf(at.x) - Stage.HALF.x, absf(at.z) - Stage.HALF.y), (absf(at.x) + absf(at.z) - Stage.HALF.x - Stage.HALF.y + Stage.CUT) / sqrt(2.0))


## need 是至少要离水边多远。
func _within(what: String, at: Vector3, need: float) -> void:
	var room := _inside(at) - need
	most[what] = minf(most.get(what, INF), room)
	if room < -0.02:
		strays.append([what, at.snapped(Vector3.ONE * 0.01), snappedf(-room, 0.01)])


func _look_around(battle: Object) -> void:
	for f: Node3D in battle.fighters:
		_within("玩家", f.global_position, 0.0)
	for foe: Node3D in battle.foes:
		_within("首领和小青团的身体", foe.global_position, 0.0)
		if foe.has_method("airborne") and foe.airborne():
			_within("跳压的落点", foe.landing, foe.def.radius * 0.9)
		if "seeds" in foe:
			for seed: RefCounted in foe.seeds:
				_within("水镜花生", seed.at, 0.0)
		if "spots" in foe:
			for at: Vector3 in foe.spots:
				_within("召唤小青团的位置", at, 0.2)
	for goo: RefCounted in battle.goos:
		for end: Vector3 in [goo.from, goo.to]:
			_within("粘脚的地毯", end, 0.0)


# --- 着色器和场地 -------------------------------------------------------

func _shaders() -> void:
	for pair: Array in [["basin", "ripples"], ["leaf", "drift"], ["reed", "leaf"], ["runoff", "speed"], ["truth", "near"], ["filling_glow", "amount"], ["veil", "amount"], ["ring_map", "now"], ["crown", "spread"], ["puff", "haze"], ["ward", "blows"]]:
		var shader: Shader = load("../production/morning_boss/view/%s.gdshader" % pair[0])
		kit.expect(shader.get_shader_uniform_list().any(func(u: Dictionary) -> bool: return u.name == pair[1]), pair[0] + " 着色器语法有效")
	var spot: Shader = preload("../../whitebox_room/view/foes/water_spot.gdshader")
	kit.expect(["radius", "half_size", "ripe", "progress", "nut", "ring", "strength", "beat", "patch"].all(func(key: String) -> bool: return spot.get_shader_uniform_list().any(func(u: Dictionary) -> bool: return u.name == key)), "水镜的参数一个不少")


func _layout() -> void:
	var room := _open(["foe=qingtuan"])
	await physics_frame
	await physics_frame
	var arena: BattleRoom = room.session.rooms[0]
	kit.expect(room.session.rooms.size() == 1 and arena.doors.size() == 1 and arena is Arena, "一间房、一扇门")
	var agree := true
	for x in range(-13, 14):
		for z in range(-11, 12):
			var at := Vector3(x + 0.13, 0, z + 0.21)
			if absf(_inside(at)) > 0.05:
				agree = agree and arena.contains(at) == (_inside(at) > 0.0)
	kit.expect(agree, "画面的水边和规则里的房间轮廓是同一圈")
	var clear := true
	for x in range(-10, 11, 2):
		for z in range(-8, 9, 2):
			var at := Vector3(x, 0, z)
			if _inside(at) > 1.0:
				clear = clear and arena.spot_is_clear(at, 0.9)
	kit.expect(clear, "中间没有任何遮挡")
	# 沿着水边走一圈：每个方向都被石沿拦住，不会走到外面，也不会离石沿很远就停。
	var battle: Object = room.session.battle
	var gaps := []
	var doorway := 0
	for i in 48:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 48)
		var at: Vector3 = way * battle.reach_to_wall(Vector3.ZERO, way, 40.0)
		# 从敞开的门里穿出去的，量到的是通道的侧墙，不算水边。
		var through: float = way.x * Stage.HALF.y / way.z if way.z > 0.01 else INF
		if at.z > Stage.HALF.y + 0.2 and absf(through - Stage.GATE.x) < Stage.DOOR * 0.5:
			doorway += 1
			continue
		gaps.append(absf(_inside(at)))
	kit.expect(gaps.max() < 0.12 and doorway in [1, 2, 3], "墙正好立在水边，最多差 %.2f 米；%d 个方向从门口通出去" % [gaps.max(), doorway])
	var spills: Array = room.place.find_children("Spill*", "MeshInstance3D", true, false).map(func(node: MeshInstance3D) -> Vector3: return node.get_aabb().get_center().snapped(Vector3.ONE * 0.1))
	kit.expect(spills.size() == room.place.NOTCHES.size(), "石沿的缺口都在漫水 %s" % [spills])
	kit.expect(room.session.start_points.all(func(at: Vector3) -> bool: return Stage.footing(at) > 0.3 and arena.spot_is_clear(at, 0.4)), "起点在石台上，站得下四个人")
	await _close(room)


# --- 从头打到尾 ---------------------------------------------------------

func _duel(words: Array, crew: int) -> void:
	Arena.seen = false
	var room := _open(words)
	await physics_frame
	await physics_frame
	var session: Object = room.session
	var battle: Object = session.battle
	room.pilots = room._make_pilots(crew)
	kit.expect(battle.fighters.size() == crew, "%d 个人开局" % crew)
	kit.expect(room.place._sleeper.visible, "开打前青团坐在箬叶上打盹")
	var locked := -1
	var came := -1
	var first := Vector3.INF
	var seen := {}
	var rings := 0
	var up := 0.0
	strays.clear()
	most.clear()
	var arena: BattleRoom = session.rooms[0]
	var shut := true
	for t in 9000:
		if locked >= 0 and t == locked + 40:
			shut = shut and room.place._weir.visible and is_equal_approx(room.place._weir.scale.y, 1.0)
		for f: Node3D in battle.fighters:
			f.hp = f.max_hp() if f.has_method("max_hp") else f.def.max_hp
		room.advance()
		for actor: Node3D in room.actors:
			up = maxf(up, actor.position.y)
		for foe: Node3D in battle.foes:
			if not seen.has(foe.def.id):
				seen[foe.def.id] = t
			# 正常打要好几分钟，这里只求走完：血扣得快一点。两个人本来就打得快，不再多扣。
			if crew == 1 and t % 60 == 0 and foe.def.rank == foe.def.Rank.BOSS and foe.state != foe.State.CHANGING and foe.state != foe.State.ENTER and foe.vitals.leads(foe):
				battle.deal(foe, battle.fighters[0].global_position, foe.def.max_hp * 0.028, 0.0, 0.0, {"action": 0, "strike": 0, "weapon": battle.fighters[0].weapon.id, "source": &"melee", "owner": battle.fighters[0], "deed": null})
		if locked < 0 and arena.locked():
			locked = t
		# 睡着时的护盾也是规则里的一个身体，不算上场。
		var out: Array = battle.foes.filter(func(foe: Node3D) -> bool: return not foe.def.practice)
		if came < 0 and not out.is_empty():
			came = t
			first = out[0].global_position
		if arena.locked():
			_look_around(battle)
		rings = maxi(rings, Array(room.place.pond._until).filter(func(u: float) -> bool: return u > 0.0).size())
		if arena.phase == BattleRoom.Phase.CLEARED:
			for i in 40:
				room.advance()
			shut = shut and not room.place._weir.visible
			break
		if t % 8 == 0:
			await physics_frame
	kit.expect(locked > 0 and up > 0.3, "从石台走下台阶、进门、锁门，用了 %d 步" % locked)
	kit.expect(shut, "锁门时竹闸升起来，开门后沉回水里")
	kit.expect(came - locked == Arena.MARKS[Arena.Play.FULL].y and first.distance_to(Stage.SEAT) < 0.05, "锁门 %d 步后青团从打盹的地方跳出来" % (came - locked))
	kit.expect(seen.has(&"qingtuan_bowl") and seen.has(&"peanut_heart") and seen.has(&"xiao_qingtuan"), "二阶段的碗、花生之心和小青团都出来过 %s" % [seen])
	kit.expect(arena.phase == BattleRoom.Phase.CLEARED and not arena.locked(), "两个阶段打完，门开了，共 %d 步" % room.ticks)
	kit.expect(strays.is_empty(), "整场没有东西跑到水外面%s" % ["" if strays.is_empty() else "，出去了 %d 次，如 %s" % [strays.size(), strays.slice(0, 4)]])
	kit.expect(rings > 6 and rings < room.place.pond.MOST, "水面上同时最多荡着 %d 圈涟漪，够用" % rings)
	session.restart()
	room._react()
	room.advance()
	kit.expect(arena.phase == BattleRoom.Phase.IDLE and room.place._sleeper.visible and room.foe_views.keys().all(func(foe: Node3D) -> bool: return foe.def.practice), "R 重来：青团又坐回箬叶上")
	await _close(room)


# --- 斜切角 -------------------------------------------------------------

func _corners() -> void:
	for foe: String in ["qingtuan", "qingtuan2"]:
		var room := _open(["foe=" + foe, "seed=3"])
		await physics_frame
		await physics_frame
		var battle: Object = room.session.battle
		var arena: BattleRoom = room.session.rooms[0]
		var man: Node3D = battle.fighters[0]
		var pilot := Still.new()
		room.pilots.append(pilot)
		strays.clear()
		most.clear()
		var acted := {}
		# 先走到跟前把它叫醒，再缩到角里去。
		pilot.home = Stage.SEAT + Vector3(0, 0, 5)
		man.relocate(pilot.home, 0)
		for t in 420:
			man.hp = 1e5
			room.advance()
			if t % 8 == 0:
				await physics_frame
		# 四个斜切角的正中、斜边和直边相接的钝角，还有门口。
		for home: Vector3 in [Vector3(-9.6, 0, -7.6), Vector3(9.6, 0, -7.6), Vector3(9.6, 0, 7.6), Vector3(-9.6, 0, 7.6), Vector3(-11.3, 0, -5.8), Vector3(8.0, 0, 9.3), Vector3(-5, 0, 9.4)]:
			pilot.home = home
			man.relocate(home, 0)
			for t in 780:
				man.hp = 1e5
				room.advance()
				if arena.locked():
					_look_around(battle)
				for e: Dictionary in battle.events:
					acted[e.kind] = acted.get(e.kind, 0) + 1
				if t % 8 == 0:
					await physics_frame
		var tight := []
		for key: String in most:
			tight.append("%s %.2f" % [key, most[key]])
		kit.expect(strays.is_empty() and battle.foes.size() > 0, "%s：玩家缩在四个斜角和门口，什么都不会跑到水外面%s" % [foe, "" if strays.is_empty() else "，出去了 %d 次，如 %s" % [strays.size(), strays.slice(0, 5)]])
		print("    离水边最近还剩（米）：" + "，".join(tight))
		if foe == "qingtuan":
			kit.expect(acted.get(&"goo", 0) > 0 and acted.get(&"slam", 0) > 3, "角里挨过地毯 %d 次、跳压 %d 次" % [acted.get(&"goo", 0), acted.get(&"slam", 0)])
		else:
			kit.expect(acted.get(&"seeds", 0) > 0 and acted.get(&"seed_burst", 0) > 0, "角里挨过水镜花生 %d 颗" % acted.get(&"seed_burst", 0))
		await _close(room)


# --- 倒影 ---------------------------------------------------------------

func _truth() -> void:
	var room := _open(["foe=qingtuan2", "seed=3"])
	await physics_frame
	await physics_frame
	kit.expect(Shared.here(), "开场以后，白盒特效知道脚下是镜面水")
	kit.expect(room.place._sleeper == null, "直接打二阶段时没有打盹的青团")
	var battle: Object = room.session.battle
	room.pilots = room._make_pilots(1)
	var truth: Node3D = room.place.truth
	var closer := true
	var glued := true
	var apart := true
	var bare := true
	var seeds := 0
	var pools := 0
	var last := {}
	for t in 2600:
		battle.fighters[0].hp = 1e5
		room.advance()
		if t % 8 == 0:
			await physics_frame
		var i := 0
		for foe: Node3D in battle.foes:
			if not "seeds" in foe:
				continue
			if not foe.spots.is_empty():
				for node: MeshInstance3D in room.foe_views[foe].find_children("*", "MeshInstance3D", true, false):
					if node.is_visible_in_tree() and node.material_override is ShaderMaterial and node.material_override.shader == truth.SPOT:
						pools += 1
						bare = bare and node.material_override.get_shader_parameter("patch") == 0.0
			for seed: RefCounted in foe.seeds:
				if seed.over():
					continue
				var nut: MeshInstance3D = truth._nuts[i]
				i += 1
				seeds += 1
				glued = glued and nut.visible and Vector2(nut.position.x - seed.at.x, nut.position.z - seed.at.z).length() < 0.001
				closer = closer and nut.position.y <= last.get(seed.id, INF) + 0.0001
				last[seed.id] = nut.position.y
				# 爆出来之前，水面上只有红圈，没有画出来的水和花生。
				for view: Node3D in room.foe_views.values():
					var actor: RefCounted = view._actor
					if actor != null and "mirror" in actor and actor.mirror._shown.has(seed.id):
						var entry: Dictionary = actor.mirror._shown[seed.id]
						bare = bare and entry.pool.material_override.get_shader_parameter("patch") == 0.0 and not entry.nut.visible
		if last.size() >= 4 and pools > 0:
			break
	kit.expect(seeds > 0 and closer and glued, "水镜花生在倒影里跟着红圈走，只会越升越近（看了 %d 颗）" % last.size())
	kit.expect(bare and pools > 0, "爆出来之前，水面上只有红圈；召唤小青团时也不再画假水洼")
	for node: GeometryInstance3D in truth.find_children("*", "GeometryInstance3D", true, false):
		apart = apart and node.layers == Mirror.TWIN
	kit.expect(apart, "倒影专用的东西只给镜像镜头看")
	var loop := []
	for node: GeometryInstance3D in room.find_children("*", "GeometryInstance3D", true, false):
		for paint: Material in WarmUp.paints(node):
			if paint is ShaderMaterial and paint.get_shader_parameter("mirror") != null and node.layers & (1 | Mirror.TWIN):
				loop.append(node.name)
	kit.expect(loop.is_empty(), "取用镜面图的东西都不会被镜子自己拍到 %s" % [loop])
	await _close(room)
	kit.expect(not Shared.here(), "离开房间后，白盒特效恢复原样")
	# 一阶段：血越少，倒影里的光越亮。
	room = _open(["foe=qingtuan", "seed=3"])
	await physics_frame
	room.pilots = room._make_pilots(1)
	battle = room.session.battle
	var lights := []
	for t in 4000:
		battle.fighters[0].hp = 1e5
		room.advance()
		if t % 8 == 0:
			await physics_frame
		if battle.foes.size() == 1 and battle.foes[0].def.id == &"qingtuan" and battle.foes[0].state == battle.foes[0].State.ROAM and lights.size() < 3:
			battle.foes[0].hp = battle.foes[0].def.max_hp * [0.95, 0.55, 0.15][lights.size()]
			for i in 60:
				battle.fighters[0].hp = 1e5
				room.advance()
			lights.append(room.place.truth._lit)
		if lights.size() == 3:
			break
	kit.expect(lights.size() == 3 and lights[0] < lights[1] and lights[1] < lights[2], "一阶段倒影肚子里的光，血越少越亮 %s" % [lights.map(func(x: float) -> float: return snappedf(x, 0.01))])
	await _close(room)


# --- 水 -----------------------------------------------------------------

func _water() -> void:
	var room := _open(["foe=qingtuan2", "seed=3"])
	await physics_frame
	room.pilots = room._make_pilots(1)
	var battle: Object = room.session.battle
	var pushed := 0.0
	var wet := false
	var quiet := true
	var waves := 0
	for t in 1700:
		battle.fighters[0].hp = 1e5
		room.advance()
		if t % 8 == 0:
			await physics_frame
		waves = maxi(waves, room.place.pond._waves.size())
		wet = wet or (room.effects.sesame.spray != null and room.effects.sesame.spray.visible)
		for i in room.place._afloat.size():
			pushed = maxf(pushed, _astray(room, i))
		# 会伤人的浪旁边不再画白线余波，涟漪由水面自己荡。
		for node: MeshInstance3D in room.effects.find_children("*", "MeshInstance3D", true, false):
			if node.is_visible_in_tree() and node.material_override is ShaderMaterial and node.material_override.shader == RIPPLE:
				quiet = false
	kit.expect(wet, "芝麻落水会溅起水珠")
	kit.expect(waves > 0 and quiet, "冲击波推着水面走，不另画白线余波")
	room.pilots.clear()
	battle.waves.clear()
	for i in 1500:
		room.place.pond._waves.clear()
		room.place._drift(1.0 / 60.0)
	var back := 0.0
	for i in room.place._afloat.size():
		back = maxf(back, _astray(room, i))
	kit.expect(pushed > 0.25 and pushed < 4.0 and back < 0.05, "冲击波把箬叶最远推开 %.2f 米，过后漂回原处（差 %.2f 米）" % [pushed, back])
	await _close(room)


func _astray(room: Fitted, i: int) -> float:
	var home: Array = room.place.FRONDS[i]
	return Vector2(room.place._afloat[i][0].x - home[0], room.place._afloat[i][0].z - home[1]).length()


# --- 预热 ---------------------------------------------------------------

func _signatures(into: Dictionary, under: Node) -> void:
	for node: GeometryInstance3D in under.find_children("*", "GeometryInstance3D", true, false):
		if node.is_visible_in_tree():
			for paint in WarmUp.paints(node):
				into[WarmUp.look_of(paint)] = String(node.name)


func _warm() -> void:
	var room := _open(["foe=qingtuan", "seed=5", "duo"])
	await physics_frame
	var warm := WarmUp.new(room)
	var ready := {}
	var shelf := Node3D.new()
	root.add_child(shelf)
	var list: Array = room.exhibits(warm)
	for item: Array in list:
		item[1].call(shelf, Vector3.ZERO)
	_signatures(ready, shelf)
	_signatures(ready, room.effects)
	# 演出里的水花和雾平时藏着，也要先看过。
	var staged := 0
	var missed := []
	for node: GeometryInstance3D in room.place.crown.find_children("*", "GeometryInstance3D", true, false) + room.place.find_children("Shell", "GeometryInstance3D", true, false) + room.place.find_children("Puff*", "GeometryInstance3D", true, false):
		for paint in WarmUp.paints(node):
			staged += 1
			if not ready.has(WarmUp.look_of(paint)):
				missed.append(node.name)
	kit.expect(staged >= 4 and missed.is_empty(), "苏醒演出的水帘、水珠、晨雾和护盾都预热过（%d 件）%s" % [staged, missed])
	warm.finish()
	shelf.free()
	room.pilots = room._make_pilots(2)
	var battle: Object = room.session.battle
	var used := {}
	for t in 5200:
		for f: Node3D in battle.fighters:
			f.hp = 1e5
		room.advance()
		for foe: Node3D in battle.foes:
			if t % 50 == 0 and foe.def.rank == foe.def.Rank.BOSS and foe.state == foe.State.ROAM and foe.def.id == &"qingtuan":
				battle.deal(foe, battle.fighters[0].global_position, foe.def.max_hp * 0.07, 0.0, 0.0, {"action": 0, "strike": 0, "weapon": battle.fighters[0].weapon.id, "source": &"melee", "owner": battle.fighters[0], "deed": null})
		if t % 8 == 0:
			await physics_frame
			_signatures(used, room)
	var late := used.keys().filter(func(key: Variant) -> bool: return not ready.has(key))
	kit.expect(used.size() > 25 and late.is_empty(), "打斗里露过面的 %d 种材质，开场都预热过%s" % [used.size(), "" if late.is_empty() else "，漏了 %s" % [late.map(func(key: Variant) -> String: return used[key])]])
	await _close(room)
