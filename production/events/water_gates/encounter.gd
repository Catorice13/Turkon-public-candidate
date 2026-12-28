extends "res://combat/battle.gd"
## Screen-aligned wet stone. Water between banks is never walkable.
enum { FIRE, SUN, CAKE }
enum { ACTIVE, REVEAL, CLAIMED, CLOSED }
const RADIUS := 0.78
const MOUTH := 0.59
const OVEN := Vector2(-5.35,-3.62)
const SOURCE := Vector2(-6.38,-2.63)
const FLAME_REACH := 1.58
const NO_DOOR := Vector2.INF
var scene := 0
var phase := ACTIVE
var age := 0
var start: Vector2
var banks: Array[Rect2] = []
var fixtures: Array[Vector2] = []
var lit: Array[bool] = []
var doors: Array[Vector2] = [NO_DOOR,NO_DOOR]
var facing: Array[Vector2] = [Vector2.ZERO,Vector2.ZERO]
var fired := [-100,-100]
var holding := false
var fire := false
var beams_2d: Array[Vector2] = []
var beam_drift := 0.0
var steady := 0
var cake := OVEN
var rolling := Vector2.DOWN
var flight := -1.0
var laps := 0
var prize: Vector2
var _arrival := -1
var _cake_arrival := -1
var _island := 0
var _held := false
var _pending: Array[Dictionary] = []


static func point(p: Vector2) -> Vector3:
	return PartyFrame.right()*p.x-PartyFrame.ahead()*p.y


static func flat(p: Vector3) -> Vector2:
	return Vector2(p.dot(PartyFrame.right()),-p.dot(PartyFrame.ahead()))


func setup(index: int) -> void:
	assert(index in [FIRE,SUN,CAKE] and banks.is_empty())
	shared_view = false
	scene = index
	match scene:
		FIRE:
			banks.assign([Rect2(-7.55,-3.55,4.35,8.25),Rect2(-2.05,-5,4.5,4.51),
					Rect2(-1.95,1.05,4.05,4.05),Rect2(3.61,-3.72,3.96,7.45)])
			start = Vector2(-5.4,2.56)
			fixtures.assign([Vector2(-5.42,-1.73),Vector2(0.2,-3.78),Vector2(0.1,3.81),Vector2(5.62,-1.68)])
		SUN:
			banks.assign([Rect2(-7.55,-4.79,15.1,4.32),Rect2(-6.06,0.68,5.22,4.39),
					Rect2(0.46,0.73,6.85,4.03)])
			start = Vector2(-3.97,-1.54)
			fixtures.assign([Vector2(-0.65,-2.63),Vector2(-2.38,3.25),Vector2(4.91,1.89)])
		CAKE:
			banks.assign([Rect2(-7.55,-4.92,4.4,9.84),Rect2(-1.91,-4.8,9.46,4.24),
					Rect2(-1.91,0.62,9.46,4.34)])
			start = Vector2(-4.21,3.25)
			fixtures.assign([Vector2(2.03,-2.62),Vector2(4.38,2.79)])
	lit.resize(fixtures.size())
	lit.fill(false)
	lit[0] = scene == FIRE
	var wall := StaticBody3D.new()
	wall.rotation.y = PartyFrame.YAW
	wall.collision_mask = 0
	add_child(wall)
	for p in fixtures:
		_post(wall,p,0.48 if scene == FIRE else 0.39)
	if scene != FIRE:
		_post(wall,SOURCE if scene == SUN else OVEN,0.76)


func _post(wall: StaticBody3D,p: Vector2,r: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = 2.5
	var part := CollisionShape3D.new()
	part.shape = shape
	part.position = Vector3(p.x,0.73,p.y)
	wall.add_child(part)


func bank(p: Vector2,margin := 0.0) -> int:
	for i in banks.size():
		if banks[i].grow(-margin).has_point(p):
			return i
	return -1


func travel(body: CharacterBody3D,motion: Vector3) -> void:
	# Even a dash longer than a channel stays on its starting bank. Only
	# _cross can change this index, and it rechecks the entire destination.
	var safe := banks[_island].grow(-fighters[0].radius()-0.055)
	super.travel(body,motion)
	var p := flat(body.global_position)
	body.global_position = point(p.clamp(safe.position,safe.end))


func paired() -> bool:
	return doors[0].is_finite() and doors[1].is_finite()


func floor_ok(p: Vector2) -> bool:
	if not p.is_finite() or bank(p,RADIUS+0.08) < 0:
		return false
	if scene != FIRE and p.distance_to(SOURCE if scene == SUN else OVEN) < 1.56:
		return false
	for at in fixtures:
		if p.distance_to(at) < 1.29:
			return false
	return true


func allowed(id: int,p: Vector2) -> bool:
	return phase == ACTIVE and id in [0,1] and floor_ok(p) and p.distance_to(doors[1-id]) >= RADIUS*2.1


func cast(id: int,p: Vector2,direction := Vector2.ZERO) -> bool:
	if not allowed(id,p) or not direction.is_finite():
		return false
	doors[id] = p
	facing[id] = direction.normalized()
	fired[id] = ticks+1
	if _arrival == id:
		_arrival = -1
	if _cake_arrival == id:
		_cake_arrival = -1
	if fire and not _near_flame():
		fire = false
		_pending.append({"kind":&"hiss","at":fighters[0].global_position})
	_pending.append({"kind":&"cast","at":point(p),"door":id})
	return true


func close_pair() -> void:
	doors.fill(NO_DOOR)
	facing.fill(Vector2.ZERO)
	_arrival = -1
	_cake_arrival = -1
	holding = false
	fire = false
	beams_2d.clear()
	_pending.clear()


func dismiss() -> void:
	close_pair()
	phase = CLOSED


func step(frames: Array) -> void:
	if phase == CLOSED:
		return
	# The borrowed device has no weapon instance or inventory identity.
	var cmd := InputFrame.new()
	if not frames.is_empty():
		cmd.move = frames[0].move.limit_length(1.0)
		cmd.aim = frames[0].aim
		cmd.dodge = frames[0].dodge
		cmd.interact_held = frames[0].interact_held
	var tap := cmd.interact_held and not _held
	_held = cmd.interact_held
	var f := fighters[0]
	var before := flat(f.global_position)
	if cmd.aim != Vector3.ZERO and phase == ACTIVE:
		f.look = 2
	super.step([cmd])
	age += 1
	for e in _pending:
		note(e.kind,e)
	_pending.clear()
	if phase == REVEAL:
		if tap and age >= 52 and flat(f.global_position).distance_to(prize) < 1.65:
			phase = CLAIMED
			age = 0
			note(&"claimed",{"at":point(prize),"slot":0})
		return
	if phase != ACTIVE:
		return
	if paired():
		_cross(f,before)
	match scene:
		FIRE: _lanterns(flat(f.global_position))
		SUN: _light()
		CAKE: _fly()
	if lit.has(false) or (scene == SUN and steady < 42):
		return
	# Raise the box on the player's current bank before taking away the gun.
	prize = _landing(flat(f.global_position))
	phase = REVEAL
	close_pair()
	age = 0
	note(&"complete",{"at":point(prize)})


func _landing(p: Vector2) -> Vector2:
	var best := banks[_island].get_center()
	var distance := INF
	var rect := banks[_island].grow(-0.82)
	for j in 13:
		for k in 9:
			var q := rect.position+rect.size*Vector2(j/12.0,k/8.0)
			if not floor_ok(q):
				continue
			var cost := absf(p.distance_to(q)-1.38)+0.16*absf(q.y-p.y+0.3)
			if cost < distance:
				distance = cost
				best = q
	return best


func _mouth(a: Vector2,b: Vector2,blocked: int) -> int:
	if not paired():
		return -1
	for i in 2:
		if i == blocked:
			continue
		var q := Geometry2D.get_closest_point_to_segment(doors[i],a,b) if a != b else a
		if q.distance_to(doors[i]) <= MOUTH:
			return i
	return -1


func _cross(f: Fighter,previous: Vector2) -> void:
	if _arrival != -1 and previous.distance_to(doors[_arrival]) > RADIUS:
		_arrival = -1
	var at := _mouth(previous,flat(f.global_position),_arrival)
	if at < 0 or not floor_ok(doors[1-at]):
		return
	_arrival = 1-at
	_island = bank(doors[_arrival])
	f.global_position = point(doors[_arrival])
	var out := facing[_arrival]
	if out != Vector2.ZERO:
		f.dodge_dir = point(out)
		f.facing = f.dodge_dir
		f.steer = f.dodge_dir*f.steer.length()
		f.velocity = f.dodge_dir*f.velocity.length()
	f.trail.clear()
	f.reset_physics_interpolation()
	note(&"cross",{"at":f.global_position,"entry":at,"from_at":point(doors[at])})


func _lanterns(p: Vector2) -> void:
	for i in fixtures.size():
		if p.distance_to(fixtures[i]) > FLAME_REACH:
			continue
		if lit[i] and not fire:
			fire = true
			note(&"ember",{"at":point(fixtures[i])})
		elif not lit[i] and fire:
			lit[i] = true
			note(&"bloom",{"at":point(fixtures[i]),"index":i})


func _near_flame() -> bool:
	var p := flat(fighters[0].global_position)
	for i in fixtures.size():
		if lit[i] and p.distance_to(fixtures[i]) <= FLAME_REACH:
			return true
	return false


func _light() -> void:
	# The sun crosses open water; the first aperture intercepts it. A beam
	# that returns to the same aperture is already on a closed optical path.
	var head := SOURCE+Vector2.RIGHT*0.68
	var tip := Vector2(banks[0].end.x,SOURCE.y)
	var hit := -1
	if paired():
		for i in 2:
			var p := doors[i]
			if p.x > head.x and p.x < tip.x and absf(p.y-head.y) < MOUTH:
				hit = i
				tip.x = p.x
	beams_2d.assign([head,tip])
	beam_drift = 0.0
	if hit >= 0:
		beam_drift = doors[hit].y-SOURCE.y
		var out := 1-hit
		var dir := facing[out] if facing[out] != Vector2.ZERO else Vector2.RIGHT
		head = doors[out]
		var span := 32.0
		for axis in 2:
			if absf(dir[axis]) > 0.00001:
				var edge := signf(dir[axis])*(7.55 if axis == 0 else 5.07)
				span = minf(span,(edge-head[axis])/dir[axis])
		var exit_point := head+dir*span
		var nearest := Geometry2D.get_closest_point_to_segment(doors[hit],head,exit_point)
		if nearest.distance_to(doors[hit]) <= MOUTH:
			exit_point = nearest
		beams_2d.append_array([head,exit_point])
	for i in fixtures.size():
		var on := false
		var p := fixtures[i]
		for j in range(0,beams_2d.size(),2):
			var q := Geometry2D.get_closest_point_to_segment(p,beams_2d[j],beams_2d[j+1])
			on = on or p.distance_to(q) < 0.43
		if on and not lit[i]:
			note(&"bloom",{"at":point(p),"index":i})
		lit[i] = on
	steady = steady+1 if not lit.has(false) else 0


func _fly() -> void:
	var dt := DT*(0.20 if holding else 1.0)
	flight += dt
	if flight < 0:
		return
	if flight <= dt:
		note(&"flip",{"at":point(OVEN)})
	var old := cake
	cake += rolling*dt*2.15
	if _cake_arrival >= 0 and old.distance_to(doors[_cake_arrival]) > RADIUS:
		_cake_arrival = -1
	var hit := _mouth(old,cake,_cake_arrival)
	if hit >= 0:
		_cake_arrival = 1-hit
		cake = doors[_cake_arrival]
		if facing[_cake_arrival] != Vector2.ZERO:
			rolling = facing[_cake_arrival]
		note(&"skip",{"at":point(cake),"entry":hit,"from_at":point(doors[hit])})
	for i in fixtures.size():
		if not lit[i] and cake.distance_to(fixtures[i]) < 0.76:
			lit[i] = true
			note(&"gong",{"at":point(fixtures[i]),"index":i})
	if bank(cake) < 0 or flight > 18.0:
		note(&"plop",{"at":point(cake),"way":rolling})
		flight = -1.05
		cake = OVEN
		rolling = Vector2.DOWN
		_cake_arrival = -1
		laps += 1
		lit.fill(false)
