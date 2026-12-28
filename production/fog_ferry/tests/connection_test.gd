extends SceneTree
const Kit = preload("../../dungeon_floor/tests/kit.gd")
const Transfer = preload("../../dungeon_floor/transfer.gd")
const Space = preload("space_test.gd")
var kit := Kit.new(self)

func _initialize() -> void:
	await physics_frame
	for mall_first in [false,true]:
		await _run(mall_first)
	kit.finish("Secret passage")

func _tick(s: Transfer, held: bool) -> Array:
	await physics_frame
	var inputs := []
	for f in s.battle.fighters:
		var frame := kit.frame()
		frame.interact_held = held and f.slot==0
		inputs.append(frame)
	s.step(inputs)
	return s.battle.events.map(func(e): return e.kind)

func _run(mall_first: bool) -> void:
	var s := Transfer.new()
	root.add_child(s)
	var w := Space.make_world(s,78 if mall_first else 33,mall_first)
	s.plot_themes.assign([&"mall",&"morning"] if mall_first else [&"morning",&"mall"])
	for i in 4:
		var f := Kit.Fighter.new()
		f.setup(i,Kit.BODY,Kit.WeaponInstance.new(Kit.BAGUETTE))
		s.battle.add_fighter(f,Vector3.ZERO)
	s.enter(w)
	for arena in s.rooms:
		arena.phase=Kit.Session.BattleRoom.Phase.CLEARED
	var link := w.plan.secret()
	var host := s.battle.fighters[0]
	var weapon := host.weapon
	s.place_party(link.a)
	kit.expect(&"passage_closed" in await _tick(s,true),"first plot: generic refusal")
	kit.expect(not s.battle.open_path(host.position,-Kit.World.solid(link.door(link.a)[1]),4.),"first door is physically sealed")
	for k in 33:
		await _tick(s,true)
	kit.expect(not w.secret_open and link.index not in s.known_links(),"no reveal or interaction from first plot")
	s.place_party(link.a,true)
	kit.expect(s.room_of(host)==link.a and s.stop_of(host)<0,"no spawn inside a locked return room")
	s.departure=link.a
	kit.expect(not s.finish_passage(true) and not w.secret_open,"reject departure from wrong side")
	s.place_party(link.b)
	await _tick(s,false)
	kit.expect(&"passage_closed" not in await _tick(s,true),"no refusal at the home terminal")
	kit.expect(s.battle.open_path(host.position,-Kit.World.solid(link.door(link.b)[1]),4.),"home terminal already open")
	for k in 34:
		await _tick(s,true)
	kit.expect(not w.secret_open and s.departure<0 and link.index not in s.known_links(),"no leak from entrance")
	kit.expect(s.by_lift()!=mall_first and s.at_mall(link.b)==s.by_lift(),"route follows plot two")
	s.place_party(link.b,true)
	kit.expect(&"passage_talk" not in await _tick(s,true),"no hold-through confirmation")
	var friend := s.battle.fighters[3]
	friend.safe=0
	friend.hurt(9999.,Vector3.FORWARD,0.,0.,{})
	await _tick(s,false)
	kit.expect(&"passage_talk" not in await _tick(s,true) and host.rescue_target==friend,"rescue takes priority")
	for room: int in [link.b,link.a]:
		var door := link.door(room)
		friend.relocate(Kit.World.solid(door[0]+door[1]*3.8),0)
		kit.expect(s.battle.open_path(Kit.World.solid(door[0]+door[1]),-Kit.World.solid(door[1]),2.),"door is walkable")
		await _tick(s,false)
		kit.expect(&"passage_talk" in await _tick(s,true),"can talk at either end")
		s.finish_passage(false)
		kit.expect(s.stop_of(host)==room and not s.finish_passage(true),"cancel does not travel")
		kit.expect(w.secret_open==(room==link.a),"cancel preserves arrival lock")
		await _tick(s,false)
		await _tick(s,true)
		kit.expect(s.finish_passage(true) and not s.finish_passage(true),"exactly one arrival")
		kit.expect(w.secret_open and link.index in s.known_links(),"arrival unlocks route")
		kit.expect(s.battle.fighters.all(func(f): return s.stop_of(f)==link.other(room)) and host.weapon==weapon,"whole party and original loadout")
		kit.expect(not friend.alive(),"transport does not revive")
		s.release_inputs()
		kit.expect(&"passage_talk" not in await _tick(s,true),"release to reboard")
	s.restart()
	kit.expect(not w.secret_open and link.index not in s.known_links() and w._plugs[0].collision_layer!=0 and w._plugs[1].collision_layer==0,"wipe restores asymmetric entrances")
	s.leave()
	kit.expect(not s.finish_passage(true),"late arrival ignored")
	w.free()
	s.enter(Space.make_world(s,57,mall_first))
	kit.expect(not s.world.secret_open and s.departure<0 and s.seen_links.is_empty(),"another floor has its own lock")
	s.free()
