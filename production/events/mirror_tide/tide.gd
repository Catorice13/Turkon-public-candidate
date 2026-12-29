extends "../activity.gd"
const Scale = preload("../../rewards/morning_scale/encounter.gd")
const Chase = preload("chase.gd")
enum { SHADE, DUSK, CATCH }
enum { WAIT, PLAY, JOINING, REVEAL, CLAIMED, MISSED, CLOSED }
const HALF := Vector2(7.65,4.32)
const PAD_RADIUS := 1.36
const POND := 1.12
const FLIP := 32
const GAP := 1.15
const SLIT := 0.82
const VOID := 99.0
const FULL := Vector4(VOID,VOID,VOID,VOID)
const EXIT := Vector2(5.77,0)
const PIER := 1.43
const PUSH_OFF := 36
const LIFT := 52
const CONTACT := 0.405

class Light:
	var center: Vector2
	var gap := GAP
	var normal: Vector2
	var along: Vector2
	var holes := FULL
	var opening := VOID
	var echo := false
	var bank := 0
	var layer := 0
	var used := [false,false,false,false]
	var warm := 0.0

	func distance(p: Vector2) -> float:
		return (p-center).dot(normal)

	func lane(p: Vector2) -> float:
		return (p-center).dot(along)

	func shelter(p: Vector2) -> int:
		var y := lane(p)
		for i in 4:
			if absf(y-holes[i])<gap:
				return i
		return -1

class Pair:
	var start: int
	var duration: int
	var delay: int
	var direction: Vector2
	var turn: float
	var blue_only := false
	var source := Light.new()
	var copy := Light.new()

	func _init(at: int,length: int,lag: int,side: int,angle: float,gap: float,spin: float) -> void:
		start = at
		duration = length
		delay = lag
		direction = Vector2.from_angle(angle)
		turn = spin
		source.bank = side
		copy.bank = -side
		copy.echo = true
		source.opening = gap
		copy.opening = gap

	func place(ray: Light,t: int) -> void:
		var u := clampf(float(t)/duration,0,1)
		var axis := direction.rotated(turn*(u-0.5))
		var radius := Vector2(HALF.x*0.5,HALF.y).dot(axis.abs())+0.64
		ray.normal = axis*Vector2(ray.bank,1)
		ray.along = Vector2(-axis.y*ray.bank,axis.x)
		ray.center = Vector2(ray.bank*HALF.x*0.5,0)+ray.normal*radius*(2*u-1)
		ray.warm = clampf(-t/32.0,0,1)

var mode := SHADE
var challenge := false
var count := 1
var phase := WAIT
var age := 0
var pad := Vector2.ZERO
var gathering := 0
var tier := 0
var rays: Array[Light] = []
var pairs: Array[Pair] = []
var rounds: Array[int] = []
var wave_end := 0
var clean := [true,true,true,true]
var breaks := 0
var saves := 0
var faults := 0
var hit_at := [-200,-200,-200,-200]
var below := [false,false,false,false]
var turns := [0,0,0,0]
var pools: Array[Vector2] = []
var walls: Array[Dictionary] = []
var seals: Array[Dictionary] = []
var home: Array[Vector2] = []
var _held := [false,false,false,false]
var prize: Vector2
var winner := 0
var hunt: Chase
var pattern := 0
var departures: Array[Vector2] = []
var started := 0


static func bank(i: int) -> int:
	return -1 if i%2==0 else 1


func reflection(p: Vector2) -> Vector2:
	return Vector2(-p.x,p.y) if count==1 else p


func bridge() -> float:
	if phase==PLAY:
		return 1.0-smoothstep(PUSH_OFF-6,PUSH_OFF+38,ticks-started)
	return smoothstep(0,LIFT,age) if phase==JOINING else 1.0


func can_use(f: Fighter) -> bool:
	var p := flat(f.global_position)
	if phase==REVEAL:
		return age>=55 and p.distance_to(prize)<1.63
	return mode==DUSK and phase==PLAY and turns[f.slot]==0 and f.state==Fighter.State.FREE and pond(p)>=0


static func point(p: Vector2) -> Vector3:
	return Scale.point(p)


static func flat(p: Vector3) -> Vector2:
	return Scale.flat(p)


func entry(i: int) -> Vector2:
	if mode==DUSK:
		return pad+Vector2(-0.54+1.18*(i/2),2.12*(-1 if i%2 else 1))
	return Vector2((2.64+1.43*(i/2))*(-1 if i%2==0 else 1),0.55-1.1*(i/2))


func setup(which: int,seats: int,route := 0,hard := false) -> void:
	assert(seats in [1,2,3,4] and which in [SHADE,DUSK,CATCH])
	mode = which
	challenge = hard and which!=CATCH
	count = seats
	battle.shared_view = false
	prize = EXIT if mode==DUSK else Vector2.ZERO
	if mode==SHADE:
		for sign_y: float in [-1,1]:
			_block(Vector2(0,sign_y*(HALF.y+PIER)*0.5),Vector2(1.18,HALF.y-PIER+0.1),1)
	elif mode==DUSK:
		pad = Vector2(-5.77,0)
		_maze()
	else:
		pattern = route
		hunt = Chase.new(count,pattern)
	for i in count:
		home.append(pad)


func _block(p: Vector2,size: Vector2,layer: int) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.rotation.y = PartyFrame.YAW
	var box := BoxShape3D.new()
	box.size = Vector3(size.x,2.6,size.y)
	var part := CollisionShape3D.new()
	part.shape = box
	part.position = Vector3(p.x,0.81,p.y)
	body.add_child(part)
	add_child(body)


func _fence(x: float,start: float,end: float,plane: int) -> void:
	var center := Vector2(x,(start+end)*0.5)
	var size := Vector2(0.83,end-start)
	walls.append({"pos":center,"size":size,"plane":plane})
	_block(center,size,1 if plane==0 else 4)


func _maze() -> void:
	for x: float in [-5.77,-1.92,1.92,5.77]:
		for side: float in [-1,1]:
			pools.append(Vector2(x,side*2.47))
	for i in 3:
		var x := (i-1)*3.84
		_fence(x-0.41,-4.4,4.4,i%2)
		x += 0.45
		if count>1:
			_fence(x,-1.32,1.32,1-i%2)
		elif i==1:
			_fence(x,-4.4,1.34,0)
		else:
			_fence(x,-1.34,4.4,1)
	for i in ([2,5,3,4] if count>1 else [2,5]):
		seals.append({"pos":pools[i],"plane":1 if i<4 else 0,"got":false})


func travel(body: CharacterBody3D,motion: Vector3) -> void:
	if turns[body.slot]!=0:
		return
	super.travel(body,motion)
	var bound := HALF-Vector2.ONE*0.34
	var p := flat(body.global_position).clamp(-bound,bound)
	if mode==SHADE and phase in [PLAY,JOINING]:
		var side := bank(body.slot)
		var elapsed := ticks-started
		if elapsed<=PUSH_OFF:
			var dest := Vector2(side*2.38,(body.slot/2-0.5)*1.24 if count>2 else 0.0)
			p = departures[body.slot].lerp(dest,smoothstep(0,PUSH_OFF,elapsed))
		else:
			p.x = side*maxf(side*p.x,0.94)
	body.global_position = point(p)


func _enter(state: int) -> void:
	phase = state
	age = 0


func stop() -> void:
	_enter(CLOSED)
	rays.clear()
	pairs.clear()
	turns.fill(0)


func step(frames: Array) -> void:
	if phase==CLOSED:
		return
	var taps := []
	var commands := []
	for f in fighters:
		var i := f.slot
		var cmd := InputFrame.new()
		var raw: InputFrame = frames[i] if i<frames.size() else null
		var parting := phase==PLAY and mode==SHADE and ticks-started<PUSH_OFF
		if raw and turns[i]==0 and not parting:
			cmd.move = raw.move.limit_length(1.0)
			cmd.dodge = raw.dodge
			if mode==CATCH and phase==PLAY and not hunt.finale() and hunt.needs(i):
				cmd.aim = raw.aim
				cmd.soft_aim = raw.soft_aim
				# Do not queue a combo before the current arc can still fill this seat.
				# A miss can buffer another swing during recovery as usual.
				cmd.attack = raw.attack and f.state!=Fighter.State.CHARGE and (
					not f.run or f.run.clock>=f.run.def.last_close())
				cmd.attack_held = raw.attack_held
			if raw.interact_held and not _held[i]:
				taps.append(i)
		_held[i] = raw!=null and raw.interact_held
		commands.append(cmd)
	super.step(commands)
	age += 1
	if phase==JOINING and age>=LIFT:
		_result(tier)
		return
	if phase==MISSED and age>=144:
		gathering = 0
		rounds.clear()
		breaks = 0
		saves = 0
		faults = 0
		if mode==CATCH:
			if standalone:
				pattern = (pattern+5)%14
			forget_attacks()
			hunt = Chase.new(count,pattern)
		_enter(WAIT)
		note(&"reset_pad",{"at":point(pad)})
		return
	if phase==WAIT:
		var ready := fighters.size()==count and fighters.all(func(f):
			return f.state==Fighter.State.FREE and flat(f.global_position).distance_to(pad)<PAD_RADIUS)
		gathering = gathering+1 if ready else 0
		if gathering>=90:
			gathering = 0
			_enter(PLAY)
			if mode==SHADE:
				started = ticks
				departures.clear()
				for f in fighters:
					departures.append(flat(f.global_position))
				_wave()
			note(&"begin",{"at":point(pad)})
		return
	if phase==REVEAL and age>=55:
		for i in taps:
			if can_use(fighters[i]):
				winner = i
				_enter(CLAIMED)
				note(&"claimed",{"slot":i,"at":point(prize),"tier":tier})
				break
	if phase!=PLAY:
		return
	rays.clear()
	if mode==SHADE:
		_sun()
	elif mode==DUSK:
		_worlds(taps)
	else:
		_chase()


func _pair(at: int,span: int,side: int,angle: float,gap: float,turn := 0.0,lag := 90) -> void:
	if challenge:
		span = roundi(span*0.84)
		lag = roundi(lag*0.77)
	var pair := Pair.new(at,span,lag,side,angle,gap,turn)
	if challenge:
		pair.source.gap = SLIT
		pair.copy.gap = SLIT
	if count>1:
		pair.copy.bank = side
	pair.blue_only = lag==0
	pairs.append(pair)
	wave_end = maxi(wave_end,at+span+lag+34)


func _wave() -> void:
	pairs.clear()
	wave_end = 0
	clean.fill(true)
	match rounds.size():
		0:
			_pair(116,171,-1,0,-2.12)
			if count>1: _pair(116,171,1,0,2.12)
		1:
			_pair(64,176,-1,PI,1.82,0,0)
			_pair(64,176,1,0,2.16,0,0)
		2:
			_pair(58,159,-1,0.18,1.67)
			_pair(73,161,1,PI/2,1.42)
		3:
			_pair(65,165,1,-PI/2,-1.03,0,0)
			_pair(65,165,-1,PI/2,-1.22,0,0)
			_pair(146,142,-1,PI,1.25)
			if count>1: _pair(146,142,1,0,-1.25)
		4:
			_pair(55,165,-1,-0.64,1.8,0,69)
			_pair(67,165,1,0.64,-1.8,0,69)
			_pair(217,164,-1,0,-1.26,0,0)
			_pair(217,164,1,PI,-1.22,0,0)
		5:
			_pair(57,181,1,0,1.81,1.64)
			_pair(65,181,-1,PI,-1.9,-1.64)
			_pair(245,169,-1,PI/2,1.1,0.74,0)
			_pair(245,169,1,-PI/2,1.15,-0.74,0)


func _sun() -> void:
	for pair in pairs:
		for ray in [pair.source,pair.copy]:
			if pair.blue_only and not ray.echo:
				continue
			var t: int = age-pair.start-(pair.delay if ray.echo else 0)
			if t < -32 or t>pair.duration:
				continue
			pair.place(ray,t)
			rays.append(ray)
			if t==-29:
				note(&"ray",{"at":point(ray.center),"echo":ray.echo})
			if t>=0:
				_contacts(pair,ray)
	if age<wave_end:
		return
	var n := clean.slice(0,count).count(true)
	rounds.append(n)
	note(&"round",{"at":Vector3.ZERO,"perfect":n==count})
	age = 0
	if rounds.size()<6:
		_wave()
		return
	var lit := 0
	var score := 0.0
	for result in rounds:
		lit += int(result>0)
		score += float(result)/count+0.25*float(result==count)
	tier = 3 if lit>=5 else (2 if score>=3.75 else (1 if score>=1.75 else 0))
	pairs.clear()
	_enter(JOINING)
	note(&"lift",{"at":point(pad)})


func _contacts(pair: Pair,ray: Light) -> void:
	# Register simultaneous cuts before evaluating anyone inside a new gap.
	if not ray.echo:
		for f in fighters:
			var slot := f.slot
			var p := flat(f.global_position)
			if not f.dodging() or p.x*ray.bank<0.0 or absf(ray.distance(p))>CONTACT:
				continue
			if pair.copy.holes[slot]!=VOID or absf(ray.lane(p)-ray.opening)<ray.gap:
				continue
			pair.copy.holes[slot] = ray.lane(p)
			ray.holes[slot] = ray.lane(p)
			breaks += 1
			note(&"ripple_cut",{"at":f.global_position,"other":point(reflection(p)),"slot":slot})
	for f in fighters:
		var slot := f.slot
		var p := flat(f.global_position)
		if ray.echo:
			p = reflection(p)
		if p.x*ray.bank < -0.015 or absf(ray.distance(p))>CONTACT:
			continue
		if absf(ray.lane(p)-ray.opening)<ray.gap:
			continue
		var friend := ray.shelter(p)
		if friend>=0:
			if ray.echo and not ray.used[slot]:
				ray.used[slot] = true
				saves += 1
				note(&"save",{"at":point(p),"by":friend,"slot":slot})
		elif (ray.echo or not f.dodging()) and clean[slot]:
			clean[slot] = false
			_burn(f,ray.echo)


func _burn(f: Fighter,echo := false) -> void:
	hit_at[f.slot] = ticks
	faults += 1
	var at := point(reflection(flat(f.global_position))) if echo else f.global_position
	note(&"burn",{"at":at,"slot":f.slot,"echo":echo or below[f.slot]})


func pond(p: Vector2) -> int:
	for i in pools.size():
		if pools[i].distance_to(p)<POND:
			return i
	return -1


func landing(p: Vector2,destination: int) -> Vector2:
	# A pool can lap against the opposite curb. Ease out of its footprint
	# along the local x-axis before swapping collision masks.
	var at := p
	for wall in walls:
		if wall.plane!=destination:
			continue
		var size: Vector2 = wall.size*0.5+Vector2.ONE*0.31
		var delta: Vector2 = at-wall.pos
		if absf(delta.y)<size.y and absf(delta.x)<size.x:
			at.x = wall.pos.x+signf(delta.x)*size.x
	return at


func _tide(layer: int,cycle: int,shift: int,slope: float) -> void:
	var tick := (age+shift)%cycle
	if tick>cycle-42:
		return
	var ray := Light.new()
	ray.gap = SLIT if challenge else GAP
	ray.layer = layer
	ray.echo = layer==1
	ray.normal = Vector2(slope,1 if layer==0 else -1).normalized()
	ray.along = Vector2(-ray.normal.y,ray.normal.x)
	var radius := HALF.dot(ray.normal.abs())+0.58
	ray.center = ray.normal*lerpf(-radius,radius,float(tick)/(cycle-42))
	ray.opening = 0.0
	rays.append(ray)
	if tick==1:
		note(&"ray",{"at":point(ray.center),"echo":ray.echo})


func _worlds(taps: Array) -> void:
	if challenge:
		_tide(0,246,0,0.19)
		_tide(1,225,102,-0.11)
		_tide((age/312)%2,312,0,-0.83 if (age/312)%2==0 else 0.83)
	else:
		_tide(0,303,0,0.19)
		_tide(1,273,128,-0.11)
	for f in fighters:
		var i := f.slot
		var pos := flat(f.global_position)
		var index := pond(pos)
		if turns[i]>0:
			turns[i] -= 1
			if turns[i]>=FLIP/2:
				var dest := landing(pos,int(not below[i]))
				f.global_position = point(pos.lerp(dest,1.0/(turns[i]-FLIP/2+1)))
			if turns[i]==FLIP/2:
				below[i] = not below[i]
				f.collision_mask = 4 if below[i] else 1
				home[i] = pools[index]
			continue
		if i in taps and can_use(f):
			turns[i] = FLIP
			f.steer = Vector3.ZERO
			f.trail.clear()
			note(&"dive",{"at":f.global_position,"slot":i})
			continue
		for ray in rays:
			if ray.layer!=int(below[i]) or absf(ray.distance(pos))>0.37 or f.dodging():
				continue
			if absf(ray.lane(pos)-ray.opening)<ray.gap or ticks-hit_at[i]<98:
				continue
			_burn(f)
			f.global_position = point(home[i])
			f.steer = Vector3.ZERO
			f.trail.clear()
			f.reset_physics_interpolation()
			break
		for seal in seals:
			if not seal.got and seal.plane==int(below[i]) and flat(f.global_position).distance_to(seal.pos)<0.89:
				seal.got = true
				note(&"lit",{"at":point(seal.pos),"slot":i})
	if not seals.all(func(s): return s.got):
		return
	if fighters.all(func(f): return not below[f.slot] and turns[f.slot]==0 and flat(f.global_position).distance_to(EXIT)<1.44):
		_result(3 if faults<=count else (2 if faults<=count*4 else 1))


func _result(rank: int) -> void:
	tier = rank
	rays.clear()
	pairs.clear()
	_enter(REVEAL if tier>0 else MISSED)
	note(&"result",{"at":point(prize),"tier":tier})


func _chase() -> void:
	var crew: Array[Vector2] = []
	if hunt.clock+1==hunt.departure() and hunt.turn+1>=Chase.ROUTE.size() and hunt.turn+1<Chase.ROUNDS:
		for f in fighters:
			crew.append(flat(f.global_position))
	if hunt.advance(crew):
		_result(hunt.rank())
		return
	var t := hunt.elapsed()
	if t==0:
		var center := hunt.pos
		for d in hunt.decoys:
			center += d.pos
		center /= 1+hunt.decoys.size()
		for basket in 1+hunt.decoys.size():
			note(&"surface",{"at":point(hunt.at(basket)),"final":hunt.finale(),"basket":basket,"center":point(center)})
	elif hunt.finale() and t==68 and hunt.rank()>0:
		note(&"surrender",{"at":point(hunt.pos)})
	elif not hunt.finale() and t==Chase.RISE+hunt.window and hunt.caught<0:
		note(&"snatch",{"at":point(hunt.pos)})


func _knock(slot: int,action: int,basket: int,p: Vector3) -> void:
	if hunt.tap(slot,action,basket):
		var kind := &"empty_lid" if basket>0 else (&"bonk" if hunt.caught>=0 else &"knock")
		note(kind,{"at":p,"slot":slot,"hands":hunt.hands,"turn":hunt.turn,"basket":basket})


# The stall is a prop. A swing uses the live blade arc but never reports battle damage.
func blade(run: AttackRun,index: int) -> void:
	if not accepts_input(run.owner) or hunt.spent.has(run.id):
		return
	for basket in 1+hunt.decoys.size():
		if not hunt.available(basket):
			continue
		var p := point(hunt.at(basket))
		if touches(run,index,p,Chase.RADIUS):
			_knock(run.owner.slot,run.id,basket,p)
			break


func accepts_input(_owner: Fighter) -> bool:
	return mode == CATCH and phase == PLAY and hunt.open()


func before_shots() -> void:
	if mode != CATCH or phase != PLAY or not hunt.open():
		forget_attacks()
		return
	for shot in shots:
		if not direct_shot(shot) or hunt.spent.has(shot.action_id):
			continue
		for basket in 1 + hunt.decoys.size():
			var p := point(hunt.at(basket))
			if hunt.available(basket) and Host._in_way(shot, shot.at, shot.at + shot.flight * DT, p, Chase.RADIUS):
				_knock(shot.owner.slot, shot.action_id, basket, p)
				shot.over = true
				break
