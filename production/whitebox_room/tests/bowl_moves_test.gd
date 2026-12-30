extends SceneTree
## 青团第二阶段的四招：预警和判定一致，每招都有解。骨架见 bowl_test.gd，小青团见 small_qingtuan_test.gd。只推进规则，不出图。

const Kit = preload("kit.gd")
const Battle = Kit.Battle
const Fighter = Kit.Fighter
const Foe = preload("res://combat/foe.gd")
const Shot = preload("res://combat/shot.gd")
const BOWL = preload("res://combat/content/qingtuan_bowl.tres")
const HEART = preload("res://combat/content/peanut_heart.tres")
const SMALL = preload("res://combat/content/xiao_qingtuan.tres")
const S := Foe.State

var kit := Kit.new(self)
var sesame: Resource = BOWL.attacks[0]
var skip: Resource = BOWL.attacks[1]
var mirror: Resource = HEART.attacks[0]
var summon: Resource = HEART.attacks[1]
var fan: Resource = sesame.strikes[0].fan
var peanut: Resource = mirror.strikes[0].seed
var litter: Resource = summon.strikes[0].summon


func _initialize() -> void:
	await physics_frame
	_sesame_gaps()
	_sesame_room_to_stand()
	_sesame_followable()
	_sesame_walls()
	_skip_lands()
	_skip_last_is_near()
	_skip_waves()
	_skip_grows()
	_seed_follows()
	_seed_escapes()
	_seed_each()
	_summons()
	_summon_limits()
	_small_is_harmless_to_rhythm()
	_small_gives_nothing()
	kit.finish("青团第二阶段四招专项")


# --- 共用 ---------------------------------------------------------------

## 已经开打，两边都不会自己出招。[战斗, 碗, 心]。
func pair(players := 1, at := Vector3.FORWARD * 6.0) -> Array:
	var weapons := []
	weapons.resize(players)
	weapons.fill(Kit.BAGUETTE)
	var b := kit.field(weapons, 3.0)
	var bowl := b.add_foe(BOWL, at)
	while bowl.state != S.ROAM:
		b.step([])
	bowl.duo._rest = 1000000
	for man in b.fighters:
		man.hp = 1e6
	return [b, bowl, b.foes[1]]


func hits_on(b: Battle, man: Fighter) -> int:
	return b.events.filter(func(e: Dictionary) -> bool: return e.kind == &"hit" and e.dealt and e.target == man).size()


func pin(man: Fighter, at: Vector3) -> void:
	man.global_position = at
	man.push = Vector3.ZERO
	man.safe = 0


# --- 撒芝麻 -------------------------------------------------------------

## 三波，每波空一格，缺口往同一边挪；画的是哪一格，撒的时候就空哪一格。
func _sesame_gaps() -> void:
	var sides := {}
	for n in 8:
		var p := pair()
		var b: Battle = p[0]
		var bowl: Foe = p[1]
		b.rng.seed = n
		bowl._begin(sesame)
		var gaps := []
		var drawn := []
		var facing := Vector3.ZERO
		var turned := 0.0
		var clean := true
		while bowl.run != null:
			b.step([kit.frame(Vector3.RIGHT)])
			if bowl.run == null:
				break
			var next: int = bowl.pouring()
			if next >= 0 and facing == Vector3.ZERO:
				facing = bowl.facing
			if facing != Vector3.ZERO:
				turned = maxf(turned, facing.angle_to(bowl.facing))
			if next >= 0 and drawn.size() == next:
				drawn.append(bowl.gap_of(next))
			for i in 3:
				if bowl.run.clock == sesame.strikes[i].open_tick:
					gaps.append(bowl.gap_of(i))
					# 这一步飞出来的每一颗都不在空着的那一格里。
					var fresh := b.shots.slice(b.shots.size() - (fan.cells - 1) * fan.per_cell)
					for shot: Shot in fresh:
						var angle := bowl.facing.signed_angle_to(shot.flight, Vector3.UP)
						clean = clean and absf(angle - fan.middle(gaps[-1])) > deg_to_rad(fan.cell_deg * 0.5) and absf(angle) < deg_to_rad(fan.cell_deg * fan.cells * 0.5)
		sides[gaps[1] - gaps[0]] = true
		if gaps[2] - gaps[1] != gaps[1] - gaps[0] or gaps != drawn or not clean or turned > 0.0001 or gaps.min() < 0 or gaps.max() >= fan.cells:
			kit.expect(false, "第 %d 次：缺口 %s，画的 %s，转了 %.3f" % [n, gaps, drawn, turned])
		b.free()
	kit.expect(sides.keys().size() == 2 and sides.has(1) and sides.has(-1), "三波缺口每次往同一边挪一格，左右两种都会出现；画哪格就空哪格，画出来以后不再转向")


## 站在缺口正中，从近到远都打不着；站在旁边的格子里，中近距离一定挨打。
func _sesame_room_to_stand() -> void:
	var widths := []
	for far: float in [1.8, 2.5, 4.0, 6.0, 8.0]:
		var safe := 0
		var struck := 0
		for wave in 3:
			for off in range(-2, 3):
				var p := pair()
				var b: Battle = p[0]
				var bowl: Foe = p[1]
				var man := b.fighters[0]
				bowl._begin(sesame)
				while bowl.pouring() < 0:
					b.step([])
				var cell: int = bowl.gap_of(wave) + off
				var spot: Vector3 = bowl.global_position + bowl.facing.rotated(Vector3.UP, fan.middle(cell)) * far
				var hit := 0
				# 只留这一波。
				while bowl.run != null or not b.shots.is_empty():
					pin(man, spot)
					var before := b.shots.size()
					b.step([])
					if bowl.run != null and b.shots.size() > before and bowl.run.clock != sesame.strikes[wave].open_tick:
						b.shots.resize(before)
					hit += hits_on(b, man)
				if off == 0:
					safe += 1 if hit == 0 else 0
				elif cell >= 0 and cell < fan.cells:
					struck += 0 if hit > 0 or far > 6.5 else 1
				b.free()
		widths.append(snappedf(2.0 * far * sin(deg_to_rad(fan.cell_deg * 0.5)) - 2.0 * (Kit.BODY.radius + sesame.strikes[0].shot.radius), 0.01))
		kit.expect(safe == 3 and struck == 0, "离碗 %.1f 米：三波站在缺口里都没事，站错格子就挨打；缺口里身子还能左右挪 %.2f 米" % [far, widths[-1]])


## 真的走着跟：看见下一波画出来再动，走路或跑都跟得上缺口，三波一下不挨。
func _sesame_followable() -> void:
	for far: float in [2.5, 4.0, 6.0]:
		var hits := 0
		for n in 6:
			var p := pair()
			var b: Battle = p[0]
			var bowl: Foe = p[1]
			var man := b.fighters[0]
			b.rng.seed = n
			bowl.global_position = Vector3(0, 0, -far)
			bowl._begin(sesame)
			var want := -1
			var seen := 0
			while bowl.run != null or not b.shots.is_empty():
				var next: int = bowl.pouring()
				seen = seen + 1 if next >= 0 and next != want else 0
				# 看见以后先愣 12 步才动。
				if seen > 12:
					want = next
				var move := Vector3.ZERO
				if want >= 0 and bowl.run != null:
					var spot: Vector3 = bowl.global_position + bowl.facing.rotated(Vector3.UP, fan.middle(bowl.gap_of(want))) * far
					move = spot - man.global_position
					move = move.normalized() if move.length() > 0.06 else Vector3.ZERO
				b.step([kit.frame(move)])
				hits += hits_on(b, man)
			b.free()
		kit.expect(hits == 0, "离碗 %.1f 米，看见缺口再走过去，不冲刺也三波都躲得开（挨 %d 下）" % [far, hits])


func _sesame_walls() -> void:
	var info: Resource = sesame.strikes[0].shot
	kit.expect(info.damage > 0.0 and info.blast_radius == 0.0 and info.trail_radius == 0.0, "芝麻只在碰到人时伤人，不留东西在地上")


# --- 打水漂 -------------------------------------------------------------

## 三跳都落在画出来的圈里，离地以后落点不变；每次碰水一圈波。
func _skip_lands() -> void:
	var p := pair()
	var b: Battle = p[0]
	var bowl: Foe = p[1]
	var man := b.fighters[0]
	bowl._begin(skip)
	var fixed := true
	var exact := true
	var spots := []
	var waves := []
	var hops := []
	var spot := Vector3.ZERO
	while bowl.run != null:
		b.step([kit.frame(Vector3.RIGHT)])
		if bowl.run == null:
			break
		if bowl.airborne():
			if bowl.run.segment_clock() == 1:
				spot = bowl.landing
				hops.append(snappedf(bowl.global_position.distance_to(spot), 0.1))
			fixed = fixed and bowl.landing == spot
		for e: Dictionary in b.events:
			if e.kind == &"slam":
				spots.append(e.at)
				exact = exact and e.at.distance_to(spot) < 0.02
			if e.kind == &"wave":
				waves.append(e.at)
	kit.expect(spots.size() == 3 and waves.size() == 3 and fixed and exact, "连跳三下，离地后落点不变，落在画出来的地方：跳 %s 米" % [hops])
	kit.expect(range(3).all(func(i: int) -> bool: return waves[i].distance_to(spots[i]) < 0.02), "每次碰水都从落点荡开一圈")
	b.free()
	# 站着不动会被每一跳砸到，一直往一边走躲得开圈的大小够不够。
	var least := INF
	for i in 3:
		var slam: Resource = skip.strikes[i * 2]
		var up: Resource = skip.segments[i * 3 + 1]
		var need: float = slam.reach + Kit.BODY.radius
		var have: float = Kit.BODY.walk * (1.0 + Kit.BODY.run_bonus) * (slam.open_tick - up.from_tick) / 60.0
		least = minf(least, have - need)
	kit.expect(least > 0.0, "离地以后再跑，来得及跑出落点圈，最少富余 %.2f 米" % least)


## 前两跳轮着追，最后一跳去离它最近的人那里，不预判。
func _skip_last_is_near() -> void:
	var p := pair(2)
	var b: Battle = p[0]
	var bowl: Foe = p[1]
	b.fighters[0].global_position = Vector3(0, 0, 0)
	b.fighters[1].global_position = Vector3(6, 0, -6)
	bowl._begin(skip)
	var ends := []
	var near: Fighter
	var error := INF
	while bowl.run != null:
		b.step([kit.frame(Vector3.LEFT * 0.5), kit.frame(Vector3.RIGHT * 0.5)])
		if bowl.run == null:
			break
		if bowl.run.segment_index() == 6 and bowl.run.segment_clock() == 1:
			near = b.nearest_fighter(bowl.global_position)
		if bowl.airborne() and bowl.run.segment_clock() == 1:
			ends.append(bowl.target)
			if bowl.run.segment_index() == 7:
				error = bowl.landing.distance_to(near.global_position)
	kit.expect(ends.size() == 3 and ends[2] == near and error < 0.1, "最后一跳瞄着离它最近的人站的地方，差 %.2f 米" % error)
	kit.expect(skip.segments[0].lead > 0.0 and skip.segments[6].lead == 0.0, "前两跳带一点预判，最后一跳不带")
	b.free()


## 躲开落点就站住的人，会被荡过来的环打到；在环到身前时冲过去、接着跑的人，一下不挨。
func _skip_waves() -> void:
	var stood := _skip_with(false)
	var ran := _skip_with(true)
	kit.expect(stood[0] >= 1 and ran[0] == 0 and ran[1] >= 1, "只躲落点不穿环，挨 %d 下；迎着环冲过去再接着跑，一下不挨（穿过 %d 圈）" % [stood[0], ran[1]])


## 三圈一圈比一圈大、一圈比一圈快，都从碗底下起。小圈走到头就没了，站在外面一点碰不到。
func _skip_grows() -> void:
	var rings := [1, 3, 5].map(func(i: int) -> Resource: return skip.strikes[i].wave)
	kit.expect(range(1, 3).all(func(i: int) -> bool: return rings[i].reach > rings[i - 1].reach + 1.0 and rings[i].speed > rings[i - 1].speed), "三圈走到 %s 米，每秒 %s 米" % [rings.map(func(w: Resource) -> float: return w.reach), rings.map(func(w: Resource) -> float: return w.speed)])
	kit.expect(rings.all(func(w: Resource) -> bool: return w.start > BOWL.radius - 0.2 and w.start < BOWL.radius) and is_equal_approx(BOWL.radius, preload("res://combat/content/qingtuan.tres").radius), "都从碗底下贴着碗边荡开，碗和第一阶段的青团一样大，半径 %.2f 米" % BOWL.radius)
	for ring: Resource in rings.slice(0, 2):
		var hits := []
		for far: float in [ring.reach - 0.2, ring.reach + ring.band * 0.5 + Kit.BODY.radius + 0.06]:
			var b := kit.field([Kit.BAGUETTE])
			var man := b.fighters[0]
			b.launch_wave(ring, &"foes", Vector3(0, 0, -far))
			var got := 0
			while not b.waves.is_empty():
				pin(man, Vector3.ZERO)
				b.step([])
				got += hits_on(b, man)
			hits.append(got)
			b.free()
		kit.expect(hits == [1, 0], "走 %.1f 米的那圈：里面会挨一下，边外一点就碰不到" % ring.reach)


func _skip_with(cross: bool) -> Array:
	var p := pair()
	var b: Battle = p[0]
	var bowl: Foe = p[1]
	var man := b.fighters[0]
	bowl._begin(skip)
	var dealt := 0
	var crossed := {}
	var held := Vector3.ZERO
	while bowl.run != null or not b.waves.is_empty():
		var move := held
		var dash := false
		if bowl.run != null and bowl.airborne() and bowl.landing.distance_to(man.global_position) < 2.6:
			var out: Vector3 = man.global_position - bowl.landing
			move = Vector3(out.x, 0, out.z).normalized() if out.length() > 0.1 else Vector3.RIGHT
			# 看见落点圈，愣 12 步，还在圈里就冲出去；冲刺没好就等它好。
			dash = bowl.run.segment_clock() >= 12 and out.length() < 1.7 and man.dodge_cool == 0
		for wave in b.waves:
			var away := wave.at - man.global_position
			var gap: float = away.length() - wave.radius
			if gap > 0.0 and gap < 0.9 and cross and not wave.passed.has(man):
				move = away.normalized()
				dash = true
				held = move
		var f := kit.frame(move)
		f.dodge = dash
		b.step([f])
		dealt += hits_on(b, man)
		for wave in b.waves:
			if wave.passed.has(man):
				crossed[wave.id] = true
	b.free()
	return [dealt, crossed.size()]


# --- 水镜花生 -----------------------------------------------------------

## 跟着人越来越清晰，停住以后不再动，顿一下才爆；爆的就是停住的那里。
func _seed_follows() -> void:
	var p := pair()
	var b: Battle = p[0]
	var heart: Foe = p[2]
	var man := b.fighters[0]
	heart._begin(mirror)
	var glued := true
	var still := true
	var rising := true
	var bursts := []
	var stops := {}
	var ripe := {}
	var opens := []
	while heart.run != null:
		b.step([kit.frame(Vector3.RIGHT)])
		if heart.run == null:
			break
		for seed: RefCounted in heart.seeds:
			if seed.age == 1:
				opens.append(heart.run.clock)
			rising = rising and seed.ripe() >= ripe.get(seed.id, 0.0)
			ripe[seed.id] = seed.ripe()
			if seed.age < peanut.follow_ticks:
				glued = glued and seed.at.distance_to(man.global_position) < 0.001 and seed.ripe() < 1.0
			elif seed.age == peanut.follow_ticks:
				stops[seed.id] = seed.at
			else:
				still = still and seed.at == stops[seed.id]
		for e: Dictionary in b.events:
			if e.kind == &"seed_burst":
				bursts.append([heart.run.clock, e.at == stops[e.seed.id]])
	kit.expect(glued and rising, "倒影一直贴在脚下，越来越清楚；乱跑也甩不掉")
	kit.expect(still and stops.size() == 3, "红圈合拢那一步停住，之后不再动")
	kit.expect(opens.size() == 3 and bursts.size() == 3 and range(3).all(func(i: int) -> bool: return bursts[i][0] - opens[i] == peanut.burst_tick() - 1 and bursts[i][1]), "停住后顿 %d 步，就在停住的地方爆，连着三颗" % peanut.hold_ticks)
	kit.expect(range(3).all(func(i: int) -> bool: return absi(bursts[i][0] - mirror.strikes[i].danger_tick()) <= 1), "排招时算的爆炸时刻和真的一致")
	b.free()


## 逼人走位：一直在走的人接着走就没事；站着的人看见停住当步就走，刚好躲开；愣了 12 步的走不掉，要冲刺。
func _seed_escapes() -> void:
	var results := {}
	for how: String in ["不走", "走开", "冲刺", "一直走"]:
		for wait in ([0, 12] if how == "走开" else [12]):
			var p := pair()
			var b: Battle = p[0]
			var heart: Foe = p[2]
			var man := b.fighters[0]
			heart._begin(mirror)
			var hits := 0
			while heart.run != null:
				var f := kit.frame()
				for seed: RefCounted in heart.seeds:
					var since: int = seed.age - peanut.follow_ticks
					if how == "走开" and since >= wait and man.global_position.distance_to(seed.at) < peanut.radius + 0.4:
						f = kit.frame(Vector3.RIGHT)
					elif how == "冲刺" and since == wait:
						f = kit.frame(Vector3.RIGHT)
						f.dodge = true
				if how == "一直走":
					f = kit.frame(Vector3.RIGHT)
				b.step([f])
				hits += hits_on(b, man)
			results["%s%s" % [how, wait if how == "走开" else ""]] = hits
			b.free()
	kit.expect(results["不走"] == 3, "站着不动，三颗都挨")
	kit.expect(results["一直走"] == 0, "一直在走的人接着走，三颗都躲得开")
	kit.expect(results["走开0"] == 0, "站着的人看见停住当步就走，刚好躲开")
	kit.expect(results["走开12"] == 3 and results["冲刺"] == 0, "愣了 12 步，走就来不及了，冲刺躲得开：%s" % results)


func _seed_each() -> void:
	var p := pair(3)
	var b: Battle = p[0]
	var heart: Foe = p[2]
	b.fighters[2].hp = 0.0
	b.fighters[2].state = Fighter.State.DOWN
	heart._begin(mirror)
	while heart.seeds.is_empty():
		b.step([])
	var who: Array = heart.seeds.map(func(seed: RefCounted) -> Node3D: return seed.victim)
	kit.expect(who == [b.fighters[0], b.fighters[1]], "每名站着的玩家脚下各一颗，倒地的没有")
	b.free()


# --- 召唤小青团 ---------------------------------------------------------

func _summons() -> void:
	var p := pair()
	var b: Battle = p[0]
	var bowl: Foe = p[1]
	var heart: Foe = p[2]
	heart._begin(summon)
	var warned := 0
	var spots := []
	while heart.run != null:
		b.step([])
		if heart.run != null and not heart.spots.is_empty():
			warned += 1
			spots = heart.spots.duplicate()
	var small := b.foes.slice(2)
	kit.expect(warned == litter.warn_ticks and small.size() == litter.count and small.all(func(f: Foe) -> bool: return f.def == SMALL and f.keeper == bowl), "水面先动 %d 步，再从那几处冒出 %d 只" % [warned, small.size()])
	var far: Array = spots.map(func(at: Vector3) -> float: return snappedf(at.distance_to(b.fighters[0].global_position), 0.1))
	kit.expect(far.min() >= litter.near.x - 0.05 and far.max() <= litter.near.y + 0.05 and far.min() > 2.4, "离人不近不远，法棍够不到：%s 米" % [far])
	b.free()


func _summon_limits() -> void:
	for players in [1, 3]:
		var p := pair(players)
		var b: Battle = p[0]
		var heart: Foe = p[2]
		var most := 0
		var tries := 0
		while heart.can_use(summon) and tries < 10:
			heart._begin(summon)
			while heart.run != null:
				b.step([])
			most = b.foes.size() - 2
			tries += 1
		kit.expect(most == litter.limit + litter.limit_each * (players - 1) and not heart.can_use(summon), "%d 个人时最多 %d 只，满了就不再叫，直接打下一招" % [players, most])
		b.foes[-1].hp = 0.0
		b.step([])
		kit.expect(heart.can_use(summon), "清掉一只，又能叫了")
		b.free()


## 场上有没有小青团，碗和心的出招时刻一步都不差。
func _small_is_harmless_to_rhythm() -> void:
	var logs := []
	for crowd: bool in [false, true]:
		var b := kit.field([Kit.BAGUETTE])
		var bowl := b.add_foe(BOWL, Vector3.FORWARD * 6.0)
		while bowl.state != S.ROAM:
			b.step([])
		if crowd:
			for i in 6:
				var small := b.add_foe(SMALL, Vector3(i - 3.0, 0, 3))
				small.keeper = bowl
				# 只看会不会影响出招。
				small.def = SMALL.duplicate()
		var log := []
		for t in 420:
			b.fighters[0].hp = 1e6
			b.step([])
			for i in 2:
				if b.foes[i].run != null and b.foes[i].run.clock == 1:
					log.append([t, b.foes[i].run.def.id])
		logs.append(log)
		b.free()
	kit.expect(logs[0].size() >= 3 and logs[0] == logs[1], "小青团在不在场，首领出招时刻一步不差：%s" % [logs[0]])


func _small_gives_nothing() -> void:
	var p := pair()
	var b: Battle = p[0]
	b.triggers.add_effect(&"none", false, func(_r: Kit.Rule, _f: RefCounted, _s: int) -> void: pass)
	var coin: RefCounted = b.triggers.hold(0, Kit.Rule.make({"id": &"coin", "on": &"kill_reward", "effect": &"gold", "value": 5.0}))
	var small := b.add_foe(SMALL, Vector3(2, 0, 0))
	small.keeper = p[1]
	small.state = S.ROAM
	b.deal(small, Vector3.ZERO, 99.0, 0.0, 0.0, {"action": 0, "strike": 0, "weapon": b.fighters[0].weapon.id, "source": &"melee", "owner": b.fighters[0], "deed": null})
	b.step([])
	kit.expect(small not in b.foes and coin.fired == 0, "打倒小青团不给击杀奖励")
	kit.expect(b.enemies_left() == 2, "也不算在清场里")
	b.free()
