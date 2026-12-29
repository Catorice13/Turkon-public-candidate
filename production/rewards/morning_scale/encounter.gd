extends "../../events/activity.gd"
const Layout = preload("layout.gd")
const DELAY := 120
const HOLD := 30
const DELIVERY := 95
const REACH := 1.35
var layout: Layout
var locked := 0
var hold := [0,0]
var weight := 0
var age := -1
var claimant := -1
var taken := -1
var past := {}
var _history := {}
var _held := [false,false,false,false]
var _landed := false

class Tape:
	var points := PackedVector3Array()
	var weights := PackedByteArray()
	func _init() -> void:
		points.resize(DELAY)
		points.fill(Vector3.INF)
		weights.resize(DELAY)


static func point(p: Vector2) -> Vector3:
	return PartyFrame.right()*p.x-PartyFrame.ahead()*p.y


static func flat(p: Vector3) -> Vector2:
	return Vector2(p.dot(PartyFrame.right()),-p.dot(PartyFrame.ahead()))


func setup(which: int) -> void:
	layout = Layout.new(which)
	var quay := StaticBody3D.new()
	quay.collision_layer = WALL
	quay.rotation.y = PartyFrame.YAW
	add_child(quay)
	var h := Layout.HALF
	for d in [-1,1]:
		_wall(quay,Vector2((h.x+0.25)*d,0),Vector2(0.5,2*h.y+1))
		_wall(quay,Vector2(0,(h.y+0.25)*d),Vector2(2*h.x+1,0.5))
	_wall(quay,Vector2(0,-3.04),Vector2(5.08,1.51))
	for block in layout.blocks:
		_wall(quay,block.origin,block.get_scale(),block.get_rotation())


func _wall(body: StaticBody3D, center: Vector2, size: Vector2, angle := 0.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x,2.0,size.y)
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position = Vector3(center.x,0.8,center.y)
	node.rotation.y = -angle
	body.add_child(node)


func solved() -> bool:
	return age >= 0


func add_fighter(fighter: Fighter, at: Vector3) -> void:
	super.add_fighter(fighter,at)
	if solved():
		return
	layout.arrange(fighters.size())
	clear_tape()


func clear_tape() -> void:
	# Only physical contact is transient. A locked pair or pending box survives a visit.
	hold.fill(0)
	weight = 0
	_held.fill(false)
	_history.clear()
	past.clear()


func _pad(p: Vector3) -> int:
	var q := flat(p)
	for i in layout.pads.size():
		if q.distance_squared_to(layout.pads[i]) <= Layout.RADIUS*Layout.RADIUS:
			return 1 << i
	return 0


func step(frames: Array) -> void:
	super.step(frames)
	if not solved():
		_weigh()
	else:
		age += 1
		if taken >= 0:
			taken += 1
		if age >= DELIVERY and not _landed:
			_set_down()
	for f in fighters:
		var pressed: bool = f.input.interact_held and not _held[f.slot]
		_held[f.slot] = f.input.interact_held
		if pressed and age >= DELIVERY and claimant < 0 and f.state == Fighter.State.FREE and f.rescue_target == null:
			var at := point(layout.landing)
			var lip := at.move_toward(f.global_position,0.58)
			if f.global_position.distance_to(at) <= REACH and battle.clear_line(f.global_position,lip):
				claimant = f.slot
				taken = 0
				note(&"claimed",{"slot":claimant,"at":at})


func _set_down() -> void:
	# Never spawn a solid collider on top of someone who was already there.
	for f in fighters:
		if f.global_position.distance_to(point(layout.landing)) < 0.88:
			return
	var crate := StaticBody3D.new()
	crate.collision_layer = WALL
	crate.collision_mask = 0
	crate.rotation.y = PartyFrame.YAW
	add_child(crate)
	_wall(crate,layout.landing,Vector2(0.9,0.64),0.188)
	_landed = true


func _weigh() -> void:
	var old := weight
	weight = 0
	var bodies := 0
	var together := not fighters.is_empty()
	past.clear()
	for f in fighters:
		if not f.alive():
			_history.erase(f.slot)
			together = false
			continue
		var p := f.global_position
		var bit := _pad(p) if f.state != Fighter.State.DODGE else 0
		if bit == 0 or bodies & bit:
			together = false
		bodies |= bit
		weight |= bit
		if not _history.has(f.slot):
			if bit == 0:
				continue
			_history[f.slot] = Tape.new()
		# A recorded step can exert weight but never creates a combat body or input.
		var tape: Tape = _history[f.slot]
		var cursor := ticks%DELAY
		if tape.points[cursor].is_finite():
			past[f.slot] = tape.points[cursor]
			weight |= tape.weights[cursor]
		tape.points[cursor] = p
		tape.weights[cursor] = bit
	for i in layout.pads.size():
		if (old ^ weight) & (1 << i) and not locked & (1 << (i/2)):
			note(&"pan",{"at":point(layout.pads[i]),"down":bool(weight & (1 << i))})
	for pair in layout.pads.size()/2:
		if locked & (1 << pair):
			continue
		var mask := 3 << (2*pair)
		hold[pair] = hold[pair]+1 if together and weight & mask == mask else 0
		if hold[pair] == HOLD:
			locked |= 1 << pair
			note(&"level",{"at":point(Layout.RACK)})
	if locked == (1 << (layout.pads.size()/2))-1:
		age = 0
		_history.clear()
