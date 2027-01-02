extends SceneTree
## 红色预警收掉以后接着画的攻击特效：时机、范围、散得多快、顿住和打断。只算参数，不出图。
## 着色器里一律不越过 radius、宽度和扇面，所以这里核对交给它们的数和规则是不是一回事。

const Kit = preload("kit.gd")
const Foe = preload("res://combat/foe.gd")
const StrikeDef = preload("res://combat/data/strike_def.gd")
const Effects = preload("../view/effects_view.gd")
const Strokes = preload("../view/strokes.gd")
const Models = preload("../view/models.gd")
const QINGTUAN = preload("res://combat/content/qingtuan.tres")
const BOWL = preload("res://combat/content/qingtuan_bowl.tres")
const SMALL = preload("res://combat/content/xiao_qingtuan.tres")
const STICK = preload("res://combat/content/stick.tres")
const AttackRun = preload("res://combat/attack_run.gd")
const S := Foe.State

var kit := Kit.new(self)
var b: Kit.Battle
var effects: Effects
var foe: Foe


func _initialize() -> void:
	await physics_frame
	_size()
	_no_red()
	_warm()
	for pair: Array in [[QINGTUAN, &"qingtuan_triple"], [BOWL, &"bowl_skip"]]:
		_landings(pair[0], pair[1])
	_sling()
	_roll()
	_pour()
	_small()
	_holds()
	_cut()
	_stick()
	Models.forget()
	kit.finish("攻击特效")


# --- 摆好 ---------------------------------------------------------------

func _stage(def: Resource, id: StringName) -> void:
	b = kit.field([Kit.BAGUETTE])
	b.fighters[0].hp = 1e9
	foe = b.add_foe(def, Vector3.FORWARD * 6.0)
	effects = Effects.new()
	b.add_child(effects)
	effects.setup(b)
	while foe.state != S.ROAM:
		_step()
	if "duo" in foe and foe.duo != null:
		foe.duo._rest = 1000000
	foe.rest = 1000000
	var action: Resource = def.attacks.filter(func(a: Resource) -> bool: return a.id == id)[0]
	if foe.has_method("_begin"):
		foe._begin(action)
	else:
		foe.run = AttackRun.new(action, foe)
		foe._enter(S.ATTACK)


func _step() -> void:
	b.fighters[0].hp = 1e9
	# 站远一点，不挨打，也就没有顿帧。
	b.fighters[0].global_position = foe.global_position + Vector3.BACK * 9.0
	b.step([])
	effects.present(Kit.Battle.DT)


func _live(kind: Shader) -> Array:
	return effects.strokes.shown.filter(func(one: RefCounted) -> bool: return one.kind == kind)


func _value(stroke: RefCounted, key: String) -> Variant:
	return stroke.node.material_override.get_shader_parameter(key)


# --- 各项 ---------------------------------------------------------------

func _size() -> void:
	kit.expect(is_equal_approx(QINGTUAN.radius, 0.95) and is_equal_approx(BOWL.radius, QINGTUAN.radius) and SMALL.radius < 0.5, "青团和碗一样大，半径 %.2f 米；小青团还是 %.2f 米" % [QINGTUAN.radius, SMALL.radius])
	var least := INF
	for def: Resource in [QINGTUAN, BOWL]:
		for action: Resource in def.attacks:
			for strike: Resource in action.strikes:
				if strike.shape == StrikeDef.Shape.RING:
					least = minf(least, strike.reach - def.radius)
	kit.expect(least >= 0.35, "每个落点圈都比身子宽出至少 %.2f 米" % least)


## 特效里不用红色：每种颜色的红都不比绿多。
func _no_red() -> void:
	var red := []
	for kind: Shader in Strokes.LIFE.keys() + [preload("../view/surf.gdshader"), preload("../view/wake.gdshader")]:
		for line: String in kind.code.split("\n"):
			if line.begins_with("uniform vec3") and "source_color" in line:
				var parts := line.get_slice("= vec3(", 1).get_slice(")", 0).split(",")
				if parts[0].to_float() > parts[1].to_float() + 0.01:
					red.append(line)
	kit.expect(red.is_empty(), "四种笔触、冲击波的浪和横扫的扫痕里没有红色 %s" % [red])


func _warm() -> void:
	_stage(QINGTUAN, &"qingtuan_triple")
	effects.strokes.rest()
	effects.show_off(Vector3.ZERO)
	var made := {}
	for stroke: RefCounted in effects.strokes.shown:
		made[stroke.kind] = stroke.node.is_visible_in_tree()
	kit.expect(made.size() == Strokes.LIFE.size() and made.values().all(func(on: bool) -> bool: return on), "预热时 %d 种笔触都亮出来" % made.size())
	effects.rest()
	var before := effects.strokes.get_child_count()
	kit.expect(effects.strokes.shown.is_empty(), "预热完全部收起")
	while foe.run != null:
		_step()
	kit.expect(effects.strokes.get_child_count() <= before + 2, "打完一整套三连跳，只多备了 %d 份，之后循环着用" % (effects.strokes.get_child_count() - before))
	b.free()


## 每次落地：同一步出现，半径就是伤人的半径，半秒左右散完，散完前不碰到自己的下一次落地。
func _landings(def: Resource, id: StringName) -> void:
	_stage(def, id)
	var rings: Array = foe.run.def.strikes.filter(func(s: Resource) -> bool: return s.shape == StrikeDef.Shape.RING)
	var good := 0
	var longest := 0
	while foe.run != null:
		_step()
		if foe.run == null:
			break
		for strike: Resource in rings:
			if foe.run.clock == strike.open_tick:
				var fresh := _live(Strokes.BLOT).filter(func(s: RefCounted) -> bool: return s.age == 0) + _live(Strokes.SPLASH).filter(func(s: RefCounted) -> bool: return s.age == 0)
				if fresh.size() == 2 and fresh.all(func(s: RefCounted) -> bool: return is_equal_approx(_value(s, "radius"), strike.reach) and Vector2(s.node.global_position.x - foe.global_position.x, s.node.global_position.z - foe.global_position.z).length() < 0.01):
					good += 1
		for stroke: RefCounted in effects.strokes.shown:
			longest = maxi(longest, stroke.age)
	kit.expect(rings.size() == 3 and good == 3, "%s：%d 次落地，那一步就有水冠和墨，半径和伤人的一样" % [id, good])
	kit.expect(longest <= 34, "%s：最长 %d 步散完" % [id, longest + 1])
	b.free()


## 水痕的宽度和判定一样，只画到身子现在的地方；到头撞起一片水。
func _sling() -> void:
	_stage(QINGTUAN, &"qingtuan_sling")
	var over := 0.0
	var ploughed := {}
	var wide := true
	var burst := 0
	while foe.run != null:
		_step()
		if foe.run == null:
			break
		if foe.slinging() == "thrust":
			for stroke: RefCounted in _live(Strokes.FURROW):
				if stroke.until > foe.run.clock:
					ploughed[stroke.until] = true
					over = maxf(over, _value(stroke, "head") - foe.takeoff.distance_to(foe.global_position))
					wide = wide and (_value(stroke, "half_widths") as Vector2).is_equal_approx(foe.lane_widths() * 0.5)
		for e: Dictionary in b.events:
			if e.kind == &"splat":
				var now := _live(Strokes.SPLASH).filter(func(s: RefCounted) -> bool: return s.age == 0)
				burst += 1 if now.size() == 1 and is_equal_approx(_value(now[0], "radius"), foe.run.def.strikes[0].width_at(1.0) * 0.5) else 0
	kit.expect(ploughed.size() == 3 and wide and over < 0.01, "三次弹射各犁一道水痕，和判定一样宽，不画到身子前面")
	kit.expect(burst == 3, "三次到头都撞起一片水，不比判定宽")
	b.free()


## 甩水珠：越快越多，刚起转时几乎没有。
func _roll() -> void:
	_stage(QINGTUAN, &"qingtuan_roll")
	var slow := 0
	var fast := 0
	while foe.run != null:
		var before := effects.strokes._seed
		_step()
		if foe.run == null or not foe.rolling():
			continue
		var thrown := 1 if effects.strokes._seed > before else 0
		if foe.heat() > 0.8:
			fast += thrown
		elif foe.heat() < 0.1:
			slow += thrown
	kit.expect(fast > 20, "长条转到最快时两头一直在甩水珠（%d 步）" % fast)
	kit.expect(_live(Strokes.BLOT).is_empty(), "横扫不留落地的墨团")
	b.free()


## 每一波：出手那一步起笔，扇面、缺口和规则一样，笔头不跑到芝麻前面；下一次预警亮起时已经很淡。
func _pour() -> void:
	_stage(BOWL, &"bowl_sesame")
	var waves: Array = foe.run.def.strikes
	var good := 0
	var ahead := 0.0
	while foe.run != null:
		_step()
		if foe.run == null:
			break
		for i in waves.size():
			if foe.run.clock != waves[i].open_tick:
				continue
			var fresh := _live(Strokes.FLICK).filter(func(s: RefCounted) -> bool: return s.age == 0)
			if fresh.size() == 1 and int(_value(fresh[0], "gap")) == foe.gap_of(i) and is_equal_approx(_value(fresh[0], "cell"), deg_to_rad(waves[i].fan.cell_deg)) and is_equal_approx(_value(fresh[0], "heading"), atan2(foe.facing.z, foe.facing.x)):
				good += 1
		var near := -1.0
		for shot in b.shots:
			if shot.life == b.shots[-1].life:
				near = maxf(near, Vector2(shot.at.x - foe.global_position.x, shot.at.z - foe.global_position.z).length())
		for stroke: RefCounted in _live(Strokes.FLICK):
			if near > 0.0 and stroke == _live(Strokes.FLICK)[-1]:
				ahead = maxf(ahead, _value(stroke, "front") - near)
	kit.expect(good == waves.size(), "撒芝麻 %d 波，每波一笔，朝向、每格多宽、空着哪一格都和规则一样" % good)
	kit.expect(ahead < 0.25, "笔头不跑到芝麻前面（最多差 %.2f 米）" % ahead)
	b.free()


## 小青团的更淡，范围也按它自己的来。
func _small() -> void:
	b = kit.field([Kit.BAGUETTE])
	b.fighters[0].hp = 1e9
	foe = b.add_foe(SMALL, Vector3.FORWARD * 2.0)
	effects = Effects.new()
	b.add_child(effects)
	effects.setup(b)
	while foe.state != S.ROAM:
		_step()
	foe.rest = 1000000
	foe._begin(SMALL.attacks[0])
	var seen := []
	while foe.run != null:
		_step()
		for stroke: RefCounted in _live(Strokes.BLOT):
			if stroke.age == 0:
				seen = [_value(stroke, "radius"), stroke.power]
	var reach: float = SMALL.attacks[0].strikes[0].reach
	kit.expect(seen.size() == 2 and is_equal_approx(seen[0], reach) and seen[1] < 0.8, "小青团扑下来也有一小团，半径 %.2f 米，浓淡 %s" % [reach, seen])
	b.free()


## 命中顿帧、被冻住时一起停。
func _holds() -> void:
	_stage(QINGTUAN, &"qingtuan_triple")
	while foe.run.clock < 70:
		_step()
	var stroke: RefCounted = _live(Strokes.BLOT)[0]
	var age: int = stroke.age
	foe.hold = 6
	for i in 5:
		_step()
	kit.expect(stroke.age == age, "顿帧时停在第 %d 步" % age)
	for i in 6:
		_step()
	kit.expect(stroke.age > age, "顿完接着散")
	b.free()


## 弹到一半被打断：几步内收干净。打完了的不收，照常散。
func _cut() -> void:
	_stage(QINGTUAN, &"qingtuan_sling")
	while foe.run.clock < 46:
		_step()
	var had := _live(Strokes.FURROW).size()
	foe._break()
	for i in Strokes.CUT + 1:
		_step()
	kit.expect(had == 1 and _live(Strokes.FURROW).is_empty(), "弹到一半被打断，%d 步内收掉" % (Strokes.CUT + 1))
	b.free()
	_stage(QINGTUAN, &"qingtuan_triple")
	while foe.run.clock < 70:
		_step()
	foe._break()
	for i in Strokes.CUT + 1:
		_step()
	kit.expect(_live(Strokes.BLOT).size() == 1, "已经砸下去的那一团照常散，不突然消失")
	b.free()


## 油条在脚下爆开，那一团要画得出来。
func _stick() -> void:
	_stage(STICK, &"oil")
	var open := foe.run.def.first_open()
	while foe.run != null and foe.run.clock < open - 1:
		_step()
	effects._life.fill(0.0)
	for i in 3:
		_step()
	kit.expect(Array(effects._life).any(func(life: float) -> bool: return life > 0.0), "油条爆开时画出那一团")
	b.free()
