extends "../../dungeon_floor/tests/kit.gd"
## 样板房的无画面测试共用部分。

const MallSession = preload("../rules/mall_session.gd")
const MallWorld = preload("../rules/mall_world.gd")
const Sample = preload("../rules/sample.gd")
const Ground = preload("../rules/ground.gd")
const Riser = preload("../rules/riser.gd")
const MALL = preload("../theme/mall.tres")
const ROOM = preload("../room.tscn")


## 只有规则没有画面的样板房。
func mall(count: int, seed_value := 7) -> MallSession:
	var s := MallSession.new()
	s.battle.rng.seed = seed_value
	tree.root.add_child(s)
	var sheet := Sample.draft(MALL, seed_value)
	var place := MallWorld.new()
	place.ground = Sample.ground_of(sheet.plan)
	s.add_child(place)
	for job in place.jobs(sheet):
		job[1].call()
	for i in count:
		var fighter := Fighter.new()
		fighter.setup(i, BODY, WeaponInstance.new([BAGUETTE, CORN][i % 2]))
		s.battle.add_fighter(fighter, Vector3.ZERO)
	s.enter(place)
	return s


## 连画面一起的样板房，已经揭开幕布。
func room(count: int) -> Node3D:
	var place: Node3D = ROOM.instantiate()
	place.live = false
	place.crossing.least_seconds = 0.0
	tree.root.add_child(place)
	place.set_physics_process(false)
	for i in range(place.actors.size(), count):
		place.devices.join(place.DeviceInput.Source.PAD, 100 + i)
	while place.crossing.busy or not place.curtain.opened():
		await tree.process_frame
	return place


static func still(count: int) -> Array:
	var out := []
	for i in count:
		out.append(InputFrame.new())
	return out


static func on(s: MallSession, slot: int) -> Vector2:
	return s.world.ground.risers[0].local(Dungeon.flat(s.battle.fighters[slot].global_position))


func put(s: MallSession, slot: int, along: float, across: float) -> void:
	s.battle.fighters[slot].relocate(World.solid(s.world.ground.risers[0].place(along, across)), 0)
