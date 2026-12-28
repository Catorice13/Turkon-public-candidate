extends SceneTree

const Kit = preload("../../../whitebox_room/tests/kit.gd")
const Room = preload("../encounter.gd")
var kit := Kit.new(self)


func _initialize() -> void:
	await process_frame
	_order()
	await _timing()
	await _party()
	await _numbers()
	await _paths()
	kit.expect(kit.checks == 37,"coverage")
	kit.finish("Morning scale")


func _open(index: int, crew := 1) -> Room:
	var w := Room.new()
	root.add_child(w)
	w.setup(index)
	for slot in crew:
		var f := Room.Fighter.new()
		f.setup(slot,Kit.BODY,Kit.WeaponInstance.new(Kit.BAGUETTE))
		w.add_fighter(f,Room.point(w.layout.spawn(slot)))
	return w


func _order() -> void:
	var valid := true
	for s in 60:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var last := -1
		for cycle in 4:
			var bag := Room.Layout.draw(rng,last)
			valid = valid and bag.size() == 6 and (bag[0] == 0 if cycle == 0 else bag[0] != last)
			for n in 6:
				valid = valid and bag.count(n) == 1
			last = bag.back()
	kit.expect(valid,"first visit, cycles and boundary")


func _timing() -> void:
	var w := _open(0)
	await physics_frame
	var f := w.fighters[0]
	for t in 255:
		w.step([])
	kit.expect(w.locked == 0 and w.past.is_empty(),"idle")
	f.relocate(Room.point(w.layout.pads[0]),0)
	for t in 40:
		w.step([])
	f.relocate(Room.point(w.layout.pads[1]),0)
	for t in 80:
		w.step([])
	kit.expect(w.past.is_empty() and w.locked == 0,"no early contact")
	w.step([])
	kit.expect(w.past[0].is_equal_approx(Room.point(w.layout.pads[0])),"exact playback")
	for t in 28:
		w.step([])
	kit.expect(w.locked == 0,"no early completion")
	f.relocate(Room.point(w.layout.spawn(0)),0)
	w.step([])
	kit.expect(w.hold[0] == 0 and w.locked == 0,"interrupted")
	f.state = Room.Fighter.State.DOWN
	w.step([])
	kit.expect(w.past.is_empty(),"inactive slot removed")
	w.queue_free()


func _party() -> void:
	var w := _open(5,4)
	await physics_frame
	for i in 4:
		w.fighters[i].relocate(Room.point(w.layout.pads[i]),0)
	for t in 30:
		w.step([])
	kit.expect(w.locked == 3 and w.solved(),"simultaneous finish")
	var held := kit.frame()
	held.interact_held = true
	for f in w.fighters:
		f.relocate(Room.point(w.layout.landing),0)
	for t in 170:
		w.step([held,held,held,held])
	kit.expect(w.claimant == -1,"fresh input required")
	w.step([])
	w.step([held,held,held,held])
	kit.expect(w.claimant == 0 and w.events.filter(func(e): return e.kind == &"claimed").size() == 1,"one owner")
	w.step([])
	w.step([held,held,held,held])
	kit.expect(not w.events.any(func(e): return e.kind == &"claimed"),"one receipt")
	w.queue_free()


func _numbers() -> void:
	for count in range(1,5):
		var valid := true
		for j in 6:
			var sample := _open(j,count)
			valid = valid and sample.layout.pads.size() == (2 if count == 1 else 4)
			sample.free()
		kit.expect(valid,"plate count across six sets: %d" % count)
	for count in range(2,5):
		var w := _open(0,count)
		await physics_frame
		if w.layout.pads.size() != 4:
			w.queue_free()
			continue
		for i in count-1:
			w.fighters[i].relocate(Room.point(w.layout.pads[i]),0)
		for t in 170:
			w.step([])
		kit.expect(w.locked == 0,"no unattended seat: %d" % count)
		w.fighters[-1].relocate(Room.point(w.layout.pads[0]),0)
		for t in 31:
			w.step([])
		kit.expect(w.locked == 0,"no double count on one plate: %d" % count)
		w.fighters[-1].relocate(Room.point(w.layout.pads[count-1]),0)
		for t in 30:
			w.step([])
		if count < 4:
			for i in 2:
				w.fighters[i].relocate(Room.point(w.layout.pads[2+i]),0)
			if count == 3:
				w.fighters[2].relocate(Room.point(w.layout.pads[0]),0)
			for t in 30:
				w.step([])
		kit.expect(w.solved(),"all owners present: %d" % count)
		if count == 2:
			var guest := Room.Fighter.new()
			guest.setup(2,Kit.BODY,Kit.WeaponInstance.new(Kit.BAGUETTE))
			w.add_fighter(guest,Room.point(w.layout.spawn(2)))
			w.step([])
			kit.expect(w.age == 1 and w.locked == 3,"late join cannot roll back a delivery")
		w.queue_free()


func _paths() -> void:
	for j in 6:
		var w := _open(j)
		await physics_frame
		var f := w.fighters[0]
		for pair in w.layout.pads.size()/2:
			var start := w.layout.pads[2*pair]
			var end := w.layout.pads[2*pair+1]
			f.relocate(Room.point(start),0)
			for t in 64:
				w.step([])
			var elapsed := 0
			for target: Vector2 in _route(j,end):
				for t in 90:
					var delta := Room.point(target)-f.global_position
					if delta.length() < 0.18:
						break
					var act := kit.frame(delta.normalized())
					act.dodge = t == 0 and delta.length() > 2.7
					w.step([act])
					elapsed += 1
			for t in 110:
				w.step([])
			kit.expect(elapsed <= 90 and w.locked & (1 << pair) != 0,"route %d.%d (%d)" % [j,pair,elapsed])
		kit.expect(w.solved() and w.foes.is_empty() and w.fighters.size() == 1,"solo %d" % j)
		w.queue_free()
		await process_frame


func _route(index: int, end: Vector2) -> Array:
	match index:
		1: return [Vector2(-1.55,1.18),end]
		2: return [Vector2(-1.72,-0.74),Vector2(1.72,-0.74),end]
	return [end]
