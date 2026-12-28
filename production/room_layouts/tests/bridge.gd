extends SceneTree
## Real battle bodies and inputs. No changes to enemy definitions or shared movement.
const Preview = preload("../preview.gd")
const Tea = preload("../tea.gd")
const Kit = preload("../../whitebox_room/tests/kit.gd")
const World = preload("res://floors/floor_world.gd")
const Pilot = preload("../../dungeon_floor/pilot.gd")
var kit := Kit.new(self)
var scene: Preview
var fit: Tea
var frame: Transform3D
var battle: Kit.Battle


func _initialize() -> void:
	await process_frame
	scene = load("res://../production/room_layouts/preview.tscn").instantiate()
	scene.live = false
	scene.crossing.least_seconds = 0
	root.add_child(scene)
	scene.set_physics_process(false)
	while scene.crossing.busy or not scene.curtain.opened():
		await process_frame
	await physics_frame
	var index := scene.find_room(3)
	battle = scene.dungeon.battle
	if index < 0 or battle.fighters.size()!=4:
		printerr("Expected morning seed=78 or 7, crew=4")
		quit(1)
		return
	fit = scene.world.sheet.fittings[index]
	frame = Transform3D(Basis(Vector3.UP,fit.axis),World.solid(fit.center))
	var arena: Kit.Session.BattleRoom = scene.world.battle_rooms[index]
	await check_doors(arena)
	await check_bridge(arena)
	scene.dungeon.restart()
	scene.queue_free()
	await process_frame
	await process_frame
	kit.finish("tea bridge")


func check_doors(arena: Kit.Session.BattleRoom) -> void:
	var nav := Pilot.Nav.new(scene.world)
	for door in arena.doors:
		var pos := door.at+door.inward*1.6
		var path := nav.path(Vector2(pos.x,pos.z),fit.center)
		kit.expect(not path.is_empty() and path[-1].distance_to(fit.center)<.5,"approach reaches bridge")
		for hero in battle.fighters:
			hero.relocate(door.at-door.inward,0)
		arena.open_fight(battle)
		await physics_frame
		var arrived := true
		for hero in battle.fighters:
			var at := hero.global_position
			arrived = arrived and dry(at) and arena.contains(at) and arena.spot_is_clear(at,hero.radius())
		kit.expect(arrived,"party gathered on dry ground")
		arena.restore()
	var valid := true
	for i in 100:
		var spawn := arena._foe_spot(battle,.55)
		valid = valid and dry(spawn) and arena.contains(spawn) and arena.spot_is_clear(spawn,.55)
	kit.expect(valid,"100 spawns on dry ground")


func check_bridge(arena: Kit.Session.BattleRoom) -> void:
	for side: float in [-1,1]:
		for end: float in [-1,1]:
			var at := frame*Vector3(side*Tea.LANDING,0,end*3.6)
			for hero in battle.fighters:
				hero.relocate(at+frame.basis.z*hero.slot*.76*end,0)
			var toward := -frame.basis.x*side
			var shot := battle._launch(Kit.Battle.ShotDef.new(),&"crew",at,toward)
			var dodged := false
			for t in 70:
				await physics_frame
				var move := kit.frame(toward)
				move.dodge = t==3
				battle.step([move,move,move,move])
				dodged = dodged or battle.fighters[0].dodging()
			var here := frame.affine_inverse()*battle.fighters[0].global_position
			kit.expect(dodged and absf(here.x*side-Tea.HALF_RIVER-battle.fighters[0].radius())<.06,
				"dodge stops at bank, x=%.2f" % here.x)
			kit.expect(shot.over and absf((frame.affine_inverse()*shot.at).x*side-Tea.HALF_RIVER-shot.def.radius)<.02,"rail stops flat shot")
		for hero in battle.fighters:
			hero.relocate(frame*Vector3(side*Tea.LANDING,0,(hero.slot-1.5)*.76),0)
		var move := kit.frame(-frame.basis.x*side)
		var crossed := battle._launch(Kit.Battle.ShotDef.new(),&"crew",frame*Vector3(side*Tea.LANDING,0,0),move.move)
		var on_path := true
		for t in 180:
			await physics_frame
			battle.step([move,move,move,move])
			for hero in battle.fighters:
				on_path = on_path and dry(hero.global_position)
		kit.expect(on_path and battle.fighters.all(func(h): return (frame.affine_inverse()*h.global_position).x*side < -Tea.HALF_RIVER),
			"four abreast, bank to bank")
		kit.expect((frame.affine_inverse()*crossed.at).x*side < -Tea.HALF_RIVER,"shot travels along bridge")
	var bun: Kit.FoeDef = arena.waves[0].filter(func(def): return def.id==Kit.BUN.id)[0]
	kit.expect(bun.behavior==Preview.Towpath and Kit.BUN.behavior==null,"room-local route, original definition unchanged")
	for offset: float in [0,-4.6,4.6]:
		battle.clear_foes()
		for hero in battle.fighters:
			hero.relocate(frame*Vector3(Tea.LANDING,0,offset+(hero.slot-1.5)*.76),0)
		var foe := battle.add_foe(bun,frame*Vector3(-Tea.LANDING,0,offset))
		var stayed_dry := true
		for t in 720:
			await physics_frame
			battle.step([])
			stayed_dry = stayed_dry and dry(foe.global_position)
			if (frame.affine_inverse()*foe.global_position).x>Tea.HALF_RIVER:
				break
		var finish := frame.affine_inverse()*foe.global_position
		kit.expect(stayed_dry and finish.x>Tea.HALF_RIVER,"melee pursuit from %.1f m: %s" % [offset,finish])


func dry(at: Vector3) -> bool:
	var p := (frame.affine_inverse()*at).abs()
	return p.x>=Tea.HALF_RIVER or p.z<=Tea.HALF_PATH
