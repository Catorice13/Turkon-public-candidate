extends RefCounted
## Seven breakfast stalls and a central well. All timings in physics ticks.
const STALLS := [Vector2(-5.5,-2.17),Vector2(-1.96,-2.69),Vector2(2.14,-2.52),
		Vector2(5.46,-1.55),Vector2(4.84,2.02),Vector2(0.61,2.62),Vector2(-4.25,2.02)]
const ROUTE := [1,3,2,5,6,4]
const ROUNDS := 8
const EXTRA := 36
const STUN := 19+EXTRA
const RADIUS := 0.79
const RISE := 31
const FALL := 39
const BOW := 185

class Decoy:
	var origin: Vector2
	var target: Vector2
	var pos: Vector2
	var cross_at: float
	var fooled := -1
	var entering := false

var seats: int
var pos := Vector2.ZERO
var origin := Vector2.ZERO
var target := Vector2.ZERO
var turn := 0
var clock := 0
var travel := 0
var window := 0
var decoys: Array[Decoy] = []
var score := 0
var mistakes := 0
var caught := -1
var hands := 0
var touched := -1
var spent := {}
var _offset: int
var _stride: int


func _init(n: int,pattern: int) -> void:
	seats = n
	_offset = pattern%7
	_stride = 1 if pattern<7 else -1
	_leg([])


func _leg(crew: Array[Vector2]) -> void:
	origin = pos
	clock = 0
	hands = 0
	touched = -1
	caught = -1
	window = base_window()
	var exits: Array[Vector2] = []
	if finale():
		target = Vector2.ZERO
	elif turn>=ROUTE.size():
		exits = _far_wells(crew)
		target = exits.pop_front()
		if decoys[0].target==exits[0] or (decoys.size()==2 and decoys[1].target==exits[1]):
			exits.reverse()
	else:
		var index := posmod(_offset+_stride*ROUTE[turn],7)
		target = STALLS[index]
		if turn>=2:
			var side := _stride*(1 if (turn+_offset)%2 else -1)
			var well: Vector2 = STALLS[posmod(index+side,7)]
			if not decoys.is_empty() and well==decoys[0].target:
				well = STALLS[posmod(index-side,7)]
			exits.append(well)
	var distance := origin.distance_to(target)
	var starts := [origin]
	decoys.resize(exits.size())
	for i in exits.size():
		var previous := decoys[i]
		var d := Decoy.new()
		d.target = exits[i]
		d.cross_at = (0.38 if i==0 else 0.65) if exits.size()==2 else (0.0 if turn==4 else 0.5)
		var bend := _swim(d.cross_at)
		d.origin = previous.target if previous else _inlet(starts,bend,d.target)
		d.pos = d.origin
		d.entering = not previous or previous.fooled>=0
		starts.append(d.origin)
		decoys[i] = d
		var path := d.origin.distance_to(bend)+bend.distance_to(d.target) if d.cross_at>0 else d.origin.distance_to(d.target)
		distance = maxf(distance,path)
	travel = 46+roundi(distance*9.2)


func _far_wells(crew: Array[Vector2]) -> Array[Vector2]:
	# Sample once at departure. A player camping alone still guards their well.
	var wells: Array[Vector2] = []
	var clearance := {}
	for p: Vector2 in STALLS:
		if p.is_equal_approx(origin):
			continue
		var nearest := p.distance_to(origin) if crew.is_empty() else INF
		for player in crew:
			nearest = minf(nearest,p.distance_to(player))
		clearance[p] = nearest
		wells.append(p)
	wells.sort_custom(func(a,b): return clearance[a]>clearance[b])
	wells.resize(3)
	# A close runner-up can take the real basket; distance alone isn't a giveaway.
	if clearance[wells[0]]-clearance[wells[1]]<1.2 and (_offset+turn)%2==1:
		wells.push_front(wells.pop_at(1))
	return wells


func _inlet(starts: Array,bend: Vector2,end: Vector2) -> Vector2:
	var ideal := 2.0*bend-end
	var start := Vector2.INF
	for p: Vector2 in STALLS:
		if p==target or p==end or p in starts:
			continue
		if ideal.distance_squared_to(p)<ideal.distance_squared_to(start):
			start = p
	return start


func _swim(u: float) -> Vector2:
	if u>=1.0: return target
	var curve := origin.direction_to(target).orthogonal()*(1 if turn%2 else -1)
	return origin.lerp(target,smoothstep(0,1,u))+curve*sin(PI*u)*0.68


func _feint(d: Decoy,u: float) -> Vector2:
	if u>=1.0: return d.target
	if d.cross_at==0:
		return d.origin.lerp(d.target,smoothstep(0,1,u))+Vector2.UP*sin(TAU*u)*0.53
	# Stagger the two crossings, keeping velocity continuous at each join.
	var middle := _swim(d.cross_at)
	var tangent := origin.direction_to(target).orthogonal()*2.84
	if tangent.dot(d.target-d.origin)<0:
		tangent = -tangent
	if u<d.cross_at:
		return d.origin.bezier_interpolate(d.origin,middle-tangent*d.cross_at,middle,u/d.cross_at)
	var rest := 1.0-d.cross_at
	return middle.bezier_interpolate(middle+tangent*rest,d.target,d.target,(u-d.cross_at)/rest)


func finale() -> bool:
	return turn==ROUNDS


func base_window() -> int:
	return 96-6*turn


func elapsed() -> int:
	return clock-travel


func open() -> bool:
	return not finale() and caught<0 and elapsed()>=RISE and elapsed()<RISE+window


# Basket 0 is real; each empty lid has its own hit and dive.
func at(basket: int) -> Vector2:
	return pos if basket==0 else decoys[basket-1].pos


func available(basket: int) -> bool:
	return open() and basket>=0 and basket<=decoys.size() and (basket==0 or decoys[basket-1].fooled<0)


func needs(slot: int) -> bool:
	return slot>=0 and slot<seats and (hands & (1<<slot))==0


func tap(slot: int,action: int,basket := 0) -> bool:
	if not available(basket) or not needs(slot) or spent.has(action):
		return false
	spent[action] = true
	if basket>0:
		mistakes += 1
		decoys[basket-1].fooled = clock
	else:
		hands |= 1<<slot
		touched = clock
		window += EXTRA
		if hands==(1<<seats)-1:
			caught = clock
			score += 1
	return true


func height(basket := 0) -> float:
	var t := elapsed()
	if finale():
		return smoothstep(0,59,t)*(1.0-smoothstep(BOW-41,BOW,t))
	var end := RISE+window if caught<0 else caught-travel+STUN
	if basket>0 and decoys[basket-1].fooled>=0:
		end = decoys[basket-1].fooled-travel+19
	return smoothstep(0,RISE,t)*(1.0-smoothstep(end,end+FALL,t))


func departure() -> int:
	return (caught+STUN if caught>=0 else travel+RISE+window)+FALL


func advance(crew: Array[Vector2] = []) -> bool:
	clock += 1
	var u := clampf(float(clock)/travel,0,1)
	pos = _swim(u)
	for d in decoys:
		d.pos = _feint(d,u)
	if finale():
		return elapsed()>=BOW
	if clock>=departure():
		turn += 1
		_leg(crew)
	return false


func rank() -> int:
	var value := score-int(mistakes/2)
	if value<3:
		return 0
	if value>=7 or (value==6 and seats>1):
		return 3
	return 2 if value>=5 else 1
