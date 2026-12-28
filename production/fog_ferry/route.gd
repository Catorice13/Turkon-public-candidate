extends RefCounted
## This isolated stop represents an already discovered, two-way secret.
enum {WALK, TALK, TRAVEL}
var state := WALK
var mall := false
var lift := false
var seats: Array[int] = []


func setup(at_mall: bool, by_lift: bool, party: int) -> void:
	mall=at_mall
	lift=by_lift
	seats.resize(clampi(party,1,4))


func interact(near: bool) -> void:
	if state==WALK and near:
		state=TALK
	elif state==TALK:
		seats.fill(0)
		if not lift and seats.size()>1:
			seats[randi_range(0,2) if seats.size()==3 else 1]=1
			if seats.size()==4:
				seats[3]=1
		state=TRAVEL


func cancel() -> void:
	if state==TALK:
		state=WALK


func arrive() -> void:
	if state==TRAVEL:
		mall=not mall
		state=WALK
