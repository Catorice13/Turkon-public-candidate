extends SceneTree
## 逐招对账：每一招单独拿出来，四种打法的替身各练几遍，数挨了几下、躲过几下、有没有拆成。调数以后跑它看趋势，不是断言。
## 用法见 tests/run.sh 同目录的说明。-- 后面可以只写招名，例如 -- big_roe surge；写 two 就两个人一起上。

const Kit = preload("sushi_kit.gd")
const SEEDS := 5

var kit := Kit.new(self)


func _initialize() -> void:
	await physics_frame
	var args := OS.get_cmdline_user_args()
	var crew := 2 if "two" in args else 1
	for def: Resource in Kit.Party.roster:
		for action: Resource in def.attacks + [def.ultimate]:
			if args.size() - (crew - 1) > 0 and not String(action.id) in args:
				continue
			print("== %s · %s" % [def.label, action.label])
			for style: String in ["still", "dasher", "reader", "hugger"]:
				_try(def, action, style, crew)
	quit()


func _try(def: Resource, action: Resource, style: String, crew: int) -> void:
	kit.clear_tally()
	var ticks := 0
	var dealt := 0.0
	for seed_value in range(1, SEEDS + 1):
		var battle := kit.duel(kit.party([def.id], true), [Kit.BAGUETTE, Kit.BAGUETTE].slice(0, crew), seed_value)
		var foe: Node3D = battle.encounter.stage[0]
		foe.def = foe.def.duplicate()
		foe.def.max_hp = 1e5
		foe.def.poise = 1e5
		foe.hp = 1e5
		foe.poise = 1e5
		while foe.state != foe.State.ROAM:
			battle.step([])
		battle.encounter.pause = 1000000
		# 先走两秒站好位置，再出招。
		for i in 60:
			_step(battle, style)
		foe._begin(action)
		var idle := 0
		var before: float = foe.hp
		while idle < 60 and ticks < 20000:
			_step(battle, style)
			ticks += 1
			kit.count(battle)
			for f in battle.fighters:
				f.hp = 100.0
			var busy: bool = foe.state != foe.State.ROAM or not battle.surges.is_empty() or not battle.shots.is_empty() or battle.foes.size() > 1
			idle = 0 if busy else idle + 1
		dealt += before - foe.hp
		battle.queue_free()
	var k := kit.tally
	print("  %-7s 挨 %s 掉血 %.0f · 闪过 %s · 掉料 %d 转晕 %d 被骗 %d 打爆 %d 打回 %d · 打出 %.0f · 平均 %d 步" % [
		{"still": "站着", "dasher": "连冲", "reader": "会拆", "hugger": "贴身"}[style], kit.landed, _sum(kit.pain) / SEEDS, kit.slipped,
		k.get(&"topping_off", 0), k.get(&"spent", 0), k.get(&"fooled", 0), k.get(&"roe_burst", 0), k.get(&"pit_back", 0) + k.get(&"slice_down", 0), dealt / SEEDS, ticks / SEEDS])


func _step(battle: Node3D, style: String) -> void:
	var frames := []
	for f in battle.fighters:
		frames.append(kit.call(style, battle, f))
	battle.step(frames)
	kit.fence(battle)


func _sum(all: Dictionary) -> float:
	var out := 0.0
	for key in all:
		out += all[key]
	return out
