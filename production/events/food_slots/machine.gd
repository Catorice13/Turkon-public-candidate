extends RefCounted
## One counter per cabinet. Drawing a prize and choosing its visible permutation
## use separate streams so reel art cannot change the next customer's odds.
enum { MISS, FOOD, HEARTS, JACKPOT, BAD, GOOD, PAIR_7, PAIR_T }
enum { CONE, LASAGNA, TEA, HEART, T, SEVEN }
const WEIGHTS := [
	[37,8,12,2,4,1,18,18],
	[30,13,14,2,4,1,18,18],
	[21,18,18,2,4,1,18,18],
	[0,18,80,2,0,0,0,0],
]
const LIMIT := 5
static var _rows := {}
var _draw := RandomNumberGenerator.new()
var _tiles := RandomNumberGenerator.new()
var used := 0
var won := false
var result := MISS
var faces := [CONE,LASAGNA,TEA]


func _init(room_seed: int) -> void:
	_draw.seed = room_seed
	_tiles.seed = room_seed ^ 0x57a142
	if _rows.is_empty():
		_rows = {MISS:[],PAIR_7:[],PAIR_T:[]}
		for a in 6:
			for b in 6:
				for c in 6:
					if a == b and b == c:
						continue
					var line := [a,b,c]
					var group := PAIR_7 if line.count(SEVEN) == 2 else (PAIR_T if line.count(T) == 2 else MISS)
					_rows[group].append(line)


static func pick(table: int, ticket: int) -> int:
	for i in WEIGHTS[table].size():
		ticket -= WEIGHTS[table][i]
		if ticket < 0:
			return i
	assert(false,"Invalid ticket")
	return MISS


func courtesy() -> bool:
	return used == LIMIT-1 and not won


func price() -> int:
	return used+2 if used < LIMIT else 0


func roll(menu: Array) -> bool:
	if used >= LIMIT or menu.is_empty():
		return false
	var table := 3 if courtesy() else (used >> 1)
	result = pick(table,_draw.randi_range(0,99))
	faces = pattern(result,menu)
	used += 1
	won = won or result in [FOOD,HEARTS,JACKPOT,GOOD]
	return true


func pattern(kind: int, menu: Array) -> Array:
	if kind in _rows:
		var rows: Array = _rows[kind]
		return rows[_tiles.randi_range(0,rows.size()-1)].duplicate()
	var face := T
	match kind:
		FOOD: face = menu[_tiles.randi_range(0,menu.size()-1)]
		HEARTS: face = HEART
		JACKPOT: face = SEVEN
	return [face,face,face]


func refund() -> int:
	if result in [PAIR_7,PAIR_T]:
		return used # Paid (used + 1) on the most recent pull.
	return 30 if result == JACKPOT else 0
