extends SceneTree
## 扶梯规则。分段参数：
##   plain   1 到 4 人站着坐上行、下行
##   odd     中途走、逆行、冲刺、出手、有人倒地、有人没上来、进房带人
##   storm   四个人在扶梯上乱按一分半钟
##   home    自动玩家坐下楼、打完、再坐回楼上，固定的十局

const Kit = preload("kit.gd")
const Riser = Kit.Riser
const Fighter = Kit.Fighter
const MallPilot = preload("../pilot.gd")
const Items = preload("../../whitebox_room/items/all.gd")
const DT := 1.0 / 60.0

var kit: Kit


func _initialize() -> void:
	kit = Kit.new(self)
	await process_frame
	var parts := OS.get_cmdline_user_args()
	if parts.is_empty() or "plain" in parts:
		await _plain()
	if parts.is_empty() or "odd" in parts:
		await _odd()
	if parts.is_empty() or "storm" in parts:
		await _storm()
	if parts.is_empty() or "home" in parts:
		await _home()
	kit.finish("乘扶梯 " + " ".join(parts))


## 走一步，顺带检查没有人离开地面、没有人陷进墙里。
func _step(s: Kit.MallSession, frames: Array) -> bool:
	await physics_frame
	s.step(frames)
	return kit.grounded(s) and s.battle.fighters.all(func(f: Fighter) -> bool: return f.global_position.is_finite() and f.global_position.y == 0.0)


func _plain() -> void:
	print("站着乘坐")
	for side: float in [1.0, -1.0]:
		for count in range(1, 5):
			var s := kit.mall(count)
			var riser: Riser = s.world.ground.risers[0]
			var middle := (riser.lane().x + riser.lane().y) * 0.5
			for i in count:
				var gone := 0.4 + 0.8 * i
				kit.put(s, i, gone if side > 0.0 else riser.length - gone, side * (middle + (0.2 if i % 2 == 0 else -0.2)))
			var ground: Kit.Ground = s.world.ground
			var safe := true
			var steady := true
			var smooth := true
			var slip := 0.0
			var phase := {}
			var last := {}
			var t := 0
			while t < 700:
				t += 1
				safe = await _step(s, Kit.still(count)) and safe
				for f in s.battle.fighters:
					var p := Kit.on(s, f.slot)
					var gone := p.x if side > 0.0 else riser.length - p.x
					var tall := ground.footing(f.global_position)
					if last.has(f.slot):
						# 下行只降不升，上行只升不降，一步里的变化不超过一厘米半。
						steady = steady and (tall - last[f.slot]) * side < 0.0001
						smooth = smooth and absf(tall - last[f.slot]) < 0.015
					last[f.slot] = tall
					if gone > 1.0 and gone < riser.length - 0.1:
						var cell := Riser.tread(gone, ground.clock).y
						if phase.has(f.slot):
							slip = maxf(slip, absf(cell - phase[f.slot]) * Riser.PITCH)
						phase[f.slot] = cell
				if range(count).all(func(i: int) -> bool: return (Kit.on(s, i).x - riser.length * (0.5 + 0.5 * side)) * side > 0.2):
					break
			var rest := s.battle.fighters.map(func(f: Fighter) -> Vector3: return f.global_position)
			for i in 90:
				await _step(s, Kit.still(count))
			var stopped := range(count).all(func(i: int) -> bool: return rest[i].distance_to(s.battle.fighters[i].global_position) < Riser.RUNOUT and s.carried.is_empty())
			var way := "下行" if side > 0.0 else "上行"
			kit.expect(safe and t < 700 and stopped, "%d 人%s，%.1f 秒全部送到，出梯后停住" % [count, way, t * DT])
			kit.expect(steady and smooth, "%d 人%s，脚下高度只往一个方向变，没有跳动" % [count, way])
			kit.expect(slip < 0.002 and phase.size() == count, "%d 人%s，站着的人始终踩在同一级梯级上（最多错开 %.1f 毫米）" % [count, way, slip * 1000.0])
			s.free()


func _odd() -> void:
	print("各种情况")
	var s := kit.mall(1)
	var riser: Riser = s.world.ground.risers[0]
	var middle := (riser.lane().x + riser.lane().y) * 0.5
	var down := Vector3(riser.way.x, 0, riser.way.y)
	# 边坐边走比站着快，逆着走也能走回来。
	var speeds := {}
	for name: String in ["站", "顺", "逆"]:
		kit.put(s, 0, 5.0, middle)
		for i in 20:
			await _step(s, [kit.frame({"站": Vector3.ZERO, "顺": down, "逆": -down}[name])])
		var from := Kit.on(s, 0).x
		for i in 30:
			await _step(s, [kit.frame({"站": Vector3.ZERO, "顺": down, "逆": -down}[name])])
		speeds[name] = (Kit.on(s, 0).x - from) / 0.5
	kit.expect(absf(speeds["站"] - Riser.BELT) < 0.01, "站着每秒走 %.2f 米，和梯级一样快" % speeds["站"])
	kit.expect(speeds["顺"] > Riser.BELT + 2.4 and speeds["逆"] < -1.0, "顺着走每秒 %.2f 米，逆着走每秒 %.2f 米，走错边也能走回来" % [speeds["顺"], speeds["逆"]])
	# 中途停下。
	kit.put(s, 0, 2.0, middle)
	for i in 30:
		await _step(s, [kit.frame(down)])
	var half := Kit.on(s, 0).x
	for i in 15:
		await _step(s, [kit.frame()])
	var slowed := Kit.on(s, 0).x
	for i in 30:
		await _step(s, [kit.frame()])
	kit.expect(slowed - half < 0.6 and absf(Kit.on(s, 0).x - slowed - Riser.BELT * 0.5) < 0.01, "中途松手，四分之一秒内就停下来跟着梯级走")
	# 冲刺：顺着、逆着、横着都不会冲出扶手。
	var safe := true
	for way: Vector3 in [down, -down, down.cross(Vector3.UP), -down.cross(Vector3.UP)]:
		kit.put(s, 0, 5.0, middle)
		for i in 60:
			var frame := kit.frame(way, way)
			frame.dodge = i % 20 == 0
			safe = await _step(s, [frame]) and safe
			var p := Kit.on(s, 0)
			safe = safe and (p.y > 0.0 or p.x < 0.0 or p.x > riser.length) and absf(p.y) < riser.link.width * 0.5
	kit.expect(safe, "在扶梯上朝四个方向连续冲刺，都不会穿过扶手和隔板")
	# 出手和蓄力时照样被带着走。
	kit.put(s, 0, 2.0, middle)
	var swings := 0
	var began := Kit.on(s, 0).x
	for i in 120:
		var frame := kit.frame(Vector3.ZERO, down)
		frame.attack = i % 14 == 0
		await _step(s, [frame])
		swings += int(s.battle.fighters[0].state == Fighter.State.ATTACK)
	kit.expect(swings > 40 and Kit.on(s, 0).x - began > 2.5, "在扶梯上可以出手，出手时照样往下走")
	s.free()

	# 有人没上来：先走的人被出屏限制拦在画面里，后面的人跟上后继续。
	s = kit.mall(3)
	riser = s.world.ground.risers[0]
	kit.put(s, 0, 1.0, middle)
	kit.put(s, 1, 0.4, middle)
	kit.put(s, 2, -10.5, 0.3)
	safe = true
	var widest := 0.0
	var bound := Kit.PartyFrame.limit()
	for i in 1500:
		safe = await _step(s, Kit.still(3)) and safe
		var span := Kit.PartyFrame.spread(_spots(s))
		widest = maxf(widest, maxf(span.z / bound.x, span.w / bound.y))
	kit.expect(safe and widest <= 1.001 and Kit.on(s, 2).x < -10.0, "有人留在走廊里不动，乘梯的人不会被带出画面")
	var arrived := 0
	for i in 900:
		var frames := Kit.still(3)
		var p := Kit.on(s, 2)
		frames[2] = kit.frame(down + Vector3(riser.right.x, 0, riser.right.y) * (middle - p.y) * 0.6 if p.x < 0.8 else Vector3.ZERO)
		safe = await _step(s, frames) and safe
		arrived = range(3).filter(func(n: int) -> bool: return Kit.on(s, n).x > riser.length).size()
	kit.expect(safe and arrived == 3, "落下的人跟上来以后，三个人都到了楼下")
	s.free()

	# 乘梯时倒地：继续被带到底，队友一起坐着就能救。
	s = kit.mall(2)
	riser = s.world.ground.risers[0]
	kit.put(s, 0, 2.0, middle)
	kit.put(s, 1, 2.6, middle)
	s.battle.fighters[1].take(9999.0, down, 0.0) if s.battle.fighters[1].has_method("take") else s.battle.fighters[1].set("hp", 0.0)
	s.battle.fighters[1].hp = 0.0
	s.battle.fighters[1].state = Fighter.State.DOWN
	var revived := -1.0
	safe = true
	for i in 700:
		var frame := kit.frame()
		frame.interact_held = true
		safe = await _step(s, [frame, kit.frame()]) and safe
		if revived < 0.0 and s.battle.fighters[1].alive():
			revived = i * DT
	kit.expect(safe and revived > 0.0 and Kit.on(s, 1).x > riser.length, "倒在扶梯上的人被一起送到底，队友在梯上 %.1f 秒把他救起" % revived)
	s.free()

	# 队友正坐在扶梯上，新玩家中途加入。
	safe = true
	var landed := true
	for along: float in [0.4, 3.0, 5.0, 8.0, 9.7]:
		s = kit.mall(1)
		riser = s.world.ground.risers[0]
		kit.put(s, 0, along, middle)
		for i in range(1, 4):
			var fighter := Fighter.new()
			fighter.setup(i, kit.BODY, Kit.WeaponInstance.new(kit.BAGUETTE))
			s.battle.add_fighter(fighter, s.join_spot())
			safe = await _step(s, Kit.still(i + 1)) and safe
			landed = landed and absf(Kit.on(s, i).y) < riser.link.width * 0.5
		for i in 60 * 9:
			safe = await _step(s, Kit.still(4)) and safe
		for i in 4:
			landed = landed and (Kit.on(s, i).x >= riser.length or Kit.on(s, i).x <= 0.0)
		s.free()
	kit.expect(safe and landed, "队友坐在扶梯上时另外三人陆续加入，都落在扶手以内，站着不动也都能被送到头")

	# 一个人先进战斗房，还在扶梯上的人被带进房。
	s = kit.mall(4)
	riser = s.world.ground.risers[0]
	kit.put(s, 0, riser.length + 4.6, 0.0)
	for i in range(1, 4):
		kit.put(s, i, 2.0 + 2.2 * i, middle if i != 2 else -middle)
	safe = true
	for i in 240:
		var frames := Kit.still(4)
		if s.current == null:
			frames[0] = kit.frame(down)
		safe = await _step(s, frames) and safe
	kit.expect(safe and s.fighting() and s.battle.fighters.all(func(f: Fighter) -> bool: return s.current.contains(f.global_position)), "一个人先进房，三个人还在扶梯上，开战时全部带进房，门关上")
	s.free()


func _spots(s: Kit.MallSession) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for f in s.battle.fighters:
		out.append(f.global_position)
	return out


func _storm() -> void:
	print("乱按")
	var s := kit.mall(4)
	var riser: Riser = s.world.ground.risers[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var frames := Kit.still(4)
	var safe := true
	var ridden := 0
	var out := 0.0
	var bound := Kit.PartyFrame.limit()
	for t in 5400:
		for i in 4:
			var frame: Kit.InputFrame = frames[i]
			frame.dodge = rng.randf() < 0.02
			frame.attack = rng.randf() < 0.04
			frame.skill = rng.randf() < 0.01
			if t % 30 == i * 7:
				frame.move = Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * (1.0 if rng.randf() < 0.7 else 0.0)
				frame.aim = Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
			# 走远了就拉回扶梯附近，时间都花在梯上。
			var p := Kit.on(s, i)
			if p.x < -4.0 or p.x > riser.length + 2.4:
				frame.move = Vector3(riser.way.x, 0, riser.way.y) * (1.0 if p.x < 0.0 else -1.0) - Vector3(riser.right.x, 0, riser.right.y) * p.y * 0.3
			ridden += int(riser.riding(Kit.Dungeon.flat(s.battle.fighters[i].global_position)))
		safe = await _step(s, frames) and safe
		var span := Kit.PartyFrame.spread(_spots(s))
		out = maxf(out, maxf(span.z / bound.x, span.w / bound.y))
	kit.expect(safe and ridden > 5400, "四个人乱走、乱冲、乱打 90 秒，没有人穿墙或掉出地面（人均在梯上 %.0f 秒）" % (ridden * DT / 4.0))
	kit.expect(out < 1.001, "全程没有人被带出画面")
	s.free()


## 16、19、30、40 这四局，两名自动玩家曾经有一个正对着自助台走不动，同屏限制又把扶梯上的同伴拦住。
func _home() -> void:
	print("自动玩家打完回楼上")
	for count: int in [2, 4]:
		var stuck := []
		var slowest := 0.0
		for seed_value: int in [16, 19, 30, 40, 5]:
			var s := kit.mall(count, seed_value)
			for rule: Resource in Items.ALL:
				if s.battle.triggers.held(0, rule.id) == null:
					s.battle.triggers.hold(0, rule)
			var pilots := []
			for f in s.battle.fighters:
				f.def = f.def.duplicate()
				f.def.max_hp = 100000.0
				f.hp = 90000.0
				pilots.append(MallPilot.new())
			var home := false
			var t := 0
			while not home and t < 60 * 90:
				await _step(s, s.battle.fighters.map(func(f: Fighter) -> Kit.InputFrame: return pilots[f.slot].drive(s, f, t)))
				t += 1
				home = s.rooms[0].phase != s.rooms[0].Phase.IDLE and not s.fighting() and s.battle.fighters.all(func(f: Fighter) -> bool: return Kit.on(s, f.slot).x < -1.0)
			slowest = maxf(slowest, t / 60.0)
			if not home:
				stuck.append(seed_value)
			s.free()
			await process_frame
		kit.expect(stuck.is_empty(), "%d 名自动玩家五局都回到了楼上，最慢 %.0f 秒%s" % [count, slowest, "" if stuck.is_empty() else "，停住的种子 %s" % [stuck]])
