extends RefCounted
## One shared shelf per shop. Theme is deliberately absent from both draws.
## Trial weights only. Supply eligible IDs per grade, excluding boss-only rewards.
const KINDS := [&"staple", &"ingredient", &"seasoning"]
const FOOD := [&"common", &"rare", &"precious", &"legend"]
const SAUCES := [&"sauce", &"special"]
const FOOD_WEIGHTS := [[60, 28, 10, 2], [48, 38, 12, 2], [36, 48, 14, 2]]
const SPECIAL_PERCENT := 10

class Offer:
	var id: StringName
	var tier: StringName

	func _init(item: StringName, price_grade: StringName) -> void:
		id = item
		tier = price_grade


var slots: Array[Offer] = []
var bottle := Offer.new(&"bottle", &"bottle")
var refills: int:
	get:
		return _stock.size()
var _stock: Array[Offer] = []
var _selling := false


static func kind_for(room_seed: int) -> StringName:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([room_seed, &"stall"])
	return KINDS[rng.randi_range(0, KINDS.size() - 1)]


static func grade(kind: StringName, depth: int, roll: int) -> StringName:
	if kind == &"seasoning":
		return &"special" if roll < SPECIAL_PERCENT else &"sauce"
	if kind != &"ingredient":
		return &""
	# Floor four provisionally reuses floor three for its fixed three-shop row.
	var weights: Array = FOOD_WEIGHTS[clampi(depth, 1, 3) - 1]
	for i in weights.size():
		if roll < weights[i]:
			return FOOD[i]
		roll -= weights[i]
	return &""


func _init(kind: StringName, players: int, depth: int, room_seed: int, eligible: Dictionary) -> void:
	# Staple stock is not defined yet.
	if kind != &"ingredient" and kind != &"seasoning":
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([room_seed, &"stock", kind, depth])
	var pool := eligible.duplicate(true)
	var food := kind == &"ingredient"
	var tiers := FOOD if food else SAUCES
	slots.resize(6 if food else 3)
	var total := slots.size() + (2 * (clampi(players, 1, 4) - 1) if food else 0)
	for i in total:
		var tier := grade(kind, depth, rng.randi_range(0, 99))
		if pool.get(tier, []).is_empty():
			# No reroll into the top grade when a lower pool runs dry.
			tier = &""
			for fallback in tiers.slice(0, -1):
				if not pool.get(fallback, []).is_empty():
					tier = fallback
					break
			if tier == &"":
				break
		var ids: Array = pool[tier]
		var id: StringName = ids[rng.randi_range(0, ids.size() - 1)]
		for key in tiers:
			if pool.has(key):
				while pool[key].has(id):
					pool[key].erase(id)
		var offer := Offer.new(id, tier)
		if i < slots.size():
			slots[i] = offer
		else:
			_stock.append(offer)


## The transaction must synchronously check eligibility, charge and deliver.
## The exact Offer is the ticket: a stale request cannot buy its replacement.
func sell(offer: Offer, transaction: Callable) -> bool:
	if not offer or _selling:
		return false
	var index := slots.find(offer)
	if index < 0 and offer != bottle:
		return false
	_selling = true
	var ok: bool = transaction.call(offer)
	_selling = false
	if not ok:
		return false
	if offer == bottle:
		bottle = null
	else:
		slots[index] = _stock.pop_front() if not _stock.is_empty() else null
	return true
