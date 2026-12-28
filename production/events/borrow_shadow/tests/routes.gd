extends SceneTree
const Kit = preload("../../../whitebox_room/tests/kit.gd")
const Room = preload("../encounter.gd")
const Route = preload("route.gd")
var kit := Kit.new(self)


func _initialize() -> void:
	await process_frame
	for i in 6:
		var w := Room.new()
		root.add_child(w)
		w.setup(i)
		var f := Room.Fighter.new()
		f.setup(0,Kit.BODY,Kit.WeaponInstance.new(Kit.BAGUETTE))
		w.add_fighter(f,Room.point(Room.ENTRY))
		await physics_frame
		var path := Route.find_path(w)
		kit.expect(path.size() >= 15,"detour %d: %d" % [i,path.size()])
		kit.expect(Route.find_path(w,".X").size() < path.size(),"both surfaces matter %d" % i)
		kit.expect(not _straight_lane(w),"no edge shortcut")
		for t in 140:
			w.step([])
		kit.expect(w.phase == Room.WAIT,"no idle start")
		f.relocate(Room.point(w.cell(Room.START)),0)
		w.step([])
		kit.expect(w.phase == Room.OPEN,"solo engages immediately")
		for t in Room.OPEN_TICKS:
			w.step([])
		kit.expect(w.phase == Room.PLAY,"engaged")
		for t in 230:
			var rush := kit.frame(Room.PartyFrame.right())
			rush.dodge = t%42 == 0
			w.step([rush])
		kit.expect(w.phase == Room.PLAY and Room.flat(f.global_position).x < 5.1,"dash cannot bypass")
		var at := Room.flat(f.global_position)
		kit.expect(w.reflection().is_equal_approx(Vector2(at.x,-at.y)),"alignment")
		w.queue_free()
		await process_frame
	await _collect()
	kit.expect(kit.checks == 52,"coverage")
	kit.finish("Mirror quay")


func _collect() -> void:
	var w := Room.new()
	root.add_child(w)
	w.setup(0)
	var f := Room.Fighter.new()
	f.setup(0,Kit.BODY,Kit.WeaponInstance.new(Kit.BAGUETTE))
	w.add_fighter(f,Room.point(Room.LAND+Vector2(0,1.18)))
	w.phase = Room.RISE
	await physics_frame
	var use := kit.frame()
	use.interact_held = true
	for i in Room.FLIGHT-1:
		w.step([use])
	kit.expect(w.phase == Room.RISE,"cannot grab in air")
	for i in 10:
		w.step([use])
	kit.expect(w.phase == Room.READY,"held input does not collect on landing")
	w.step([])
	w.step([use])
	kit.expect(w.phase == Room.TAKEN and w.events.any(func(e): return e.kind == &"claimed"),"single receipt")
	w.step([])
	w.step([use])
	kit.expect(not w.events.any(func(e): return e.kind == &"claimed"),"no second receipt")
	w.queue_free()


func _straight_lane(w: Room) -> bool:
	for row: String in w.map:
		if row == ".".repeat(11):
			return true
	return false
