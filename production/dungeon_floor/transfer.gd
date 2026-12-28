extends "res://floors/dungeon_session.gd"
## Optional transport on the generator's SECRET edge. Empty for the old walkable whitebox.
const Reception = preload("reception.gd")
const Outward = preload("outward.gd")
var outward:Outward
var stops := {}
var plot_themes: Array[StringName] = []
var departure := -1
var _held := {}


func prepare(next:World) -> void:
	stops.clear()
	outward=null
	if not plot_themes.is_empty():
		outward=Outward.new(next,plot_themes[0]==&"mall")
		var link := next.plan.secret()
		for room: int in [link.a,link.b]:
			stops[room]=Reception.new(next.plan,room)
			stops[room].locate(by_lift(),plot_themes[next.plan.rooms[room].plot]==&"mall")


func enter(next:World) -> void:
	if not plot_themes.is_empty():
		if outward==null:
			prepare(next)
		outward.enclose(next)
		for room:int in stops:
			stops[room].enclose(next,by_lift(),plot_themes[next.plan.rooms[room].plot]==&"mall")
	super.enter(next)


func _forget() -> void:
	super._forget()
	departure = -1
	_held.clear()
	if not stops.is_empty():
		outward.reset()
		# Both plugs are restored on a wipe. Only the return room has a blockade.
		world._plugs[1].collision_layer=0
		world.secret_spots.clear()


func leave() -> void:
	outward=null
	stops.clear()
	departure = -1
	super.leave()


func _one_way() -> void:
	if not outward:
		super._one_way()
		return
	var link := world.plan.one_way()
	if outward.stairs:
		outward.carried.clear()
		for fighter in battle.fighters:
			if link_of(fighter)!=link.index:
				continue
			var before := fighter.global_position
			var push := outward.stairs.carry(flat(before))
			if not push.is_zero_approx():
				battle.travel(fighter,World.solid(push)*Battle.DT)
				outward.carried[fighter.slot]=fighter.global_position-before
		super._one_way()
		return
	if outward.arrived:
		outward.arrived=false
		battle.note(&"one_way_passed",{"fighter":battle.fighters[0]})
	var first:Fighter
	if not fighting():
		for fighter in battle.living():
			if link_of(fighter)==link.index and past_line(fighter)<0. and fighter.global_position.distance_to(outward.pool)<=Outward.Water.REACH:
				first=fighter
				break
	outward.wet=outward.wet+1 if first else 0
	if outward.wet>=Outward.Water.STAND:
		outward.wet=0
		outward.turning=true
		battle.note(&"flip",{"fighter":first})


func arrive(spots:Array[Vector3]) -> void:
	for f in battle.fighters:
		f.relocate(spots[f.slot],BattleRoom.ARRIVE_SAFE)
	outward.turning=false
	outward.arrived=true
	gate.reset()
	_track()


func by_lift() -> bool:
	return plot_themes[1] == &"mall"


func at_mall(room: int) -> bool:
	return plot_themes[world.plan.rooms[room].plot] == &"mall"


func accessible(room:int) -> bool:
	return stops.has(room) and (world.plan.rooms[room].plot==1 or world.secret_open)


func stop_of(fighter:Fighter) -> int:
	for room:int in stops:
		if accessible(room) and stops[room].contains(fighter.global_position):
			return room
	return -1


func past_line(fighter:Fighter) -> float:
	var side := stop_of(fighter)
	if side>=0:
		return INF if world.plan.rooms[side].plot==1 else -INF
	return super.past_line(fighter)


func _track() -> void:
	super._track()
	if stops.is_empty():
		return
	var link := world.plan.secret()
	for f in battle.fighters:
		if stop_of(f)>=0:
			_link_of[f.slot]=link.index
	if not world.secret_open:
		seen_links.erase(link.index)


func near_passage(fighter: Fighter) -> bool:
	var side := stop_of(fighter)
	return side>=0 and fighter.alive() and fighter.global_position.distance_to(stops[side].clerk())<=Spot.REACH


func near_gate(fighter: Fighter) -> bool:
	var room := room_of(fighter)
	var link := world.plan.secret()
	if not fighter.alive() or room not in [link.a,link.b]:
		return false
	var door := link.door(room)
	return flat(fighter.global_position).distance_to(door[0]+door[1]*.5) <= Spot.REACH


func _secret() -> void:
	if plot_themes.is_empty():
		super._secret()
		return
	if outward.turning:
		return
	var offered := false
	for f in battle.fighters:
		var pressed := f.input.interact_held and not _held.has(f.slot)
		if f.input.interact_held:
			_held[f.slot] = true
		else:
			_held.erase(f.slot)
		if not pressed or offered or fighting() or departure >= 0 or f.rescue_target != null:
			continue
		if f.state != Fighter.State.FREE:
			continue
		if near_passage(f):
			departure = stop_of(f)
			battle.note(&"passage_talk", {"room":departure, "fighter":f})
			offered = true
		elif not world.secret_open and room_of(f)==world.plan.secret().a and near_gate(f):
			battle.note(&"passage_closed", {"fighter":f})
			offered = true


func finish_passage(confirmed: bool,landings:Array[Vector3]=[]) -> bool:
	var from := departure
	departure = -1
	if not confirmed or world == null or left or fighting() or not accessible(from):
		return false
	var link := world.plan.secret()
	if not landings.is_empty():
		var dock:Reception=stops[link.other(from)]
		if landings.size()!=battle.fighters.size() or not landings.all(dock.contains):
			return false
	# Called after the last travel frame, never on approach, dialogue or confirmation.
	if not world.secret_open:
		if from!=link.b:
			return false
		world.open_secret()
	place_party(link.other(from),true,landings)
	seen_links[link.index] = true
	return true


func release_inputs() -> void:
	# A different seat may confirm. Require a release from every held button.
	for f in battle.fighters:
		_held[f.slot]=true


func place_party(room: int,inside:=false,landings:Array[Vector3]=[]) -> void:
	if inside and not accessible(room):
		return
	var door := world.plan.secret().door(room)
	var side := door[1].orthogonal()
	for f in battle.fighters:
		var lane := (f.slot%2-.5)*.96 if battle.fighters.size()>1 else 0.
		var row := f.slot/2-.5 if battle.fighters.size()>2 else 0.
		var to := door[0]+side*lane+door[1]*(BattleRoom.ARRIVE_DEPTH+.86*row)
		var spot: Vector3 = stops[room].arrival(f.slot,battle.fighters.size()) if inside else World.solid(to)
		if inside and not landings.is_empty():
			spot=landings[f.slot]
		f.relocate(spot,BattleRoom.ARRIVE_SAFE)
		f.facing = spot.direction_to(stops[room].clerk()) if inside else -World.solid(door[1])
	gate.reset()
	_ahead_ticks = 0
	_track()
	_one_way()
