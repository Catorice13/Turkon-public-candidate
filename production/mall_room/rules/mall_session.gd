extends "res://floors/dungeon_session.gd"
## 整层主循环加上自动扶梯：站上去的人每步被带着走一截。
## 走 battle.travel，和自己走路一样受墙和出屏限制；不算自己走的，也不打断站立。

const Ground = preload("../rules/ground.gd")

## 这一步每名玩家被带走了多远：槽位 → 位移。画面用它让脚跟着梯级走。
var carried := {}


func step(frames: Array) -> void:
	carried.clear()
	super.step(frames)
	if world == null or left or wiped_ticks >= 0 or battle.held:
		return
	world.resolve_props(battle)
	var ground: Ground = world.ground
	ground.clock = battle.ticks / 60.0
	for fighter in battle.fighters:
		# 倒地的人也带：谁都不会被丢在半路，救援的人和他一起动。
		var push := Vector2.ZERO
		for riser in ground.risers:
			push += riser.carry(flat(fighter.global_position))
		if push == Vector2.ZERO:
			continue
		var before := fighter.global_position
		battle.travel(fighter, World.solid(push) * Battle.DT)
		carried[fighter.slot] = fighter.global_position - before


func restart() -> void:
	carried.clear()
	super.restart()


func _one_way() -> void:
	if world.plan.one_way() != null:
		super._one_way()


func past_line(fighter: Fighter) -> float:
	return super.past_line(fighter) if world.plan.one_way() != null else -INF


func _secret() -> void:
	if world.plan.secret() != null:
		super._secret()


func _exit() -> void:
	if world.boss_room() != null:
		super._exit()
