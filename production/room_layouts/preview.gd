extends "../dungeon_floor/floor.gd"
## Isolated full-floor preview. Keep the normal floor, encounters and door events.
const Layout = preload("layout.gd")
const Dock = preload("dock.gd")
const Tea = preload("tea.gd")
const TeaView = preload("tea_view.gd")
const QueueHall = preload("queue.gd")
const DockTheme = preload("../morning_room/theme/morning.tres")
const HallTheme = preload("../mall_room/theme/mall.tres")
const PropWorld = preload("../room_props/prop_world.gd")
const BreakView = preload("../room_props/break_view.gd")
const Mirror = preload("../morning_room/view/mirror.gd")

class Towpath:
	extends "res://combat/foe.gd"

	# Only guide pursuit in the clear strip between the furniture and the water.
	# Never redirect attacks, knockback, retreat, or a specialized foe's movement.
	func _steer(want: Vector3) -> Vector3:
		var fit: Tea = battle.get_parent().bridge
		var here := fit.local(Vector2(global_position.x,global_position.z))
		var goal := fit.local(Vector2(target.global_position.x,target.global_position.z))
		if absf(here.x)>Tea.HALF_RIVER+Tea.Sheet.AISLE-radius() or want.dot(target.global_position-global_position)<=0:
			return super._steer(want)
		var waypoint: Vector2
		if absf(here.x)>=Tea.HALF_RIVER+radius()-.01:
			if here.x*goal.x>=0 and absf(goal.x)>=Tea.HALF_RIVER:
				return super._steer(want)
			if absf(here.y)>Tea.HALF_PATH-radius()-.25:
				waypoint = fit.point(signf(here.x)*Tea.LANDING,0)
			else:
				waypoint = fit.point(0,0)
		elif absf(goal.x)>=Tea.HALF_RIVER:
			waypoint = fit.point(signf(goal.x)*Tea.LANDING,0)
		else:
			return super._steer(want)
		return global_position.direction_to(World.solid(waypoint))*want.length()


class PreviewSession:
	extends "res://floors/dungeon_session.gd"

	const ICE = preload("res://combat/content/ice.tres")
	var bridge: Tea

	func enter(next: World) -> void:
		super.enter(next)
		bridge = null
		for room in world.plan.rooms:
			if world.sheet.fittings[room.index] is Tea:
				bridge = world.sheet.fittings[room.index]
				_guide(world.battle_rooms[room.index])
		_ice_tracks()

	func _guide(arena: BattleRoom) -> void:
		# Arena waves normally alias the theme's resources. Copy only this room's rows.
		for i in arena.waves.size():
			var wave := arena.waves[i].duplicate()
			for k in wave.size():
				if wave[k].behavior == null and wave[k].role == "brawler":
					wave[k] = wave[k].duplicate()
					wave[k].behavior = Towpath
			arena.waves[i] = wave

	func restart() -> void:
		super.restart()
		_ice_tracks()

	# FloorSession.reset and leave clear patches. Only restore the room's own ice.
	func _ice_tracks() -> void:
		for fit in world.sheet.fittings:
			if fit is Layout:
				for point in fit.ice:
					battle.stain(World.solid(point),Layout.ICE_RADIUS,0x7fffffff,ICE.attacks[0].strikes[0].shot.slide_speed)

	func step(frames: Array) -> void:
		super.step(frames)
		if world != null and not left and wiped_ticks < 0:
			world.resolve_props(battle)


func _make_parts() -> void:
	theme = HallTheme if "mall" in OS.get_cmdline_user_args() else DockTheme
	if theme == HallTheme:
		# The mall shaders disable cutaways for cameras that see the probe-only ceiling.
		camera.cull_mask &= ~QueueHall.SeeThrough.MIRROR_LAYER
	dungeon = PreviewSession.new()
	session = dungeon
	hud = FloorHud.new()
	hud.dungeon = dungeon
	hud.map.session = dungeon
	play_log = FloorLog.new()
	play_log.folder = "room_layouts/logs/"+String(theme.id)
	play_log.title = theme.label+" · 子样房试玩"


func _draft(seed_value: int) -> Callable:
	return Tea.with_bridge.bind(RULES,theme,seed_value)


func _make_world() -> World:
	var made := PropWorld.new()
	made.melee_contact.connect(BreakView.contact.bind(effects,camera))
	return made


func _make_scenery() -> Scenery:
	var made: Scenery = QueueHall.new() if theme == HallTheme else TeaView.new()
	made._breaks._foley.actors = actors
	return made


func _last_jobs() -> Array[Array]:
	if theme == DockTheme:
		for label: Label3D in effects.find_children("*","Label3D",true,false):
			label.layers = Mirror.REAL
		return []
	var jobs: Array[Array] = scenery.mirror_jobs()
	for i in 10:
		jobs.append(["Mirror",func(): return Crossing.NEXT_FRAME])
	return jobs


func _present_place() -> void:
	if theme == HallTheme:
		scenery.ground.clock = dungeon.battle.ticks*DT
		var see: RefCounted = scenery.see
		for fighter in dungeon.battle.fighters:
			see.follow(fighter,fighter.global_position+Vector3.UP*.9,Vector2(1.15,1.35),DT)
		for foe in dungeon.battle.foes:
			if not foe.def.practice and (see.spots.has(foe) or see.spots.size() < see.MOST-4+dungeon.battle.fighters.size()):
				see.follow(foe,foe.global_position+Vector3.UP*.54,Vector2.ONE*maxf(1.0,foe.radius()*2),DT,.54)
		see.present(camera,DT)
	super._present_place()


func _enter() -> void:
	super._enter()
	for room in world.plan.rooms:
		var f := world.sheet.fittings[room.index]
		if f is Layout:
			var title := "茶座 · 一水独桥" if f is Tea else ("卸货码头" if theme == DockTheme else "排队区")+" "+"ABC"[f.variant]
			print("LAYOUT ",theme.id," ",room.index+1," ",title," ports=",room.links.size(),
				" props=",f.props.size()," centre=",f.center," front=",f.front," normal=",f.normal)
			if live:
				play_log.line("房间 %d · %s · %d 个接口，%d 组陈设" % [
					room.index+1,title,room.links.size(),f.props.size()])
	if dungeon.depth != 1 or dungeon.battle.fighters.size() != 1:
		return
	for arg in OS.get_cmdline_user_args():
		if arg in ["focus=A","focus=B","focus=C","focus=T"]:
			var i := find_room("ABCT".find(arg.right(1)))
			if i >= 0:
				var fit := world.sheet.fittings[i]
				var start: Vector2 = fit.point(-Tea.LANDING,0) if fit is Tea else fit.center
				dungeon.battle.fighters[0].relocate(World.solid(start),0)
			return


func find_room(which: int) -> int:
	for room in world.plan.rooms:
		var f := world.sheet.fittings[room.index]
		if f is Layout and f.variant == which:
			return room.index
	return -1
