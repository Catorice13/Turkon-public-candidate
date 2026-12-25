extends "../../whitebox_room/tests/kit.gd"
## 无画面测试共用：直接搭起一层，不经过过场。

const Dungeon = preload("res://floors/dungeon_session.gd")
const World = preload("res://floors/floor_world.gd")
const Blueprint = preload("res://floors/floor_blueprint.gd")
const Plan = preload("res://floors/floor_plan.gd")
const FloorPilot = preload("../pilot.gd")
const RULES = preload("res://floors/rules_default.tres")
const THEME = preload("../theme/morning.tres")


func world(seed_value: int, parent: Node) -> World:
	var out := World.new()
	parent.add_child(out)
	for job in out.jobs(Blueprint.draft(RULES, THEME, seed_value)):
		job[1].call()
	return out


func dungeon(weapons: Array, seed_value: int) -> Dungeon:
	var s := Dungeon.new()
	s.battle.rng.seed = seed_value
	tree.root.add_child(s)
	var place := world(seed_value, s)
	for i in weapons.size():
		var fighter := Fighter.new()
		fighter.setup(i, BODY, WeaponInstance.new(weapons[i]))
		s.battle.add_fighter(fighter, Vector3.ZERO)
	s.enter(place)
	return s


func pilots(count: int, style: FloorPilot.Style) -> Array[FloorPilot]:
	var out: Array[FloorPilot] = []
	for i in count:
		out.append(FloorPilot.new(style, out[0] if i > 0 else null))
	return out


## 当前所有人在不在合法的地面上，且没有压在墙里。
func grounded(s: Dungeon) -> bool:
	for f in s.battle.fighters:
		if s.world.plan.room_at(Dungeon.flat(f.global_position)) < 0 and s.world.plan.link_at(Dungeon.flat(f.global_position)) < 0:
			return false
	return true
