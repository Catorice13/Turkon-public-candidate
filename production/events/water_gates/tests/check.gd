extends SceneTree
const Kit = preload("../../../whitebox_room/tests/kit.gd")
const W = preload("../encounter.gd")
var kit := Kit.new(self)


func make(index: int) -> W:
	var w := W.new()
	root.add_child(w)
	w.setup(index)
	var f := W.Fighter.new()
	f.setup(0,Kit.BODY,Kit.WeaponInstance.new(Kit.CORN))
	w.add_fighter(f,W.point(w.start))
	return w


func _initialize() -> void:
	await process_frame
	for index in 3:
		var w := make(index)
		await physics_frame
		var f := w.fighters[0]
		var weapon := f.weapon
		for p in [Vector2.INF,Vector2(NAN,0),Vector2(18,0),Vector2(-12,0),Vector2(0,10)]:
			kit.expect(not w.cast(0,p),"off-stage denied")
		kit.expect(not w.cast(2,w.start),"unknown seal")
		kit.expect(w.cast(0,w.start),"cast underfoot")
		kit.expect(not w.cast(1,w.start+Vector2(0.25,0)),"no overlap")
		var to := w.banks[-1].get_center()+Vector2(0.24,0.65)
		kit.expect(w.cast(1,to),"free opposite bank")
		kit.expect(not w.cast(1,Vector2(-20,0)) and w.doors[1] == to,"failed shot keeps last door")
		w.step([])
		kit.expect(w.flat(f.global_position).distance_to(to) < 0.02,"underfoot passage")
		for i in 100:
			w.step([])
		kit.expect(w.flat(f.global_position).distance_to(to) < 0.02,"no ping-pong")
		kit.expect(w.cast(1,to),"recast beneath occupant")
		w.step([])
		kit.expect(W.flat(f.global_position).distance_to(w.start)<0.02,"reverse passage")
		w.cast(0,w.start)
		w.step([])
		w.close_pair()
		kit.expect(not w.cast(0,w.banks[0].position+Vector2.ONE*0.6),"no overhanging mouth")
		kit.expect(not w.cast(1,w.fixtures[0]),"no cast inside prop")
		var inside := true
		for i in 1200:
			var input := kit.frame()
			input.move = W.point(Vector2.from_angle((i/72)*2.4))
			input.dodge = i%43 == 0
			input.attack = true
			input.skill = true
			w.step([input])
			inside = inside and w.bank(W.flat(f.global_position),0.26) == w.banks.size()-1
		kit.expect(inside and w.phase == W.ACTIVE,"dash and idling cannot escape or win")
		kit.expect(weapon == f.weapon and w.shots.is_empty() and weapon.actions_committed == 0,"no real attack")
		w.dismiss()
		kit.expect(not w.cast(0,w.start) and not w.paired(),"gun unavailable on teardown")
		w.queue_free()
	await _carry()
	await _optics()
	await _oven()
	kit.finish("Water gates")


func _carry() -> void:
	var w := make(W.FIRE)
	await physics_frame
	var f := w.fighters[0]
	for i in 90:
		w.step([kit.frame(W.point(Vector2.UP))])
	kit.expect(w.fire,"carry fire from a lit lamp")
	w.cast(0,Vector2(-5.0,2.89))
	w.step([])
	kit.expect(w.fire,"cast beside source")
	for i in 63:
		w.step([kit.frame(W.point(Vector2.DOWN))])
	w.cast(0,Vector2(-4.923,2.806))
	w.step([])
	kit.expect(not w.fire and w.events.any(func(e): return e.kind==&"hiss"),"recasting away from fire extinguishes it")
	w.cast(0,W.flat(f.global_position))
	w.cast(1,Vector2(0.1,2.37),Vector2.RIGHT)
	var dash := kit.frame(W.point(Vector2.UP))
	dash.dodge = true
	w.step([dash])
	kit.expect(w.bank(W.flat(f.global_position))==2 and W.flat(f.dodge_dir).x>0.99,"exit turns active dash")
	kit.expect(not w.lit[2],"cold traversal does not light a lamp")
	w.queue_free()


func _optics() -> void:
	var w := make(W.SUN)
	await physics_frame
	w.cast(0,Vector2(2.5,-2.63))
	w.cast(1,Vector2(-4,3.55),Vector2(7.29,-1.36))
	for i in 41:
		w.step([])
	kit.expect(w.phase==W.ACTIVE and w.steady==41,"no partial exposure reward")
	w.cast(1,Vector2(-4,3.55),Vector2.UP)
	w.step([])
	kit.expect(w.steady==0 and w.lit.count(true)==1,"broken light resets")
	w.cast(1,Vector2(-4,3.55),Vector2(7.29,-1.36))
	var hold := kit.frame()
	hold.interact_held = true
	for i in 130:
		w.step([hold])
	kit.expect(w.phase==W.REVEAL and not w.paired() and not w.cast(0,w.start),"sealed gun, held key cannot claim")
	w.step([])
	w.step([hold])
	kit.expect(w.phase==W.CLAIMED,"new interact edge claims")
	w.queue_free()


func _oven() -> void:
	var w := make(W.CAKE)
	await physics_frame
	w.cast(0,Vector2(-5.35,1))
	w.cast(1,Vector2(0,-2.62),Vector2.RIGHT)
	var once := false
	for i in 450:
		w.step([])
		once = once or w.lit[0]
		if w.laps>0:
			break
	kit.expect(once and w.laps==1 and not w.lit.has(true),"miss clears first gong")
	kit.expect(w.paired() and w.phase==W.ACTIVE,"miss keeps player setup")
	for i in 72:
		w.step([])
	kit.expect(w.flight>0 and w.cake.y>W.OVEN.y,"fresh cake from oven")
	w.queue_free()
