extends "res://combat/battle.gd"
## Production adapter. All transfers, timer edges and hazard hits occur on a
## simulation step, including when the cabinet, camera and sound are absent.
const M = preload("machine.gd")
const Pet = preload("pet.gd")
const FOODS := [preload("res://combat/content/items/snow.tres"),
	preload("res://combat/content/items/layers.tres"),preload("res://combat/content/items/pearl.tres"),
	preload("res://combat/content/items/chocolate.tres")]
const STOPS := [74,107,150]
const FUSE_TICKS := 84
const DROP_TICKS := 120
const TRAY_TICKS := 33
const DANGER := 1.8
enum { READY, SPIN, TRAY, FUSE, CHUTE, SETTLE }
var m: M
var items := []
var _queued := []
var menu_version := 0
var phase := READY
var age := 0
var payer: Fighter
var mark := Vector3.ZERO
var drinks := [0,0,0,0]
var pets := {}
var _held := [false,false,false,false]
var closing_age := -1


func setup(room_seed: int) -> void:
	rng.seed = room_seed
	m = M.new(room_seed)
	var pool := []
	for item in FOODS:
		pool.append(item.id)
	var choice := RandomNumberGenerator.new()
	choice.seed = room_seed ^ 0x71a344
	pool.remove_at(choice.randi_range(0,pool.size()-1))
	set_menu(pool)


func set_menu(ids: Array) -> bool:
	if ids.size() != 3 or closed():
		return false
	var list := []
	for id in ids:
		for food in FOODS:
			if food.id == id and not list.has(food):
				list.append(food)
	if list.size() != 3:
		return false
	# An incoming run update must never substitute a paid prize.
	_queued = list
	if phase == READY:
		_apply_menu()
	return true


func _apply_menu() -> void:
	if _queued.is_empty():
		return
	if items != _queued:
		items = _queued
		menu_version += 1
	_queued = []


static func point(x: float, z: float) -> Vector3:
	return PartyFrame.right()*x-PartyFrame.ahead()*z


static func spawn(slot: int) -> Vector3:
	return point([-2.02,2.02,-0.92,0.92][slot],2.05 if slot < 2 else 2.97)


func near(f: Fighter) -> bool:
	return f.global_position.distance_to(point(0,1.25)) <= 2.32 and f.global_position.dot(-PartyFrame.ahead()) > 1.0


func closed() -> bool:
	return closing_age >= 0


func menu(slot: int) -> Array:
	var list := []
	for i in items.size():
		if triggers.held(slot,items[i].id) == null:
			list.append(i)
	return list


func _enter(next: int) -> void:
	phase = next
	age = 0


func _use(f: Fighter) -> void:
	if f.state != Fighter.State.FREE or f.rescue_target != null:
		return
	if not near(f):
		if drinks[f.slot] > 0 and f.hp < f.def.max_hp:
			drinks[f.slot] -= 1
			f.heal(f.def.max_hp*0.30)
			note(&"sip",{"at":f.global_position})
		return
	if phase == TRAY and f == payer and age >= TRAY_TICKS:
		if m.result == M.FOOD:
			if triggers.hold(f.slot,items[m.faces[0]]) == null:
				return
		else:
			drinks[f.slot] += 1
		note(&"take")
		_enter(SETTLE)
	elif phase == READY and not closed() and foes.is_empty() and shots.is_empty():
		var cost := m.price()
		if f.gold < cost or not m.roll(menu(f.slot)):
			note(&"reject")
			return
		f.gold -= cost
		payer = f
		_enter(SPIN)
		note(&"pull")


func _show_result() -> void:
	if m.used == M.LIMIT:
		closing_age = 0
	note(&"receipt",{"result":m.result})
	match m.result:
		M.FOOD,M.HEARTS:
			_enter(TRAY)
		M.BAD,M.GOOD:
			mark = payer.global_position
			if m.result == M.GOOD:
				var side := 1 if mark.dot(PartyFrame.right()) < 0 else -1
				var offset := point(side*1.19,0.44)
				if clear_line(mark,mark+offset):
					mark += offset
			_enter(FUSE if m.result == M.BAD else CHUTE)
		_:
			payer.gold += m.refund()
			_enter(SETTLE)


func _deliver_pet() -> void:
	if payer.slot in pets:
		pets[payer.slot].fuses += 1
	else:
		var pet := Pet.new()
		pet.bind(payer)
		add_child(pet)
		pet.global_position = mark
		pets[payer.slot] = pet
	note(&"relit",{"at":mark})
	_enter(SETTLE)


func _advance() -> void:
	age += 1
	if closed():
		closing_age += 1
		if closing_age == 44:
			note(&"shut")
	match phase:
		SPIN:
			if age in STOPS:
				note(&"stop",{"wheel":STOPS.find(age)})
			if age == STOPS[2]:
				_show_result()
		FUSE:
			if age == FUSE_TICKS:
				note(&"detonate",{"at":mark})
				if payer.alive() and payer.global_position.distance_to(mark) <= DANGER:
					deal(payer,mark,payer.def.max_hp*0.30,0.28,0.0,{
						"owner":null,"source":&"hazard","weapon":0,"action":0,"strike":-1})
				_enter(SETTLE)
		CHUTE:
			if age == DROP_TICKS:
				_deliver_pet()
		SETTLE:
			if age >= (87 if m.result == M.JACKPOT else 48):
				_enter(READY)
				_apply_menu()


# This hook runs after movement, inside Battle's open damage / trigger window.
func _separate() -> void:
	super._separate()
	_reached.clear()
	for pet: Pet in pets.values():
		pet.follow()
	var before := phase
	_advance()
	for f in fighters:
		var down := f.input.interact_held
		if down and not _held[f.slot] and before == phase:
			_use(f)
		_held[f.slot] = down


func nearest_fighter(from: Vector3) -> Fighter:
	var best := super.nearest_fighter(from)
	for pet: Pet in pets.values():
		if pet.alive() and (best == null or from.distance_to(pet.global_position) < from.distance_to(best.global_position)):
			best = pet
	return best


func _targets(team: StringName) -> Array:
	var targets := super._targets(team)
	if team != &"crew":
		_append_pets(targets)
	return targets


func _append_pets(targets: Array) -> void:
	for pet: Pet in pets.values():
		if pet.alive():
			targets.append(pet)


func _grid(bodies: Array) -> Dictionary:
	# Only the crew projectile grid gets decoys, never the real player list.
	if bodies.is_same_typed(fighters):
		bodies = bodies.duplicate()
		_append_pets(bodies)
	return super._grid(bodies)


func contact(run: AttackRun, index: int) -> void:
	super.contact(run,index)
	# Spin uses sustained contact, not _targets(). Keep its per-victim clock
	# without putting helpers in the party, even temporarily.
	var strike := run.def.strikes[index]
	var at := run.owner.global_position
	for pet: Pet in pets.values():
		var record: Vector2i = run.struck[index].get(pet,Vector2i.ZERO)
		var close := pet.alive() and at.distance_to(pet.global_position) <= strike.reach+pet.radius()
		record.x = record.x+1 if close and clear_line(at,pet.global_position) else 0
		if record.x >= strike.contact_ticks and ticks >= record.y:
			if deal(pet,at,strike.damage,0,0,{}):
				record.y = ticks+strike.every_ticks
		run.struck[index][pet] = record


func deal(target: Node3D, from: Vector3, amount: float, knockback: float, poise: float, info: Dictionary) -> bool:
	if target is Pet:
		return target.hurt(amount,Vector3.ZERO,knockback,poise,info)
	return super.deal(target,from,amount,knockback,poise,info)
