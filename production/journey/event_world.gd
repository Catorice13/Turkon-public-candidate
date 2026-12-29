extends "../room_props/prop_world.gd"
## Replace a shrine or chest before either scenery builder runs. Keep the map's room kind.
const Stamp = preload("../events/seat_mark.gd")
const Activity = preload("../events/activity.gd")
const Tide = preload("../events/mirror_tide/tide.gd")
const Shadow = preload("../events/borrow_shadow/encounter.gd")
const Bun = preload("../events/giant_bun/encounter.gd")
const Slots = preload("../events/food_slots/encounter.gd")
const Pickup = preload("../events/pickup/service.gd")
const Scale = preload("../rewards/morning_scale/encounter.gd")
const SCALE_ID := &"morning.reward.scale.01"
const POOL := {&"morning": [&"catch", &"shadow", &"bun"], &"mall": [&"pickup", &"slots"]}
const TITLES := {&"catch":"逮住你了", &"shadow":"借个影儿", &"bun":"大白胖肉包",
		&"pickup":"请取餐，别取错", &"slots":"食来运转", SCALE_ID:"扁担秤"}
const VIEWS := {
	&"catch": preload("../events/mirror_tide/view.gd"),
	&"shadow": preload("../events/borrow_shadow/view.gd"),
	&"bun": preload("../events/giant_bun/view.gd"),
	&"pickup": preload("../events/pickup/view.gd"),
	&"slots": preload("../events/food_slots/view.gd"),
	SCALE_ID: preload("../rewards/morning_scale/view.gd"),
}
var themes: Array[StringName]
var invitations: Array[Invitation] = []
var scale_stop: Invitation
var _drawn := [0, 0]


class Invitation extends Spot:
	var id: StringName
	var room_seed: int
	var layout_index := -1
	var rules: Activity
	var receipts := {}
	var label: Label3D
	var stamp: MeshInstance3D
	var resume_at: Vector3

	func place(piece: Node3D) -> void:
		stamp = Stamp.make(2)
		piece.add_child(stamp)
		stamp.position = at + Vector3.UP * .045
		stamp.scale = Vector3.ONE * 3.6
		label = Label3D.new()
		piece.add_child(label)
		label.position = at + Vector3.UP * 2.56
		label.layers = preload("../morning_room/view/mirror.gd").REAL
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 56
		label.pixel_size = .005
		label.outline_size = 12
		label.modulate = Color("fff1b8")
		label.outline_modulate = Color("203437")
		label.text = TITLES[id]

	func start(host: Activity.Host, stage: Node) -> void:
		if rules:
			rules.reparent(stage, false)
			rules.process_mode = Node.PROCESS_MODE_INHERIT
			host.activity = rules
			if rules is Bun and is_instance_valid(rules.idol):
				rules.idol.reparent(host, false)
				host.foes.append(rules.idol)
			return
		match id:
			SCALE_ID:
				var scale_room := Scale.new(host)
				scale_room.setup(layout_index)
				resume_at = Scale.point(scale_room.layout.spawn(0))
				rules = scale_room
			&"catch":
				var tide := Tide.new(host)
				tide.setup(Tide.CATCH, 1, room_seed % 14)
				resume_at = Tide.point(tide.entry(0))
				rules = tide
			&"shadow":
				var shadow := Shadow.new(host)
				shadow.setup(room_seed % Shadow.MAPS.size())
				resume_at = Shadow.point(Shadow.ENTRY)
				rules = shadow
			&"pickup":
				var service := Pickup.new(host)
				var rng := RandomNumberGenerator.new()
				rng.seed = room_seed
				service.setup(Pickup.Card.draw(1, rng))
				resume_at = Pickup.point(0, 5.63)
				rules = service
			&"slots":
				var slots := Slots.new(host)
				slots.trial = true
				slots.setup(room_seed)
				var menu := []
				for item in Slots.FOODS:
					if host.triggers.held(0, item.id) == null:
						menu.append(item.id)
				if menu.size() == 3:
					slots.set_menu(menu)
				resume_at = Slots.spawn(0)
				rules = slots
			&"bun":
				var bun := Bun.new(host)
				bun.setup(room_seed, "random")
				resume_at = bun.spawn(0)
				rules = bun
		stage.add_child(rules)

	func can_leave() -> bool:
		if not rules or not rules.fighters[0].alive():
			return false
		if rules is Scale:
			return true
		if rules is Bun:
			return not rules.draw.locked() and rules.draw.phase != Bun.Draw.REVEALING
		if rules is Tide:
			return rules.phase in [Tide.WAIT, Tide.REVEAL, Tide.CLAIMED, Tide.MISSED]
		if rules is Shadow:
			return rules.phase in [Shadow.WAIT, Shadow.PLAY, Shadow.READY, Shadow.TAKEN]
		if rules is Pickup:
			return rules.phase != Pickup.RUN
		return rules.phase in [Slots.READY, Slots.TRAY]

	func finished() -> bool:
		if rules is Scale:
			return rules.claimant >= 0
		if rules is Bun:
			return rules.draw.phase == Bun.Draw.DONE
		if rules is Tide:
			return rules.phase == Tide.CLAIMED
		if rules is Shadow:
			return rules.phase == Shadow.TAKEN
		if rules is Pickup:
			return rules.phase == Pickup.TAKEN or (rules.phase == Pickup.RESULT and rules.tier() == 0)
		return rules.closed() and rules.phase == Slots.READY

	func record(event: Dictionary) -> bool:
		if event.kind != &"claimed":
			return false
		var number: int = event.get("ticket", event.get("pull", event.get("box", 0)))
		if receipts.has(number):
			return false
		receipts[number] = {"slot": event.get("slot", 0), "tier": event.get("tier", 0),
			"bonus": event.get("bonus", 0), "food": event.get("food", &""),
			"result": event.get("result", -1)}
		return true

	func store(owner: Node) -> void:
		var host := rules.battle
		host.activity = null
		used = finished()
		held.clear()
		if used:
			label.text = TITLES[id] + " · 已结束"
			label.modulate = Color("e3e6df")
			stamp.hide()
			rules.free()
			rules = null
			return
		resume_at = host.fighters[0].position
		rules.forget_attacks()
		if rules is Scale:
			rules.clear_tape()
		if rules is Tide:
			rules.gathering = 0
		if rules is Bun and is_instance_valid(rules.idol):
			host.foes.erase(rules.idol)
			rules.idol.reparent(rules, false)
		rules.process_mode = Node.PROCESS_MODE_DISABLED
		rules.reparent(owner, false)
		label.text = TITLES[id] + " · 继续"


func _fit(room: Plan.Room) -> void:
	var theme := themes[room.plot]
	if room.kind == Plan.Kind.REWARD and theme == &"morning" and not scale_stop:
		scale_stop = _invite(room, SCALE_ID)
	elif room.kind == Plan.Kind.EVENT and POOL.has(theme):
		var choices: Array = POOL[theme]
		var first := hash([plan.seed_used, theme, "events"])
		var id: StringName = choices[posmod(first + _drawn[room.plot], choices.size())]
		_drawn[room.plot] += 1
		invitations.append(_invite(room, id))
	else:
		super._fit(room)


func _invite(room: Plan.Room, id: StringName) -> Invitation:
	var stop := Invitation.new(&"activity", solid(sheet.fittings[room.index].center), room.index)
	stop.id = id
	stop.room_seed = hash([plan.seed_used, room.index, stop.id])
	spots.append(stop)
	return stop
