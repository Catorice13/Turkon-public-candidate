extends SceneTree
## 量节奏：没有任何攻击或飞行物威胁玩家的时间占多少。青团一阶段当尺子，和泗寿司用同一套数法。不是断言，调间隔时看。
## 宽：场上有人正在出手（前摇算，收招不算），或有任何还会伤人的东西。
## 严：出手照算，飞行物只有一秒内够得着人的才算。
## 倒地：场上能打的全躺着，是正当的输出窗口，单列。空：站着却没有威胁，这就是要压下去的那种。
## -- 后面写 two 量双人，写 hit 改成一直贴身打（真掉血），不写是站着不动、谁也打不死。

const Kit = preload("sushi_kit.gd")
const QINGTUAN = preload("res://combat/content/qingtuan.tres")
const S := Kit.Sushi.State
const LONG := 60 * 80
const PAIRS := [[&"mango_sushi", &"avocado_sushi"], [&"mango_sushi", &"eel_sushi"], [&"roe_sushi", &"avocado_sushi"], [&"roe_sushi", &"eel_sushi"], [&"mango_sushi", &"roe_sushi"], [&"eel_sushi", &"avocado_sushi"]]

var kit := Kit.new(self)
var crew := 1
var style := "still"


func _initialize() -> void:
	await physics_frame
	var args := OS.get_cmdline_user_args()
	crew = 2 if "two" in args else 1
	style = "hugger" if "hit" in args else "still"
	print("%d 人，%s" % [crew, "贴身打" if style == "hugger" else "站着不动"])
	if style == "still":
		_line("青团一阶段", range(1, 4).map(func(s: int) -> Dictionary: return _qingtuan(s)))
	var pairs := []
	for i in PAIRS.size():
		pairs.append(_sushi(Array(PAIRS[i], TYPE_STRING_NAME, &"", null), false, i + 1))
	_line("泗寿司，进狂暴以前" if style == "still" else "泗寿司整场", pairs)
	if style == "still":
		for id: StringName in [&"mango_sushi", &"roe_sushi", &"eel_sushi", &"avocado_sushi"]:
			_line("狂暴 " + String(id).trim_suffix("_sushi"), [_sushi(Array([id], TYPE_STRING_NAME, &"", null), true, 3)])
	quit()


func _line(title: String, rows: Array) -> void:
	var sum := {}
	for row: Dictionary in rows:
		for key: String in row:
			sum[key] = sum.get(key, 0) + row[key]
	var all: float = maxf(sum.get("all", 1), 1)
	print("  %-14s 没威胁：宽 %2.0f%%  严 %2.0f%% ｜ 其中倒地 %2.0f%%，站着空着：宽 %2.0f%%  严 %2.0f%% ｜ 转台占 %2.0f%%，转台上严空 %2.0f%%，出手 %.1f 次/分，%.0f 秒" % [title,
		100.0 * sum.get("free", 0) / all, 100.0 * sum.get("near_free", 0) / all, 100.0 * sum.get("down", 0) / all,
		100.0 * sum.get("idle", 0) / all, 100.0 * sum.get("near_idle", 0) / all, 100.0 * sum.get("ride", 0) / all, 100.0 * sum.get("ride_idle", 0) / all,
		sum.get("moves", 0) / all * 3600.0, all / rows.size() / 60.0])


func _qingtuan(seed_value: int) -> Dictionary:
	var battle := kit.field([Kit.BAGUETTE, Kit.BAGUETTE].slice(0, crew), 2.0, seed_value)
	var foe: Node3D = battle.add_foe(QINGTUAN, Vector3(0, 0, -6))
	return _watch(battle, func() -> Array: return [foe])


func _sushi(order: Array[StringName], last: bool, seed_value: int) -> Dictionary:
	var party := kit.party(order, last)
	var battle := kit.duel(party, [Kit.BAGUETTE, Kit.BAGUETTE].slice(0, crew), seed_value)
	var encounter: RefCounted = battle.encounter
	return _watch(battle, func() -> Array: return encounter.stage)


func _watch(battle: Node3D, bodies: Callable) -> Dictionary:
	var out := {}
	var runs := {}
	var on := false
	for i in LONG:
		var frames := []
		for f in battle.fighters:
			frames.append(kit.call(style, battle, f))
			f.hp = f.def.max_hp
		battle.step(frames)
		kit.fence(battle)
		var line: Array = bodies.call()
		if line.is_empty():
			break
		if style == "still":
			for foe: Node3D in line:
				foe.hp = foe.def.max_hp
		# 开战的暖场不算。
		on = on or line.any(func(f: Node3D) -> bool: return f.state != S.ENTER and f.state != S.OPENING)
		if not on:
			continue
		_add(out, "all")
		var busy := false
		for foe: Node3D in line:
			if foe.run != null and not runs.has(foe.run.id):
				runs[foe.run.id] = true
				_add(out, "moves")
			busy = busy or _striking(foe)
		var wide := busy or _flying(battle, false)
		var near := busy or _flying(battle, true)
		var down: bool = line.all(func(f: Node3D) -> bool: return f.state in [S.SPENT, S.BROKEN, S.CRACKED])
		var ride: bool = battle.encounter != null and battle.encounter.part == battle.encounter.Part.RIDE
		if ride:
			_add(out, "ride")
			if not near:
				_add(out, "ride_idle")
		if not wide:
			_add(out, "free")
			_add(out, "down" if down else "idle")
		if not near:
			_add(out, "near_free")
			if not down:
				_add(out, "near_idle")
	battle.queue_free()
	return out


func _add(out: Dictionary, key: String) -> void:
	out[key] = out.get(key, 0) + 1


## 正在出手：从前摇到最后一下打完。绝技从头到尾都算。
func _striking(foe: Node3D) -> bool:
	if foe.state != S.ATTACK or foe.run == null:
		return false
	if foe is Kit.Sushi:
		if foe.run.def == foe.def.ultimate:
			return true
		if foe.acting(&"string"):
			return foe.run.clock <= foe.run.def.first_open() + foe.def.small_every * foe.def.small_count
	return foe.run.clock <= foe.run.def.last_close()


## 有没有还会伤人的东西在外面。near 只看一秒内够得着人的。
func _flying(battle: Node3D, near: bool) -> bool:
	for foe: Node3D in battle.foes:
		if not foe is Kit.Morsel or foe.leaving or (&"returned" in foe and foe.returned) or (&"homeward" in foe and foe.homeward):
			continue
		if not near or _close(battle, foe.global_position, foe.flight.length() + 2.0):
			return true
	for shot in battle.shots:
		if shot.team == &"foes" and (not near or _close(battle, shot.at, shot.flight.length() + 2.0)):
			return true
	for wave in battle.waves:
		if wave.team != &"foes":
			continue
		for f in battle.living():
			var ahead: float = f.global_position.distance_to(wave.at) - wave.radius
			if not near or (ahead > -0.6 and ahead < wave.def.speed):
				return true
	return not battle.surges.is_empty()


func _close(battle: Node3D, at: Vector3, reach: float) -> bool:
	return battle.living().any(func(f: Node3D) -> bool: return Vector2(f.global_position.x - at.x, f.global_position.z - at.z).length() < reach)
