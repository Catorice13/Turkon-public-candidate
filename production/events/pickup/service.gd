extends "res://combat/battle.gd"
## One physical step moves the line 5 cm. +x is screen right, +z is the apron.
enum { WAIT, RUN, RESULT, TAKEN }
enum { QUEUED, BELT, SENT, DONE }
const Card = preload("card.gd")
const PAD := 3.42
const PAD_R := 1.38
const HALF := 5.4
const TURN := 3.0/PI
const STRAIGHT := 216
const BEND := 60
const PASS := STRAIGHT+2*BEND
const LAP := PASS+STRAIGHT
const BRAKE := 42
const SPACE := 38
const GATE := 0.86
const TRAY := 0.49
const ARRIVE := 23
const RETURN := 37
const CLEAR := 78

class Dish:
	var id: int
	var food: int
	var wave: int
	var fake: bool
	var due: int
	var progress := 0
	var state := QUEUED
	var pos := Vector2.ZERO
	var laps := 0
	var gate := -1
	var slot := -1
	var sent := -1
	var bumped := -100
	var correct := false

var dishes: Array[Dish] = []
var phase := WAIT
var age := 0
var score := 0
var gathered := 0
var card: Card
var direction := 1
var clock := 0
var braking := 0
var belt_offset := 0.0
var errors := 0
var _last_feed := -SPACE
var _held := [false,false,false,false]
var _spent := {}
var _glanced := {}


static func point(x: float,z: float) -> Vector3:
	return PartyFrame.right()*x-PartyFrame.ahead()*z


static func flat(p: Vector3) -> Vector2:
	return Vector2(p.dot(PartyFrame.right()),-p.dot(PartyFrame.ahead()))


static func track(tick: float) -> Vector2:
	var i := fposmod(tick,LAP)
	var side := 1.0 if i < LAP/2 else -1.0
	i = fmod(i,LAP/2)
	if i <= STRAIGHT:
		return Vector2(side*(i*0.05-HALF),TURN*(side-1))
	var angle := PI*(i-STRAIGHT)/BEND
	return Vector2(side*(HALF+TURN*sin(angle)),TURN*(side*cos(angle)-1))


func setup(order: Card) -> void:
	shared_view = false
	card = order
	direction = card.direction
	for i in card.food.size():
		var dish := Dish.new()
		dish.id = i
		dish.food = card.food[i]
		dish.wave = card.waves[i]
		dish.due = card.times[i]
		dish.fake = dish.food >= card.ports
		dishes.append(dish)


func travel(body: CharacterBody3D, motion: Vector3) -> void:
	super.travel(body,motion)
	var at := flat(body.global_position)
	body.global_position = point(clampf(at.x,-6.42,6.42),clampf(at.y,1.26,5.98))


func tier() -> int:
	return card.tier(score)


func bonus() -> int:
	if tier() == 0:
		return 0
	return maxi(0,int(card.mode != Card.STANDARD)+int(card.mode == Card.BOTH)-errors)


func step(frames: Array) -> void:
	super.step(frames)
	age += 1
	var claimant := -1
	for f in fighters:
		var held := f.input.interact_held
		if held and not _held[f.slot] and near_bell(f) and claimant < 0:
			claimant = f.slot
		_held[f.slot] = held
	match phase:
		WAIT:
			gathered = gathered+1 if not fighters.is_empty() and fighters.all(near_bell) else 0
			if gathered >= (1 if fighters.size() == 1 else 90):
				phase = RUN
				age = 0
				shots.clear()
				note(&"ring",{"at":point(0,PAD)})
		RUN:
			_drive()
			for d in dishes:
				_advance(d)
			if dishes.all(func(d): return d.state == DONE):
				phase = RESULT
				age = 0
				note(&"result",{"tier":tier(),"score":score,"bonus":bonus(),"at":point(0,PAD)})
		RESULT:
			if tier() > 0 and age >= 50 and claimant >= 0:
				phase = TAKEN
				age = 0
				note(&"claimed",{"slot":claimant,"tier":tier(),"bonus":bonus(),"at":point(0,PAD)})


func near_bell(f: Fighter) -> bool:
	return f.state == Fighter.State.FREE and f.global_position.distance_to(point(0,PAD)) <= PAD_R


func _drive() -> void:
	# Pause the dispatch clock, not the attack or delivery clocks. A late plate
	# must clear the visible turn before we can change the motor's direction.
	if clock == card.turn_at and direction == card.direction and braking == 0:
		if dishes.any(func(d): return d.state == BELT):
			belt_offset += direction
			return
		braking = BRAKE
		note(&"clutch",{"at":point(0,0)})
	if braking > 0:
		if braking == BRAKE/2:
			direction *= -1
			note(&"reverse",{"at":point(0,0)})
		belt_offset += direction*smoothstep(3,20,absf(braking-BRAKE/2))
		braking -= 1
		return
	belt_offset += direction
	clock += 1
	if age-_last_feed < SPACE:
		return
	# A missed tray waits in the back kitchen for a clear gap. New waves always
	# keep their spacing, including the last three plates of a four-seat run.
	var retry: Dish
	for d in dishes:
		if d.state != QUEUED:
			continue
		if d.laps == 0:
			if d.due <= clock:
				_feed(d)
				return
			if d.due-clock < SPACE:
				return
		elif age >= d.due and (retry == null or d.due < retry.due):
			retry = d
	if retry != null and not (clock <= card.turn_at and card.turn_at-clock < PASS):
		_feed(retry)


func _feed(d: Dish) -> void:
	_last_feed = age
	d.progress = -1
	d.state = BELT
	note(&"feed",{"at":point(-direction*HALF,-TURN),"id":d.id})


func _advance(d: Dish) -> void:
	if d.state == BELT:
		d.progress += 1
		d.pos = track(d.progress-BEND)
		d.pos.x *= direction
		if d.progress == PASS:
			d.laps += 1
			d.state = DONE
			if not d.fake:
				if d.laps == 1:
					d.state = QUEUED
					d.due = age+STRAIGHT
				note(&"again" if d.laps == 1 else &"miss",{"at":point(direction*HALF,-TURN),"id":d.id})
	elif d.state == SENT:
		var t := ticks-d.sent
		var at := point(card.window_x(d.gate),-1.7)
		if t == ARRIVE:
			d.correct = d.gate == d.food
			errors += int(d.fake)
			score += int(d.correct)
			note(&"served" if d.correct else &"wrong",{"at":at,"id":d.id})
		if not d.correct and t == RETURN:
			note(&"reject",{"at":at,"id":d.id})
		if t >= CLEAR:
			d.state = DONE


func push(d: Dish, slot: int, action: int) -> bool:
	if phase != RUN or d.state != BELT or d.pos.y != 0 or _spent.has(action):
		return false
	var at := point(d.pos.x,0)
	var gate := clampi(roundi((d.pos.x-card.window_x(0))/card.pitch),0,card.ports-1)
	if absf(card.window_x(gate)-d.pos.x) > GATE:
		if not _glanced.has(action):
			_glanced[action] = true
			d.bumped = ticks
			note(&"rim",{"at":at})
		return false
	_spent[action] = true
	d.state = SENT
	d.sent = ticks
	d.gate = gate
	d.slot = slot
	note(&"push",{"at":at,"id":d.id,"slot":slot})
	return true


# Trays aren't foes. Test the same swept blade as Battle without producing a Hit.
func strike(run: AttackRun,index: int) -> int:
	var hold := super.strike(run,index)
	var s := run.def.strikes[index]
	if phase != RUN or not run.committed or not run.owner is Fighter or _spent.has(run.id):
		return hold
	if s.shape in [StrikeDef.Shape.SHOT,StrikeDef.Shape.CONTACT] or s.beam != null:
		return hold
	var origin := run.owner.global_position
	for d in dishes:
		if d.state != BELT or d.pos.y != 0:
			continue
		if WeaponPath.touches(origin,run.owner.facing,s,WeaponPath.phase(s,run.clock-1),
				WeaponPath.phase(s,run.clock),point(d.pos.x,0),TRAY):
			if push(d,run.owner.slot,run.id):
				break
	return hold


func _step_shots() -> void:
	if phase == RUN:
		for shot in shots:
			if shot.over or shot.cause != null or shot.deed == null or not shot.owner is Fighter \
					or shot.warning > 0 or shot.def.arc_height > 0 or _spent.has(shot.action_id):
				continue
			for d in dishes:
				if d.state != BELT or d.pos.y != 0:
					continue
				if _in_way(shot,shot.at,shot.at+shot.flight*DT,point(d.pos.x,0),TRAY):
					push(d,shot.owner.slot,shot.action_id)
					shot.over = true
					break
	super._step_shots()
