extends SceneTree
## 敌人的声音：抬手的长度正好到出手那一步，该响的都响过，被打断就收住，持续声在停下、倒下、重开以后都没了。
## 用 -- egg、guokui、douhua、roujiamo、chunjuan、tangsanjiao 挑一段；加 dump=目录 就把响过的每一声记成 json，给 production/audio/source/morning_mix.py 混成试听。

const Kit = preload("kit.gd")
const Duel = preload("duel.gd")
const FoeSound = preload("../foe_sound.gd")
const Foe = preload("res://combat/foe.gd")
const DEFS := {
	"egg": [preload("res://combat/content/egg.tres")],
	"guokui": [preload("res://combat/content/guokui.tres")],
	"douhua": [preload("res://combat/content/douhua.tres"), preload("res://combat/content/salty_douhua.tres")],
	"roujiamo": [preload("res://combat/content/roujiamo.tres")],
	"chunjuan": [preload("res://combat/content/chunjuan.tres")],
	"tangsanjiao": [preload("res://combat/content/tangsanjiao.tres")],
}
const WANTED := {
	"egg": ["egg_wind", "egg_go", "egg_bounce", "egg_brake", "egg_dizzy", "egg_bump", "egg_hurt", "egg_down"],
	"guokui": ["guokui_charge_wind", "guokui_charge", "guokui_crash", "guokui_smash_wind", "guokui_smash", "guokui_pull", "guokui_up", "guokui_block", "guokui_ice",
		"guokui_shatter", "guokui_butt_wind", "guokui_butt", "guokui_pot", "guokui_miss", "guokui_winded", "guokui_hurt", "guokui_down"],
	"douhua": ["douhua_quarrel_wind", "douhua_pour_wind", "sweet_splash", "salty_splash", "douhua_clash", "sweet_pour", "salty_pour", "curd_land", "curd_hit",
		"douhua_hurt", "douhua_shocked", "sweet_down", "salty_down"],
	"roujiamo": ["rou_leap_wind", "rou_dive", "rou_lurk_wind", "rou_breach", "rou_snap", "rou_beach", "rou_flop", "rou_bite_wind", "rou_bite", "rou_chomp", "rou_hurt", "rou_down"],
	"chunjuan": ["juan_wind", "juan_whirl", "juan_lash", "juan_stop", "juan_reel", "juan_hurt", "juan_down"],
	"tangsanjiao": ["tang_wind", "tang_squirt", "tang_meet", "tang_land", "tang_hit", "tang_sag", "tang_hurt", "tang_down"],
}
const LOOP_OF := {"egg": "egg_roll_loop", "guokui": "guokui_push_loop", "douhua": "douhua_slosh_loop", "roujiamo": "rou_swim_loop", "chunjuan": "juan_whirl_loop", "tangsanjiao": "tang_glob_loop"}

var kit := Kit.new(self)
var room: Node3D
var sound: FoeSound
var man: Node3D
var action := 9000


func _initialize() -> void:
	await physics_frame
	var args := OS.get_cmdline_user_args()
	for word: String in DEFS:
		if args.is_empty() or word in args:
			await _bout(word, args)
	kit.finish("敌人声音专项")


func run(ticks: int, each := Callable()) -> void:
	for i in ticks:
		room.tick()
		if not each.is_null():
			each.call(i)
		if i % 60 == 0:
			await process_frame


func mine(word: String) -> Array:
	return room.session.battle.foes.filter(func(foe: Foe) -> bool: return foe.def in DEFS[word] and foe.alive())


## 潜在水下打不着，等它上来。
func ashore(word: String) -> void:
	for i in 400:
		if mine(word).all(func(foe: Foe) -> bool: return not foe.untouchable()):
			return
		await run(1)


func heard(key: String) -> int:
	return sound.said.filter(func(row: Dictionary) -> bool: return row.key == key).size()


## 玩家打它一下，紧跟着走一步。
func strike(foe: Foe, amount: float, from: Vector3) -> void:
	action += 1
	var info := {"action": action, "strike": -1, "weapon": man.weapon.id, "source": &"melee", "owner": man, "deed": null, "contact": from}
	room.session.battle.deal(foe, from, amount, 0.0, 0.0, info)
	# 手动打的这一下不在步子里，直接交给声音。
	sound._happen({"kind": &"hit", "target": foe, "dealt": info.dealt, "at": foe.global_position, "owner": man}.merged(info, true))


func _bout(word: String, args: PackedStringArray) -> void:
	print(word)
	room = await Duel.open(self, ["foe=" + word, "seed=3"])
	sound = room.foe_sound
	sound.listening = true
	man = room.session.battle.fighters[0]
	var loop: RefCounted = sound.loops[LOOP_OF[word]]
	for def: Resource in DEFS[word]:
		for act: Resource in def.attacks:
			var key: String = FoeSound.TELLS[def.look][act.id]
			var long: float = sound.bank[key][0].get_length() * 60.0
			# 潜跃的抬手只到入水，张嘴那一段另有一条。
			var due: int = def.hop_ticks if act.id == &"leap" else act.first_open()
			kit.expect(absf(long - due) <= 1.0, "%s 抬手 %.0f 步，出手在第 %d 步" % [key, long, due])
	if word == "roujiamo":
		kit.expect(absf(sound.bank["rou_lurk_wind"][0].get_length() * 60.0 - DEFS[word][0].lurk_ticks) <= 1.0, "水下张嘴的提示正好到冲出来")
	kit.expect(WANTED[word].all(func(key: String) -> bool: return sound.bank.has(key)), "文件都在")
	var hummed := [0, 0]
	await run(1500 if word != "guokui" else 1300, func(_i: int) -> void:
		if loop.goal > 0.0:
			hummed[0] += 1
		if loop.gain > 0.0 and loop.goal == 0.0:
			hummed[1] += 1)
	kit.expect(hummed[0] > 60, "持续声响过 %d 步，停下后退场 %d 步" % hummed)
	if word == "guokui":
		# 正面挨打、盾上结冰、打碎，再看铁锅那一套。
		for foe: Foe in mine(word):
			foe.planted = 0
			strike(foe, 5.0, foe.global_position + foe.facing)
			foe.freeze()
			foe._stopped = true
			foe.freeze()
		await run(60)
		for foe: Foe in mine(word):
			foe.frozen = 0
			foe.planted = 0
			strike(foe, 999.0, foe.global_position + foe.facing)
			sound._happen({"kind": &"plate_broken", "foe": foe, "at": foe.global_position})
		await run(1100)
	if word == "tangsanjiao":
		# 认准位置以后人走开，两头的糖才会自己撞上。
		for i in 600:
			await run(1)
			if mine(word)[0].locked():
				man.global_position -= mine(word)[0].facing * 1.6
				break
		await run(80)
	# 抬手到一半被冻住，提示要马上收。
	var cut := [-1, -1]
	for i in 900:
		await run(1)
		var winding := mine(word).filter(func(foe: Foe) -> bool: return foe.state == foe.State.ATTACK and foe.run != null and foe.run.clock == 12 and foe.frozen == 0)
		if not winding.is_empty():
			cut[0] = sound._tick
			winding[0].freeze()
			break
	await run(8)
	for row in sound.said:
		if row.cut >= cut[0] and cut[0] > 0 and row.key.ends_with("_wind"):
			cut[1] = row.cut
	kit.expect(cut[1] >= 0 and cut[1] - cut[0] <= 2, "抬手时被冻住，提示 %d 步内收住" % (cut[1] - cut[0]))
	await run(260)
	await ashore(word)
	for foe: Foe in mine(word):
		strike(foe, 3.0, foe.global_position - foe.facing)
	await run(30)
	if word == "douhua":
		# 对泼到一半倒一只，另一只要愣住。
		for i in 1500:
			await run(1)
			if mine(word).size() == 2 and mine(word).all(func(foe: Foe) -> bool: return foe.state == foe.State.ATTACK and foe.run.def.id == &"quarrel" and foe.run.clock > 20):
				break
		strike(mine(word)[0], 9999.0, man.global_position)
		await run(200)
	else:
		for i in 900:
			await run(1)
			if loop.goal > 0.0:
				break
			if word == "guokui":
				break
	await ashore(word)
	for foe: Foe in mine(word):
		strike(foe, 9999.0, foe.global_position - foe.facing)
	await run(20)
	kit.expect(loop.gain == 0.0, "倒下以后持续声没了")
	await run(60)
	var missing: Array = WANTED[word].filter(func(key: String) -> bool: return heard(key) == 0)
	kit.expect(missing.is_empty(), "该响的都响过%s" % ("" if missing.is_empty() else "，缺 " + ", ".join(missing)))
	var most := 0
	for t in range(0, sound._tick, 7):
		most = maxi(most, sound.said.filter(func(row: Dictionary) -> bool: return row.tick <= t and t < row.tick + 60).size())
	print("  一秒里最多 %d 声，一共 %d 声" % [most, sound.said.size()])
	for arg in args:
		if arg.begins_with("dump="):
			var file := FileAccess.open(arg.trim_prefix("dump=").path_join(word + ".json"), FileAccess.WRITE)
			file.store_string(JSON.stringify({"said": sound.said, "hums": sound.hums}))
	# 重开：正响着的全停。
	sound.play(WANTED[word][0], man.global_position)
	sound._hum(LOOP_OF[word], man.global_position, 0.0, 1.0)
	loop.gain = 1.0
	var key := InputEventKey.new()
	key.physical_keycode = KEY_R
	key.keycode = KEY_R
	key.pressed = true
	room._unhandled_input(key)
	kit.expect(loop.gain == 0.0 and sound.voices.all(func(v: RefCounted) -> bool: return v.until <= sound._tick), "重开以后一声不剩")
	room.shut()
	await process_frame
