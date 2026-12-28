extends SceneTree
const Kit = preload("../../../whitebox_room/tests/kit.gd")
const W = preload("../tide.gd")
var kit := Kit.new(self)


func _initialize() -> void:
	await process_frame
	_routes()
	_relay()
	_far_checks()
	_team_checks()
	_last_hit()
	_repeat_input()
	_challenge_checks()
	for mode in 3:
		for n in range(1,5):
			var w := W.new()
			root.add_child(w)
			w.setup(mode,n)
			for i in n:
				var f := W.Fighter.new()
				f.setup(i,Kit.BODY,Kit.WeaponInstance.new(Kit.BAGUETTE))
				w.add_fighter(f,W.point(w.entry(i)))
			await physics_frame
			for i in 95:
				w.step([])
			kit.expect(w.phase==W.WAIT,"no unattended start")
			for f in w.fighters:
				f.global_position = W.point(w.pad)
			for i in 89:
				w.step([])
			kit.expect(w.phase==W.WAIT,"continuous gather")
			w.step([])
			kit.expect(w.phase==W.PLAY,"ready")
			if mode == W.SHADE:
				for i in 88:
					w.step([])
				kit.expect(w.bridge()==0.0,"bridge fully submerged")
				var immobile := true
				for f in w.fighters:
					var start := f.global_position
					var side := W.bank(f.slot)
					w.travel(f,W.point(Vector2(-side*4.0,0)))
					immobile = immobile and W.flat(f.global_position).x*side>0.9
					f.global_position = start
				kit.expect(immobile,"each seat stays on its own side")
				_light_checks(w)
				_dash_checks(w)
				for i in 3000:
					w.step([])
					if w.phase==W.MISSED or w.phase==W.REVEAL:
						break
				kit.expect(w.rounds.size()==6 and w.tier==0,"camping cannot earn a prize")
				kit.expect(w.bridge()==1.0,"bridge back before retry")
				for i in 144:
					w.step([])
				kit.expect(w.phase==W.WAIT and w.rounds.is_empty(),"failed round restores pad")
				_five_lights(w)
			elif mode==W.DUSK:
				var valid := true
				for pool in w.pools:
					for k in 48:
						var rim := pool+Vector2.from_angle(k*TAU/48)*(W.POND-0.001)
						for layer in 2:
							var exit := w.landing(rim,layer)
							valid = valid and w.pond(exit)==w.pond(rim)
							for wall in w.walls:
								if wall.plane==layer:
									valid = valid and not Rect2(wall.pos-wall.size*0.5,wall.size).grow(0.29).has_point(exit)
				kit.expect(valid,"pool rims clear target collisions")
				var tap := kit.frame()
				tap.interact_held = true
				w.step([tap])
				kit.expect(not w.below[0],"dry stone rejects dive")
				kit.expect(not w.can_use(w.fighters[0]),"no stray key over dry stone")
				w.step([])
				w.fighters[0].global_position = W.point(w.pools[0])
				kit.expect(w.can_use(w.fighters[0]),"pool offers interaction")
				w.step([tap])
				kit.expect(not w.can_use(w.fighters[0]),"no prompt while turning")
				for i in 40:
					w.step([tap])
				kit.expect(w.below[0] and w.below.count(true)==1,"one independent dive, no auto repeat")
				w.step([])
				w.step([tap])
				for i in 34:
					w.step([])
				kit.expect(not w.below[0],"return to same shore")
			else:
				_hunt_checks(w)
			kit.expect(w.shots.is_empty() and w.fighters[0].weapon.actions_committed==0,"no combat leakage")
			w.queue_free()
	kit.finish("Mirror tide")


func _challenge_checks() -> void:
	for mode in 3:
		var w := W.new()
		root.add_child(w)
		w.setup(mode,1,0,true)
		if mode==W.CATCH:
			kit.expect(not w.challenge,"hidden difficulty cannot leak into event")
		else:
			var f := W.Fighter.new()
			f.setup(0,Kit.BODY,Kit.WeaponInstance.new(Kit.BAGUETTE))
			w.add_fighter(f,W.point(w.pad))
			for i in 90: w.step([])
			var narrow := false
			var peak := 0
			for i in 390:
				w.step([])
				peak = maxi(peak,w.rays.size())
				for r in w.rays:
					narrow = narrow or r.gap<W.GAP
			kit.expect(narrow and peak>=(3 if mode==W.DUSK else 2),"challenge uses smaller gaps and overlapping sweeps")
		w.free()


func _relay() -> void:
	for n in range(1,5):
		var h := W.Chase.new(n,0)
		var timing := true
		var extended := true
		var groups := []
		for tick in 3600:
			if h.advance(): break
			if not h.open(): continue
			var base := h.window
			timing = timing and base==96-6*h.turn
			groups.append(1+h.decoys.size())
			for i in n:
				h.tap(i,100*h.turn+i)
				extended = extended and h.window==base+36*(i+1)
		kit.expect(groups==[1,1,2,2,2,2,3,3],"continuous double then triple swimmers %dP"%n)
		kit.expect(timing,"shorter base window independent of party size %dP"%n)
		kit.expect(extended,"every new player adds exactly 36 ticks %dP"%n)


func _far_checks() -> void:
	for side: int in [-1,1]:
		var h := W.Chase.new(2,0)
		var crew: Array[Vector2] = [Vector2(6*side,2),Vector2(5*side,-2)]
		for tick in 3200:
			h.advance(crew)
			if h.turn==6: break
			if h.open():
				h.tap(0,h.turn*2)
				h.tap(1,h.turn*2+1)
		var goal := h.target
		kit.expect(h.turn==6 and goal.x*side < -4,"seventh leg avoids the occupied shore")
		crew = [Vector2(-6*side,2),Vector2(-5*side,-2)]
		for tick in 400:
			if h.open(): break
			h.advance(crew)
		kit.expect(h.open() and h.pos==goal,"players moving mid-swim cannot redirect the exit")
		var base := h.window
		kit.expect(h.tap(0,31,2) and not h.available(2) and h.available(1) and not h.tap(0,31,1),
			"second empty lid dives independently; a strike cannot hit both")
		kit.expect(h.tap(1,32,1) and h.mistakes==2 and h.window==base and h.hands==0,
			"neither decoy adds time or consumes a seat")
		for tick in base-1: h.advance(crew)
		kit.expect(h.tap(0,33) and not h.tap(0,34) and h.window==base+36,"one last-tick save, no duplicate time")
		for tick in 36: h.advance(crew)
		kit.expect(h.open() and h.height()==1 and h.tap(1,35) and h.score==7,"last tick of extension still playable")
		for tick in 150:
			h.advance(crew)
			if h.turn==7: break
		kit.expect(h.turn==7 and h.target.x*side>4 and h.window==54,"last leg takes a fresh position sample and resets time")


func _team_checks() -> void:
	for n in range(2,5):
		var h := W.Chase.new(n,0)
		for tick in 300:
			if h.open(): break
			h.advance()
		kit.expect(h.tap(n-1,11) and h.score==0 and h.caught==-1,"first vote cannot stun")
		kit.expect(not h.tap(n-1,12) and h.hands==1<<(n-1),"same player cannot help twice")
		kit.expect(not h.tap(0,11),"one action cannot vote twice")
		for tick in 45: h.advance()
		var pending := true
		for slot in n-1:
			pending = pending and h.score==0 and h.caught==-1 and h.tap(slot,slot+21)
		kit.expect(pending and h.caught==h.clock and h.score==1,"last unique player stuns after a staggered arrival")
		kit.expect(not h.tap(0,31) and h.score==1,"closed after one point")
		for tick in 340:
			if h.turn==1 and h.open(): break
			h.advance()
		kit.expect(h.hands==0 and h.tap(0,40),"new appearance clears all seats")
		for tick in 500:
			if h.turn==2 and h.open(): break
			h.advance()
		kit.expect(h.turn==2 and h.score==1 and h.hands==0,"unfinished group loses the chance, no carry")
		kit.expect(h.tap(0,44,1) and not h.tap(0,44) and h.tap(0,45),"wrong lid costs an action, not a seat")
		kit.expect(not h.tap(n,98),"unregistered seat rejected")


func _last_hit() -> void:
	for n in range(1,5):
		var h := W.Chase.new(n,0)
		for tick in h.travel+W.Chase.RISE+h.window-1:
			h.advance()
		for i in n:
			h.tap(i,i)
		kit.expect(h.caught==h.clock and h.score==1 and not h.open(),"last legal tick still stuns once")
		for tick in 19+36: h.advance()
		kit.expect(h.turn==0 and h.height()==1.0,"late stun gets the full recoil before diving")
		for tick in W.Chase.FALL: h.advance()
		kit.expect(h.turn==1 and h.hands==0 and h.height()==0.0,"late dive finishes before the next leg")
		h.score = 6
		kit.expect(h.rank()==(2 if n==1 else 3),"six catches are top tier only for a team")
		h.mistakes = 2
		kit.expect(h.rank()==2,"two false lids take one point off six catches")


func _repeat_input() -> void:
	var w := W.new()
	root.add_child(w)
	w.setup(W.CATCH,2)
	for i in 2:
		var f := W.Fighter.new()
		f.setup(i,Kit.BODY,Kit.WeaponInstance.new(Kit.BAGUETTE))
		w.add_fighter(f,W.point(Vector2(W.bank(i)*0.55,0)))
	for tick in 240:
		if w.hunt.open(): break
		w.step([])
	for f in w.fighters:
		f.global_position = W.point(w.hunt.pos+Vector2(W.bank(f.slot)*1.6,0))
		f.facing = f.global_position.direction_to(W.point(w.hunt.pos))
	var first := kit.frame(Vector3.ZERO,W.point(Vector2.RIGHT))
	var second := kit.frame(Vector3.ZERO,W.point(Vector2.LEFT))
	first.attack = true
	second.attack = true
	for tick in 76: w.step([first])
	kit.expect(w.hunt.hands==1 and w.hunt.score==0 and w.fighters[0].weapon.actions_committed==1,
		"spamming real attacks cannot swing again or replace a missing player")
	for tick in 38: w.step([first,second])
	kit.expect(w.hunt.hands==3 and w.hunt.score==1 and w.fighters[1].weapon.actions_committed==1,
		"the other player's real swing finishes the stun")
	w.free()


func _five_lights(w: W) -> void:
	for n in [4,5,6]:
		w.rounds.clear()
		for k in 5:
			w.rounds.append(1 if k<n else 0)
		w.clean.fill(n==6)
		w.pairs.clear()
		w.age = w.wave_end
		w._sun()
		kit.expect((w.tier==3)==(n>=5),"tier three iff five lamps lit, even on split clears: %d/%dP"%[n,w.count])


func _routes() -> void:
	for k in 14:
		var hunt := W.Chase.new(1,k)
		var stops := {}
		var smooth := true
		var last := hunt.pos
		var groups := []
		var crossed := {}
		var previous := [Vector2.ZERO,Vector2.ZERO]
		var separated := true
		var change := 0
		for tick in 3200:
			if hunt.advance():
				break
			smooth = smooth and hunt.pos.distance_to(last)<0.32 and hunt.pos.abs().x<7 and hunt.pos.abs().y<4
			last = hunt.pos
			for i in hunt.decoys.size():
				var d := hunt.decoys[i]
				if not d.entering or hunt.clock>0:
					smooth = smooth and d.pos.distance_to(previous[i])<0.36
				smooth = smooth and d.pos.abs().x<7 and d.pos.abs().y<4
				if d.cross_at>0 and absf(hunt.clock-hunt.travel*d.cross_at)<=0.5:
					if d.pos.distance_to(hunt.pos)<0.23: crossed[2*hunt.turn+i] = true
				if hunt.open():
					separated = separated and d.pos==d.target and d.target in W.Chase.STALLS
					for other in i+1:
						separated = separated and d.pos.distance_to(hunt.at(other))>2.5
				previous[i] = d.pos
			if hunt.open() and hunt.caught<0:
				stops[hunt.target] = true
				groups.append(1+hunt.decoys.size())
				change += int(hunt.tap(0,hunt.turn))
		kit.expect(hunt.finale() and stops.size()>=6 and smooth and change==8 and hunt.rank()==3,"eight smooth chases on route %d"%k)
		kit.expect(groups==[1,1,2,2,2,2,3,3] and separated and crossed.size()==7,"seven staggered crossings and distinct exits on route %d"%k)


func _dash_checks(w: W) -> void:
	# Actual dodge input, first towards the gap in the bridge, then into a blue sweep.
	var starts := []
	var frames := []
	for f in w.fighters:
		starts.append(f.global_position)
		var dash := kit.frame(W.point(Vector2(-W.bank(f.slot),0)))
		dash.dodge = true
		frames.append(dash)
	w.step(frames)
	var beam := W.Pair.new(0,60,0,-1,0,W.VOID,0)
	beam.copy.normal = Vector2.RIGHT
	beam.copy.along = Vector2.DOWN
	if w.count>1:
		beam.copy.bank = -1
	beam.copy.center = Vector2(1.36*beam.copy.bank,0)
	for step in 14:
		w.step([])
		w._contacts(beam,beam.copy)
	kit.expect(not w.clean[0],"real dash moves reflection through blue")
	var fenced := true
	for f in w.fighters:
		fenced = fenced and W.flat(f.global_position).x*W.bank(f.slot)>0.93
		f.global_position = starts[f.slot]
	kit.expect(fenced,"no crossing with live dash")
	w.clean.fill(true)
	w.faults = 0


func _light_checks(w: W) -> void:
	var pair := W.Pair.new(0,90,60,-1,0,W.VOID,0)
	var f := w.fighters[0]
	var p := W.flat(f.global_position)
	var ray := pair.copy
	ray.normal = Vector2.RIGHT
	ray.along = Vector2.DOWN
	ray.bank = -1 if w.count==1 else 1
	ray.center = p if w.count==1 else Vector2(-p.x,p.y)
	w._contacts(pair,ray)
	kit.expect(w.clean[0],"blue ignores non-reflected bank")
	w.clean.fill(true)
	ray.bank = 1
	ray.center = Vector2(-p.x,p.y)
	ray.echo = false
	w._contacts(pair,ray)
	kit.expect(w.clean[0],"reflection ignores red")
	w.clean.fill(true)
	if w.count>1:
		ray.bank = -1
		ray.center = p
	ray.echo = true
	f.state = W.Fighter.State.DODGE
	f.state_ticks = 4
	w._contacts(pair,ray)
	kit.expect(not w.clean[0] and w.events.any(func(e):
		return e.kind==&"burn" and e.slot==0 and e.echo and e.at.is_equal_approx(W.point(ray.center))),
		"blue catches opposite mirror solo and underfoot in co-op")
	f.state = W.Fighter.State.FREE
	w.clean.fill(true)
	ray.bank = -1
	ray.center = p
	ray.echo = false
	w._contacts(pair,ray)
	kit.expect(not w.clean[0],"red catches real player")
	w.clean.fill(true)
	w.faults = 0


func _hunt_checks(w: W) -> void:
	var hunt := w.hunt
	kit.expect(not hunt.tap(0,1),"no submerged points")
	var smooth := true
	var last := hunt.pos
	while not hunt.open() and w.age<300:
		w.step([])
		smooth = smooth and hunt.pos.distance_to(last)<0.32
		last = hunt.pos
	kit.expect(smooth and hunt.open(),"first emergence follows a continuous route")
	kit.expect(hunt.tap(0,2) and not hunt.tap(0,3),"one bun per appearance")
	for slot in range(1,w.count):
		kit.expect(hunt.score==0 and hunt.tap(slot,10+slot),"require every seat to stun")
	kit.expect(hunt.score==1 and hunt.caught>=0,"one stun for a simultaneous party")
	var fake := false
	for i in 2900:
		w.step([])
		if hunt.open() and not hunt.decoys.is_empty() and not fake:
			fake = hunt.tap(0,5,1) and not hunt.tap(0,5)
		if w.phase==W.MISSED:
			break
	kit.expect(fake and hunt.score==1 and hunt.mistakes==1,"empty lid costs an attack, never scores")
	kit.expect(w.phase==W.MISSED,"one bun cannot win")
	for i in 144:
		w.step([])
	kit.expect(w.phase==W.WAIT and w.hunt.score==0,"fresh hunt on retry")
