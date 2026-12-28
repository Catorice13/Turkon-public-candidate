extends RefCounted
## Immutable round draw. Menus are indexed from the incoming end, not screen left.
const Card = preload("card.gd")
enum { STANDARD, REVERSE, LOOKALIKE, BOTH }
const SOLO := [
	[2,1,0,1,1,2,2,0],
	[1,0,1,2,1,2,2,0],
	[0,1,0,2,1,2,2,0],
]
const PARTY := [
	[3,0,1,2,0,3,2,1,3,2,0,1],
	[1,2,0,3,1,2,0,1,3,2,0,3],
	[2,0,3,1,1,2,2,0,3,0,3,1],
]
# Each pair is (wave, offset from its first real tray). Never replace an order.
const SAMPLES := [
	[[1,60],[3,120]],
	[[2,-66],[4,-70]],
	[[1,-66],[3,-66]],
]
const WAVES := [1,1,2,2,3,3]
const SOLO_START := [0,220,408,665,1080]
const PARTY_START := [0,184,389,648,908,1230]
const SOLO_GAPS := [0,0,48,51,45]
const PARTY_GAPS := [[0,0,66,62,62,56],[0,0,58,56,54,52],[0,0,54,52,50,48]]
const SOLO_ODDS := [60,22,18,0]
const PARTY_ODDS := [0,42,34,24]
const LEAD := 34
var seats: int
var variant: int
var mode: int
var menu: int
var ports: int
var total: int
var pitch: float
var direction: int
var turn_at := -1
var waves: Array[int] = []
var times: Array[int] = []
var food: Array[int] = []


static func weights(count: int) -> Array:
	return SOLO_ODDS if count == 1 else PARTY_ODDS


static func draw(count: int,rng: RandomNumberGenerator,last := -1) -> Card:
	var odds := weights(count)
	var roll := rng.randi_range(0,99)
	var kind := 0
	while roll >= odds[kind]:
		roll -= odds[kind]
		kind += 1
	var pick := 2*kind+rng.randi_range(0,1)
	if pick == last:
		pick ^= 1
	var pivot := rng.randi_range(2,3)+int(count > 1)
	return Card.new(count,pick,rng.randi_range(0,2),pivot)


func _init(count: int,pick: int,order: int,pivot: int) -> void:
	assert(count in [1,2,3,4] and pick >= 0 and pick < weights(count).size()*2 and weights(count)[pick/2] > 0)
	seats = count
	variant = pick
	mode = pick/2
	menu = order
	direction = 1 if pick%2 == 0 else -1
	var solo := count == 1
	ports = 3 if solo else 4
	total = 8 if solo else 12
	pitch = 3.4 if solo else 2.6
	var start := SOLO_START if solo else PARTY_START
	var gap: Array = SOLO_GAPS if solo else PARTY_GAPS[count-2]
	var sequence: Array = SOLO[menu] if solo else PARTY[menu]
	var samples: Array = SAMPLES[menu] if mode in [LOOKALIKE,BOTH] else []
	var n := 0
	for wave in start.size():
		var first: int = LEAD+start[wave]
		var offset := 0
		var sample := 0
		for k in samples.size():
			if samples[k][0] == wave:
				offset = samples[k][1]
				sample = 4+(menu+k)%2
		if reverses() and wave == pivot:
			turn_at = first+mini(0,offset)-18
		if offset < 0:
			_add(wave,first+offset,sample)
		var sign_in := heading(first)
		for j in (2 if solo and wave == 4 else WAVES[wave]):
			var gate: int = sequence[n]
			_add(wave,first+gap[wave]*j,gate if sign_in > 0 else ports-1-gate)
			n += 1
		if offset > 0:
			_add(wave,first+offset,sample)


func _add(wave: int,at: int,kind: int) -> void:
	waves.append(wave)
	times.append(at)
	food.append(kind)


func next_variant() -> int:
	var odds := weights(seats)
	var next := (variant+1)%(odds.size()*2)
	while odds[next/2] == 0:
		next = (next+2)%(odds.size()*2)
	return next


func reverses() -> bool:
	return mode in [REVERSE,BOTH]


func heading(at: int) -> int:
	return -direction if turn_at >= 0 and at >= turn_at else direction


func window_x(gate: int) -> float:
	return (gate-(ports-1)*0.5)*pitch


func tier(points: int) -> int:
	return int(points >= (3 if seats == 1 else 5))+int(points >= (6 if seats == 1 else 9))+int(points == total)
