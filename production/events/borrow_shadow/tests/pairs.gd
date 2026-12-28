extends SceneTree
const Kit = preload("../../../whitebox_room/tests/kit.gd")
const Room = preload("../encounter.gd")
const Route = preload("route.gd")
var kit := Kit.new(self)


func _initialize() -> void:
	await process_frame
	for n in [2,3,4]:
		for index in 6:
			var w := Room.new()
			root.add_child(w)
			var order := range(n)
			order.push_back(order.pop_front())
			w.pair_up(order)
			w.setup(index)
			for j in n:
				var f := Room.Fighter.new()
				f.setup(j,Kit.BODY,Kit.WeaponInstance.new(Kit.BAGUETTE))
				w.add_fighter(f,Room.point(Vector2(1+j,1)))
			await physics_frame
			_paths(w,n,index)
			_race(w,n,index)
			w.queue_free()
			await process_frame
	kit.finish("Mirror pairs")


func _paths(w: Room, n: int, index: int) -> void:
	var cells := {}
	var count := 0
	var label := "%dP layout %d" % [n,index]
	for side in 2:
		var distance := 0
		for slot in w.teams[side]:
			count += 1
			var path := Route.find_path(w,".",w.starts[slot],w.goals[side])
			kit.expect(path.size() >= 14,label+" detour")
			kit.expect(Route.find_path(w,".X",w.starts[slot],w.goals[side]).size() < path.size(),label+" both surfaces")
			kit.expect(not distance or distance == path.size(),label+" even contest")
			distance = path.size()
			path.pop_back()
			kit.expect(path.all(func(cell): return not cells.has(cell)),label+" distinct lanes")
			for cell in path:
				cells[cell] = true
	kit.expect(count == n and w.teams.size() == 2 and not w.teams[1].is_empty(),label+" two teams")


func _race(w: Room, n: int, index: int) -> void:
	var label := "%dP layout %d: " % [n,index]
	var last := w.fighters[index%n]
	var edge := Room.point(Vector2(w.extent.x-0.6,0))
	for f in w.fighters:
		f.relocate(Room.point(w.socket()),0)
	last.relocate(edge,0)
	for tick in 120:
		w.step([])
	kit.expect(w.phase == Room.WAIT and last.global_position.is_equal_approx(edge),label+"no pull from edge")
	if w.phase != Room.WAIT:
		return
	for f in w.fighters:
		f.relocate(Room.point(w.socket()+Vector2.from_angle(TAU*f.slot/n)*1.1),0)
	for tick in 89:
		w.step([])
	kit.expect(w.phase == Room.WAIT,label+"not before 1.5 seconds")
	var leaving := w.fighters[(index+1)%n]
	var back := leaving.global_position
	leaving.relocate(Room.point(w.socket()+Vector2(1.6,0)),0)
	w.step([])
	kit.expect(w.phase == Room.WAIT,label+"step off at the last tick")
	leaving.relocate(back,0)
	for tick in 89:
		w.step([])
	kit.expect(w.phase == Room.WAIT,label+"re-entry needs the full hold")
	w.step([])
	kit.expect(w.phase == Room.OPEN and w.age == 0 and w.events.filter(func(e): return e.kind == &"engage").size() == 1,label+"one start on tick 90")
	if w.phase != Room.OPEN:
		return
	for tick in Room.OPEN_TICKS:
		w.step([])
	kit.expect(w.phase == Room.PLAY and w.age == 0,label+"opening duration unchanged")
	var a: int = w.teams[0][0]
	var b: int = w.teams[1][0]
	var left := Room.point(w.tile(w.goals[0]))
	var right := Room.point(w.tile(w.goals[1]))
	w.fighters[b].relocate(left,0)
	w.step([])
	kit.expect(w.winners == [-1,-1],"wrong color rejected")
	w.fighters[b].relocate(Room.point(w.tile(w.starts[b])),0)
	for slot in w.teams[0]:
		w.fighters[slot].relocate(left,0)
	if index != 5:
		w.step([])
		kit.expect(w.phase == Room.PLAY and w.winners == [a,-1],"first winner; tie follows draw")
		w.fighters[a].relocate(Room.point(w.tile(w.starts[a])),0)
		for tick in 121:
			w.step([])
		kit.expect(w.phase == Room.PLAY and w.winners == [a,-1],"no timeout or steal")
	w.fighters[b].relocate(right,0)
	w.step([])
	kit.expect(w.phase == Room.FOLD and w.winners == [a,b],"both required")
	if index == 5:
		kit.expect(w.events.filter(func(e): return e.kind == &"marked").size() == 2,"both marked in one step")
		kit.expect(w.events.filter(func(e): return e.kind == &"reached").size() == 1,"one return")
	var held := []
	for slot in n:
		var cmd := kit.frame()
		cmd.interact_held = true
		held.append(cmd)
	for tick in Room.FOLD_TICKS:
		w.step(held)
	kit.expect(w.phase == Room.RISE and w.events.filter(func(e): return e.kind == &"breach").size() == 1,"one breach")
	for tick in Room.FLIGHT:
		w.step(held)
	for side in 2:
		w.fighters[w.winners[side]].relocate(Room.point(w.lands[1-side]+Vector2(0,1.17)),0)
	w.step([])
	w.step(held)
	kit.expect(w.taken_at == [-1,-1],"no cross-claim on shore")
	for side in 2:
		w.fighters[w.winners[side]].relocate(Room.point(w.lands[side]+Vector2(0,1.17)),0)
	w.step(held)
	kit.expect(w.phase == Room.READY and w.taken_at == [-1,-1],"held input blocked")
	w.step([])
	if index == 5:
		w.step(held)
		kit.expect(w.phase == Room.TAKEN and w.taken_at[0] == w.taken_at[1],"simultaneous opening")
		kit.expect(w.events.filter(func(e): return e.kind == &"claimed").size() == 2,"two receipts in one step")
	else:
		held[b].interact_held = false
		w.step(held)
		kit.expect(w.phase == Room.READY and w.taken_at[0] >= 0 and w.taken_at[1] < 0,"one taken")
		w.step([])
		held[b].interact_held = true
		w.step(held)
		kit.expect(w.phase == Room.TAKEN and w.events.filter(func(e): return e.kind == &"claimed" and e.slot == b).size() == 1,"other taken")
	w.step([])
	w.step(held)
	kit.expect(not w.events.any(func(e): return e.kind == &"claimed"),"single claim each")
