extends RefCounted
## One room. Supply clear_path if walls or water split the room.
const SHARED := -1
const RADIUS := 1.2
const LOOSE_LIMIT := 6

class Piece:
	extends RefCounted
	var at: Vector2
	var owner: int
	var amount := 1

	func is_bar() -> bool:
		return amount > LOOSE_LIMIT


class Wallet:
	extends RefCounted
	const UNIT := 10000
	var bonus_bp: Array[int]
	var break_bonus_bp: Array[int] = []
	var _initial: int
	var _earned: Array[int] = []
	var _spent: Array[int] = []

	func _init(bonuses: Array[int], starting_gold := 0) -> void:
		_initial = starting_gold
		bonus_bp = bonuses.duplicate()
		for slot in bonuses.size():
			break_bonus_bp.append(0)
			_earned.append(0)
			_spent.append(0)

	func collected(slot: int) -> int:
		@warning_ignore("integer_division")
		return _earned[slot] / UNIT

	func balance(slot: int) -> int:
		return _initial + collected(slot) - _spent[slot]

	func pay(slot: int, price: int) -> bool:
		if slot < 0 or slot >= _spent.size() or price <= 0 or balance(slot) < price:
			return false
		_spent[slot] += price
		return true

	func credit(slot: int, amount: int) -> void:
		_earned[slot] += amount * (UNIT + bonus_bp[slot])

	# Credited flat: no collection bonus.
	func grant(slot: int, amount: int) -> void:
		_earned[slot] += amount * UNIT


var pieces: Array[Piece] = []
var clear_path: Callable

func drop(at: Vector2, owner := SHARED) -> Piece:
	var coin := Piece.new()
	coin.at = at
	coin.owner = owner
	var near: Array[Piece] = []
	for p in pieces:
		if owner != p.owner or at.distance_squared_to(p.at) > RADIUS * RADIUS:
			continue
		if clear_path.is_valid() and not clear_path.call(at, p.at):
			continue
		if p.is_bar():
			p.amount += 1
			return p
		near.append(p)
	if near.size() >= LOOSE_LIMIT:
		for p in near:
			pieces.erase(p)
			coin.amount += p.amount
	pieces.append(coin)
	return coin


func take(piece: Piece, collector: int, wallet: Wallet) -> bool:
	if collector < 0 or collector >= wallet.bonus_bp.size() or not pieces.has(piece):
		return false
	if piece.owner != SHARED and collector != piece.owner:
		return false
	pieces.erase(piece)
	for slot in wallet.bonus_bp.size():
		if piece.owner == SHARED or slot == collector:
			wallet.credit(slot, piece.amount)
	return true
