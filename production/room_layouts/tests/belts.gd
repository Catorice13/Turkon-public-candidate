extends SceneTree
const Preview = preload("../preview.gd")
const Kit = preload("../../whitebox_room/tests/kit.gd")
var kit := Kit.new(self)


class Driver:
	extends "../../whitebox_room/pilot.gd"
	var command := InputFrame.new()
	func drive(_session: Session,_fighter: Fighter,_t: int) -> InputFrame:
		return command


func _initialize() -> void:
	await process_frame
	var scene: Preview = load("res://../production/room_layouts/preview.tscn").instantiate()
	scene.live = false
	scene.crossing.least_seconds = 0
	root.add_child(scene)
	scene.set_physics_process(false)
	while scene.crossing.busy or not scene.curtain.opened():
		await process_frame
	var session := scene.dungeon
	var fighter := session.battle.fighters[0]
	var driver := Driver.new()
	scene.pilots.assign([driver])
	for v in 3:
		var f := scene.world.sheet.fittings[scene.find_room(v)]
		var p: Preview.Blueprint.Prop = f.props.filter(func(q): return q.def.look == &"belt")[0]
		var group: Array = scene.world.parts[p]
		for side: int in [0,1]:
			session.restart()
			scene._react()
			for room in session.rooms:
				room.phase = room.Phase.CLEARED
			var piece = group[0 if side == 0 else -1]
			var aim := Vector3.BACK.rotated(Vector3.UP,p.turn)
			var end := Vector3.RIGHT.rotated(Vector3.UP,p.turn)*(.59 if side == 1 else -.59)
			var point: Vector3 = piece.center+end
			fighter.relocate(point-aim*1.5,0)
			fighter.facing = aim
			scene.actors[0].snap()
			scene.camera.snap()
			for t in 80:
				await physics_frame
				driver.command = kit.frame(Vector3.ZERO,aim)
				driver.command.attack = t == 10
				scene.advance()
			var item = scene.scenery._breaks._pieces[piece]
			kit.expect(piece.broken_at >= 0 and piece.shape.disabled and item.released and item.pieces.size() >= 3,
				"belt %s end %d releases the struck section" % ["ABC"[v],side])
			kit.expect(group[side-1].broken_at < 0,"far section stays intact")
	scene.queue_free()
	await process_frame
	await process_frame
	kit.finish("queue stanchions")
