extends SceneTree
## 搓条横扫丢出来的粘脚地毯：粘脚不伤人，铺在要逃的那一边，总给人留一条路，转完就化掉。

const Kit = preload("kit.gd")
const Battle = Kit.Battle
const Fighter = Kit.Fighter
const Foe = preload("res://combat/foe.gd")
const Goo = preload("res://combat/goo.gd")
const Layer = preload("res://combat/foes/goo_layer.gd")
const GooView = preload("../view/goo_view.gd")
const Effects = preload("../view/effects_view.gd")
const QINGTUAN = preload("res://combat/content/qingtuan.tres")
const STEP := 1.0 / 60.0
const S := Foe.State

var kit := Kit.new(self)
var roll: Resource = QINGTUAN.attacks.filter(func(a: Resource) -> bool: return a.gesture == "spin")[0]
var def: Resource = roll.strikes[0].whirl.goo


func _initialize() -> void:
	await physics_frame
	_slows()
	_heavier_and_heavier()
	_pulls_back()
	_never_backwards()
	_dash_through()
	_over_ice()
	_only_people()
	_thrown_ahead()
	_forces_a_choice()
	_melts()
	_drawn_where_it_sticks()
	await _always_a_way()
	await _cleared()
	kit.finish("粘脚地毯专项")


## 直接摆一块已经落地的。
func lay(b: Battle, from: Vector3, to: Vector3) -> Goo:
	var goo := Goo.new(def)
	goo.from = from
	goo.to = to
	goo.age = def.flight_ticks
	b.goos.append(goo)
	return goo


func walk(b: Battle, way: Vector3, count: int, dash_at := -1) -> void:
	for t in count:
		var f := kit.frame(way)
		f.dodge = t == dash_at
		b.step([f])


func speed(man: Fighter) -> float:
	return man.last_motion.length() * 60.0


func rolling(gap: float, players := 1) -> Battle:
	var weapons := []
	weapons.resize(players)
	weapons.fill(Kit.BAGUETTE)
	var b := kit.field(weapons, 3.0)
	for fighter in b.fighters:
		fighter.hp = 1e6
	var foe := b.add_foe(QINGTUAN, Vector3.FORWARD * gap)
	foe.def = QINGTUAN.duplicate()
	var list: Array[Resource] = [roll]
	foe.def.attacks = Array(list, TYPE_OBJECT, &"Resource", preload("res://combat/data/action_def.gd"))
	foe.def.opener = null
	foe.state = S.ROAM
	foe.rest = 0
	return b


# --- 粘脚 ---------------------------------------------------------------

func _slows() -> void:
	var b := kit.field([Kit.BAGUETTE])
	var man := b.fighters[0]
	walk(b, Vector3.RIGHT, 220)
	var fast := speed(man)
	lay(b, man.global_position + Vector3(1.5, 0, -6), man.global_position + Vector3(1.5, 0, 6))
	var into := 0
	while not b.goos[0].sticks(man.global_position):
		walk(b, Vector3.RIGHT, 1)
	while speed(man) > def.slow * man.def.walk + 0.05 and into < 60:
		walk(b, Vector3.RIGHT, 1)
		into += 1
	kit.expect(fast > 4.0 and into < 12 and man.run_mix == 0.0, "跑着踩上去，%d 步内从 %.1f 掉到 %.1f 米/秒，也不再是跑" % [into, fast, speed(man)])
	var out := 0
	while b.goos[0].sticks(man.global_position):
		walk(b, Vector3.RIGHT, 1)
		out += 1
	walk(b, Vector3.RIGHT, 30)
	kit.expect(out > 60 and absf(speed(man) - man.def.walk) < 0.02, "走出来用了 %d 步，出来后是走路，要重新走一阵才跑得起来" % out)
	kit.expect(man.hp == man.def.max_hp, "全程没掉血")
	b.free()


## 泥里起步：不是一下就有速度，走出一小段最快，再往后越来越沉。平地上不变。
func _heavier_and_heavier() -> void:
	var curves := []
	for sticky: bool in [false, true]:
		var b := kit.field([Kit.BAGUETTE])
		if sticky:
			lay(b, Vector3(-9, 0, 0), Vector3(9, 0, 0))
		var curve := []
		for t in 90:
			walk(b, Vector3.RIGHT, 1)
			curve.append(speed(b.fighters[0]))
		curves.append(curve)
		b.free()
	var mud: Array = curves[1]
	var top: float = mud.max()
	var when := mud.find(top)
	var rising := range(1, when).all(func(i: int) -> bool: return mud[i] >= mud[i - 1] - 0.001 and mud[i] - mud[i - 1] < 0.09)
	var sinking := range(when + 1, 90).all(func(i: int) -> bool: return mud[i] <= mud[i - 1] + 0.001)
	kit.expect(mud[2] < curves[0][2] * 0.5 and when >= 12 and rising, "起步费劲：第 3 步 %.2f 米/秒，平地是 %.2f；第 %d 步才到最快 %.2f" % [mud[2], curves[0][2], when + 1, top])
	kit.expect(sinking and mud[89] < top * 0.85 and absf(mud[89] - def.heavy * Kit.BODY.walk) < 0.02, "接着越走越沉，落到 %.2f 米/秒为止" % mud[89])
	# 站着不动的人脚下铺上再收掉，和从没铺过一样。
	var clean := []
	for touched: bool in [false, true]:
		var c := kit.field([Kit.BAGUETTE])
		if touched:
			lay(c, Vector3(-9, 0, 0), Vector3(9, 0, 0))
		walk(c, Vector3.RIGHT, 40)
		c.goos.clear()
		walk(c, Vector3.ZERO, 60)
		var from := c.fighters[0].global_position
		walk(c, Vector3.RIGHT, 200)
		var gone := c.fighters[0].global_position.x - from.x
		walk(c, Vector3.ZERO, 30)
		clean.append([snappedf(gone, 0.001), snappedf(c.fighters[0].global_position.x - from.x - gone, 0.001)])
		c.free()
	kit.expect(clean[0] == clean[1], "离开地毯以后，平地上的走、跑和刹停一点不差：%s" % [clean])


## 松手：当场停住，不往前滑；再平顺地被扯回去一小段，然后真的停下。
func _pulls_back() -> void:
	var b := kit.field([Kit.BAGUETTE])
	var man := b.fighters[0]
	lay(b, Vector3(-9, 0, 0), Vector3(9, 0, 0))
	walk(b, Vector3.RIGHT, 80)
	var at := man.global_position.x
	var forward := 0.0
	var fastest := 0.0
	var jerk := 0.0
	var last := 0.0
	for t in def.recoil_ticks + 10:
		walk(b, Vector3.ZERO, 1)
		forward = maxf(forward, man.global_position.x - at)
		fastest = maxf(fastest, speed(man))
		jerk = maxf(jerk, absf(speed(man) - last))
		last = speed(man)
	kit.expect(forward <= 0.0, "松开方向当场停住，一点不往前滑")
	kit.expect(absf(at - man.global_position.x - def.recoil) < 0.002 and speed(man) == 0.0, "再被扯回去 %.2f 米，然后停稳" % (at - man.global_position.x))
	kit.expect(fastest < 1.6 and jerk < 0.35, "扯的过程是慢慢起、慢慢停：最快 %.2f 米/秒，一步最多变 %.2f" % [fastest, jerk])
	# 扯到一半又走：接着往前，不会先被扯完。
	walk(b, Vector3.RIGHT, 80)
	walk(b, Vector3.ZERO, 5)
	at = man.global_position.x
	walk(b, Vector3.RIGHT, 1)
	kit.expect(man.global_position.x >= at, "扯到一半又按方向，立刻听手的")
	# 出手时不扯，免得打歪；冲刺也把丝挣断。
	for how: String in ["出手", "冲刺"]:
		walk(b, Vector3.RIGHT, 60)
		var f := kit.frame()
		f.attack = how == "出手"
		f.dodge = how == "冲刺"
		b.step([f])
		walk(b, Vector3.ZERO, 2)
		kit.expect(man.tether.strand == Vector3.ZERO, how + "时丝就断了，不会再往回扯")
		walk(b, Vector3.ZERO, 60)
	kit.expect(man.hp == man.def.max_hp, "扯来扯去也不掉血")
	b.free()


## 一下一下地点方向键，也总是往前挪，不会越点越往后。
func _never_backwards() -> void:
	var slowest := INF
	for tap: int in [1, 2, 4, 8, 20]:
		var b := kit.field([Kit.BAGUETTE])
		lay(b, Vector3(-9, 0, 0), Vector3(9, 0, 0))
		var last := 0.0
		for n in 6:
			walk(b, Vector3.RIGHT, tap)
			walk(b, Vector3.ZERO, 20)
			slowest = minf(slowest, b.fighters[0].global_position.x - last)
			last = b.fighters[0].global_position.x
		b.free()
	kit.expect(slowest > 0.0 and def.recoil < def.stretch, "点一下走一步，每次都有净前进，最少 %.4f 米" % slowest)


## 冲刺冲得进去、也穿得过去；停在上面照样粘。
func _dash_through() -> void:
	var clear := kit.field([Kit.BAGUETTE])
	walk(clear, Vector3.RIGHT, 12, 0)
	var free := clear.fighters[0].global_position.x
	clear.free()
	var b := kit.field([Kit.BAGUETTE])
	var man := b.fighters[0]
	lay(b, Vector3(2.6, 0, -6), Vector3(2.6, 0, 6))
	walk(b, Vector3.RIGHT, 12, 0)
	kit.expect(is_equal_approx(man.global_position.x, free), "冲刺的距离一点没变：%.2f 对 %.2f 米" % [man.global_position.x, free])
	walk(b, Vector3.RIGHT, 1)
	kit.expect(b.goos[0].sticks(man.global_position), "这一冲正好停在地毯上")
	walk(b, Vector3.RIGHT, 8)
	kit.expect(speed(man) < def.slow * man.def.walk + 0.02 and man.run_mix == 0.0, "停在上面照样粘脚，按住方向也接不上奔跑")
	b.free()
	var c := kit.field([Kit.BAGUETTE])
	lay(c, Vector3(1.35, 0, -6), Vector3(1.35, 0, 6)).radius = 0.8
	walk(c, Vector3.RIGHT, 16, 0)
	kit.expect(not c.goos[0].sticks(c.fighters[0].global_position) and speed(c.fighters[0]) > 4.0, "窄的地方冲得过去，出来接着跑")
	c.free()


## 和冰面叠在一起：粘脚说了算，不打滑也不变快。
func _over_ice() -> void:
	var speeds := []
	var slides := []
	for ice: bool in [false, true]:
		var b := kit.field([Kit.BAGUETTE])
		var man := b.fighters[0]
		lay(b, Vector3(-8, 0, 0), Vector3(8, 0, 0))
		if ice:
			b.stain(Vector3.ZERO, 8.0, 1000, 1.6)
		walk(b, Vector3.RIGHT, 60)
		speeds.append(snappedf(speed(man), 0.001))
		var at := man.global_position
		walk(b, Vector3.ZERO, 40)
		slides.append(snappedf(at.distance_to(man.global_position), 0.001))
		b.free()
	kit.expect(speeds[0] == speeds[1] and slides[0] == slides[1], "垫着冰和没垫冰，走得一样慢，停下也一样不滑：%s 米/秒" % [speeds])
	var c := kit.field([Kit.BAGUETTE])
	c.stain(Vector3.ZERO, 8.0, 1000, 1.6)
	walk(c, Vector3.RIGHT, 60)
	kit.expect(speed(c.fighters[0]) > speeds[0] * 2.0, "旁边没粘脚的冰面照旧打滑")
	c.free()


func _only_people() -> void:
	var moved := []
	for sticky: bool in [false, true]:
		var b := kit.field([Kit.BAGUETTE])
		b.fighters[0].hp = 1e6
		var bun := b.add_foe(Kit.BUN, Vector3(0, 0, -12))
		bun.state = S.ROAM
		if sticky:
			lay(b, Vector3(0, 0, -12), Vector3(0, 0, -4))
		walk(b, Vector3.ZERO, 120)
		moved.append(bun.global_position)
		b.free()
	kit.expect(moved[0] == moved[1], "别的敌人踩上去照走不误")


# --- 丢在哪里 -----------------------------------------------------------

## 开转那一步丢一块，横在他前面；飞的时候不粘，落地才粘。
func _thrown_ahead() -> void:
	var ahead := true
	var harmless := true
	var once := true
	var landed := []
	for way: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3(1, 0, 1).normalized(), Vector3(-1, 0, 1).normalized()]:
		var b := rolling(3.5)
		var man := b.fighters[0]
		var foe: Foe = b.foes[0]
		var thrown := 0
		var goo: Goo
		while foe.state != S.SPENT:
			b.step([kit.frame(way)])
			for e in b.events.filter(func(e: Dictionary) -> bool: return e.kind == &"goo"):
				thrown += 1
				goo = e.goo
				landed.append(foe.run.clock == roll.first_open())
				var near := Geometry3D.get_closest_point_to_segment(man.global_position, goo.from, goo.to)
				ahead = ahead and (near - man.global_position).normalized().dot(way) > 0.8 and goo.from.distance_to(goo.to) > 3.0
			if goo != null and not goo.landed():
				harmless = harmless and b.goo_at((goo.from + goo.to) * 0.5) == null
		once = once and thrown == 1
		b.free()
	kit.expect(landed.size() == 4 and landed.all(func(ok: bool) -> bool: return ok) and once, "一次横扫只丢一块，就在开转那一步丢")
	kit.expect(ahead, "往哪边逃，地毯就横在哪边前面")
	kit.expect(harmless, "落地之前不粘脚")
	# 追谁就按谁算，踩上去谁都粘。
	var c := rolling(3.5, 2)
	while c.goos.is_empty():
		c.step([kit.frame(Vector3.BACK), kit.frame(Vector3.BACK)])
	var target: Fighter = c.foes[0].target
	var other := c.fighters[1 - target.slot]
	var spot := Geometry3D.get_closest_point_to_segment(target.global_position, c.goos[0].from, c.goos[0].to)
	kit.expect((spot - target.global_position).normalized().z > 0.8, "两个人时，按正被追的那个人铺")
	while not c.goos[0].landed():
		c.step([])
	other.global_position = c.goos[0].to
	for t in 30:
		c.step([kit.frame(Vector3.RIGHT if other.slot == 0 else Vector3.ZERO), kit.frame(Vector3.RIGHT if other.slot == 1 else Vector3.ZERO)])
	kit.expect(speed(other) < 1.2, "另一个人踩上去也粘")
	c.free()


## 照原来的方向一直跑会踩上去、被追上；看着地毯往留空的那边拐就没事。
func _forces_a_choice() -> void:
	var results := {}
	for gap: float in [3.0, 4.0]:
		for turned: bool in [false, true]:
			var b := rolling(gap)
			var foe: Foe = b.foes[0]
			var man := b.fighters[0]
			foe.rest = 1000000
			walk(b, Vector3.BACK, 200)
			foe.global_position = man.global_position + Vector3.FORWARD * gap
			foe.rest = 0
			var way := Vector3.BACK
			var hits := 0
			var stuck := 0
			var react := 0
			while foe.state != S.SPENT:
				if turned and not b.goos.is_empty():
					react += 1
					if react == 12:
						# 看见范围两成秒后，往没封住的那一侧斜着拐。
						var goo := b.goos[0]
						way = (Vector3.BACK + (goo.from - goo.to).normalized() * 1.2).normalized()
				b.step([kit.frame(way)])
				stuck += 1 if b.goo_at(man.global_position) != null else 0
				hits += b.events.filter(func(e: Dictionary) -> bool: return e.kind == &"hit" and e.dealt and e.target == man).size()
			results[[gap, turned]] = [hits, stuck]
			b.free()
	kit.expect(results[[3.0, false]][1] > 30 and results[[4.0, false]][1] > 30 and results[[3.0, false]][0] + results[[4.0, false]][0] > 0, "已经跑起来的人不理它、直着跑，会踩上去再被追上：%s（挨几下、粘几步）" % [[results[[3.0, false]], results[[4.0, false]]]])
	kit.expect(results[[3.0, true]] == [0, 0] and results[[4.0, true]] == [0, 0], "看见范围再往留空的那边拐，一步不粘，也扫不到")


func _melts() -> void:
	var b := rolling(4.0)
	var foe: Foe = b.foes[0]
	var last := 0
	var gone := 0
	while foe.state != S.SPENT:
		b.step([kit.frame(Vector3.RIGHT)])
		if foe.run != null and not b.goos.is_empty() and b.goos[0].melting < 0:
			last = foe.run.clock
		if foe.run != null and gone == 0 and foe.run.clock > 100 and b.goos.is_empty():
			gone = foe.run.clock
	kit.expect(last >= roll.last_close() - 1 and gone > last and gone - last <= def.melt_ticks + 2, "转完才开始化，%d 步化完" % (gone - last))
	b.free()
	# 半路被打破韧：飞着的不落地，落了地的跟着化。
	for wait: int in [5, 60]:
		var c := rolling(4.0)
		var broken: Foe = c.foes[0]
		while c.goos.is_empty() or c.goos[0].age < wait:
			c.step([kit.frame(Vector3.RIGHT)])
		c.deal(broken, Vector3.ZERO, 1.0, 0.0, 999.0, {"action": 0, "strike": 0, "weapon": 1, "source": &"melee", "owner": c.fighters[0], "deed": null})
		var sticky := 0
		var count := 0
		while not c.goos.is_empty() and count < 100:
			var goo := c.goos[0]
			sticky += 1 if goo.sticks(goo.from) else 0
			c.step([])
			count += 1
		kit.expect(broken.state == S.BROKEN and count <= def.melt_ticks + 2 and (sticky == 0) == (wait == 5), "丢出第 %d 步时被打破韧，地毯 %d 步后没了" % [wait, count])
		c.free()


# --- 画面 ---------------------------------------------------------------

## 飞的时候画出来的范围，和落地后粘脚的范围是同一段、同一个粗细。
func _drawn_where_it_sticks() -> void:
	for pair: Array in [[GooView.SHEET, "half_width"], [GooView.SPAN, "tint"]]:
		kit.expect(pair[0].get_shader_uniform_list().any(func(u: Dictionary) -> bool: return u.name == pair[1]), pair[0].resource_path.get_file() + " 语法有效")
	var b := rolling(4.0)
	var effects := Effects.new()
	b.add_child(effects)
	effects.setup(b)
	var worst := 0.0
	var seen := [0, 0]
	var over := 0.0
	var threads := [0.0, 0.0]
	var foe: Foe = b.foes[0]
	while foe.state != S.SPENT:
		b.step([kit.frame(Vector3.RIGHT)])
		effects.present(STEP)
		if b.goos.is_empty():
			continue
		var goo := b.goos[0]
		var parts: Array = effects.carpets._shown[goo.id].parts
		var node: MeshInstance3D = parts[1 if goo.landed() else 0]
		seen[1 if goo.landed() else 0] += 1
		var paint: ShaderMaterial = node.material_override
		var middle := Vector2(node.global_position.x, node.global_position.z)
		worst = maxf(worst, (middle + paint.get_shader_parameter("from")).distance_to(Vector2(goo.from.x, goo.from.z)))
		worst = maxf(worst, (middle + paint.get_shader_parameter("to")).distance_to(Vector2(goo.to.x, goo.to.z)))
		if not goo.landed():
			worst = maxf(worst, absf(paint.get_shader_parameter("half_widths").x - goo.radius))
		elif goo.age > def.flight_ticks + 21:
			worst = maxf(worst, absf(paint.get_shader_parameter("half_width") - goo.reach()))
		if goo.landed():
			over = maxf(over, paint.get_shader_parameter("half_width") / maxf(goo.reach(), 0.001))
			var part := 1 if goo.melting >= 0 else 0
			threads[part] = maxf(threads[part], paint.get_shader_parameter("pull"))
		if not node.visible:
			worst = INF
	kit.expect(worst < 0.01 and seen[0] == def.flight_ticks and seen[1] > 100, "先画 %d 步范围，再铺开；画的和粘的最多差 %.3f 米" % [seen[0], worst])
	kit.expect(over < 1.07 and threads[0] > 0.9 and threads[1] > 0.5, "落地时摊开到 %d%% 再弹回来，落地和化掉时边上都拉出丝" % roundi(over * 100.0))
	for t in 20:
		b.step([])
		effects.present(STEP)
	kit.expect(effects.carpets._shown.is_empty(), "化完以后画面也收掉")
	b.free()


# --- 整间房 -------------------------------------------------------------

## 房间里到处试：铺得下的，都真的走得出去；角落里堵死的，不铺。
func _always_a_way() -> void:
	var s := Kit.Session.new()
	root.add_child(s)
	Kit.Stage.new().build(s, "qingtuan")
	var man := Fighter.new()
	man.setup(0, Kit.BODY, Kit.WeaponInstance.new(Kit.BAGUETTE))
	s.battle.add_fighter(man, Vector3(0, 0, -13))
	await physics_frame
	await physics_frame
	var b := s.battle
	var room := s.rooms[0]
	room._set_blocked(true)
	var laid := 0
	var tried := 0
	var trapped := []
	var outside := 0
	var narrow := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for n in 260:
		var prey := Vector3(rng.randf_range(-11.6, 11.6), 0, rng.randf_range(-23.0, -3.8))
		var boss := prey + Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(1.2, 6.0)
		if not room.contains(prey) or not room.contains(boss) or not room.spot_is_clear(boss, QINGTUAN.radius):
			continue
		var away := boss.direction_to(prey)
		var way := away.rotated(Vector3.UP, rng.randf_range(-1.4, 1.4))
		var goo: Goo = Layer.plan(b, boss, prey, way, prey + way * rng.randf_range(0.0, 1.6), 1.0, def)
		tried += 1
		if goo == null:
			continue
		laid += 1
		narrow += 1 if goo.radius < def.radius - 0.01 else 0
		for end: Vector3 in [goo.from, goo.to]:
			outside += 0 if room.contains(end) else 1
		# 另外拿真的身子走一遍，不用它自己的判断。
		goo.age = def.flight_ticks
		var free := false
		for k in 25:
			var turn := deg_to_rad(-90.0 + 7.5 * k)
			var out := away.rotated(Vector3.UP, turn)
			var ok := not man.test_move(Transform3D(Basis.IDENTITY, prey), out * def.path_length)
			for d in 21:
				ok = ok and not goo.sticks(prey + out * def.path_length * d / 20.0)
			free = free or ok
		if not free:
			trapped.append([prey, boss])
	kit.expect(tried > 150 and laid > tried * 0.6 and trapped.is_empty(), "随机 %d 种站位，铺了 %d 块（%d 块缩小过），每一块旁边都走得出去 %s" % [tried, laid, narrow, trapped])
	kit.expect(outside == 0, "两头都在房里，不铺进墙")
	var corners := 0
	for corner: Vector3 in [Vector3(-11.5, 0, -22.9), Vector3(11.5, 0, -22.9), Vector3(11.5, 0, -3.9), Vector3(-11.5, 0, -3.9)]:
		var center := Vector3(0, 0, -13.4)
		corners += 1 if Layer.plan(b, corner + corner.direction_to(center) * 2.5, corner, center.direction_to(corner), corner, 1.0, def) != null else 0
	kit.expect(corners == 0, "人已经被逼进墙角，就不再铺")
	# 前面不远就是墙：改挡他能走的那边。
	var wall: Goo = Layer.plan(b, Vector3(0, 0, -19), Vector3(0, 0, -22.6), Vector3.FORWARD, Vector3(0, 0, -23.0), 1.0, def)
	print("    背后是墙：", null if wall == null else [wall.from, wall.to, wall.radius])
	kit.expect(wall != null and minf(absf(wall.from.x), absf(wall.to.x)) > 0.8 and wall.from.x * wall.to.x > 0.0, "背后就是墙时，封住左右其中一边")
	kit.close(s)


func _cleared() -> void:
	var s := Kit.Session.new()
	root.add_child(s)
	Kit.Stage.new().build(s, "qingtuan")
	var man := Fighter.new()
	man.setup(0, Kit.BODY, Kit.WeaponInstance.new(Kit.BAGUETTE))
	s.battle.add_fighter(man, s.start_points[0])
	await physics_frame
	await physics_frame
	for how: String in ["重开", "转换"]:
		man.global_position = Vector3(-3, 0, -6)
		man.hp = 1e6
		var t := 0
		while s.battle.goos.is_empty() and t < 1500:
			s.step([kit.frame()])
			t += 1
		var there := not s.battle.goos.is_empty()
		if how == "重开":
			s.restart()
		else:
			var foe: Foe = s.battle.foes[0]
			s.battle.deal(foe, Vector3.ZERO, 1e6, 0.0, 0.0, {"action": 0, "strike": 0, "weapon": 1, "source": &"melee", "owner": man, "deed": null})
			kit.expect(foe.state == S.CHANGING, "横扫时血条打空，进入转换")
		kit.expect(there and s.battle.goos.is_empty(), "%s时地毯当场收掉" % how)
	kit.close(s)
