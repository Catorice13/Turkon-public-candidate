extends "serving.gd"
const Hall = Preview.Hall
const View = Preview.MallView
const AISLES := [
	Vector2(4.5,0),Vector2(5.5,-.13),Vector2(2.6,-2.11),
	Vector2(3.66,0),Vector2(4.15,-1.6),Vector2(3.66,0)
]


func _initialize() -> void:
	await _start_preview()
	var tested := {}
	for v in range(Hall.WINDOW,Hall.CINEMA+1):
		var index := scene.find_room(v)
		kit.expect(index>=0,"found "+Hall.NAMES[v-Hall.WINDOW])
		if index<0:
			continue
		fit = scene.world.sheet.fittings[index]
		await _arrivals(index)
		var end: Vector2 = AISLES[v-Hall.WINDOW]
		var start := -end if v==Hall.TEA else Vector2(-end.x,end.y)
		await _probe(start,end)
		for p in fit.props:
			if p is Fragile:
				tested[p.def.look] = true
				for part in p.count:
					await _strike(p,part)
			elif p.def.look!=&"auditorium":
				var loc := (p.at-fit.center).rotated(fit.axis)
				var axis := Vector2.DOWN.rotated(fit.axis-p.turn)
				var half := p.def.size.z*.5
				for side: float in [-1,1]:
					await _probe(loc+axis*(half+1.17)*side,loc,1.17)
		if v==Hall.CINEMA:
			for k in [0,3,7,11,14]:
				var a := Hall.angle(k)+Hall.ARC/Hall.SLICES
				var d := Hall.RADIUS*cos(Hall.ARC/Hall.SLICES)
				await _probe(Hall.HUB+Vector2.DOWN.rotated(-a)*(d+1.17),Hall.HUB,1.17)
	for kind in [&"parcel",&"promotion",&"cafe"]:
		kit.expect(tested.has(kind),"broke "+String(kind))
	_movement(scene.scenery)
	scene.queue_free()
	await process_frame
	await process_frame
	kit.finish("dining and atrium")


func _movement(view: View) -> void:
	kit.expect(view.dishes.size()==23 and view.reels.size()==2,"one train and two reels")
	var closed := true
	for k in 128:
		var t := k*View.LOOP/128
		closed = closed and View._runner(t).origin.distance_to(View._runner(t+View.LOOP).origin)<.001
		closed = closed and View._runner(t).origin.distance_to(View._runner(t+.01).origin)<.011
	kit.expect(closed,"unbroken plate path through both bends")
	view.ground.clock = 0
	view.present(scene.dungeon,0)
	var dish := view.dishes[0].position
	var reel := view.reels[0].transform
	var craft := view.zeppelin.position
	view.ground.clock = .5
	view.present(scene.dungeon,.5)
	kit.expect(absf(dish.distance_to(view.dishes[0].position)-.265)<.001,"conveyor pace")
	kit.expect(reel.origin.is_equal_approx(view.reels[0].position) and not reel.basis.is_equal_approx(view.reels[0].basis),
		"film runs on fixed axle")
	kit.expect(craft.distance_to(view.zeppelin.position)>.1,"screen motion")
