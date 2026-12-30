extends SceneTree
## 小青团：在法棍够不到的地方绕着人，扑过来碾一下；碗撒芝麻时晚半拍跟着撒一小把。只推进规则，不出图。

const Kit = preload("kit.gd")
const Battle = Kit.Battle
const Fighter = Kit.Fighter
const Foe = preload("res://combat/foe.gd")
const Shot = preload("res://combat/shot.gd")
const BOWL = preload("res://combat/content/qingtuan_bowl.tres")
const HEART = preload("res://combat/content/peanut_heart.tres")
const SMALL = preload("res://combat/content/xiao_qingtuan.tres")
const S := Foe.State
## 法棍最远够得到多远，不算敌人的身子。
const LOAF := 2.3

var kit := Kit.new(self)
var sesame: Resource = BOWL.attacks[0]
var hop: Resource = SMALL.attacks[0]
var litter: Resource = HEART.attacks[1].strikes[0].summon


func _initialize() -> void:
	await physics_frame
	_circles()
	_first_strike()
	_spread_out()
	_hops()
	_weak()
	_echoes()
	_echo_locks()
	_echo_stops()
	_echo_misses()
	_way_out()
	kit.finish("小青团专项")


# --- 共用 ---------------------------------------------------------------

## 已经开打，碗和心都不会自己出招。
func stage(at: Vector3) -> Array:
	var b := kit.field([Kit.BAGUETTE])
	var bowl := b.add_foe(BOWL, at)
	bowl.duo.barrier.def = HEART.duplicate()
	bowl.duo.barrier.def.shift_most = 0
	while bowl.state != S.ROAM:
		b.step([])
	bowl.duo._rest = 1000000
	b.fighters[0].hp = 1e6
	return [b, bowl]


func add(b: Battle, bowl: Foe, at: Vector3, rest := 100000) -> Foe:
	var small := b.add_foe(SMALL, at)
	small.keeper = bowl
	small.state = S.ROAM
	small.rest = rest
	return small


func around(count: int, far: float, turn := 0.0) -> Array:
	return range(count).map(func(i: int) -> Vector3: return Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * i / count) * far)


func hits_on(b: Battle, man: Fighter, from: Resource = null) -> int:
	return b.events.filter(func(e: Dictionary) -> bool: return e.kind == &"hit" and e.dealt and e.target == man and (from == null or e.owner.def == from)).size()


# --- 平时 ---------------------------------------------------------------

## 平时待在法棍够不到的地方，一直绕着转；人站着不动，几只会散到四面。
func _circles() -> void:
	var b := kit.field([Kit.BAGUETTE])
	b.fighters[0].hp = 1e6
	# 三只都从同一侧来。
	for x: float in [-0.8, 0.0, 0.8]:
		add(b, null, Vector3(x, 0, -4.6))
	var least := INF
	var most := 0.0
	var walked := 0.0
	var jump := 0.0
	var last := {}
	for t in 900:
		b.step([])
		for foe in b.foes:
			var pace: Vector3 = foe.last_motion * 60.0
			if t > 1:
				jump = maxf(jump, pace.distance_to(last[foe]))
			last[foe] = pace
			if t > 240:
				least = minf(least, foe.global_position.length())
				most = maxf(most, foe.global_position.length())
				walked += foe.last_motion.length() / 3.0
	var angles := b.foes.map(func(f: Foe) -> float: return atan2(f.global_position.z, f.global_position.x))
	var close := INF
	for i in 3:
		close = minf(close, absf(angle_difference(angles[i], angles[(i + 1) % 3])))
	kit.expect(least > LOAF + SMALL.radius - 0.1 and most < 3.4, "绕着人转，离人 %.2f 到 %.2f 米，法棍扫不到" % [least, most])
	kit.expect(walked > 6.0, "十一秒里每只走了 %.1f 米，没有站着不动" % walked)
	kit.expect(close > deg_to_rad(50.0), "从同一侧来的三只自己散开，最近的两只隔着 %d 度" % rad_to_deg(close))
	b.free()


## 冒出来以后很快就出手：到第一次砸下来不超过 110 步。上一版要 132 到 172 步，还得人自己走过去。
func _first_strike() -> void:
	var waits := []
	for n in 8:
		var b := kit.field([Kit.BAGUETTE], 30.0, 20 + n)
		b.fighters[0].hp = 1e6
		var foe := b.add_foe(SMALL, Vector3.RIGHT.rotated(Vector3.UP, n) * lerpf(litter.near.x, litter.near.y, n / 7.0))
		var t := 0
		while t < 400 and (foe.run == null or foe.run.clock < hop.first_open()):
			b.step([])
			t += 1
		waits.append(t)
		b.free()
	kit.expect(waits.max() <= 110, "从冒头到第一次砸下来 %d 到 %d 步" % [waits.min(), waits.max()])


## 冒出来的几处散在人的四面，也避开已经在场的。
func _spread_out() -> void:
	var least := INF
	var beside := INF
	for n in 12:
		var p := stage(Vector3.FORWARD * 7.0)
		var b: Battle = p[0]
		b.rng.seed = 50 + n
		var heart: Foe = b.foes[1]
		if n % 2 == 1:
			add(b, p[1], Vector3(2.9, 0, 0))
		heart._begin(HEART.attacks[1])
		while heart.spots.is_empty():
			b.step([])
		var old: Vector3 = b.foes[2].global_position if n % 2 == 1 else Vector3.INF
		for i in heart.spots.size():
			for j in range(i + 1, heart.spots.size()):
				least = minf(least, rad_to_deg(heart.spots[i].angle_to(heart.spots[j])))
			if old.is_finite():
				beside = minf(beside, rad_to_deg(heart.spots[i].angle_to(old)))
		b.free()
	kit.expect(least > 55.0 and beside > 55.0, "同时冒出来的几处，从人这里看最近也隔着 %d 度，离已经在场的隔着 %d 度" % [least, beside])


# --- 扑过来 -------------------------------------------------------------

## 从外圈里圈都扑得到站着的人；看见它蹲下就走开、或者一直在走，都躲得掉；跳出去以后不转向。
func _hops() -> void:
	var got := {}
	var turned := 0.0
	for far: float in [SMALL.keep_range.x, SMALL.keep_range.y]:
		for how: String in ["站着", "蹲下就走", "一直走", "冲刺"]:
			var b := kit.field([Kit.BAGUETTE])
			var man := b.fighters[0]
			man.hp = 1e6
			var foe := add(b, null, Vector3(0, 0, -far))
			if how == "一直走":
				for t in 40:
					b.step([kit.frame(Vector3.RIGHT)])
				foe.global_position = man.global_position + Vector3(0, 0, -far)
			foe.facing = Vector3.BACK
			foe.rest = 0
			var hits := 0
			var way := Vector3.ZERO
			for t in 90:
				var clock: int = foe.run.clock if foe.run != null else 0
				var go: bool = how == "一直走" or (how == "蹲下就走" and clock >= 1)
				var f := kit.frame(Vector3.RIGHT if go or how == "冲刺" and clock >= 22 else Vector3.ZERO)
				f.dodge = how == "冲刺" and clock == 22
				b.step([f])
				if foe.run != null and foe.run.clock >= hop.commit_tick:
					if way == Vector3.ZERO:
						way = foe.facing
					turned = maxf(turned, way.angle_to(foe.facing))
				hits += hits_on(b, man)
				foe.rest = maxi(foe.rest, 1000 if foe.run == null and t > 2 else 0)
			got["%s%.1f" % [how, far]] = hits
			b.free()
	var ok := func(how: String, count: int) -> bool: return [SMALL.keep_range.x, SMALL.keep_range.y].all(func(far: float) -> bool: return got["%s%.1f" % [how, far]] == count)
	kit.expect(ok.call("站着", 1), "站着不动会被扑中一下：%s" % got)
	kit.expect(ok.call("蹲下就走", 0) and ok.call("一直走", 0) and ok.call("冲刺", 0), "看见它蹲下就走、一直在走、等它跳出来再冲，都躲得掉")
	kit.expect(turned < 0.0001, "跳出去以后方向不变")


func _weak() -> void:
	var b := kit.field([Kit.BAGUETTE])
	var one := add(b, null, Vector3(0, 0, -3))
	for i in 2:
		b.deal(one, Vector3.ZERO, 10.0, 0.0, 1.0, {"action": i, "strike": 0, "weapon": 1, "source": &"melee", "owner": b.fighters[0], "deed": null})
	kit.expect(not one.alive() and SMALL.max_hp == 14.0, "血量没动，法棍两下就倒")
	b.free()


# --- 跟着碗撒 -----------------------------------------------------------

## 碗撒的每一波，在场的每只都晚半拍跟一把，正在扑的也赶得上。碗离得远、大的飞得久时多等一会儿，
## 大小两把从来不会同一刻打到人。
func _echoes() -> void:
	for far: float in [2.5, 4.0, 6.0, 8.0, 9.5]:
		var p := stage(Vector3.FORWARD * far)
		var b: Battle = p[0]
		var bowl: Foe = p[1]
		var man := b.fighters[0]
		for at: Vector3 in around(4, 2.9, 0.4):
			add(b, bowl, at)
		# 有一只正好刚扑出去。
		b.foes[2].rest = 0
		b.step([])
		bowl._begin(sesame)
		var beat := 0
		var big := []
		var late := {}
		var land := {}
		var hopping := 0
		while beat < 240:
			man.global_position = Vector3.ZERO
			man.push = Vector3.ZERO
			b.step([])
			beat += 1
			for e: Dictionary in b.events:
				if e.kind == &"fire" and e.owner == bowl:
					big.append(beat)
				elif e.kind == &"fire":
					late.get_or_add(e.owner, []).append(beat - big[mini(late.get(e.owner, []).size(), big.size() - 1)])
				elif e.kind == &"commit" and e.run.def == hop and beat > 20 and beat < 186:
					hopping += 1
			# 芝麻飞到人跟前是第几步。
			for shot: Shot in b.shots:
				if shot.at.length() < Kit.BODY.radius + shot.def.radius + shot.def.speed / 60.0:
					land.get_or_add(shot.def.id, []).append(beat)
		var waits := []
		for list: Array in late.values():
			waits.append_array(list)
		var least := INF
		for one: int in land.get(&"sesame", []):
			for other: int in land.get(&"small_sesame", []):
				least = minf(least, absi(one - other))
		kit.expect(big == [48, 102, 156] and late.size() == 4 and waits.size() == 12 and hopping == 0, "碗离人 %.1f 米：碗撒三波，四只每波都跟一把；这期间不扑" % far)
		kit.expect(waits.min() >= SMALL.echo_ticks and waits.max() < 62 and (far > 3.0 or waits.max() == SMALL.echo_ticks), "碗离人 %.1f 米：比碗晚 %d 到 %d 步" % [far, waits.min(), waits.max()])
		kit.expect(least >= 10, "碗离人 %.1f 米：大小两把打到人的时刻最近也隔 %d 步" % [far, least])
		b.free()


## 朝着人撒，画出来以后不转向；画的范围就是撒的范围，扇面窄，约 3 米远。
func _echo_locks() -> void:
	var p := stage(Vector3.FORWARD * 6.0)
	var b: Battle = p[0]
	var bowl: Foe = p[1]
	var foe := add(b, bowl, Vector3(2.9, 0, 0))
	bowl._begin(sesame)
	var strike: Resource = SMALL.echo.strikes[0]
	var spread: Resource = strike.fan
	var way := Vector3.ZERO
	var turned := 0.0
	var aimed := 0.0
	var drawn := 0
	var outside := 0.0
	var far := 0.0
	var from := Vector3.ZERO
	for t in 240:
		b.step([kit.frame(Vector3.BACK * 0.6)])
		if foe.pouring() < 0:
			way = Vector3.ZERO
		else:
			if way == Vector3.ZERO:
				way = foe.facing
				aimed = maxf(aimed, way.angle_to(foe.global_position.direction_to(b.fighters[0].global_position)))
				drawn = 0
			drawn += 1
			turned = maxf(turned, way.angle_to(foe.facing))
		for e: Dictionary in b.events:
			if e.kind == &"fire" and e.owner == foe:
				from = foe.global_position
				for shot: Shot in b.shots.slice(b.shots.size() - spread.per_cell):
					outside = maxf(outside, foe.facing.angle_to(shot.flight))
		for shot: Shot in b.shots:
			if shot.owner == foe:
				far = maxf(far, shot.at.distance_to(from))
	kit.expect(turned < 0.0001 and drawn == spread.warn_ticks, "提前 %d 步画出来，之后不转向" % drawn)
	kit.expect(aimed < deg_to_rad(4.0), "画的时候正对着人，偏 %.1f 度" % rad_to_deg(aimed))
	kit.expect(outside <= deg_to_rad(spread.cell_deg * 0.5) and spread.cells * spread.cell_deg <= 30.0 and absf(far - 3.0) < 0.15, "都撒在画出来的 %d 度里，最远 %.2f 米" % [spread.cells * spread.cell_deg, far])
	b.free()


## 碗这一招被打断，它们也停，画了一半的不撒出来；碗自己打完的，最后一把照样撒完。
func _echo_stops() -> void:
	var p := stage(Vector3.FORWARD * 6.0)
	var b: Battle = p[0]
	var bowl: Foe = p[1]
	for at: Vector3 in around(3, 2.9):
		add(b, bowl, at)
	bowl._begin(sesame)
	while b.foes[2].pouring() < 0:
		b.step([])
	for i in 6:
		b.step([])
	bowl.duo.barrier._left.clear()
	b.deal(bowl, Vector3.ZERO, 1.0, 0.0, 99.0, {"action": 1, "strike": 0, "weapon": 1, "source": &"melee", "owner": b.fighters[0], "deed": null})
	var fired := 0
	for t in 120:
		b.step([])
		fired += b.events.filter(func(e: Dictionary) -> bool: return e.kind == &"fire").size()
		if t == 0:
			kit.expect(bowl.state == S.BROKEN and b.foes.slice(2).all(func(f: Foe) -> bool: return f.pouring() < 0 and f.state == S.ROAM), "碗被打断，当步三只都停手，地上的扇面也收了")
	kit.expect(fired == 0, "之后一粒都没撒出来")
	b.free()


## 挨打站不稳的那只跳过这一把，下一把接着跟；倒下的不撒。首领倒下，撒出来的也一起收掉。
func _echo_misses() -> void:
	var p := stage(Vector3.FORWARD * 6.0)
	var b: Battle = p[0]
	var bowl: Foe = p[1]
	var one := add(b, bowl, Vector3(2.9, 0, 0))
	var two := add(b, bowl, Vector3(-2.9, 0, 0))
	bowl._begin(sesame)
	var count := {one: 0, two: 0}
	while bowl.run != null:
		if bowl.run.clock == 60:
			b.deal(one, Vector3.ZERO, 1.0, 0.0, 9.0, {"action": 1, "strike": 0, "weapon": 1, "source": &"melee", "owner": b.fighters[0], "deed": null})
		if bowl.run.clock == 90:
			two.hp = 0.0
		b.step([])
		for e: Dictionary in b.events:
			if e.kind == &"fire" and count.has(e.owner):
				count[e.owner] += 1
	kit.expect(count[one] == 2 and count[two] == 1, "撒到一半被打断的少一把（%d 把），倒下的不再撒（%d 把）" % [count[one], count[two]])
	bowl._begin(sesame)
	while not b.shots.any(func(shot: Shot) -> bool: return shot.owner == one):
		b.step([])
	bowl.hp = 0.0
	b.step([])
	b.step([])
	kit.expect(b.foes.is_empty() and b.shots.is_empty(), "首领倒下，它们和撒出来的芝麻一起消失")
	b.free()


# --- 有没有路 -----------------------------------------------------------

## 四只都没清、围在四面，碗在远近几处撒：一个人看着地上画的范围走，允许冲刺，每一把都躲得开。
func _way_out() -> void:
	var small := 0
	var big := 0
	var dashes := 0
	var tries := 0
	var worst := ""
	for far: float in [2.6, 4.0, 6.0]:
		for turn: float in [0.0, 0.4, 0.8]:
			var got := _dance(far, turn, tries)
			tries += 1
			small += got[0]
			big += got[1]
			dashes += got[2]
			if got[0] + got[1] > 0:
				worst += " 离碗 %.1f 米、错开 %.1f：小 %d 大 %d" % [far, turn, got[0], got[1]]
	kit.expect(small == 0, "四只围着、碗在撒，%d 种站位里没有一把小的躲不开（挨 %d 下）%s" % [tries, small, worst])
	kit.expect(big == 0, "躲小的同时，碗的三波也都躲得开（挨 %d 下），平均每次用 %.1f 次冲刺" % [big, float(dashes) / tries])


## 一场：返回 [挨了几下小的, 挨了几下碗的, 冲了几次]。
func _dance(far: float, turn: float, seed_value: int) -> Array:
	var p := stage(Vector3.FORWARD * far)
	var b: Battle = p[0]
	var bowl: Foe = p[1]
	var man := b.fighters[0]
	b.rng.seed = 300 + seed_value
	for at: Vector3 in around(4, 2.9, turn):
		add(b, bowl, at)
	bowl._begin(sesame)
	var out := [0, 0, 0]
	var plan := [Vector3.ZERO, false]
	var t := 0
	while bowl.run != null or not b.shots.is_empty():
		if t % 3 == 0:
			plan = _choose(b, bowl, man)
		else:
			plan[1] = false
		var f := kit.frame(plan[0])
		f.dodge = plan[1]
		out[2] += 1 if plan[1] else 0
		b.step([f])
		out[0] += hits_on(b, man, SMALL)
		out[1] += hits_on(b, man, BOWL)
		t += 1
	b.free()
	return out


## 只看得见的东西：飞着的芝麻，和已经在地上画出来的扇面。挑一个接下来最安全的走法。
func _choose(b: Battle, bowl: Foe, man: Fighter) -> Array:
	# 每粒：[起点, 每步走多少, 从第几步起在飞, 到第几步没了, 多粗]。
	var grains := []
	for shot: Shot in b.shots:
		grains.append([shot.at, shot.flight / 60.0, 0, shot.life, shot.def.radius])
	var gap := Vector3.INF
	for foe in b.foes:
		if foe == bowl or foe.def == SMALL:
			var wave: int = foe.pouring()
			if wave < 0:
				continue
			var strike: Resource = foe.run.def.strikes[wave]
			var wait: int = strike.open_tick - foe.run.clock
			for way: Vector3 in strike.fan.ways(foe.facing, foe.gap_of(wave)):
				grains.append([foe.global_position + way * strike.reach, way * strike.shot.speed / 60.0, wait, wait + strike.shot.life_ticks, strike.shot.radius])
			if foe == bowl:
				var middle: Vector3 = foe.facing.rotated(Vector3.UP, strike.fan.middle(foe.gap_of(wave)))
				gap = foe.global_position + middle * clampf((man.global_position - foe.global_position).length(), 3.0, 5.0)
	var best := [Vector3.ZERO, false]
	var most := -INF
	for way_index in 17:
		var way := Vector3.ZERO if way_index == 0 else Vector3.RIGHT.rotated(Vector3.UP, TAU * way_index / 16.0)
		for dash: bool in ([false, true] if way_index > 0 and man.dodge_cool == 0 and man.state == Fighter.State.FREE else [false]):
			var at := man.global_position
			var score := 0.0
			var moved := man.move_ticks
			for i in range(1, 49):
				if way != Vector3.ZERO:
					moved += 1
					if dash and i <= 13:
						at += way * Kit.BODY.dodge_distance / 13.0
					elif man.state != Fighter.State.DODGE or i > 13 - man.state_ticks:
						var ramp := 1.0 - pow(1.0 - clampf(float(moved) / Kit.BODY.walk_ramp_ticks, 0.0, 1.0), 3.0)
						at += way * Kit.BODY.walk * lerpf(Kit.BODY.start_fraction, 1.0, ramp) * (1.0 + (Kit.BODY.run_bonus if dash else 0.0)) / 60.0
				if dash and i <= 11:
					continue
				var near := INF
				for grain: Array in grains:
					if i < grain[2] or i > grain[3]:
						continue
					near = minf(near, at.distance_to(grain[0] + grain[1] * (i - grain[2])) - grain[4] - Kit.BODY.radius)
				if near < 0.05:
					score -= 100.0 - i
				elif near < 0.3:
					score -= (0.3 - near) * 4.0
			if dash:
				score -= 6.0
			if gap.is_finite():
				score -= at.distance_to(gap) * 1.5
			if score > most:
				most = score
				best = [way, dash]
	return best
