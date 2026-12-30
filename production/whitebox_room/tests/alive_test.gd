extends SceneTree
## 青团一家像不像活的：神情每一步都接得上，眼神和红圈同一个方向，规则停住时表情也停；
## 挨打先闭那一侧的眼、身子往外歪；打碎一层屏障时，水晶片抢到武器前面，再顺着挥击的方向碎开。只算姿势和参数，不出图。

const Kit = preload("kit.gd")
const Battle = Kit.Battle
const Foe = preload("res://combat/foe.gd")
const AttackRun = preload("res://combat/attack_run.gd")
const StrikeDef = preload("res://combat/data/strike_def.gd")
const FoeView = preload("../view/foe_view.gd")
const Mood = preload("../view/foes/mood.gd")
const Eyes = preload("../view/foes/eyes.gd")
const Shards = preload("../view/foes/shards.gd")
const Plate = preload("../view/foes/plate.gd")
const Small = preload("../view/foes/small_qingtuan.gd")
const QINGTUAN = preload("res://combat/content/qingtuan.tres")
const BOWL = preload("res://combat/content/qingtuan_bowl.tres")
const SMALL = preload("res://combat/content/xiao_qingtuan.tres")
const S := Foe.State
const STEP := 1.0 / 60.0

var kit := Kit.new(self)


func _initialize() -> void:
	await physics_frame
	_three_ways_to_open()
	_flows()
	_looks_where_it_strikes()
	_stops_with_the_rules()
	_feels_hits()
	_lying_faces()
	_small_ones()
	_plate_breaks()
	_plate_scratches()
	_plates_grow_beside_the_face()
	_shards_clear_the_hitter()
	kit.finish("青团神情与碎屏障专项")


class Stage:
	extends RefCounted
	var b: Battle
	var views := {}

	func _init(battle: Battle) -> void:
		b = battle

	func step(frame: RefCounted = null) -> void:
		for man in b.fighters:
			man.hp = 1e6
		b.step([frame])
		draw()

	func draw() -> void:
		for e: Dictionary in b.events:
			if e.kind in [&"foe_down", &"foe_left"] and views.has(e.foe):
				views[e.foe].queue_free()
				views.erase(e.foe)
		for foe in b.foes:
			if not views.has(foe):
				var view := FoeView.new()
				b.add_child(view)
				view.setup(foe)
				views[foe] = view
			views[foe].present(STEP)

	func actor(foe: Foe) -> RefCounted:
		return views[foe]._actor

	func mood() -> RefCounted:
		return actor(b.foes[0]).mood


## 摆好一只，等它站定，不自己出招。
func calm(def: Resource, gap := 4.0) -> Stage:
	var b := kit.field([Kit.BAGUETTE])
	b.add_foe(def, Vector3.FORWARD * gap)
	var stage := Stage.new(b)
	var foe: Foe = b.foes[0]
	while foe.state != S.ROAM:
		stage.step()
	rest(foe)
	for i in 60:
		stage.step()
	return stage


func rest(foe: Foe) -> void:
	if foe.duo != null:
		foe.duo._rest = 1000000
	foe.rest = 1000000


func poke(stage: Stage, foe: Foe, from := Vector3.INF, impact := 0.0, amount := 1.0) -> void:
	var man := stage.b.fighters[0]
	if from.is_finite():
		man.global_position = from
	stage.b.deal(foe, man.global_position, amount, 0.0, impact, {"action": 900000 + stage.b.ticks, "strike": 0, "weapon": 1, "source": &"melee", "owner": man, "deed": null})
	stage.draw()


func bare(stage: Stage) -> void:
	var barrier: RefCounted = stage.b.foes[0].duo.barrier
	barrier._left = {barrier.giver: 6, barrier.taker: 0}
	barrier._chipped.clear()


# --- 神情 ---------------------------------------------------------------

## 平时停在哪一种，都是同一双眼睛：出手前睁得最大，累了、使劲时最窄，闭上时上下合拢。
func _three_ways_to_open() -> void:
	var gap := func(key: StringName) -> float: return Eyes.LIDS[key][0] + Eyes.LIDS[key][1]
	kit.expect(gap.call(&"bean") > gap.call(&"drowsy") and gap.call(&"drowsy") > gap.call(&"droop") and gap.call(&"droop") > gap.call(&"shut") and gap.call(&"pinch") > gap.call(&"shut") and gap.call(&"shut") < 0.1, "豆眼、半睁、眯缝、闭上，一种比一种窄")
	kit.expect(Eyes.LIDS.values().all(func(lid: Array) -> bool: return lid[2] <= 0.0), "没有一种眼皮是内低外高的凶相")
	var was: StringName = Eyes.rest
	var same := true
	var tops := []
	for kind: StringName in [&"bean", &"drowsy", &"pinch"]:
		Eyes.rest = kind
		var eyes := Eyes.new()
		var lids: ArrayMesh = eyes.pair[0].lids.mesh
		same = same and lids.get_blend_shape_count() == Eyes.SHAPES.size() and eyes.pair[0].ball.scale == Eyes.BALL
		var wide: Array = lids.surface_get_blend_shape_arrays(0)[Eyes.SHAPES.keys().find(&"wide")]
		tops.append(wide[Mesh.ARRAY_VERTEX])
		eyes.free()
	Eyes.rest = was
	kit.expect(same and tops[0] == tops[1] and tops[1] == tops[2], "平时停在哪一种，睁大以后都一样")

## 从开场打到换形态，再一路打断，每条通道一步变多少都有上限；眼睛在皮上也不跳。
func _flows() -> void:
	# 左眼、右眼、眯、瞪、耷拉、偏、抬、瞳光、散、左陷、右陷。陷下去是被打的那一下，允许最快。
	# 偏得最快的是起手时先瞟过去那一下。
	var limits := [0.32, 0.32, 0.16, 0.24, 0.08, 0.28, 0.08, 0.22, 0.09, 0.44, 0.44]
	kit.expect(limits.size() == Mood.CHANNELS, "每条神情通道都量到了")
	var most := []
	most.resize(limits.size())
	most.fill(0.0)
	var where := {}
	var lids := true
	var slid := 0.0
	var slid_at := ""
	for def: Resource in [QINGTUAN, BOWL]:
		var b := kit.field([Kit.BAGUETTE])
		b.add_foe(def, Vector3.FORWARD * 5.0)
		var stage := Stage.new(b)
		var before := PackedFloat32Array()
		var eyes_before := []
		var looked := Vector3.ZERO
		for t in 2600:
			stage.step(kit.frame(Vector3.RIGHT.rotated(Vector3.UP, t * 0.012)))
			var foe: Foe = b.foes[0]
			if t % 37 == 0 and t > 200:
				poke(stage, foe, Vector3.INF, 0.0, 12.0)
			if t == 900 or t == 1700:
				if foe.duo != null:
					bare(stage)
				poke(stage, foe, Vector3.INF, 99.0)
			if t == 2300 and foe.duo != null:
				foe.duo.barrier._left = {foe.duo.barrier.giver: 1, foe.duo.barrier.taker: 0}
				poke(stage, b.foes[1])
			var mood := stage.mood()
			var eyes: Node3D = stage.actor(foe).eyes
			# 偏了多少按场地方向量：身子转过去时眼睛盯着原处，相对身子挪得快，其实没动。
			var gaze: Vector3 = foe.facing.rotated(Vector3.UP, mood.shown[Mood.TURN])
			for i in limits.size():
				if before.is_empty():
					continue
				var change: float = gaze.angle_to(looked) if i == Mood.TURN else absf(mood.shown[i] - before[i])
				if change > most[i]:
					most[i] = change
					where[i] = "%s %s 第 %d 步" % [foe.def.id, S.keys()[foe.state], foe.state_ticks]
			before = mood.shown.duplicate()
			looked = gaze
			for i in 2:
				var sum := 0.0
				var looks: Dictionary = mood.lids(i)
				for key: StringName in looks:
					lids = lids and looks[key] >= 0.0
					sum += looks[key]
				lids = lids and sum < 1.07
			var spots: Array = eyes.pair.map(func(eye: Dictionary) -> Vector3: return eye.hold.position)
			for i in eyes_before.size():
				if spots[i].distance_to(eyes_before[i]) > slid:
					slid = spots[i].distance_to(eyes_before[i])
					slid_at = "%s %s 第 %d 步" % [foe.def.id, S.keys()[foe.state], foe.state_ticks]
			eyes_before = spots
		b.free()
	var smooth := true
	for i in limits.size():
		smooth = smooth and most[i] <= limits[i]
		print("    神情通道 %d：一步最多变 %.3f（%s）%s" % [i, most[i], where.get(i, ""), "" if most[i] <= limits[i] else "　超了"])
	kit.expect(smooth, "从开场打到倒下，再各种打断，神情每一步都接得上")
	kit.expect(lids, "眼皮几种样子加起来不超过一份，不会翻过去")
	kit.expect(slid < 0.30, "眼睛跟着皮走，一步最多挪 %.2f 米（%s）" % [slid, slid_at])


## 出手那一步，眼睛看着的方向和真正要砸、要撒的方向一致；看过去的动作比出手早。
func _looks_where_it_strikes() -> void:
	for pair: Array in [[QINGTUAN, 0], [BOWL, 0], [BOWL, 1]]:
		var stage := calm(pair[0], 6.0)
		var foe: Foe = stage.b.foes[0]
		var action: Resource = pair[0].attacks[pair[1]]
		foe._begin(action)
		var seen := 0
		var right := true
		var early := true
		var said := []
		while foe.run != null:
			var t: float = foe.run.clock
			stage.step(kit.frame(Vector3.RIGHT))
			if foe.run == null:
				break
			var goal := Vector3.ZERO
			if foe.has_method("airborne") and foe.airborne() and foe.run.segment_clock() == 1:
				goal = foe.landing - foe.global_position
			for i in action.strikes.size():
				if action.strikes[i].fan != null and foe.run.clock == action.strikes[i].open_tick:
					for way: Vector3 in action.strikes[i].fan.ways(foe.facing, foe.gap_of(i)):
						goal += way
			goal.y = 0.0
			if goal.length() < 0.3:
				continue
			seen += 1
			var want := clampf(foe.facing.signed_angle_to(goal, Vector3.UP), -Mood.ASIDE, Mood.ASIDE)
			var turn: float = stage.mood().shown[Mood.TURN]
			said.append("%.2f/%.2f" % [turn, want])
			right = right and absf(turn - want) < 0.16 and (absf(want) < 0.12 or signf(turn) == signf(want))
			early = early and stage.mood().shown[Mood.WIDE] + stage.mood().shown[Mood.SQUINT] > 0.15
		kit.expect(seen >= 1 and right and early, "%s：%d 次出手，眼睛都已经看着要打的地方，神情也先变了 %s" % [action.label, seen, said])
		stage.b.free()


## 规则没往前走，画多少回都不动；冻住也一样。
func _stops_with_the_rules() -> void:
	for def: Resource in [QINGTUAN, BOWL]:
		var stage := calm(def)
		var foe: Foe = stage.b.foes[0]
		if foe.duo != null:
			bare(stage)
		poke(stage, foe, foe.global_position + foe.facing * 2.0)
		for i in 4:
			stage.step()
		var held: PackedFloat32Array = stage.mood().shown.duplicate()
		var tipped: Vector3 = stage.mood().shove
		for i in 30:
			stage.draw()
		kit.expect(held == stage.mood().shown and tipped == stage.mood().shove and tipped.length() > 0.02, "%s：规则停住时，表情和歪着的身子都停在那里" % def.label)
		foe.frozen = 40
		for i in 20:
			stage.step()
		kit.expect(held == stage.mood().shown, "%s：冻住时表情也冻住" % def.label)
		stage.b.free()


## 从左边、右边各挨一下：那一侧的眼先闭、那一侧的皮陷下去，身子往另一边歪，随后都回来。
func _feels_hits() -> void:
	for def: Resource in [QINGTUAN, BOWL]:
		var good := true
		var back := true
		var most := 0.0
		for side in 2:
			var stage := calm(def)
			var foe: Foe = stage.b.foes[0]
			if foe.duo != null:
				bare(stage)
			var mood := stage.mood()
			var toward := Vector3.UP.cross(foe.facing) * (side * 2.0 - 1.0)
			mood._blink = 40
			mood._next = 400
			poke(stage, foe, foe.global_position + toward * 2.0 + foe.facing * 0.5)
			var sunk := 0.0
			for i in 5:
				stage.step()
				sunk = maxf(sunk, mood.shown[Mood.DENT_LEFT + side])
			print("    %s 侧 %d：闭眼 %.2f/%.2f，陷下去 %.2f/%.2f，歪 %.2f" % [def.id, side, mood.shown[Mood.LEFT], mood.shown[Mood.RIGHT], mood.shown[Mood.DENT_LEFT], mood.shown[Mood.DENT_RIGHT], mood.shove.dot(toward)])
			good = good and mood.shown[Mood.LEFT + side] > mood.shown[Mood.LEFT + 1 - side] + 0.25
			good = good and sunk > 0.4 and absf(mood.shown[Mood.DENT_LEFT + 1 - side]) < 0.05
			good = good and mood.shove.dot(toward) < -0.05
			most = maxf(most, mood.shove.length())
			for i in 90:
				stage.step()
			back = back and mood.shove.length() < 0.01 and absf(mood.shown[Mood.DENT_LEFT + side]) < 0.03 and mood.shown[Mood.LEFT + side] < 0.05
			stage.b.free()
		kit.expect(good and most < 0.3, "%s：挨打那一侧先闭眼、先陷下去，身子往另一边歪 %d 度" % [def.label, roundi(rad_to_deg(most))])
		kit.expect(back, "%s：一秒半以内眼睛睁开，皮弹平，身子回正" % def.label)


## 累瘫半垂、破盾一只眼睁不开、破韧眼神散掉、花生之心掉下来眼里的光也暗、血少一边眼皮抬不起来。
func _lying_faces() -> void:
	for def: Resource in [QINGTUAN, BOWL]:
		var stage := calm(def)
		var foe: Foe = stage.b.foes[0]
		if foe.duo != null:
			foe.duo._lie(S.SPENT, 300)
		else:
			foe._lie_down(S.SPENT, 300)
		var least := 9.0
		var most := 0.0
		for i in 220:
			stage.step()
			if i > 60:
				least = minf(least, stage.mood().shown[Mood.LEFT])
				most = maxf(most, stage.mood().shown[Mood.LEFT])
		kit.expect(least > 0.05 and most < 0.75 and most - least > 0.25 and stage.mood().shown[Mood.DROOP] > 0.9, "%s：累瘫时眼皮半垂，一沉一沉地喘" % def.label)
		while foe.state != S.ROAM:
			stage.step()
		rest(foe)
		for i in 30:
			stage.step()
		if foe.duo != null:
			bare(stage)
		poke(stage, foe, Vector3.INF, 99.0)
		for i in 90:
			stage.step()
		kit.expect(foe.state == S.BROKEN and stage.mood().shown[Mood.LOOSE] > 0.9 and stage.mood().shown[Mood.LIT] < 0.6, "%s：破韧时瞳光散掉、暗下去" % def.label)
		while foe.state != S.ROAM:
			stage.step()
		rest(foe)
		kit.expect(stage.mood().shown[Mood.LOOSE] < 0.1, "%s：醒来时眼神已经收回来" % def.label)
		foe.vitals.hp = def.max_hp * 0.1
		for i in 60:
			stage.step()
		kit.expect(stage.mood().shown[Mood.RIGHT] > 0.35 and stage.mood().shown[Mood.LEFT] < 0.1, "%s：血快没了，一边眼皮一直抬不起来" % def.label)
		stage.b.free()
	var stage := calm(BOWL)
	var barrier: RefCounted = stage.b.foes[0].duo.barrier
	barrier._left = {barrier.giver: 1, barrier.taker: 0}
	poke(stage, stage.b.foes[1])
	for i in 60:
		stage.step()
	kit.expect(stage.b.foes[0].state == S.CRACKED and stage.mood().shown[Mood.LEFT] > 0.95 and stage.mood().shown[Mood.RIGHT] < 0.4, "破盾时一只眼睁不开，另一只还撑着")
	kit.expect(stage.b.foes[1].fallen and stage.mood().shown[Mood.LIT] < 0.5, "花生之心掉在地上，碗的瞳光也暗下去")
	stage.b.free()


## 两粒芝麻眼：会眨，会往人那边看；花生之心没有眼睛。
func _small_ones() -> void:
	var stage := calm(BOWL)
	var small := stage.b.add_foe(SMALL, Vector3(2.5, 0, 0))
	small.keeper = stage.b.foes[0]
	small.state = S.ROAM
	small.rest = 100000
	stage.step()
	var actor := stage.actor(small)
	var shut := 0.0
	var turned := 0.0
	var jump := 0.0
	var was: float = actor._turn
	for t in 400:
		if t % 80 == 40:
			stage.b.fighters[0].global_position = small.global_position + small.facing.rotated(Vector3.UP, 1.2) * 3.0
		stage.step()
		shut = maxf(shut, actor._shut)
		turned = maxf(turned, absf(actor._turn))
		jump = maxf(jump, absf(actor._turn - was))
		was = actor._turn
	kit.expect(actor._eyes.size() == 2 and shut > 0.7 and turned > 0.1 and jump < 0.15, "小青团两粒眼睛会眨（闭到 %.2f）、会跟着人看（偏到 %.2f），一步最多转 %.2f" % [shut, turned, jump])
	var heart: Node3D = stage.actor(stage.b.foes[1]).body
	kit.expect(heart.find_children("Eye*", "", true, false).is_empty(), "花生之心没有眼睛")
	stage.b.free()


# --- 碎屏障 -------------------------------------------------------------

## 真用武器扫一下：当步就有一片顶到武器和身体之间，裂纹亮几步再碎；六大块都顺着扫的方向走，最后一片飞得更远。
func _plate_breaks() -> void:
	var far := []
	for last: bool in [false, true]:
		for side: int in [1, -1]:
			var stage := calm(BOWL)
			var bowl: Foe = stage.b.foes[0]
			var man := stage.b.fighters[0]
			var ring: Node3D = stage.actor(bowl).ring
			var barrier: RefCounted = bowl.duo.barrier
			barrier._left = {barrier.giver: 4, barrier.taker: 1 if last else 5}
			barrier._chipped.clear()
			for i in 90:
				barrier.settle()
				stage.step()
			man.global_position = bowl.global_position + bowl.facing.rotated(Vector3.UP, 1.1) * 2.0
			var toward: Vector3 = bowl.global_position.direction_to(man.global_position)
			var swing: Resource
			for i in 3:
				var action: Resource = man.weapon.step_action(i, 0)
				if swing == null and action.strikes[0].shape == StrikeDef.Shape.ARC:
					swing = action.duplicate(true)
					swing.strikes[0].side = side
			man.run = AttackRun.new(swing, man)
			stage.b.deal(bowl, man.global_position, 20.0, 0.0, 0.0, {"action": man.run.id, "strike": 0, "weapon": 1, "source": &"melee", "owner": man, "deed": null})
			man.run = null if last else man.run
			stage.draw()
			var one: RefCounted = ring.loose[0]
			var ahead: Vector3 = one.guard.origin - bowl.global_position
			ahead.y = 0.0
			var good: bool = ring.loose.size() == 1 and ring.ring.size() == bowl.shield and one.last == last and ahead.normalized().dot(toward) > 0.98 and ahead.length() > bowl.def.radius
			kit.expect(good and one.holds >= 3, "%s：当步就有一片顶在武器和身体之间，裂纹亮 %d 步再碎" % ["最后一片" if last else "掉一层", one.holds])
			if not last:
				# 从人那边看，正扫是往左，刀到身上那一点就往那边带。
				var along: Vector3 = (-toward).cross(Vector3.UP) * -float(side)
				var flown: Array = one.flings.map(func(v: Vector3) -> float: return v.dot(along))
				kit.expect(flown.size() == Plate.PIECES and flown.min() > 0.0, "六大块都顺着挥击的方向飞 %s" % [flown.map(func(v: float) -> float: return snappedf(v, 0.1))])
			var speed := 0.0
			for v: Vector3 in one.flings:
				speed += v.length() / Plate.PIECES
			far.append(speed)
			for i in 45:
				stage.step()
			kit.expect(ring.loose.is_empty(), "不到一秒就收干净")
			stage.b.free()
	kit.expect(minf(far[2], far[3]) > maxf(far[0], far[1]) * 1.1, "最后一片碎得最重：%s" % [far.map(func(v: float) -> float: return snappedf(v, 0.1))])


## 打的人站在身子后面时，碎块不往上飞、早点收掉，不挡在人和镜头中间。
func _shards_clear_the_hitter() -> void:
	var lasts := []
	var rise := []
	for away: float in [-1.0, 1.0]:
		var stage := calm(BOWL)
		var bowl: Foe = stage.b.foes[0]
		var ahead := Kit.PartyFrame.ahead()
		poke(stage, bowl, bowl.global_position + ahead * away * 2.0)
		var one: RefCounted = stage.actor(bowl).ring.loose[0]
		lasts.append(one.lasts)
		var up := 0.0
		for v: Vector3 in one.flings:
			up += v.y / Plate.PIECES
		rise.append(up)
		stage.b.free()
	kit.expect(lasts[1] < lasts[0] * 0.7 and rise[1] < 0.3 and rise[0] > 1.0, "人在后面时碎块留 %d 步、往上 %.1f，在前面时 %d 步、%.1f" % [lasts[1], rise[1], lasts[0], rise[0]])


## 长回来时直接在两边冒，从头到尾没有一片从眼睛前面经过。
func _plates_grow_beside_the_face() -> void:
	for left: int in [0, 1, 3]:
		var stage := calm(BOWL)
		var bowl: Foe = stage.b.foes[0]
		var ring: Node3D = stage.actor(bowl).ring
		var barrier: RefCounted = bowl.duo.barrier
		barrier._left = {barrier.giver: 6, barrier.taker: left}
		for i in 60:
			barrier._quiet = 0
			stage.step()
		barrier._left = {barrier.giver: 6, barrier.taker: 6}
		var near := PI
		for i in 90:
			barrier._quiet = 0
			stage.step()
			for shard: RefCounted in ring.ring:
				near = minf(near, Vector3.RIGHT.rotated(Vector3.UP, shard.angle).angle_to(bowl.facing))
		kit.expect(ring.ring.size() == 6 and near > Shards.GAP * 0.5 - 0.25, "从 %d 片长回 6 片，没有一片从眼睛前面冒出来，最近差 %d 度" % [left, roundi(rad_to_deg(near))])
		stage.b.free()


## 道具打出来的不掉层：不少片，也不碎，只划一道；连着打也不会每步都迸火星。
func _plate_scratches() -> void:
	var stage := calm(BOWL)
	var bowl: Foe = stage.b.foes[0]
	var man := stage.b.fighters[0]
	var ring: Node3D = stage.actor(bowl).ring
	for i in 60:
		stage.step()
	var count: int = ring.ring.size()
	var sparks := 0
	var shoved := 0.0
	for i in 30:
		stage.b.deal(bowl, man.global_position, 2.0, 0.0, 0.0, {"action": 5, "strike": 0, "weapon": 1, "source": &"shot", "owner": man, "deed": null, "by": &"cola"})
		stage.draw()
		sparks += 1 if ring._sparked == stage.b.ticks else 0
		stage.step()
		shoved = maxf(shoved, stage.mood().shove.length())
	var marked: Array = ring.ring.filter(func(s: RefCounted) -> bool: return s.marks > 0.0)
	kit.expect(ring.ring.size() == count and ring.loose.is_empty() and marked.size() >= 1, "没掉层：一片不少，留下划痕")
	kit.expect(sparks >= 4 and sparks <= 8, "连着打 30 步，火星迸 %d 次" % sparks)
	kit.expect(shoved < 0.16, "连着打也只轻轻晃，最多歪 %d 度" % roundi(rad_to_deg(shoved)))
	stage.b.free()
