extends SceneTree
const Stage = preload("../room.gd")
const Kit = preload("../../../whitebox_room/tests/kit.gd")
var kit := Kit.new(self)


func _key(stage: Stage, key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	stage._unhandled_input(event)


func _initialize() -> void:
	await process_frame
	var scene := Stage.new()
	root.add_child(scene)
	scene.set_physics_process(false)
	await physics_frame
	_key(scene,KEY_F2)
	_key(scene,KEY_F2)
	for id in 2:
		scene.devices.join(Stage.Devices.Source.PAD,id+101)
	var w := scene.world
	kit.expect(w.fighters.size() == 4,"four seats")
	_key(scene,KEY_N)
	scene._physics_process(Stage.Room.DT)
	kit.expect(scene.world == w,"no accidental advance")
	kit.expect(scene.find_children("*","Control",true,false).is_empty(),"unassisted")
	for t in 320:
		var frames := []
		for f in w.fighters:
			var dest := w.layout.pads[f.slot]
			var way := Stage.Room.point(dest)-f.global_position
			var wait := f.slot%2 and t < 110
			frames.append(kit.frame(way.normalized() if not wait and way.length() > 0.15 else Vector3.ZERO))
		scene.advance(frames)
		if t == 226:
			kit.expect(w.past.has(0) and w.past.has(2) and not w.past.has(1),"separate records")
		if t%2 == 0:
			await physics_frame
	kit.expect(w.solved(),"team complete")
	for i in 144:
		var input := kit.frame()
		var delta := Stage.Room.point(w.layout.landing)-w.fighters[1].global_position
		if delta.length() > 1.1:
			input.move = delta.normalized()
		input.interact_held = i%12 == 6
		scene.advance([kit.frame(),input])
		if i%2 == 0:
			await physics_frame
	kit.expect(w.claimant == 1,"second seat")
	_key(scene,KEY_N)
	scene._physics_process(Stage.Room.DT)
	var second := scene.world.layout.index
	kit.expect(second != 0 and scene.world.fighters.size() == 4,"new round")
	await physics_frame
	_key(scene,KEY_R)
	scene._physics_process(Stage.Room.DT)
	kit.expect(scene.world.layout.index == second and scene.world.fighters.size() == 4 and scene.world.past.is_empty(),"restart")
	if scene.live:
		kit.expect(scene.actors.size() == 4 and scene.prints.size() == 4 and scene.weather.wet.size() == 2 and scene.balance.pans.size() == 4,"view cleanup")
	for i in 15:
		scene.advance([])
		await physics_frame
	scene.queue_free()
	await process_frame
	kit.finish("Morning scale: party")
