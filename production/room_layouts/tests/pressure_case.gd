extends RefCounted
## Shared deterministic loadout. No performance probes or changes to the room's presentation.
const Preview = preload("../preview.gd")
const World = preload("res://floors/floor_world.gd")
const Pilot = preload("../../whitebox_room/pilot.gd")
const Driver = preload("lanes.gd").Driver
const ROOM_FOES := [
	preload("res://combat/content/ice.tres"), preload("res://combat/content/tea.tres"),
	preload("res://combat/content/chocolate.tres"), preload("res://combat/content/lasagna.tres")
]
var spawns: Array[Vector3] = []


func season(scene: Preview) -> int:
	scene.dungeon.battle.pantry.unique = false
	for hero in scene.dungeon.battle.fighters:
		scene._season(hero.slot,scene._named("tomato,sesame,shacha"))
		if hero.weapon.sauces!=scene._named("tomato,sesame,shacha"):
			printerr("Missing seasoning on slot ",hero.slot)
			return 1
	return 0


func prepare(scene: Preview,index: int,players: int,enemies: int,items: bool,compare: bool) -> int:
	var failures := 0
	scene.dungeon.restart()
	scene._react()
	var battle := scene.dungeon.battle
	var arena: Pilot.BattleRoom = scene.world.battle_rooms[index]
	var center := World.solid(scene.world.sheet.fittings[index].center)
	for slot in range(battle.fighters.size(),players):
		scene._join(slot,0 if compare else -1)
	if compare:
		scene.ticks = 0
		battle.rng.seed = scene.floor_seed
	scene.pilots.clear()
	for hero in battle.fighters:
		hero.def = hero.def.duplicate()
		hero.def.max_hp = 100000
		hero.hp = hero.def.max_hp
		var offset := Vector3.RIGHT.rotated(Vector3.UP,hero.slot*PI*.5)*.64 if players>1 and not compare else Vector3.ZERO
		hero.relocate(center+offset,0)
		scene.actors[hero.slot].snap()
		scene.pilots.append(Driver.new() if enemies==0 else Pilot.new())
		if items:
			for rule in Preview.MALL_ITEMS:
				if battle.triggers.held(hero.slot,rule.id)!=null:
					continue # Restart resets counters but keeps the loadout.
				var forced = rule.duplicate()
				forced.chance = 1.0
				battle.triggers.hold(hero.slot,forced)
	if enemies==0:
		arena.phase = arena.Phase.CLEARED
	else:
		scene.dungeon.current = arena
		arena.open_fight(battle)
		var pool: Array = ROOM_FOES if items or compare else arena.waves[0]
		for j in enemies:
			var def: Pilot.BattleRoom.FoeDef = pool[j%pool.size()].duplicate()
			def.max_hp = 100000
			var at := arena._foe_spot(battle,def.radius)
			if compare:
				if j==spawns.size():
					spawns.append(at)
				elif not at.is_equal_approx(spawns[j]):
					printerr("Mismatched spawn ",j,": ",at," vs ",spawns[j])
					failures += 1
			battle.add_foe(def,at)
	if compare:
		# Spawn with all players at center so _foe_spot sees the same nearest distance.
		for hero in battle.fighters:
			var radius := 0.0 if players==1 else .64
			hero.relocate(center+Vector3.RIGHT.rotated(Vector3.UP,hero.slot*TAU/players)*radius,0)
			scene.actors[hero.slot].snap()
	scene.camera.fighting = enemies>0
	scene.camera.mix = float(enemies>0)
	scene.camera.snap()
	return failures
