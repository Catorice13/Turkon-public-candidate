extends "../room_layouts/connected.gd"
## Single-seat adapter. The connected floor still owns the only dungeon, clock and camera.
const SILVER := "res://_journey_local/silver/companion.tscn"
const Encounters = preload("encounters.gd")
const Clusters = preload("prop_clusters.gd")
const EventWorld = preload("event_world.gd")
const EventStage = preload("event_stage.gd")
const Loot = preload("loot.gd")
const LootView = preload("loot_view.gd")
var wallet: Loot.Piles.Wallet
var loot: Loot
var loot_view: LootView
var _mint: LootView.Metal
var activity: EventStage
var escort: Node3D
var first_seed: int
var loadout: Dictionary
var _starting_seats: int
var _handoff := true
var _hidden_trip := false
var _scale_order: Array[int] = []
var _last_scale := -1


class RunSession extends PreviewSession:
	var first_fight := true

	func _watch_doors() -> void:
		super._watch_doors()
		if not current:
			return
		var index: int = world.battle_rooms.find_key(current)
		var fit := world.sheet.fittings[index]
		var pack := fit.encounter as Encounters.Pack
		if not pack:
			return
		# Door arbitration has committed, but the initial wave gap has not elapsed.
		if first_fight and pack.opening:
			pack = pack.opening
			current.waves.clear()
			for wave in pack.waves:
				current.waves.append(wave.foes)
			if walks.has(index):
				_guide(current, Waterway)
			elif fit is Tea:
				_guide(current, Towpath)
		first_fight = false
		print("THREAT room=", index + 1, " ", pack.density, " ground=", pack.ground,
				" base=%.3f target=%.3f actual=%.2f" % [pack.base, pack.target, pack.quarters * .25],
				" waves=", current.waves.map(func(row): return row.size()))


func _new_session() -> PreviewSession:
	return RunSession.new(EventStage.Host.new())


func _make_world() -> World:
	var made := EventWorld.new()
	made.themes = stops.plot_themes
	made.melee_contact.connect(BreakView.contact.bind(effects, camera))
	return made


func _fit_jobs() -> Array[Array]:
	var jobs := super._fit_jobs()
	jobs.append(["事件邀约", _invitations])
	return jobs


func _invitations() -> void:
	for stop in world.spots:
		if not stop is EventWorld.Invitation:
			continue
		stop.place(scenery.pieces[stop.index])
		print("REWARD " if stop.id == EventWorld.SCALE_ID else "EVENT ", stop.index+1, " ", stop.id, " seed=", stop.room_seed)


func _after_rules() -> void:
	loot.step()
	loot_view.present(session.battle.ticks)
	for event in session.battle.events:
		if event.kind != &"spot_used":
			continue
		if event.spot is EventWorld.Invitation:
			_event_transition(EventWorld.TITLES[event.spot.id], _open_event.bind(event.spot))
			return
		if event.spot.kind == &"stove":
			_say(Gifts.give(dungeon, event.spot))


func _event_transition(title: String, job: Callable) -> void:
	var duration := crossing.least_seconds
	crossing.least_seconds = 0.
	curtain.title = title
	curtain.words = ""
	_handoff = true
	var jobs: Array[Array] = [[title, job]]
	await crossing.run(jobs)
	crossing.least_seconds = duration
	while not curtain.opened():
		await get_tree().process_frame
	curtain.words = "下一屉还在蒸…"


func _open_event(stop: EventWorld.Invitation) -> void:
	# Draw only on the first actual visit, never for skipped rooms or re-entry.
	if stop.id == EventWorld.SCALE_ID and stop.layout_index < 0:
		if _scale_order.is_empty():
			var rng := RandomNumberGenerator.new()
			rng.seed = stop.room_seed
			_scale_order = EventWorld.Scale.Layout.draw(rng, _last_scale)
		_last_scale = _scale_order.pop_front()
		stop.layout_index = _last_scale
		print("SCALE room=", stop.index+1, " layout=", stop.layout_index)
	activity = EventStage.new()
	activity.open(self, stop)


func leave_event() -> void:
	if activity and activity.can_leave() and not crossing.busy and curtain.opened() and can_process():
		_event_transition("第 %d 层" % dungeon.depth, _close_event)


func _close_event() -> void:
	activity.close(self)
	activity = null
	_dummy_wait = 0
	_rejoin()


func _exit_tree() -> void:
	if activity:
		get_viewport().disable_3d = false
	super._exit_tree()


func _options() -> PackedStringArray:
	return PackedStringArray(["seed=%d" % first_seed])


func configure(pick: Dictionary, catalog: Dictionary, map_seed: int) -> void:
	first_seed = map_seed
	loadout = {"guest": pick.guest, "weapon": catalog.weapon[pick.weapon],
		"item": catalog.item[pick.item], "sauce": catalog.sauce[pick.sauce]}
	live = false
	devices.allow_join = false
	theme = DockTheme if first_seed & 1 else HallTheme
	stops.plot_themes.assign([DockTheme.id, HallTheme.id] if theme == DockTheme else [HallTheme.id, DockTheme.id])
	hud.title = "早市 / 百货" if theme == DockTheme else "百货 / 早市"
	hud.show_trial_keys = false
	hud.interact_label = "按住 F  "


func _join(slot: int, _weapon_index := -1) -> void:
	super._join(slot, WEAPONS.find(loadout.weapon))
	if loadout.guest == &"weaver":
		_dress(slot, ActorView.Look.WEAVER)


func _begin(_args: PackedStringArray) -> void:
	var fighter := dungeon.battle.fighters[0]
	_starting_seats = dungeon.battle.fighters.size()
	var bonuses: Array[int] = []
	bonuses.resize(_starting_seats)
	wallet = Loot.Piles.Wallet.new(bonuses, 5)
	_mint = LootView.Metal.new(true)
	var problem := dungeon.battle.pantry.fit(fighter, [loadout.sauce])
	if not problem.is_empty() or dungeon.battle.triggers.hold(0, loadout.item) == null:
		push_error("无法装配本次便当：" + problem)
		return
	coats[0].dress()
	escort = load(SILVER).instantiate()
	escort.automatic = false
	escort.autonomous_fire = false
	# The pilot chooses shoulders on its own local X axis. Align it with screen space.
	escort.rotation.y = DeviceInput.PartyFrame.YAW
	escort.station = Vector3(-1.14, 0, -.38)
	add_child(escort)
	escort.set_seed(first_seed)
	escort.follow(fighter)
	change_floor(first_seed)


func _enter() -> void:
	super._enter()
	loot = Loot.new(dungeon, wallet)
	loot_view = LootView.new(loot, scenery, _mint)


func _draft(seed_value: int) -> Callable:
	return trip_sheet.bind(seed_value, theme == HallTheme)


static func trip_sheet(seed_value: int, first_mall: bool) -> Blueprint:
	var sheet := paired(seed_value, first_mall)
	Clusters.populate(sheet, first_mall)
	return sheet


func _build(sheet: Blueprint) -> Array[Array]:
	Encounters.populate(sheet, stops.plot_themes, _starting_seats, dungeon.depth + 1)
	print("JOURNEY depth=", dungeon.depth + 1, " seed=", floor_seed, " layout=", sheet.plan.seed_used,
		" themes=", stops.plot_themes, " pick=", [loadout.guest, loadout.weapon.id, loadout.item.id, loadout.sauce.id])
	return super._build(sheet)


func _warm_sources() -> Array:
	warm.available_items = [loadout.item]
	var sources := [WEAPONS, Items.DUMMY]
	for fitting in world.sheet.fittings:
		if fitting.encounter:
			sources.append(fitting.encounter)
	return sources


func _put_away() -> void:
	_handoff = true
	escort.hide()
	loot_view = null
	loot = null
	super._put_away()


func _unveil() -> void:
	super._unveil()
	_rejoin()


func _rejoin() -> void:
	var leader := dungeon.battle.fighters[0]
	escort.spawn_at(leader.global_position + escort.global_basis * escort.station, atan2(leader.facing.x, leader.facing.z))
	escort.show()
	_hidden_trip = false


func advance() -> void:
	if crossing.busy or not curtain.opened():
		return
	if _handoff:
		devices.release_actions()
		_handoff = false
	if activity:
		activity.advance(self)
		return
	super.advance()
	if crossing.busy:
		return
	if movie or stops.outward.turning:
		if not _hidden_trip:
			escort.hide()
			escort.wind.clear()
			_hidden_trip = true
		return
	if _hidden_trip:
		devices.release_actions()
	if _hidden_trip or escort.position.distance_to(escort.leader.position) > escort.leash:
		_rejoin()
	escort.advance(DT)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M:
		if not crossing.busy and not movie and not activity:
			hud.map.large = not hud.map.large
