extends SceneTree
## Isolated sightline and braking take. Uses real input frames, a rooted target and no waves.
const Preview = preload("../preview.gd")
const Kit = preload("../../whitebox_room/tests/kit.gd")
const World = preload("res://floors/floor_world.gd")
var scene: Preview
var kit := Kit.new(self)
var driver := Driver.new()

class Driver:
	extends "../../whitebox_room/pilot.gd"
	var command := InputFrame.new()
	func drive(_session: Session,_fighter: Fighter,_t: int) -> InputFrame:
		return command


func _initialize() -> void:
	await process_frame
	scene = load("res://../production/room_layouts/preview.tscn").instantiate()
	scene.live = false
	scene.crossing.least_seconds = 0
	root.add_child(scene)
	scene.set_physics_process(false)
	while scene.crossing.busy or not scene.curtain.opened():
		await process_frame
	scene.hud.hide()
	scene.pilots.assign([driver])
	var session := scene.dungeon
	var hero := session.battle.fighters[0]
	for v in [1,2]:
		session.restart()
		scene._react()
		var index := scene.find_room(v)
		var layout: Preview.Layout = scene.world.sheet.fittings[index]
		var frame := Transform3D(Basis(Vector3.UP,layout.axis),World.solid(layout.center))
		var start := Vector3(-3.3,0,2.13) if v == 1 else Vector3(1.44,0,-.78)
		hero.relocate(frame*start,0)
		session.current = scene.world.battle_rooms[index]
		session.current.open_fight(session.battle)
		session.current._gap = 600
		scene.actors[0].snap()
		scene.camera.fighting = true
		scene.camera.mix = 1.0
		scene.camera.snap()
		var target: Node3D
		if v == 1:
			target = kit.target(session.battle,frame*Vector3(-3.25,0,-1.94),500)
		var coast := Vector3.ZERO
		for t in range(-24,360):
			await physics_frame
			if t == 0:
				print("START ",v," ",Engine.get_frames_drawn())
			var where := frame.affine_inverse()*hero.global_position
			if v == 1:
				var goal := start
				if t >= 72:
					goal = Vector3(.07,0,1.95)
				if t >= 210:
					goal = Vector3(.07,0,-1.42)
				if t >= 290:
					goal = Vector3(2.86,0,-1.42)
				driver.command = kit.frame(frame.basis*(goal-where)*5,hero.global_position.direction_to(target.global_position))
				driver.command.attack = t in [10,41,167,199,276]
				if t == 71:
					kit.expect(target.hp == 500,"wall protects stationary target")
				if t == 269:
					kit.expect(target.hp < 500,"clear angle hits target")
				if t == 359:
					kit.expect(where.z < -1 and where.x > 2.1,"passed through arch and behind wing")
			else:
				var motion := Vector3.ZERO
				if t >= 8 and t < 58:
					motion = Vector3(-.51,0,-1)
				elif t >= 58 and t < 128:
					motion = Vector3.LEFT
				elif t >= 180 and t < 264:
					motion = Vector3.RIGHT
				elif t >= 264 and t < 325:
					motion = Vector3(.4,0,1)
				driver.command = kit.frame(frame.basis*motion)
				if t == 128:
					coast = where
					kit.expect(session.battle.floor_speed(hero.global_position)>1,"release on ice")
				if t == 178:
					kit.expect(coast.x-where.x>.5,"coast %.2f m" % (coast.x-where.x))
			scene.advance()
	session.restart()
	scene._react()
	scene.queue_free()
	await process_frame
	await process_frame
	kit.finish("lane film")
