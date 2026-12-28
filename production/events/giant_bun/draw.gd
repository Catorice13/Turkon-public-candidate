extends RefCounted
## One instance per island. The room keeps this record, not the model or its animation.
enum { READY, REVEALING, PRIZE, DIVE, FIGHT, BLOOM, RETURN, DONE, PREP, CAMEO, POOL, HOME_POOL }
enum { BASKET, CHEST, MOB, ELITE }
const REBOUND := 72
const DECIDE := 174
const REVEAL := 210
const PREPARE := 300
const CLOSEUP := 150
const CLEAR := 144
const STAND := 24
const CUTS := [[70, 89], [54, 79], [45, 84]]

var phase := READY
var used := 0
var paid := 0
var age := 0
var together := 0
var outcome := -1
var opened := false
var diameter: float
var _rng := RandomNumberGenerator.new()


func _init(room_seed: int) -> void:
	_rng.seed = room_seed
	diameter = _rng.randf_range(3.5, 4.5)


static func result(index: int, roll: int) -> int:
	if roll < CUTS[index][0]:
		return BASKET
	if roll < CUTS[index][1]:
		return CHEST
	return MOB if roll < 99 else ELITE


func hit(review_roll := -1) -> bool:
	if phase != READY:
		return false
	outcome = result(used, review_roll if review_roll >= 0 else _rng.randi_range(0, 99))
	used += 1
	opened = false
	_move(REVEALING)
	return true


func locked() -> bool:
	return outcome >= MOB and phase in [REVEALING, PREP, CAMEO, POOL, DIVE, FIGHT, BLOOM, HOME_POOL, RETURN]


func waiting() -> bool:
	return phase == POOL or phase == HOME_POOL


func gather(all_ready: bool) -> void:
	if not waiting():
		return
	together = together + 1 if all_ready else 0
	if together >= STAND:
		_move(DIVE if phase == POOL else RETURN)


func finale() -> bool:
	return (used == 3 and ((phase == REVEALING and outcome < MOB) or (phase == PREP and outcome == MOB))) or (phase == BLOOM and outcome == ELITE)


func burst_now() -> bool:
	if not finale():
		return false
	match phase:
		REVEALING: return age == REVEAL - 22
		PREP: return age == PREPARE - 73
		BLOOM: return age == 0
	return false


func step() -> void:
	age += 1
	if phase == REVEALING and age >= REVEAL:
		_move(PREP if outcome >= MOB else PRIZE)
	elif phase == PREP and age >= PREPARE:
		_move(CAMEO if outcome == ELITE else POOL)
	elif phase == CAMEO and age >= CLOSEUP:
		_move(POOL)
	elif phase == BLOOM and age >= CLEAR:
		_move(HOME_POOL)


func arrive() -> void:
	if phase == DIVE:
		_move(FIGHT)
	elif phase == RETURN:
		_move(PRIZE)


func clear() -> void:
	if phase == FIGHT:
		_move(BLOOM)


func take() -> bool:
	if phase != PRIZE:
		return false
	if outcome == CHEST and not opened:
		opened = true
		return false
	paid += 1
	_move(DONE if used == 3 or outcome >= MOB else READY)
	return true


func _move(next: int) -> void:
	phase = next
	age = 0
	together = 0
